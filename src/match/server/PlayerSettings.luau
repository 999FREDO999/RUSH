--!strict
-- Saves each player's own settings (camera, key bindings) so they stay between matches.
-- The client sends its settings as a small JSON string; the server keeps it on the player as
-- the attribute "RushSettings" and saves it when they leave. In Studio, saving only works
-- with "Enable Studio Access to API Services" on (Game Settings > Security); without it the
-- settings still work, they just reset next time.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerSettings = {}

local MAX_LENGTH = 2000
local store: DataStore? = nil
local dirty: { [Player]: boolean } = {}
local lastSent: { [Player]: number } = {}

local function key(player: Player): string
	return `settings_{player.UserId}`
end

local function load(player: Player)
	-- Left Shift is the sprint key, so Roblox's own Shift Lock is switched off (the gun camera
	-- already gives an over-the-shoulder view).
	player.DevEnableMouseLock = false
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
		-- No more than once a second.
		local now = os.clock()
		if lastSent[player] and now - lastSent[player] < 1 then
			return
		end
		lastSent[player] = now
		player:SetAttribute("RushSettings", value)
		dirty[player] = true
	end)

	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		save(player)
		dirty[player] = nil
		lastSent[player] = nil
	end)
	game:BindToClose(function()
		for _, player in Players:GetPlayers() do
			save(player)
		end
	end)
end

return PlayerSettings
