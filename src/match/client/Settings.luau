--!strict
-- Your own game settings: camera and key bindings. Changed in the SETTINGS panel
-- (Settings.client.luau) and saved on the server, so they stay between matches.
--
-- Other scripts read them with Settings.get("FieldOfView") or Settings.key("LeanLeft"),
-- and listen to Settings.Changed to react when something changes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer

local Settings = {}

Settings.Defaults = {
	Shoulder = "Right", -- which shoulder the camera looks over while holding a gun
	CameraDistance = 10, -- studs behind you while holding a gun
	FieldOfView = 70,
	Sensitivity = 1, -- mouse look speed
	AimSensitivity = 0.6, -- look speed while aiming down sights (times the normal speed)
	AimMode = "Hold", -- "Hold" right click to aim, or "Toggle"
	GunView = "Auto", -- with a gun out: "Auto" (keep first person if you were in it), "Shoulder" or "First"
	Wheel = "Zoom", -- mouse wheel: "Zoom" the camera, or "Items" to switch toolbar slots
	ShowArmor = "On", -- "Off" hides your helmet and chest plate (you still have their protection)
	Keys = {
		LeanLeft = "Z",
		LeanRight = "X",
		Crouch = "C",
		Sprint = "LeftShift",
		SwapShoulder = "V",
		Reload = "R",
		Map = "M",
	},
} :: { [string]: any }

-- Names shown in the panel, in order.
Settings.KeyActions = {
	{ Id = "LeanLeft", Name = "Peek left" },
	{ Id = "LeanRight", Name = "Peek right" },
	{ Id = "Crouch", Name = "Crouch" },
	{ Id = "Sprint", Name = "Sprint" },
	{ Id = "SwapShoulder", Name = "Swap shoulder" },
	{ Id = "Reload", Name = "Reload" },
	{ Id = "Map", Name = "Map" },
}

local values: { [string]: any } = {}
local changedEvent = Instance.new("BindableEvent")
-- Fires with the setting's name whenever one changes.
Settings.Changed = changedEvent.Event

local function copyDefaults()
	for name, value in Settings.Defaults do
		if type(value) == "table" then
			local t = {}
			for k, v in value do
				t[k] = v
			end
			values[name] = t
		else
			values[name] = value
		end
	end
end
copyDefaults()

-- Takes saved values on top of the defaults (ignoring anything unknown or the wrong type).
local function merge(saved: any)
	if type(saved) ~= "table" then
		return
	end
	for name, default in Settings.Defaults do
		local v = saved[name]
		if name == "Keys" and type(v) == "table" then
			for action, key in v do
				if type(key) == "string" and values.Keys[action] ~= nil and (Enum.KeyCode :: any)[key] then
					values.Keys[action] = key
				end
			end
		elseif v ~= nil and type(v) == type(default) then
			values[name] = v
		end
	end
end

local function loadFromAttribute()
	local raw = player:GetAttribute("RushSettings")
	if type(raw) == "string" and raw ~= "" then
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok then
			merge(decoded)
		end
	end
end
loadFromAttribute()
-- The server fills this in a moment after you join.
task.spawn(function()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RushSettings", 30)
	if not remote then
		return
	end
	if player:GetAttribute("RushSettings") == nil then
		player:GetAttributeChangedSignal("RushSettings"):Wait()
	end
	loadFromAttribute()
	changedEvent:Fire("All")
end)

local saveQueued = false
local function queueSave()
	if saveQueued then
		return
	end
	saveQueued = true
	task.delay(1.5, function()
		saveQueued = false
		local remote = ReplicatedStorage:WaitForChild("Remotes"):FindFirstChild("RushSettings")
		if remote and remote:IsA("RemoteEvent") then
			remote:FireServer(HttpService:JSONEncode(values))
		end
	end)
end

function Settings.get(name: string): any
	return values[name]
end

function Settings.set(name: string, value: any)
	if values[name] == value then
		return
	end
	values[name] = value
	changedEvent:Fire(name)
	queueSave()
end

-- The key bound to an action, e.g. Settings.key("Crouch") -> Enum.KeyCode.C
function Settings.key(action: string): Enum.KeyCode
	local name = values.Keys[action] or Settings.Defaults.Keys[action]
	local ok, code = pcall(function()
		return (Enum.KeyCode :: any)[name]
	end)
	return if ok and code then code else (Enum.KeyCode :: any).Unknown
end

function Settings.setKey(action: string, key: Enum.KeyCode)
	-- A key can only do one thing: swap with whatever used it before.
	for other, name in values.Keys do
		if other ~= action and name == key.Name then
			values.Keys[other] = values.Keys[action]
		end
	end
	values.Keys[action] = key.Name
	changedEvent:Fire("Keys")
	queueSave()
end

function Settings.reset()
	copyDefaults()
	changedEvent:Fire("All")
	queueSave()
end

return Settings
