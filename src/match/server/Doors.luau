--!strict
-- Front doors: walk up and press E (or tap the prompt) to open or close them.
-- The doors themselves are built by Kit.door in Map/Kit.luau.
--
-- Locked doors (Kit.lockDoor) need a lockpick: hold E for 3 seconds to pick the lock.
--   "Lockpicks"       player attribute: lockpicks found in this match (used first, lost at the end).
--   "SavedLockpicks"  player attribute: lockpicks bought in the Store, saved on the account
--                     (Shared.PlayerData, read when you join). At most MAX_SAVED_PER_MATCH a match.
--   "LockpicksUsed"   player attribute: saved lockpicks used this match (reset by Match.luau).

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local Doors = {}

local SWING = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local MAX_SAVED_PER_MATCH = 3
local started = false
local busy: { [BasePart]: boolean } = {}

-- The saved-data module comes from the lobby work. If it (or its lockpick functions)
-- isn't there, bought lockpicks simply aren't available.
local PlayerData: any = nil
do
	local module = ReplicatedStorage.Shared:FindFirstChild("PlayerData")
	if module and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" then
			PlayerData = result
		end
	end
end

local function toast(player: Player, text: string)
	Remotes.get("Toast"):FireClient(player, text)
end

local function swing(door: BasePart, prompt: ProximityPrompt, open: boolean)
	local target = door:GetAttribute(if open then "OpenCFrame" else "ClosedCFrame") :: CFrame?
	if not target then
		return
	end
	door:SetAttribute("Open", open)
	prompt.ActionText = if open then "Close" else "Open"
	-- An open door never traps anyone; a closed one blocks the way (and bullets).
	door.CanCollide = not open
	TweenService:Create(door, SWING, { CFrame = target }):Play()
end

local function unlock(door: BasePart, prompt: ProximityPrompt)
	door:SetAttribute("Locked", false)
	local padlock = door:FindFirstChild("Padlock")
	if padlock then
		padlock:Destroy()
	end
	prompt.ObjectText = "Door"
	prompt.HoldDuration = 0
	swing(door, prompt, true)
end

-- Uses a found lockpick, or else a saved one. Returns true if the lock was picked.
local function useLockpick(player: Player): boolean
	local found = (player:GetAttribute("Lockpicks") :: number?) or 0
	if found > 0 then
		player:SetAttribute("Lockpicks", found - 1)
		toast(player, "Lock picked! (used a found lockpick)")
		return true
	end
	local saved = (player:GetAttribute("SavedLockpicks") :: number?) or 0
	local used = (player:GetAttribute("LockpicksUsed") :: number?) or 0
	if saved <= 0 then
		toast(player, "Locked. You need a lockpick.")
		return false
	end
	if used >= MAX_SAVED_PER_MATCH then
		toast(player, `You've used {MAX_SAVED_PER_MATCH} of your own lockpicks this match. Find one to open more.`)
		return false
	end
	if not (PlayerData and PlayerData.spendLockpickAsync) then
		toast(player, "Your lockpicks can't be used right now.")
		return false
	end
	local ok, spent = pcall(PlayerData.spendLockpickAsync, player.UserId)
	if not (ok and spent == true) then
		toast(player, "Couldn't use your lockpick right now. Try again.")
		return false
	end
	player:SetAttribute("SavedLockpicks", math.max(0, saved - 1))
	player:SetAttribute("LockpicksUsed", used + 1)
	toast(player, `Lock picked! ({math.max(0, saved - 1)} lockpicks left)`)
	return true
end

-- Breaking a locked door with the Breaker: louder and slower than a lockpick, but you
-- don't need one. Each hit dents the door; on the last one it bursts open.
Doors.BashesToBreak = 5

local function bangSound(door: BasePart, final: boolean)
	local sound = Instance.new("Sound")
	sound.SoundId = "rbxasset://sounds/swordlunge.wav"
	sound.PlaybackSpeed = if final then 0.45 else 0.6
	sound.Volume = if final then 1.6 else 1.1
	sound.RollOffMaxDistance = 160 -- people nearby hear you breaking in
	sound.Parent = door
	sound:Play()
	task.delay(2, function()
		sound:Destroy()
	end)
end

-- Called by Weapons when a melee swing hits a door. Returns true if it was a locked door.
function Doors.bash(door: BasePart, player: Player, weaponName: string): boolean
	if door.Name ~= "Door" or door:GetAttribute("Locked") ~= true then
		return false
	end
	if weaponName ~= "Breaker" then
		toast(player, "Locked. Break it down with your Breaker, or use a lockpick.")
		return true
	end
	if player:GetAttribute("Alive") ~= true then
		return true
	end
	local hits = ((door:GetAttribute("Bashes") :: number?) or 0) + 1
	door:SetAttribute("Bashes", hits)
	local closed = door:GetAttribute("ClosedCFrame") :: CFrame?
	if hits < Doors.BashesToBreak then
		bangSound(door, false)
		-- A little jolt so you can see it took the hit.
		if closed then
			door.CFrame = closed * CFrame.new(0, 0, 0.12)
			TweenService:Create(door, TweenInfo.new(0.15), { CFrame = closed }):Play()
		end
		toast(player, `Breaking in... {hits}/{Doors.BashesToBreak}`)
		return true
	end
	bangSound(door, true)
	local prompt = door:FindFirstChild("DoorPrompt")
	if prompt and prompt:IsA("ProximityPrompt") then
		unlock(door, prompt)
	end
	door:SetAttribute("Broken", true)
	toast(player, "Door smashed open!")
	return true
end

local function onTriggered(prompt: ProximityPrompt, player: Player)
	if prompt.Name ~= "DoorPrompt" then
		return
	end
	local door = prompt.Parent
	if not (door and door:IsA("BasePart") and door.Name == "Door") or busy[door] then
		return
	end
	if door:GetAttribute("Locked") == true then
		if player:GetAttribute("Alive") ~= true then
			toast(player, "You can pick locks during a match.")
			return
		end
		busy[door] = true
		if useLockpick(player) and door.Parent then
			unlock(door, prompt)
		end
		busy[door] = nil
		return
	end
	swing(door, prompt, door:GetAttribute("Open") ~= true)
end

local function loadSaved(player: Player)
	if not (PlayerData and PlayerData.getLockpicksAsync) then
		return
	end
	local ok, count = pcall(PlayerData.getLockpicksAsync, player.UserId)
	if ok and type(count) == "number" and player.Parent then
		player:SetAttribute("SavedLockpicks", count)
	end
end

function Doors.init()
	if started then
		return
	end
	started = true
	ProximityPromptService.PromptTriggered:Connect(onTriggered)
	Players.PlayerAdded:Connect(function(player)
		task.spawn(loadSaved, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(loadSaved, player)
	end
end

return Doors
