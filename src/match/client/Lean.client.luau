--!strict
-- Shoulder peeking (see server/Lean.luau): hold Z to lean left, X to lean right while a gun
-- is out (change the keys in SETTINGS). On a controller: hold D-pad left / D-pad up.
-- Draws everyone's lean (upper body tipped sideways) and moves your camera round the corner.

if workspace:GetAttribute("RushPlace") == "Hub" then
	return
end

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Settings = require(script.Parent.Settings)

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RushLean") :: RemoteEvent

local ANGLE = math.rad(22) -- how far the upper body tips
local CAMERA_SHIFT = 1.6
local CAMERA_ROLL = math.rad(7)

-- (E used to be peek right; it clashed with picking things up. Kept for the key check below.)
local promptsShown = 0
ProximityPromptService.PromptShown:Connect(function()
	promptsShown += 1
end)
ProximityPromptService.PromptHidden:Connect(function()
	promptsShown = math.max(0, promptsShown - 1)
end)

local function isLeft(key: Enum.KeyCode): boolean
	return key == Settings.key("LeanLeft") or key == Enum.KeyCode.DPadLeft
end
local function isRight(key: Enum.KeyCode): boolean
	return key == Settings.key("LeanRight") or key == Enum.KeyCode.DPadUp
end

local held = { Left = false, Right = false }
local wanted = 0

local function holdingGun(): boolean
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	return tool ~= nil and tool:GetAttribute("Kind") == "Gun"
end

local function update()
	local value = (if held.Right then 1 else 0) - (if held.Left then 1 else 0)
	if not holdingGun() then
		value = 0
	end
	if value ~= wanted then
		wanted = value
		remote:FireServer(value)
	end
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if isLeft(input.KeyCode) then
		held.Left = true
		update()
	elseif isRight(input.KeyCode) and not (input.KeyCode == Enum.KeyCode.E and promptsShown > 0) then
		held.Right = true
		update()
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if isLeft(input.KeyCode) then
		held.Left = false
		update()
	elseif isRight(input.KeyCode) then
		held.Right = false
		update()
	end
end)

-- Smoothed lean per character (-1..1), so it tips over gently.
local smooth: { [Model]: number } = {}
local applied: { [Instance]: { Delta: CFrame, Result: CFrame } } = {}

local function waistOf(character: Model): Instance?
	local upper = character:FindFirstChild("UpperTorso")
	local waist = upper and upper:FindFirstChild("Waist")
	if waist and (waist:IsA("Motor6D") or waist:IsA("AnimationConstraint")) then
		return waist
	end
	return nil
end

-- Upper body: added on top of whatever animation is playing, every frame before physics.
RunService.PreSimulation:Connect(function(dt: number)
	for _, p in Players:GetPlayers() do
		local character = p.Character
		if character then
			local target = if p == player then wanted else ((character:GetAttribute("Lean") :: number?) or 0)
			local current = smooth[character] or 0
			current += (target - current) * math.min(1, dt * 12)
			if math.abs(current) < 0.001 and target == 0 then
				current = 0
			end
			smooth[character] = current
			local waist = waistOf(character)
			if waist then
				local j = waist :: any
				local base: CFrame = j.Transform
				-- If no animation rewrote the joint since last frame, take our old tilt back off
				-- first, so it never piles up.
				local last = applied[waist]
				if last and base == last.Result then
					base = base * last.Delta:Inverse()
				end
				-- Right lean tips the top of the body to the character's right (+X).
				local delta = CFrame.Angles(0, 0, -current * ANGLE)
				j.Transform = base * delta
				applied[waist] = { Delta = delta, Result = j.Transform }
			end
		end
	end
	for character in smooth do
		if character.Parent == nil then
			smooth[character] = nil
		end
	end
	for joint in applied do
		if joint.Parent == nil then
			applied[joint] = nil
		end
	end
end)

-- Camera: slide and roll toward the side you lean, after Roblox's camera has updated.
RunService:BindToRenderStep("RushLeanCamera", Enum.RenderPriority.Camera.Value + 1, function()
	local character = player.Character
	local current = character and smooth[character] or 0
	if current ~= 0 then
		local camera = workspace.CurrentCamera
		camera.CFrame = camera.CFrame * CFrame.new(current * CAMERA_SHIFT, 0, 0) * CFrame.Angles(0, 0, -current * CAMERA_ROLL)
	end
end)

-- Swapping off the gun straightens you up.
local function onCharacter(character: Model)
	character.ChildRemoved:Connect(function(child)
		if child:IsA("Tool") then
			update()
		end
	end)
	character.ChildAdded:Connect(function(child)
		if child:IsA("Tool") then
			update()
		end
	end)
end
if player.Character then
	onCharacter(player.Character)
end
player.CharacterAdded:Connect(onCharacter)
