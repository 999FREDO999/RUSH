--!strict
-- The Solo matchmaking queue, shared by every hub server.
--
-- How it works (design doc, "Matchmaking in short"):
--   * Pressing Play puts you in a shared list (a MemoryStore sorted map) that every
--     hub server can read.
--   * One hub server at a time is the "matchmaker" (it holds a short lock).
--   * When the list has MaxPlayers, or FillSeconds have passed since the first player
--     joined and at least MinPlayers are waiting, the matchmaker reserves a private
--     Match server and tells every hub server (MessagingService) who goes there.
--   * Each hub server then teleports its own players into that match together.
--
-- In Studio, or when MemoryStore isn't reachable, it falls back to a queue for this
-- server only, so the Play button and countdown can still be tested. The teleport
-- itself only works in the published game.

local MemoryStoreService = game:GetService("MemoryStoreService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TeleportHelper = require(ReplicatedStorage.Shared.TeleportHelper)

local Queue = {}

local QUEUE_MAP = "RushSoloQueue_v1"
local LOCK_MAP = "RushLocks_v1"
local LOCK_KEY = "SoloMatchmaker"
local TOPIC = "RushMatchFound_v1"
local TICK_SECONDS = 3
local ENTRY_LIFETIME = 90 -- an entry vanishes if its hub server stops refreshing it
local REFRESH_SECONDS = 30
local LOCK_LIFETIME = 10

type Entry = { UserId: number, JoinedAt: number }

local toastRemote = Remotes.get("Toast")

local queueMap: MemoryStoreSortedMap? = nil
local lockMap: MemoryStoreSortedMap? = nil
local sharedQueue = false

local queued: { [Player]: number } = {} -- player -> time they joined (os.time)
local lastRefresh: { [Player]: number } = {}
local handledCodes: { [string]: boolean } = {}

local function toast(player: Player, text: string)
	toastRemote:FireClient(player, text)
end

local function setStatus(player: Player, state: string, count: number?, startsIn: number?)
	player:SetAttribute("QueueState", state)
	player:SetAttribute("QueueCount", count or 0)
	player:SetAttribute("QueueStartsIn", startsIn or -1)
end

local function writeEntry(player: Player)
	local map = queueMap
	if not (sharedQueue and map) then
		return
	end
	local joinedAt = queued[player]
	local ok, err = pcall(function()
		map:SetAsync(tostring(player.UserId), { JoinedAt = joinedAt }, ENTRY_LIFETIME)
	end)
	if ok then
		lastRefresh[player] = os.clock()
	else
		warn(`[RUSH] Queue write failed: {err}`)
	end
end

local function removeEntry(userId: number)
	local map = queueMap
	if not (sharedQueue and map) then
		return
	end
	pcall(function()
		map:RemoveAsync(tostring(userId))
	end)
end

function Queue.join(player: Player)
	if queued[player] then
		return
	end
	queued[player] = os.time()
	setStatus(player, "Queued", 1, -1)
	task.spawn(writeEntry, player)
end

function Queue.leave(player: Player)
	if not queued[player] then
		return
	end
	queued[player] = nil
	lastRefresh[player] = nil
	setStatus(player, "Idle")
	task.spawn(removeEntry, player.UserId)
end

-- Everyone waiting, in every hub server (or just this one in Studio).
local function readEntries(): { Entry }
	local entries: { Entry } = {}
	local map = queueMap
	if sharedQueue and map then
		local ok, result = pcall(function()
			return map:GetRangeAsync(Enum.SortDirection.Ascending, 200)
		end)
		if ok then
			for _, item in result :: { any } do
				local userId = tonumber(item.key)
				local value = item.value
				if userId and type(value) == "table" and type(value.JoinedAt) == "number" then
					table.insert(entries, { UserId = userId, JoinedAt = value.JoinedAt })
				end
			end
			return entries
		end
		warn(`[RUSH] Queue read failed: {result}`)
	end
	for player, joinedAt in queued do
		table.insert(entries, { UserId = player.UserId, JoinedAt = joinedAt })
	end
	return entries
end

local function isMatchmaker(): boolean
	local map = lockMap
	if not (sharedQueue and map) then
		return true
	end
	local ok, holder = pcall(function()
		return map:UpdateAsync(LOCK_KEY, function(current)
			if current == nil or current == game.JobId then
				return game.JobId
			end
			return nil
		end, LOCK_LIFETIME)
	end)
	return ok and holder == game.JobId
end

-- Called on every hub server when a match is made. Sends this server's players in it.
local function onMatchFound(code: string, userIds: { number })
	if handledCodes[code] then
		return
	end
	handledCodes[code] = true

	local going: { Player } = {}
	for _, userId in userIds do
		local player = Players:GetPlayerByUserId(userId)
		if player and queued[player] then
			queued[player] = nil
			lastRefresh[player] = nil
			setStatus(player, "Teleporting")
			table.insert(going, player)
		end
	end
	if #going == 0 then
		return
	end

	-- Each player's Locker choices travel with them into the match.
	local loadouts = {}
	for _, player in going do
		loadouts[tostring(player.UserId)] = {
			Outfit = player:GetAttribute("EquippedOutfit"),
			Backpack = player:GetAttribute("EquippedBackpack"),
			GunSkin = player:GetAttribute("EquippedGunSkin"),
			Breaker = player:GetAttribute("EquippedBreaker"),
			Helmet = player:GetAttribute("EquippedHelmet"),
			Chest = player:GetAttribute("EquippedChest"),
			Glider = player:GetAttribute("EquippedGlider"),
			GliderCamo = player:GetAttribute("EquippedGliderCamo"),
			Builds = player:GetAttribute("GunBuilds"), -- Gunsmith builds (JSON text)
		}
	end
	local data = { Mode = "Solo", Expected = #userIds, Loadouts = loadouts }
	if not TeleportHelper.teleportToReserved(TeleportHelper.resolvePlaceId(Config.PlaceIds.Match), code, going, data) then
		for _, player in going do
			setStatus(player, "Idle")
			toast(player, "Couldn't join the match. Press Play to try again.")
		end
	end
end

local function makeMatch(entries: { Entry })
	table.sort(entries, function(a, b)
		return a.JoinedAt < b.JoinedAt
	end)
	local chosen: { number } = {}
	for i = 1, math.min(#entries, Config.Queue.MaxPlayers) do
		table.insert(chosen, entries[i].UserId)
	end

	local canGo, reason = TeleportHelper.canTeleport(TeleportHelper.resolvePlaceId(Config.PlaceIds.Match))
	if not canGo then
		-- Testing in Studio: show what would have happened, then reset.
		for _, userId in chosen do
			local player = Players:GetPlayerByUserId(userId)
			if player then
				Queue.leave(player)
				toast(player, `Match found with {#chosen} player(s)! {reason}`)
			end
		end
		return
	end

	local ok, code = pcall(function()
		local accessCode = TeleportService:ReserveServer(TeleportHelper.resolvePlaceId(Config.PlaceIds.Match))
		return accessCode
	end)
	if not ok or type(code) ~= "string" then
		warn(`[RUSH] Couldn't reserve a match server: {code}`)
		return
	end

	for _, userId in chosen do
		task.spawn(removeEntry, userId)
	end
	if sharedQueue then
		local published = pcall(function()
			MessagingService:PublishAsync(TOPIC, { Code = code, UserIds = chosen })
		end)
		if not published then
			warn("[RUSH] Couldn't tell other hub servers about the match.")
		end
	end
	onMatchFound(code, chosen)
end

local function tick()
	-- Keep our own entries alive, and drop players who left.
	for player in queued do
		if player.Parent == nil then
			queued[player] = nil
		elseif os.clock() - (lastRefresh[player] or 0) > REFRESH_SECONDS then
			task.spawn(writeEntry, player)
		end
	end

	local entries = readEntries()
	local count = #entries
	local oldest = math.huge
	for _, entry in entries do
		oldest = math.min(oldest, entry.JoinedAt)
	end
	local now = os.time()
	local startsIn = if count >= Config.Queue.MinPlayers then math.max(0, oldest + Config.Queue.FillSeconds - now) else -1

	for player in queued do
		setStatus(player, "Queued", math.max(count, 1), startsIn)
	end

	local ready = count >= Config.Queue.MaxPlayers or (count >= Config.Queue.MinPlayers and startsIn == 0)
	if ready and count > 0 and isMatchmaker() then
		makeMatch(entries)
	end
end

function Queue.start()
	-- Try the shared queue. This needs the game to be published; in Studio it also needs
	-- "Enable Studio Access to API Services" in Game Settings > Security.
	local ok = pcall(function()
		queueMap = MemoryStoreService:GetSortedMap(QUEUE_MAP)
		lockMap = MemoryStoreService:GetSortedMap(LOCK_MAP)
		MessagingService:SubscribeAsync(TOPIC, function(message)
			local data = message.Data
			if type(data) == "table" and type(data.Code) == "string" and type(data.UserIds) == "table" then
				onMatchFound(data.Code, data.UserIds)
			end
		end)
	end)
	sharedQueue = ok and not game:GetService("RunService"):IsStudio()
	print(`[RUSH] Queue running ({if sharedQueue then "shared across hub servers" else "this server only (Studio test)"}).`)

	Remotes.get("QueueJoin").OnServerEvent:Connect(Queue.join)
	Remotes.get("QueueLeave").OnServerEvent:Connect(Queue.leave)
	Players.PlayerAdded:Connect(function(player)
		setStatus(player, "Idle")
	end)
	for _, player in Players:GetPlayers() do
		setStatus(player, "Idle")
	end
	Players.PlayerRemoving:Connect(function(player)
		if queued[player] then
			queued[player] = nil
			task.spawn(removeEntry, player.UserId)
		end
		lastRefresh[player] = nil
	end)

	task.spawn(function()
		while true do
			task.wait(TICK_SECONDS)
			local success, err = pcall(function()
				tick()
			end)
			if not success then
				warn(`[RUSH] Queue tick failed: {err}`)
			end
		end
	end)
end

return Queue
