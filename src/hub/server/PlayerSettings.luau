--!strict
-- Your game settings (camera, keys, show armour) in the lobby: the same saved settings the
-- match uses (DataStore "RushSettings_v1", key "settings_<UserId>", a JSON string), so the
-- lobby's SETTINGS page and the match's SETTINGS menu change the same thing. The match's
-- copy is src/match/server/PlayerSettings.luau; keep the two in step.
--
-- The client sends the whole JSON; the server keeps it on the player as the attribute
-- "RushSettings" and saves it a moment later (and when they leave), so it's stored before a
-- teleport into a match. In Studio, saving needs "Enable Studio Access to API Services".

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerSettings = {}

local MAX_LENGTH = 2000
local SAVE_DELAY = 4
local store: DataStore? = nil
local dirty: { [Player]: boolean } = {}
local lastSent: { [Player]: number } = {}
local saveQueued: { [Player]: boolean } = {}

local function key(player: Player): string
	return `settings_{player.UserId}`
end

local function load(player: Player)
	local value: any = ""
	if store then
		local ok, result = pcall(function()
			return (store :: DataStore):GetAsync(key(player))
		end)
		if ok and type(result) == "string" and #result <= MAX_LENGTH then
			value = result
		end
	end
	if player.Parent then
		player:SetAttribute("RushSettings", value)
	end
end

local function save(player: Player)
	if not dirty[player] or not store then
		return
	end
	dirty[player] = nil
	local value = player:GetAttribute("RushSettings")
	if type(value) ~= "string" then
		return
	end
	pcall(function()
		(store :: DataStore):SetAsync(key(player), value)
	end)
end

function PlayerSettings.init()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore("RushSettings_v1")
	end)
	store = if ok then result else nil

	local folder = ReplicatedStorage:WaitForChild("Remotes")
	local remote = Instance.new("RemoteEvent")
	remote.Name = "RushSettings"
	remote.Parent = folder
	remote.OnServerEvent:Connect(function(player, value)
		if type(value) ~= "string" or #value > MAX_LENGTH then
			return
		end
		local now = os.clock()
		if lastSent[player] and now - lastSent[player] < 0.5 then
			return
		end
		lastSent[player] = now
		player:SetAttribute("RushSettings", value)
		dirty[player] = true
		if not saveQueued[player] then
			saveQueued[player] = true
			task.delay(SAVE_DELAY, function()
				saveQueued[player] = nil
				if player.Parent then
					save(player)
				end
			end)
		end
	end)

	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		save(player)
		dirty[player] = nil
		lastSent[player] = nil
		saveQueued[player] = nil
	end)
	game:BindToClose(function()
		for _, player in Players:GetPlayers() do
			save(player)
		end
	end)
end

return PlayerSettings
