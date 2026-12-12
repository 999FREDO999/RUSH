--!strict
-- Over-the-shoulder gun camera and aiming down sights, the same on PC, phone, tablet and
-- controller:
--   * While you hold a gun, the camera sits over your shoulder (Settings: Left/Right, swap
--     with V), you face where the camera looks, and a crosshair marks the middle of the
--     screen. Shots go to the crosshair (see WeaponInput), so tapping or dragging on a phone
--     no longer sends bullets where your finger is.
--   * Aim down sights: right mouse button (hold or toggle, see Settings), L2 on a controller,
--     the AIM button on a phone. The camera zooms in, your look speed slows, and your shots
--     spread much less (the server checks this). Peeking (Z/X) with aim is the strongest
--     way to hold a corner.
--   * Field of view, camera distance and look speed come from the SETTINGS panel.
-- This script also owns Humanoid.CameraOffset (crouch lowers the camera a little).

if workspace:GetAttribute("RushPlace") == "Hub" then
	return
end

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Settings = require(script.Parent.Settings)

local player = Players.LocalPlayer
local aimRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RushAim") :: RemoteEvent

-- How far each gun zooms in when aiming (times your field of view).
local AIM_ZOOM: { [string]: number } = { Sparrow = 0.8, Ranger = 0.62, Thumper = 0.85 }
local SHOULDER_X = 1.9
local SHOULDER_X_AIMING = 1.4
local SHOULDER_Y = 0.35
local AIM_DISTANCE = 4.5
local CROUCH_DROP = -1.1

local aiming = false
local aimSent = false
local aimAlpha = 0
local crouchAlpha = 0
local wasActive = false
local startMin = player.CameraMinZoomDistance
local startMax = player.CameraMaxZoomDistance
local shoulderSide = 0 -- smoothed -1 (left) .. 1 (right)
-- First person with a gun (FREDO): Settings "GunView" = "First" always, "Shoulder" never,
-- "Auto" keeps whatever you were in when you took the gun out. The mouse wheel also moves
-- between them: wheel all the way in goes first person, wheel out goes back to the shoulder.
local firstPerson = false

---------------------------------------------------------------------------
-- Crosshair
---------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "RushCrosshair"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 2
gui.Parent = player:WaitForChild("PlayerGui")

local centre = Instance.new("Frame")
centre.AnchorPoint = Vector2.new(0.5, 0.5)
centre.Position = UDim2.fromScale(0.5, 0.5)
centre.Size = UDim2.fromOffset(2, 2)
centre.BackgroundTransparency = 1
centre.Visible = false
centre.Parent = gui

local function bar(): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BackgroundColor3 = Color3.fromRGB(240, 240, 235)
	f.BorderSizePixel = 0
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(20, 20, 20)
	stroke.Transparency = 0.4
	stroke.Parent = f
	f.Parent = centre
	return f
end
local bars = { bar(), bar(), bar(), bar() }
local dot = bar()
dot.Size = UDim2.fromOffset(3, 3)

local function layoutCrosshair(gap: number)
	local length = 8
	bars[1].Size = UDim2.fromOffset(2, length)
	bars[1].Position = UDim2.fromOffset(1, 1 - gap - length / 2)
	bars[2].Size = UDim2.fromOffset(2, length)
	bars[2].Position = UDim2.fromOffset(1, 1 + gap + length / 2)
	bars[3].Size = UDim2.fromOffset(length, 2)
	bars[3].Position = UDim2.fromOffset(1 - gap - length / 2, 1)
	bars[4].Size = UDim2.fromOffset(length, 2)
	bars[4].Position = UDim2.fromOffset(1 + gap + length / 2, 1)
	dot.Position = UDim2.fromOffset(1, 1)
end

---------------------------------------------------------------------------
-- When is the gun camera on?
---------------------------------------------------------------------------

local function heldGun(): Tool?
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	if tool and tool:GetAttribute("Kind") == "Gun" then
		return tool
	end
	return nil
end

local function settingsOpen(): boolean
	-- The settings menu and the end-of-match banner both need the mouse free.
	for _, name in { "RushSettings", "RushEndBanner" } do
		local panel = player.PlayerGui:FindFirstChild(name)
		if panel ~= nil and panel:GetAttribute("Open") == true then
			return true
		end
	end
	return false
end

local function active(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or player:GetAttribute("Alive") ~= true then
		return false
	end
	local camera = workspace.CurrentCamera
	if camera.CameraType ~= Enum.CameraType.Custom or camera.CameraSubject ~= humanoid then
		return false -- spectating, the replay, the map, the airship...
	end
	return heldGun() ~= nil
end

local function sendAim(value: boolean)
	if value ~= aimSent then
		aimSent = value
		aimRemote:FireServer(value)
	end
end

---------------------------------------------------------------------------
-- Aim and shoulder-swap input
---------------------------------------------------------------------------

local usingTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local function onAim(_name: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if not active() then
		aiming = false
		return Enum.ContextActionResult.Pass
	end
	local toggle = usingTouch or input.UserInputType == Enum.UserInputType.Touch or Settings.get("AimMode") == "Toggle"
	if state == Enum.UserInputState.Begin then
		aiming = if toggle then not aiming else true
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		if not toggle then
			aiming = false
		end
	end
	return Enum.ContextActionResult.Sink
end

local function onSwap(_name: string, state: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
	if state == Enum.UserInputState.Begin and active() then
		Settings.set("Shoulder", if Settings.get("Shoulder") == "Right" then "Left" else "Right")
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end

-- Mouse wheel zooms the gun camera in and out (changes your camera distance setting),
-- unless you set the wheel to switch items.
local function onWheel(_name: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if state ~= Enum.UserInputState.Change or not active() or Settings.get("Wheel") ~= "Zoom" then
		return Enum.ContextActionResult.Pass
	end
	local step = if input.Position.Z > 0 then -1 else 1
	local distance = Settings.get("CameraDistance") :: number
	if firstPerson then
		if step > 0 and Settings.get("GunView") ~= "First" then
			firstPerson = false
		end
	elseif step < 0 and distance <= 6 and Settings.get("GunView") ~= "Shoulder" then
		firstPerson = true
	else
		Settings.set("CameraDistance", math.clamp(distance + step, 6, 18))
	end
	return Enum.ContextActionResult.Sink
end

local bound = false
local function bindInputs(on: boolean)
	if on == bound then
		return
	end
	bound = on
	if on then
		ContextActionService:BindActionAtPriority("RushAim", onAim, true, Enum.ContextActionPriority.High.Value, Enum.UserInputType.MouseButton2, Enum.KeyCode.ButtonL2)
		ContextActionService:SetTitle("RushAim", "Aim")
		ContextActionService:SetPosition("RushAim", UDim2.new(1, -245, 1, -150))
		ContextActionService:BindActionAtPriority("RushSwapShoulder", onSwap, true, Enum.ContextActionPriority.High.Value, Settings.key("SwapShoulder"), Enum.KeyCode.DPadRight)
		ContextActionService:SetTitle("RushSwapShoulder", "Swap")
		ContextActionService:SetPosition("RushSwapShoulder", UDim2.new(1, -245, 1, -220))
		ContextActionService:BindActionAtPriority("RushGunZoom", onWheel, false, Enum.ContextActionPriority.High.Value + 1, Enum.UserInputType.MouseWheel)
	else
		ContextActionService:UnbindAction("RushGunZoom")
		ContextActionService:UnbindAction("RushAim")
		ContextActionService:UnbindAction("RushSwapShoulder")
	end
end

Settings.Changed:Connect(function(name)
	if (name == "Keys" or name == "All") and bound then
		bindInputs(false)
		bindInputs(true)
	end
end)

---------------------------------------------------------------------------
-- Every frame, just before Roblox's camera updates
---------------------------------------------------------------------------

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function setZoom(distance: number)
	-- Max first when growing, min first when shrinking, so min never passes max.
	if distance > player.CameraMaxZoomDistance then
		player.CameraMaxZoomDistance = distance
		player.CameraMinZoomDistance = distance
	else
		player.CameraMinZoomDistance = distance
		player.CameraMaxZoomDistance = distance
	end
end

local function restore()
	player.CameraMaxZoomDistance = startMax
	player.CameraMinZoomDistance = startMin
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = true
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.AutoRotate = true
	end
end

RunService:BindToRenderStep("RushShoulderCam", Enum.RenderPriority.Camera.Value - 1, function(dt: number)
	local camera = workspace.CurrentCamera
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local on = active()
	bindInputs(on)
	if not on then
		aiming = false
	end
	sendAim(aiming and on)

	local blend = math.min(dt * 12, 1)
	aimAlpha = lerp(aimAlpha, if aiming and on then 1 else 0, blend)
	local crouched = character ~= nil and character:GetAttribute("Crouching") == true
	crouchAlpha = lerp(crouchAlpha, if crouched then 1 else 0, blend)
	local side = if Settings.get("Shoulder") == "Left" then -1 else 1
	shoulderSide = lerp(shoulderSide, if on then side else 0, math.min(dt * 10, 1))

	local fov = Settings.get("FieldOfView") :: number
	local tool = heldGun()
	local zoom = AIM_ZOOM[tool and (tool:GetAttribute("ItemId") :: string?) or ""] or 0.75
	camera.FieldOfView = fov * lerp(1, zoom, aimAlpha)
	local sensitivity = Settings.get("Sensitivity") :: number
	UserInputService.MouseDeltaSensitivity = sensitivity * lerp(1, Settings.get("AimSensitivity") :: number, aimAlpha)

	-- Just took a gun out: pick first person or the shoulder view.
	if on and not wasActive then
		local view = Settings.get("GunView")
		if view == "First" then
			firstPerson = true
		elseif view == "Shoulder" then
			firstPerson = false
		else
			firstPerson = (camera.CFrame.Position - camera.Focus.Position).Magnitude < 1.5
		end
	end
	if not on then
		firstPerson = false
	end

	if humanoid and firstPerson then
		humanoid.CameraOffset = Vector3.new(0, crouchAlpha * CROUCH_DROP, 0)
	elseif humanoid then
		local x = shoulderSide * lerp(SHOULDER_X, SHOULDER_X_AIMING, aimAlpha)
		local y = (if on then SHOULDER_Y else 0) + crouchAlpha * CROUCH_DROP
		humanoid.CameraOffset = Vector3.new(x, y, 0)
	end

	if on and humanoid and root then
		wasActive = true
		setZoom(if firstPerson then 0.5 else lerp(Settings.get("CameraDistance") :: number, AIM_DISTANCE, aimAlpha))
		if not usingTouch and not settingsOpen() then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
			UserInputService.MouseIconEnabled = false
		else
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			UserInputService.MouseIconEnabled = true
		end
		-- Face where the camera looks.
		humanoid.AutoRotate = false
		local look = camera.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 0.01 then
			root.CFrame = CFrame.lookAt(root.Position, root.Position + flat)
		end
		centre.Visible = true
		layoutCrosshair(lerp(9, 3, aimAlpha))
	elseif wasActive then
		wasActive = false
		restore()
		centre.Visible = false
	else
		centre.Visible = false
	end
end)

player.CharacterAdded:Connect(function()
	aiming = false
	aimAlpha = 0
	if wasActive then
		wasActive = false
		restore()
	end
end)

-- In first person Roblox hides your whole character, gun included. Show the gun and your
-- arms again (after the camera has updated each frame), so you can see what you hold.
RunService:BindToRenderStep("RushFirstPersonGun", Enum.RenderPriority.Camera.Value + 1, function()
	if not firstPerson then
		return
	end
	local character = player.Character
	if not character then
		return
	end
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then
			local name = d.Name
			local inTool = d:FindFirstAncestorOfClass("Tool") ~= nil
			if inTool or string.find(name, "Arm", 1, true) or string.find(name, "Hand", 1, true) then
				d.LocalTransparencyModifier = 0
			end
		end
	end
end)
