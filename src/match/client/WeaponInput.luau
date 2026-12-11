--!strict
-- Turns clicks and taps into "fire" messages for the server, handles the reload key,
-- and draws bullet lines (tracers).
--
-- Controls:
--   PC:     click to fire (hold for the Ranger Rifle), R to reload, 1-6 to switch items.
--   Phone:  tap the screen to fire, the Reload button to reload, tap the hotbar to switch.
--   Pad:    right trigger to fire, X to reload.

local ContextActionService = game:GetService("ContextActionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Items = require(ReplicatedStorage.Shared.Items)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local WeaponInput = {}

local player = Players.LocalPlayer
local mouse = player:GetMouse()

local fireRemote = Remotes.get("Fire")
local reloadRemote = Remotes.get("Reload")
local tracerRemote = Remotes.get("Tracer")

local holding = false
local lastShot = 0
local equippedTool: Tool? = nil
local toolConnections: { RBXScriptConnection } = {}

local tracerFolder = Instance.new("Folder")
tracerFolder.Name = "Tracers (local)"
tracerFolder.Parent = workspace

-- Where the player is aiming: the point under the mouse or finger.
local function aimPoint(): Vector3
	local camera = workspace.CurrentCamera
	local ray = camera:ScreenPointToRay(mouse.X, mouse.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { tracerFolder }
	if player.Character then
		table.insert(ignore, player.Character)
	end
	local loot = workspace:FindFirstChild("Loot")
	if loot then
		table.insert(ignore, loot)
	end
	params.FilterDescendantsInstances = ignore
	local result = workspace:Raycast(ray.Origin, ray.Direction * 2000, params)
	return if result then result.Position else ray.Origin + ray.Direction * 2000
end

-- A quick punch with the right arm (just on your screen; the server does the hit).
local function punchAnimation()
	local character = player.Character
	local arm = character and character:FindFirstChild("RightUpperArm")
	local shoulder = arm and arm:FindFirstChild("RightShoulder")
	if not (shoulder and shoulder:IsA("Motor6D")) then
		return
	end
	local rest = shoulder:GetAttribute("RestC0") :: CFrame?
	if not rest then
		rest = shoulder.C0
		shoulder:SetAttribute("RestC0", rest)
	end
	local restC0 = rest :: CFrame
	local out = TweenService:Create(shoulder, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		C0 = restC0 * CFrame.Angles(math.rad(90), 0, 0),
	})
	out:Play()
	out.Completed:Once(function()
		TweenService:Create(shoulder, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { C0 = restC0 }):Play()
	end)
end

local function canPunch(): boolean
	return player:GetAttribute("Alive") == true and player:GetAttribute("OnCarrier") ~= true
end

local function tryPunch()
	if equippedTool or not canPunch() then
		return
	end
	local now = os.clock()
	if now - lastShot < Items.Defs.Fists.FireDelay then
		return
	end
	lastShot = now
	punchAnimation()
	fireRemote:FireServer(aimPoint())
end

local function tryFire(firstPress: boolean)
	local tool = equippedTool
	if not tool or tool.Parent ~= player.Character then
		if firstPress then
			tryPunch()
		end
		return
	end
	local def = Items.Defs[tool:GetAttribute("ItemId") :: string]
	if not def then
		return
	end

	if def.Kind == "Heal" or def.Kind == "Shield" then
		if firstPress then
			fireRemote:FireServer(aimPoint())
		end
		return
	end

	if not firstPress and not def.Automatic then
		return
	end
	local now = os.clock()
	if now - lastShot < def.FireDelay then
		return
	end

	if def.Kind == "Gun" then
		if tool:GetAttribute("Reloading") then
			return
		end
		if ((tool:GetAttribute("Mag") :: number?) or 0) <= 0 then
			if firstPress then
				reloadRemote:FireServer()
			end
			return
		end
	end

	lastShot = now
	fireRemote:FireServer(aimPoint())
end

local function onReloadAction(_name: string, inputState: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
	if inputState == Enum.UserInputState.Begin then
		reloadRemote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end

local function onToolEquipped(tool: Tool)
	equippedTool = tool
	holding = false
	local kind = tool:GetAttribute("Kind")
	if kind == "Gun" then
		ContextActionService:BindAction("RushReload", onReloadAction, true, Enum.KeyCode.R, Enum.KeyCode.ButtonX)
		ContextActionService:SetTitle("RushReload", "Reload")
		ContextActionService:SetPosition("RushReload", UDim2.new(1, -170, 1, -150))
	end
	if kind == "Gun" or kind == "Melee" then
		UserInputService.MouseIcon = "rbxasset://SystemCursors/Cross"
	end

	table.insert(toolConnections, tool.Activated:Connect(function()
		holding = true
		tryFire(true)
	end))
	table.insert(toolConnections, tool.Deactivated:Connect(function()
		holding = false
	end))
end

local function onToolUnequipped(tool: Tool)
	if equippedTool == tool then
		equippedTool = nil
		holding = false
		for _, connection in toolConnections do
			connection:Disconnect()
		end
		table.clear(toolConnections)
		ContextActionService:UnbindAction("RushReload")
		UserInputService.MouseIcon = ""
	end
end

local function onCharacter(character: Model)
	equippedTool = nil
	holding = false
	character.ChildAdded:Connect(function(child)
		if child:IsA("Tool") then
			onToolEquipped(child)
		end
	end)
	character.ChildRemoved:Connect(function(child)
		if child:IsA("Tool") then
			onToolUnequipped(child)
		end
	end)
end

local function drawTracer(from: Vector3, to: Vector3)
	local length = (to - from).Magnitude
	if length < 0.5 then
		return
	end
	local beam = Instance.new("Part")
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CanTouch = false
	beam.CastShadow = false
	beam.Material = Enum.Material.Neon
	beam.Color = Color3.fromRGB(255, 230, 140)
	beam.Size = Vector3.new(0.12, 0.12, length)
	beam.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -length / 2)
	beam.Parent = tracerFolder
	TweenService:Create(beam, TweenInfo.new(0.12), { Transparency = 1 }):Play()
	Debris:AddItem(beam, 0.15)

	local spark = Instance.new("Part")
	spark.Anchored = true
	spark.CanCollide = false
	spark.CanQuery = false
	spark.CanTouch = false
	spark.Shape = Enum.PartType.Ball
	spark.Material = Enum.Material.Neon
	spark.Color = Color3.fromRGB(255, 200, 80)
	spark.Size = Vector3.new(0.6, 0.6, 0.6)
	spark.CFrame = CFrame.new(to)
	spark.Parent = tracerFolder
	TweenService:Create(spark, TweenInfo.new(0.2), { Transparency = 1, Size = Vector3.new(1.4, 1.4, 1.4) }):Play()
	Debris:AddItem(spark, 0.25)
end

function WeaponInput.start()
	if player.Character then
		onCharacter(player.Character)
	end
	player.CharacterAdded:Connect(onCharacter)

	RunService.RenderStepped:Connect(function()
		if holding then
			tryFire(false)
		end
	end)

	-- Punching with nothing selected: same button as shooting (left click / R2 / tap the Punch button).
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or equippedTool then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 then
			tryPunch()
		end
	end)
	if UserInputService.TouchEnabled then
		ContextActionService:BindAction("RushPunch", function(_name, state, _input)
			if state == Enum.UserInputState.Begin then
				tryPunch()
			end
			return Enum.ContextActionResult.Sink
		end, true)
		ContextActionService:SetTitle("RushPunch", "Punch")
		ContextActionService:SetPosition("RushPunch", UDim2.new(1, -95, 1, -150))
	end

	tracerRemote.OnClientEvent:Connect(function(from: Vector3, hits: { Vector3 })
		for _, hit in hits do
			drawTracer(from, hit)
		end
	end)
end

return WeaponInput
