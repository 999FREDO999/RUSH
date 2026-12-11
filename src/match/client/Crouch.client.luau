--!strict
-- Crouch controls: C (or your own key from SETTINGS) or Left Ctrl on a keyboard, B on a
-- controller, a Crouch button on a phone. Press again (or jump) to stand up. The server lowers
-- the hitbox (server/Crouch.luau); ShoulderCam.client lowers the camera a little.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Settings = require(script.Parent.Settings)

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RushCrouch") :: RemoteEvent

local function crouched(): boolean
	local character = player.Character
	return character ~= nil and character:GetAttribute("Crouching") == true
end

local function onAction(_name: string, state: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
	if state == Enum.UserInputState.Begin then
		remote:FireServer(not crouched())
	end
	return Enum.ContextActionResult.Pass
end

local function bind()
	ContextActionService:UnbindAction("RushCrouch")
	ContextActionService:BindAction("RushCrouch", onAction, UserInputService.TouchEnabled, Settings.key("Crouch"), Enum.KeyCode.LeftControl, Enum.KeyCode.ButtonB)
	ContextActionService:SetTitle("RushCrouch", "Crouch")
	ContextActionService:SetPosition("RushCrouch", UDim2.new(1, -170, 1, -220))
end
bind()
Settings.Changed:Connect(function(name)
	if name == "Keys" or name == "All" then
		bind()
	end
end)

-- Jumping stands you up.
UserInputService.JumpRequest:Connect(function()
	if crouched() then
		remote:FireServer(false)
	end
end)


---------------------------------------------------------------------------
-- The crouch pose for everyone (yours and other players'): bent hips and knees and a little
-- lean forward, added on top of the walk/idle animation each frame. Works on both old
-- (Motor6D) and new (AnimationConstraint) avatar joints.
---------------------------------------------------------------------------

local RunService = game:GetService("RunService")

local POSE: { [string]: CFrame } = {
	RightHip = CFrame.Angles(math.rad(65), 0, 0),
	LeftHip = CFrame.Angles(math.rad(65), 0, 0),
	RightKnee = CFrame.Angles(math.rad(-95), 0, 0),
	LeftKnee = CFrame.Angles(math.rad(-95), 0, 0),
	Waist = CFrame.Angles(math.rad(-14), 0, 0),
}

local amount: { [Model]: number } = {}
local applied: { [Instance]: { Delta: CFrame, Result: CFrame } } = {}

local function jointsOf(character: Model): { Instance }
	local list: { Instance } = {}
	for _, d in character:GetDescendants() do
		if POSE[d.Name] and (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) then
			table.insert(list, d :: Instance)
		end
	end
	return list
end

local jointCache: { [Model]: { Instance } } = {}
local posed: { [Model]: boolean? } = {}

RunService.PreSimulation:Connect(function(dt: number)
	for _, p in Players:GetPlayers() do
		local character = p.Character
		if character then
			local target = if character:GetAttribute("Crouching") == true then 1 else 0
			local current = amount[character] or 0
			current += (target - current) * math.min(1, dt * 14)
			if target == 0 and current < 0.01 then
				current = 0
			end
			amount[character] = current
			if current > 0 or posed[character] then
				posed[character] = if current > 0 then true else nil
				local joints: { Instance } = jointCache[character] or {}
				if #joints == 0 then
					joints = jointsOf(character)
					jointCache[character] = joints
				end
				for _, joint in joints do
					local j = joint :: any
					local base: CFrame = j.Transform
					local last = applied[joint]
					if last and base == last.Result then
						base = base * last.Delta:Inverse()
					end
					local delta = CFrame.identity:Lerp(POSE[joint.Name], current)
					j.Transform = base * delta
					applied[joint] = { Delta = delta, Result = j.Transform }
				end
			end
		end
	end
	for character in amount do
		if character.Parent == nil then
			amount[character] = nil
			jointCache[character] = nil
			posed[character] = nil
		end
	end
	for joint in applied do
		if joint.Parent == nil then
			applied[joint] = nil
		end
	end
end)
