--!strict
-- Sprinting with stamina. Hold Left Shift (your key in SETTINGS), click the left stick on a
-- controller, or tap SPRINT on a phone. You run 1.5x faster while stamina lasts; it refills
-- after a short rest. No sprinting while crouched, aiming or reloading-and-aiming.
-- The stamina bar sits just above the shield bar (bottom left).

if workspace:GetAttribute("RushPlace") == "Hub" then
	return
end

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Settings = require(script.Parent.Settings)
local MatchConfig = require(game:GetService("ReplicatedStorage").Shared.MatchConfig)

local player = Players.LocalPlayer

local WALK = MatchConfig.WalkSpeed
local CROUCH = 9 -- server/Crouch.luau
local SPRINT = WALK * 1.5
local DRAIN = 22 -- stamina per second while sprinting
local REFILL = 16 -- per second once rested
local REST = 1.0 -- seconds before it starts refilling
local MAX = 100

local stamina = MAX
local wantSprint = false
local lastUsed = 0
local sprinting = false

---------------------------------------------------------------------------
-- Bar
---------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "RushStamina"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local back = Instance.new("Frame")
back.Position = UDim2.new(0, 8, 1, -74) -- shield bar is at -60, 22 tall
back.Size = UDim2.fromOffset(260, 10)
back.BackgroundColor3 = Color3.fromRGB(20, 22, 30)
back.BackgroundTransparency = 0.3
back.Visible = false
back.Parent = gui
local c1 = Instance.new("UICorner")
c1.CornerRadius = UDim.new(0, 5)
c1.Parent = back
local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(1, 1)
fill.BackgroundColor3 = Color3.fromRGB(235, 205, 90)
fill.Parent = back
local c2 = Instance.new("UICorner")
c2.CornerRadius = UDim.new(0, 5)
c2.Parent = fill

---------------------------------------------------------------------------
-- Input
---------------------------------------------------------------------------

local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local function onSprint(_name: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if input.UserInputType == Enum.UserInputType.Touch or touchOnly then
		if state == Enum.UserInputState.Begin then
			wantSprint = not wantSprint -- tap to toggle on phones
		end
	elseif state == Enum.UserInputState.Begin then
		wantSprint = true
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		wantSprint = false
	end
	return Enum.ContextActionResult.Pass
end

local function bind()
	ContextActionService:UnbindAction("RushSprint")
	ContextActionService:BindAction("RushSprint", onSprint, UserInputService.TouchEnabled, Settings.key("Sprint"), Enum.KeyCode.ButtonL3)
	ContextActionService:SetTitle("RushSprint", "Sprint")
	ContextActionService:SetPosition("RushSprint", UDim2.new(1, -95, 1, -220))
end
bind()
Settings.Changed:Connect(function(name)
	if name == "Keys" or name == "All" then
		bind()
	end
end)

---------------------------------------------------------------------------
-- Every frame
---------------------------------------------------------------------------

RunService.Heartbeat:Connect(function(dt: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local alive = player:GetAttribute("Alive") == true
	back.Visible = alive and player:GetAttribute("OnCarrier") ~= true
	if not (character and humanoid) or humanoid.Health <= 0 then
		return
	end
	local crouched = character:GetAttribute("Crouching") == true
	local aiming = character:GetAttribute("Aiming") == true
	local moving = humanoid.MoveDirection.Magnitude > 0.1
	local now = os.clock()

	local canSprint = wantSprint and moving and not crouched and not aiming and stamina > 0
		and humanoid.FloorMaterial ~= Enum.Material.Air and player:GetAttribute("Gliding") ~= true
	if canSprint then
		stamina = math.max(stamina - DRAIN * dt, 0)
		lastUsed = now
		if stamina <= 0 then
			wantSprint = false -- out of breath: let go and press again
		end
	elseif now - lastUsed > REST then
		stamina = math.min(stamina + REFILL * dt, MAX)
	end

	local base = if crouched then CROUCH else WALK
	local speed = if canSprint then SPRINT else base
	if canSprint ~= sprinting or (not canSprint and humanoid.WalkSpeed == SPRINT) then
		sprinting = canSprint
		humanoid.WalkSpeed = speed
	end

	fill.Size = UDim2.fromScale(stamina / MAX, 1)
	fill.BackgroundColor3 = if stamina < 25 then Color3.fromRGB(220, 110, 80) else Color3.fromRGB(235, 205, 90)
end)
