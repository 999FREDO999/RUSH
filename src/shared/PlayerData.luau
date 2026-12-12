--!strict
-- Saves each player's coins, Rush Points, XP, bought items and Locker picks (server only).
-- Both places use the same DataStore, so everything carries between lobby and match.
--
-- The lobby keeps a copy while you're in it and saves it when you leave (and every minute).
-- The match never overwrites that copy: it only adds coins and XP with addRewardsAsync.
--
-- In Studio, saving needs Game Settings > Security > "Enable Studio Access to API Services".
-- Without it, everything still works but is forgotten when you stop.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Gunsmith = require(ReplicatedStorage.Shared.Gunsmith)

local PlayerData = {}

export type Data = {
	Coins: number,
	Points: number,
	Lockpicks: number, -- bought lockpicks not used yet (matches spend them with spendLockpickAsync)
	XP: number, -- total XP ever earned; the level comes from it (Shared.Progression)
	Owned: { [string]: boolean }, -- "Category:Id" = true
	Equipped: { [string]: string }, -- Category = Id
	Favourites: { [string]: boolean }, -- "Category:Id" = true, starred in the Locker
	Receipts: { [string]: boolean }, -- Robux purchases already given (so none count twice)
	Builds: { [string]: { [string]: string } }, -- Gunsmith: Gun = { Slot = attachment Id }
	Mastery: { [string]: number }, -- Gunsmith: Gun = mastery points
	GunUnlocks: { [string]: boolean }, -- Gunsmith: "Gun:Attachment" = bought with coins
	EmoteSlots: { string }, -- the six emotes on your emote wheel ("" = empty)
}

local EMOTE_SLOTS = 6

local STORE_NAME = "RushPlayers_v1"

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	end
end

local function key(userId: number): string
	return `u_{userId}`
end

local function default(): Data
	local equipped: { [string]: string } = {}
	for category, id in Cosmetics.Defaults :: { [string]: string } do
		equipped[category] = id
	end
	return { Coins = 0, Points = 0, XP = 0, Lockpicks = 0, Owned = {}, Equipped = equipped, Favourites = {}, Receipts = {}, Builds = {}, Mastery = {}, GunUnlocks = {}, EmoteSlots = { Cosmetics.Defaults.Emote, "", "", "", "", "" } }
end

-- Turns whatever was saved into a full, valid Data table.
local function clean(raw: any): Data
	local data = default()
	if type(raw) ~= "table" then
		return data
	end
	data.Coins = if type(raw.Coins) == "number" then math.max(0, math.floor(raw.Coins)) else 0
	data.Points = if type(raw.Points) == "number" then math.max(0, math.floor(raw.Points)) else 0
	data.XP = if type(raw.XP) == "number" then math.max(0, math.floor(raw.XP)) else 0
	data.Lockpicks = if type(raw.Lockpicks) == "number" then math.max(0, math.floor(raw.Lockpicks)) else 0
	if type(raw.Owned) == "table" then
		for itemKey, value in raw.Owned do
			if type(itemKey) == "string" and value == true then
				data.Owned[itemKey] = true
			end
		end
	end
	if type(raw.Favourites) == "table" then
		for itemKey, value in raw.Favourites do
			if type(itemKey) == "string" and value == true then
				data.Favourites[itemKey] = true
			end
		end
	end
	if type(raw.Receipts) == "table" then
		for receipt, value in raw.Receipts do
			if type(receipt) == "string" and value == true then
				data.Receipts[receipt] = true
			end
		end
	end
	if type(raw.GunUnlocks) == "table" then
		for unlockKey, value in raw.GunUnlocks do
			if type(unlockKey) == "string" and value == true then
				data.GunUnlocks[unlockKey] = true
			end
		end
	end
	if type(raw.Mastery) == "table" then
		for _, gunId in Gunsmith.Guns do
			local points = raw.Mastery[gunId]
			if type(points) == "number" and points > 0 then
				data.Mastery[gunId] = math.floor(points)
			end
		end
	end
	if type(raw.Builds) == "table" then
		for _, gunId in Gunsmith.Guns do
			local build = raw.Builds[gunId]
			if type(build) == "table" then
				local kept = {}
				for _, slot in Gunsmith.Slots do
					local id = build[slot]
					local attachment = Gunsmith.find(id)
					if attachment and attachment.Slot == slot and Gunsmith.unlocked(data.GunUnlocks, data.Mastery, gunId, id) then
						kept[slot] = id
					end
				end
				data.Builds[gunId] = kept
			end
		end
	end
	if type(raw.EmoteSlots) == "table" then
		for i = 1, EMOTE_SLOTS do
			local id = raw.EmoteSlots[i]
			data.EmoteSlots[i] = if type(id) == "string" and (id == "" or Cosmetics.owns(data.Owned, "Emote", id)) then id else ""
		end
	end
	if type(raw.Equipped) == "table" then
		for _, category in Cosmetics.Categories do
			local id = raw.Equipped[category]
			if type(id) == "string" and Cosmetics.owns(data.Owned, category, id) then
				data.Equipped[category] = id
			end
		end
	end
	return data
end

local function retry<T>(attempts: number, fn: () -> T): (boolean, T?)
	for attempt = 1, attempts do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		warn(`[RUSH] Saving service error (try {attempt}): {result}`)
		if attempt < attempts then
			task.wait(attempt)
		end
	end
	return false, nil
end

local cache: { [Player]: Data } = {}
local savingOff = store == nil

-- Shows a player's data on their Player object, where their own device can read it:
-- Coins, Points, XP, OwnedItems (JSON list) and Equipped<Category>.
function PlayerData.publish(player: Player)
	local data = cache[player]
	if not data then
		return
	end
	player:SetAttribute("Coins", data.Coins)
	player:SetAttribute("Points", data.Points)
	player:SetAttribute("XP", data.XP)
	player:SetAttribute("SavedLockpicks", data.Lockpicks)
	player:SetAttribute("OwnedItems", HttpService:JSONEncode(data.Owned))
	player:SetAttribute("FavouriteItems", HttpService:JSONEncode(data.Favourites))
	player:SetAttribute("GunBuilds", HttpService:JSONEncode(data.Builds))
	player:SetAttribute("GunMastery", HttpService:JSONEncode(data.Mastery))
	player:SetAttribute("GunUnlocks", HttpService:JSONEncode(data.GunUnlocks))
	player:SetAttribute("EmoteSlots", HttpService:JSONEncode(data.EmoteSlots))
	for _, category in Cosmetics.Categories do
		player:SetAttribute(`Equipped{category}`, data.Equipped[category])
	end
end

-- Loads a player's saved data (lobby). Always returns something, even if loading fails.
function PlayerData.load(player: Player): Data
	local data: Data
	local isNew = false
	if store and not savingOff then
		local ok, raw = retry(3, function()
			return (store :: DataStore):GetAsync(key(player.UserId))
		end)
		if ok then
			isNew = raw == nil
			data = clean(raw)
		else
			-- Studio without API access, or the service is down: play on, but don't save
			-- over what's stored.
			savingOff = true
			isNew = true
			data = default()
			warn("[RUSH] Couldn't load saved data, so this session won't save. In Studio: Game Settings > Security > Enable Studio Access to API Services.")
		end
	else
		isNew = true
		data = default()
	end
	if isNew and RunService:IsStudio() then
		data.Coins = Config.Economy.StudioStarterCoins
		data.Points = Config.Economy.StudioStarterPoints
	end
	cache[player] = data
	PlayerData.publish(player)
	return data
end

function PlayerData.get(player: Player): Data?
	return cache[player]
end

-- Writes the lobby's copy to the DataStore. Returns true when it's safely stored.
function PlayerData.save(player: Player): boolean
	local data = cache[player]
	if not data then
		return false
	end
	if savingOff or not store then
		return true
	end
	local ok = retry(3, function()
		-- A player is only ever in one place at a time, so the lobby's copy is the latest
		-- while they're here (the match adds its coins after they've left the lobby).
		return (store :: DataStore):UpdateAsync(key(player.UserId), function()
			return data
		end)
	end)
	return ok
end

-- Forgets a player who left (after saving).
function PlayerData.release(player: Player)
	cache[player] = nil
end

-- Match only: reads a player's saved data without keeping it.
function PlayerData.readAsync(userId: number): Data?
	if not store then
		return nil
	end
	local ok, raw = retry(2, function()
		return (store :: DataStore):GetAsync(key(userId))
	end)
	if ok and raw ~= nil then
		return clean(raw)
	end
	return nil
end

-- Match only: adds coins, XP and Gunsmith mastery points (Gun = points) straight to the saved data.
function PlayerData.addRewardsAsync(userId: number, coins: number, xp: number, mastery: { [string]: number }?): boolean
	if not store or (coins <= 0 and xp <= 0 and not (mastery and next(mastery))) then
		return false
	end
	local ok = retry(3, function()
		return (store :: DataStore):UpdateAsync(key(userId), function(old: any)
			local data = clean(old)
			data.Coins += math.max(0, math.floor(coins))
			data.XP += math.max(0, math.floor(xp))
			if mastery then
				for gunId, points in mastery do
					if Gunsmith.isGun(gunId) and points > 0 then
						data.Mastery[gunId] = (data.Mastery[gunId] or 0) + math.floor(points)
					end
				end
			end
			return data
		end)
	end)
	return ok
end

-- Match only: how many bought lockpicks a player has saved.
function PlayerData.getLockpicksAsync(userId: number): number
	local data = PlayerData.readAsync(userId)
	return if data then data.Lockpicks else 0
end

-- Match only: uses one saved lockpick. Returns true only if one was really taken off the
-- saved count, so a door should only open when this says true.
function PlayerData.spendLockpickAsync(userId: number): boolean
	if not store then
		return false
	end
	local spent = false
	local ok = retry(3, function()
		return (store :: DataStore):UpdateAsync(key(userId), function(old: any)
			local data = clean(old)
			if data.Lockpicks <= 0 then
				spent = false
				return nil -- nothing to change
			end
			data.Lockpicks -= 1
			spent = true
			return data
		end)
	end)
	return ok and spent
end

return PlayerData
