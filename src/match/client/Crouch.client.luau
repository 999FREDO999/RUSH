--!strict
-- Crouch controls: C or Left Ctrl on a keyboard, B on a controller, a Crouch button on a phone.
-- Press again (or jump) to stand up. The server does the actual pose (see server/Crouch.luau);
-- this script also lowers the camera a little while you are crouched.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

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

ContextActionService:BindAction("RushCrouch", onAction, UserInputService.TouchEnabled, Enum.KeyCode.C, Enum.KeyCode.LeftControl, Enum.KeyCode.ButtonB)
ContextActionService:SetTitle("RushCrouch", "Crouch")
ContextActionService:SetPosition("RushCrouch", UDim2.new(1, -170, 1, -220))

-- Jumping stands you up.
UserInputService.JumpRequest:Connect(function()
	if crouched() then
		remote:FireServer(false)
	end
end)

-- Camera a little lower while crouched.
local function onCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	character:GetAttributeChangedSignal("Crouching"):Connect(function()
		local offset = if character:GetAttribute("Crouching") then Vector3.new(0, -1.1, 0) else Vector3.zero
		TweenService:Create(humanoid, TweenInfo.new(0.15), { CameraOffset = offset }):Play()
	end)
end

if player.Character then
	task.spawn(onCharacter, player.Character)
end
player.CharacterAdded:Connect(onCharacter)
