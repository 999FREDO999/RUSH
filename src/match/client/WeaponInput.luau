--!strict
-- Turns clicks and taps into "fire" messages for the server, handles the reload key,
-- and draws bullet lines (tracers).
--
-- Controls:
--   PC:     click to fire (hold for the Ranger Rifle), R to reload (or your key from SETTINGS),
--           1-8 or the mouse wheel to switch items. Right click aims (ShoulderCam.client).
--           Nothing selected (press the selected number again): click to punch.
--   Phone:  the FIRE button (or tap the screen) fires at the crosshair, AIM to aim, Reload.
--   Pad:    right trigger to fire, left trigger to aim, X to reload.
-- With a gun out, shots always go to the crosshair in the middle of the screen.

local ContextActionService = game:GetService("ContextActionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Items = require(ReplicatedStorage.Shared.Items)
local Gunsmith = require(ReplicatedStorage.Shared.Gunsmith)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Settings = require(script.Parent.Settings)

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

-- Where the player is aiming: the crosshair in the middle of the screen while a gun is out
-- (or on a phone or controller), otherwise the point under the mouse.
local function aimPoint(): Vector3
	local camera = workspace.CurrentCamera
	local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
	local centred = (tool ~= nil and tool:GetAttribute("Kind") == "Gun")
		or UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
		or not UserInputService.MouseEnabled
	local ray = if centred
		then camera:ViewportPointToRay(camera.ViewportSize.X / 2, camera.ViewportSize.Y / 2)
		else camera:ScreenPointToRay(mouse.X, mouse.Y)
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

-- Swings the right arm of any character: a jab for fists, a big overhead chop for the Breaker.
-- Your own swing plays the moment you click; other players' swings play when the server
-- says they swung (see watchSwings).
-- Tilts the held tool forward and back (works on every kind of avatar, including the newer
-- ones whose shoulders aren't Motor6Ds any more). angles = degrees forward per step.
local function swingTool(character: Model, steps: { { Angle: number, Time: number } })
	local tool = character:FindFirstChildOfClass("Tool")
	if not tool then
		return
	end
	local rest = (tool:GetAttribute("RestGrip") :: CFrame?) or tool.Grip
	tool:SetAttribute("RestGrip", rest)
	local value = Instance.new("NumberValue")
	value.Value = 0
	local connection = value.Changed:Connect(function(a)
		if tool.Parent == character then
			tool.Grip = rest * CFrame.Angles(math.rad(a), 0, 0)
		end
	end)
	local function play(i: number)
		local step = steps[i]
		if not step then
			connection:Disconnect()
			value:Destroy()
			tool.Grip = rest
			return
		end
		local tween = TweenService:Create(value, TweenInfo.new(step.Time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = step.Angle })
		tween.Completed:Once(function()
			play(i + 1)
		end)
		tween:Play()
	end
	play(1)
end

local function swingArm(character: Model, kind: string)
	if kind ~= "Fists" then
		-- Wind back, then chop forward and down hard, then recover.
		swingTool(character, {
			{ Angle = -45, Time = 0.1 },
			{ Angle = 95, Time = 0.09 },
			{ Angle = 0, Time = 0.22 },
		})
	end
	-- R15 avatars have RightUpperArm.RightShoulder; R6 (blocky) avatars have Torso["Right Shoulder"].
	local arm = character:FindFirstChild("RightUpperArm")
	local shoulder = arm and arm:FindFirstChild("RightShoulder")
	local isR6 = false
	if not (shoulder and shoulder:IsA("Motor6D")) then
		local torso = character:FindFirstChild("Torso")
		shoulder = torso and torso:FindFirstChild("Right Shoulder")
		isR6 = true
	end
	if not (shoulder and shoulder:IsA("Motor6D")) then
		return
	end
	local rest = shoulder:GetAttribute("RestC0") :: CFrame?
	if not rest then
		rest = shoulder.C0
		shoulder:SetAttribute("RestC0", rest)
	end
	local restC0 = rest :: CFrame
	type Step = { C0: CFrame, Time: number }
	-- "Raise the arm forward by up degrees, and across the body by side degrees."
	-- R15 shoulders turn about X; R6 shoulders turn about their own Z.
	local function pose(up: number, side: number): CFrame
		if isR6 then
			return restC0 * CFrame.Angles(math.rad(side), 0, math.rad(up))
		end
		return restC0 * CFrame.Angles(math.rad(up), 0, math.rad(side))
	end
	local steps: { Step }
	if kind == "Fists" then
		steps = {
			{ C0 = pose(95, -10), Time = 0.07 },
			{ C0 = restC0, Time = 0.18 },
		}
	else
		steps = {
			-- The Breaker is already held out in front, so: lift it back over the shoulder,
			-- then chop down hard past the start.
			{ C0 = pose(70, 15), Time = 0.12 },
			{ C0 = pose(-60, -20), Time = 0.08 },
			{ C0 = restC0, Time = 0.22 },
		}
	end
	local function play(i: number)
		local step = steps[i]
		if not step then
			return
		end
		local tween = TweenService:Create(shoulder, TweenInfo.new(step.Time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { C0 = step.C0 })
		tween.Completed:Once(function()
			play(i + 1)
		end)
		tween:Play()
	end
	play(1)
end

-- Plays other players' melee swings when the server bumps their "Swing" counter.
local function watchSwings(character: Model)
	if character == player.Character then
		return -- your own swing already played when you clicked
	end
	character:GetAttributeChangedSignal("Swing"):Connect(function()
		swingArm(character, (character:GetAttribute("SwingKind") :: string?) or "Fists")
	end)
end

local function punchAnimation()
	if player.Character then
		swingArm(player.Character, "Fists")
	end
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
	local def = Gunsmith.defFor(tool)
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
	if def.Kind == "Melee" then
		if player.Character then
			swingArm(player.Character, def.DisplayName)
		end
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
		ContextActionService:BindAction("RushReload", onReloadAction, true, Settings.key("Reload"), Enum.KeyCode.ButtonX)
		ContextActionService:SetTitle("RushReload", "Reload")
		ContextActionService:SetPosition("RushReload", UDim2.new(1, -170, 1, -150))
		-- A big FIRE button on phones and tablets (it shoots at the crosshair).
		if UserInputService.TouchEnabled then
			ContextActionService:BindAction("RushFire", function(_name, state, _input)
				if state == Enum.UserInputState.Begin then
					holding = true
					tryFire(true)
				elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
					holding = false
				end
				return Enum.ContextActionResult.Sink
			end, true)
			ContextActionService:SetTitle("RushFire", "FIRE")
			ContextActionService:SetPosition("RushFire", UDim2.new(1, -110, 1, -250))
		end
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
		ContextActionService:UnbindAction("RushFire")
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

-- Gunshot sound at the gun's position: heard by everyone nearby, fading with distance.
local soundTemplates = ReplicatedStorage:FindFirstChild("GunSounds")
local function playAt(position: Vector3, id: string, volume: number, pitch: number, range: number, template: Instance?): Sound
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.CFrame = CFrame.new(position)
	local sound: Sound
	if template and template:IsA("Sound") then
		sound = template:Clone()
	else
		sound = Instance.new("Sound")
		sound.SoundId = id
		sound.Volume = volume
		sound.PlaybackSpeed = pitch * (0.95 + math.random() * 0.1)
	end
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = 12
	sound.RollOffMaxDistance = range
	sound.Parent = holder
	holder.Parent = tracerFolder
	sound:Play()
	Debris:AddItem(holder, 4)
	return sound
end

local function playGunSound(from: Vector3, weaponId: string)
	local template = soundTemplates and soundTemplates:FindFirstChild(weaponId)
	local entry = Sounds.Guns[weaponId]
	if not template and (not entry or entry.Id == 0) then
		return
	end
	local sound = playAt(from, if entry then Sounds.asset(entry.Id) else "", if entry then entry.Volume else 0.8, if entry then entry.Pitch else 1, 700, template)
	if template or not entry then
		return
	end
	local cut = entry.Cut
	if cut then
		-- Keep only the blast: fade the long tail out quickly.
		task.delay(cut, function()
			if sound.Parent then
				TweenService:Create(sound, TweenInfo.new(0.15), { Volume = 0 }):Play()
			end
		end)
	end
	local pump = entry.Pump
	if pump then
		task.delay(entry.PumpDelay or 0.45, function()
			playAt(from, Sounds.asset(pump), entry.Volume * 0.6, 1, 90, nil)
		end)
	end
end

-- Plays the reload sound when your gun starts reloading.
local function reloadSoundWatch()
	local watched: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local function watchTool(tool: Instance)
		if watched[tool] or not tool:IsA("Tool") or tool:GetAttribute("Kind") ~= "Gun" then
			return
		end
		watched[tool] = true
		tool:GetAttributeChangedSignal("Reloading"):Connect(function()
			local template = soundTemplates and soundTemplates:FindFirstChild("Reload")
			if tool:GetAttribute("Reloading") and (template or Sounds.Reload.Id ~= 0) then
				local handle = tool:FindFirstChild("Handle") :: BasePart?
				if handle then
					playAt(handle.Position, Sounds.asset(Sounds.Reload.Id), Sounds.Reload.Volume, Sounds.Reload.Pitch, 60, template)
				end
			end
		end)
	end
	local function watchContainer(container: Instance)
		for _, child in container:GetChildren() do
			watchTool(child)
		end
		container.ChildAdded:Connect(watchTool)
	end
	player.CharacterAdded:Connect(function(character)
		watchContainer(character)
		watchContainer(player:WaitForChild("Backpack"))
	end)
	if player.Character then
		watchContainer(player.Character)
		watchContainer(player:WaitForChild("Backpack"))
	end
end

-- A small reminder above the hotbar of what clicking does right now.
local function startHints()
	local gui = Instance.new("ScreenGui")
	gui.Name = "RushHints"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Parent = player:WaitForChild("PlayerGui")
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.new(0.5, 0, 1, -92)
	label.Size = UDim2.fromOffset(420, 20)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 14
	label.TextColor3 = Color3.fromRGB(235, 232, 225)
	label.TextStrokeTransparency = 0.5
	label.TextTransparency = 0.15
	label.Text = ""
	label.Parent = gui
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	task.spawn(function()
		while true do
			local text = ""
			if canPunch() then
				local crouch = if touch then "" else "   ·   C to crouch"
				local tool = equippedTool
				local kind = tool and tool:GetAttribute("Kind")
				if not tool then
					text = (if touch then "Tap Punch to hit" else "Click to punch") .. crouch
				elseif kind == "Melee" then
					text = (if touch then "Tap to swing" else "Click to swing") .. crouch
				elseif kind == "Gun" and not touch then
					text = "C to crouch: steadier aim"
				end
			end
			label.Text = text
			task.wait(0.3)
		end
	end)
end

function WeaponInput.start()
	if player.Character then
		onCharacter(player.Character)
	end
	player.CharacterAdded:Connect(onCharacter)
	-- Other players' melee swings.
	for _, other in Players:GetPlayers() do
		if other.Character then
			watchSwings(other.Character)
		end
		other.CharacterAdded:Connect(watchSwings)
	end
	Players.PlayerAdded:Connect(function(other)
		other.CharacterAdded:Connect(watchSwings)
	end)
	-- (The "Click to punch / C to crouch" hint was removed at FREDO's request; startHints is unused.)
	local _ = startHints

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

	tracerRemote.OnClientEvent:Connect(function(from: Vector3, hits: { Vector3 }, weaponId: string?)
		for _, hit in hits do
			drawTracer(from, hit)
		end
		if weaponId then
			playGunSound(from, weaponId)
		end
	end)
	-- Your own reload.
	reloadSoundWatch()
end

return WeaponInput
