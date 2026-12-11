--!strict
-- The Gunsmith workbench: a small workshop only you can see (built on your device), with
-- the gun you're building standing on a rack on the table. Its attachments change on the
-- model as you fit them, and the part that changed flashes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Gunsmith = require(ReplicatedStorage.Shared.Gunsmith)

local Workbench = {}

-- Far above the lobby stage, so nothing else is in view.
local LIFT = Vector3.new(0, 180, 0)
local TABLE_TOP = 3
-- Where the middle of the gun sits, relative to the room.
local GUN_CENTER = Vector3.new(0, TABLE_TOP + 1.15, 0.2)

local FABRIC = Enum.Material.Fabric
local METAL = Enum.Material.Metal
local PLASTIC = Enum.Material.SmoothPlastic
local DARK = Color3.fromRGB(28, 28, 30)

local room: Model? = nil
local origin = Vector3.zero
local gunModel: Model? = nil
local gunKey = ""
local lastBuilds: { [string]: { [string]: string } } = {}
local lampPart: BasePart? = nil
local lampBulb: BasePart? = nil
local lampLight: SpotLight? = nil
-- Every gun part's place relative to the gun's middle, and how far it still has to slide in.
local rest: { [BasePart]: CFrame } = {}
local slide: { [BasePart]: Vector3 } = {}
local slideStart = 0

local function part(parent: Instance, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function surfaceText(target: BasePart, face: Enum.NormalId, words: string, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.CanvasSize = Vector2.new(200, 100)
	gui.LightInfluence = 1
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.Arcade
	label.TextScaled = true
	label.Text = words
	label.TextColor3 = color
	label.TextTransparency = 0.15
	label.Parent = gui
	gui.Parent = target
end

-- A metal ammo can: body, lid, latch, carry handle and a stencilled label.
local function ammoCan(model: Model, at: CFrame, color: Color3, label: string)
	local body = part(model, Vector3.new(1.1, 0.7, 0.55), at * CFrame.new(0, 0.35, 0), color, METAL)
	part(model, Vector3.new(1.14, 0.1, 0.6), at * CFrame.new(0, 0.74, 0), color:Lerp(Color3.new(0, 0, 0), 0.15), METAL)
	part(model, Vector3.new(0.12, 0.3, 0.06), at * CFrame.new(0.5, 0.6, -0.3), Color3.fromRGB(150, 150, 140), METAL)
	part(model, Vector3.new(0.55, 0.06, 0.06), at * CFrame.new(0, 0.84, 0), DARK, METAL)
	for _, x in { -0.24, 0.24 } do
		part(model, Vector3.new(0.05, 0.12, 0.05), at * CFrame.new(x, 0.8, 0), DARK, METAL)
	end
	-- Ribs pressed into the sides.
	for _, y in { 0.2, 0.5 } do
		part(model, Vector3.new(1.12, 0.04, 0.57), at * CFrame.new(0, y, 0), color:Lerp(Color3.new(0, 0, 0), 0.25), METAL)
	end
	surfaceText(body, Enum.NormalId.Front, label, Color3.fromRGB(222, 214, 180))
end

-- A two-tier steel toolbox with a handle and latches.
local function toolbox(model: Model, at: CFrame)
	local red = Color3.fromRGB(112, 40, 34)
	part(model, Vector3.new(1.7, 0.55, 0.75), at * CFrame.new(0, 0.275, 0), red, METAL)
	part(model, Vector3.new(1.72, 0.3, 0.77), at * CFrame.new(0, 0.7, 0), red:Lerp(Color3.new(0, 0, 0), 0.12), METAL)
	part(model, Vector3.new(1.74, 0.04, 0.79), at * CFrame.new(0, 0.56, 0), DARK, METAL)
	part(model, Vector3.new(0.9, 0.07, 0.07), at * CFrame.new(0, 1.02, 0), Color3.fromRGB(30, 30, 32), PLASTIC)
	for _, x in { -0.4, 0.4 } do
		part(model, Vector3.new(0.06, 0.18, 0.06), at * CFrame.new(x, 0.93, 0), DARK, METAL)
		part(model, Vector3.new(0.16, 0.12, 0.05), at * CFrame.new(x * 1.6, 0.56, -0.39), Color3.fromRGB(170, 170, 166), METAL)
	end
end

-- Builds the workshop the first time it's needed.
local function buildRoom(stage: Vector3)
	origin = stage + LIFT
	local model = Instance.new("Model")
	model.Name = "GunsmithWorkbench"
	local o = CFrame.new(origin)
	local brick = Color3.fromRGB(104, 78, 66)
	local wood = Color3.fromRGB(96, 72, 52)
	-- Floor, brick back wall, side walls and ceiling (the camera looks along +Z).
	part(model, Vector3.new(40, 1, 30), o * CFrame.new(0, -0.5, 0), Color3.fromRGB(58, 56, 54), Enum.Material.Concrete)
	part(model, Vector3.new(40, 22, 1), o * CFrame.new(0, 10, 3.2), brick, Enum.Material.Brick)
	part(model, Vector3.new(1, 22, 30), o * CFrame.new(-14, 10, 0), brick, Enum.Material.Brick)
	part(model, Vector3.new(1, 22, 30), o * CFrame.new(14, 10, 0), brick, Enum.Material.Brick)
	part(model, Vector3.new(40, 1, 30), o * CFrame.new(0, 14, 0), Color3.fromRGB(40, 40, 42), Enum.Material.Concrete)
	-- Pegboard with tool outlines and tools.
	local board = part(model, Vector3.new(9, 4.2, 0.15), o * CFrame.new(0, TABLE_TOP + 3.4, 2.62), Color3.fromRGB(150, 128, 98), Enum.Material.Cardboard)
	board.CastShadow = false
	local steel = Color3.fromRGB(160, 162, 166)
	part(model, Vector3.new(0.1, 1.3, 0.1), o * CFrame.new(-3.2, TABLE_TOP + 3.7, 2.5), steel, METAL) -- screwdriver shaft
	part(model, Vector3.new(0.2, 0.5, 0.2), o * CFrame.new(-3.2, TABLE_TOP + 4.5, 2.5), Color3.fromRGB(150, 110, 40), PLASTIC) -- handle
	part(model, Vector3.new(0.12, 1.1, 0.1), o * CFrame.new(-2.5, TABLE_TOP + 3.8, 2.5), steel, METAL) -- spanner
	part(model, Vector3.new(0.3, 0.2, 0.1), o * CFrame.new(-2.5, TABLE_TOP + 4.38, 2.5), steel, METAL)
	part(model, Vector3.new(1.4, 0.1, 0.1), o * CFrame.new(3.1, TABLE_TOP + 4.6, 2.5), DARK, METAL) -- cleaning rod
	part(model, Vector3.new(0.35, 0.6, 0.2), o * CFrame.new(2.2, TABLE_TOP + 3.0, 2.5), Color3.fromRGB(40, 40, 44), PLASTIC) -- spare mag
	part(model, Vector3.new(0.35, 0.75, 0.2), o * CFrame.new(2.7, TABLE_TOP + 3.0, 2.5), Color3.fromRGB(40, 40, 44), PLASTIC)
	part(model, Vector3.new(0.6, 0.35, 0.3), o * CFrame.new(3.5, TABLE_TOP + 3.0, 2.48), Color3.fromRGB(52, 54, 50), PLASTIC) -- scope
	-- Shelf on the left wall area with boxes.
	part(model, Vector3.new(3.2, 0.15, 0.9), o * CFrame.new(-7, TABLE_TOP + 3.2, 2.3), wood, Enum.Material.WoodPlanks)
	ammoCan(model, o * CFrame.new(-7.8, TABLE_TOP + 3.27, 2.3), Color3.fromRGB(74, 80, 58), "7.62")
	ammoCan(model, o * CFrame.new(-6.4, TABLE_TOP + 3.27, 2.3), Color3.fromRGB(66, 70, 54), "12GA")
	-- The workbench: thick top with a darker edge, legs and a lower shelf.
	part(model, Vector3.new(10, 0.35, 3.4), o * CFrame.new(0, TABLE_TOP - 0.175, 0.8), wood, Enum.Material.WoodPlanks)
	part(model, Vector3.new(10.05, 0.12, 0.08), o * CFrame.new(0, TABLE_TOP - 0.1, -0.92), Color3.fromRGB(70, 52, 38), Enum.Material.Wood)
	for _, x in { -4.6, 4.6 } do
		for _, z in { -0.6, 2.2 } do
			part(model, Vector3.new(0.35, TABLE_TOP - 0.35, 0.35), o * CFrame.new(x, (TABLE_TOP - 0.35) / 2, z), Color3.fromRGB(70, 54, 40), Enum.Material.Wood)
		end
	end
	part(model, Vector3.new(9.4, 0.2, 2.8), o * CFrame.new(0, 0.7, 0.8), Color3.fromRGB(80, 62, 46), Enum.Material.WoodPlanks)
	-- Cutting mat under the rack.
	part(model, Vector3.new(4.6, 0.03, 1.6), o * CFrame.new(0, TABLE_TOP + 0.015, 0.25), Color3.fromRGB(46, 70, 60), Enum.Material.Rubber)
	-- Gun rack: a base and two padded arms the gun rests on.
	part(model, Vector3.new(3.4, 0.14, 0.9), o * CFrame.new(0, TABLE_TOP + 0.1, GUN_CENTER.Z), DARK, METAL)
	for _, x in { -0.9, 0.9 } do
		part(model, Vector3.new(0.14, 0.7, 0.14), o * CFrame.new(x, TABLE_TOP + 0.45, GUN_CENTER.Z + 0.3), DARK, METAL)
		part(model, Vector3.new(0.3, 0.1, 0.3), o * CFrame.new(x, TABLE_TOP + 0.82, GUN_CENTER.Z + 0.3), Color3.fromRGB(110, 40, 34), Enum.Material.Rubber)
	end
	-- Props on the bench: toolbox, ammo can, loose rounds, a rag and a parts tray.
	toolbox(model, o * CFrame.new(-3.6, TABLE_TOP, 1.6))
	ammoCan(model, o * CFrame.new(3.7, TABLE_TOP, 1.7), Color3.fromRGB(74, 80, 58), "5.56")
	local brass = Color3.fromRGB(184, 146, 76)
	for i, offset in { Vector3.new(2.2, 0, -0.3), Vector3.new(2.45, 0, -0.15), Vector3.new(2.35, 0, -0.5), Vector3.new(2.7, 0, -0.35) } do
		local round = part(model, Vector3.new(0.28, 0.07, 0.07), o * CFrame.new(offset + Vector3.new(0, TABLE_TOP + 0.04, 0)) * CFrame.Angles(0, math.rad(i * 37), 0), brass, METAL, Enum.PartType.Cylinder)
		round.CastShadow = false
	end
	part(model, Vector3.new(0.9, 0.06, 0.6), o * CFrame.new(-2.2, TABLE_TOP + 0.03, -0.25) * CFrame.Angles(0, math.rad(12), 0), Color3.fromRGB(120, 110, 96), FABRIC)
	part(model, Vector3.new(0.8, 0.08, 0.5), o * CFrame.new(1.9, TABLE_TOP + 0.04, 1.3), Color3.fromRGB(60, 62, 66), METAL)
	-- Industrial lamp on a cable.
	local lamp = part(model, Vector3.new(1.4, 0.35, 1.4), o * CFrame.new(0, TABLE_TOP + 5.2, 0.4), Color3.fromRGB(56, 62, 58), METAL)
	part(model, Vector3.new(0.05, 5, 0.05), o * CFrame.new(0, TABLE_TOP + 7.8, 0.4), DARK, PLASTIC)
	local bulb = part(model, Vector3.new(0.9, 0.08, 0.9), o * CFrame.new(0, TABLE_TOP + 5.0, 0.4), Color3.fromRGB(255, 236, 200), Enum.Material.Neon)
	bulb.CastShadow = false
	lamp.CastShadow = false
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Bottom
	spot.Angle = 80
	spot.Range = 14
	spot.Brightness = 2.2
	spot.Color = Color3.fromRGB(255, 236, 205)
	spot.Shadows = true
	spot.Parent = bulb
	local fill = Instance.new("PointLight")
	fill.Range = 16
	fill.Brightness = 0.7
	fill.Color = Color3.fromRGB(200, 210, 230)
	local fillPart = part(model, Vector3.new(0.2, 0.2, 0.2), o * CFrame.new(0, TABLE_TOP + 2.5, -5), DARK, PLASTIC)
	fillPart.Transparency = 1
	fill.Parent = fillPart
	-- Dust drifting in the lamp light.
	local dustBox = part(model, Vector3.new(6, 4, 3), o * CFrame.new(0, TABLE_TOP + 2.5, -0.5), DARK, PLASTIC)
	dustBox.Transparency = 1
	dustBox.CastShadow = false
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	dust.Color = ColorSequence.new(Color3.fromRGB(255, 240, 210))
	dust.LightEmission = 0.3
	dust.Size = NumberSequence.new(0.04)
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.6), NumberSequenceKeypoint.new(1, 1) })
	dust.Lifetime = NumberRange.new(5, 8)
	dust.Rate = 6
	dust.Speed = NumberRange.new(0.05, 0.2)
	dust.SpreadAngle = Vector2.new(180, 180)
	dust.Acceleration = Vector3.new(0, -0.02, 0)
	dust.Parent = dustBox
	model.Parent = workspace
	room = model
	lampPart = lamp
	lampBulb = bulb
	lampLight = spot
end

---------------------------------------------------------------------------
-- Gun models. f = along the gun (toward the muzzle), u = up. Sizes are in studs.
---------------------------------------------------------------------------

type Shape = {
	Body: { number }, -- f0, f1, u, height
	Stock: { number }?, -- f0, f1, u, height
	Grip: { number }, -- f, u, height
	Handguard: { number }?, -- f0, f1, u, height
	Barrel: { number }, -- f0, length, u, diameter
	Mag: { number }, -- f, u (top), width, height
	MagKind: string, -- "Box", "Tube" or "Pistol"
	Sight: { number }, -- f0, f1, u
	Foregrip: { number }, -- f, u (top)
}

local SHAPES: { [string]: Shape } = {
	Ranger = {
		Body = { -0.8, 0.8, 0, 0.45 },
		Stock = { -1.75, -0.8, -0.05, 0.4 },
		Grip = { -0.45, -0.22, 0.55 },
		Handguard = { 0.8, 1.65, 0.02, 0.3 },
		Barrel = { 1.65, 0.75, 0.04, 0.12 },
		Mag = { 0.35, -0.2, 0.32, 0.62 },
		MagKind = "Box",
		Sight = { -0.2, 0.5, 0.29 },
		Foregrip = { 1.25, -0.13 },
	},
	Sparrow = {
		Body = { -0.45, 0.55, 0.12, 0.3 },
		Grip = { -0.28, -0.05, 0.75 },
		Barrel = { 0.55, 0.22, 0.14, 0.1 },
		Mag = { -0.28, -0.74, 0.26, 0.12 },
		MagKind = "Pistol",
		Sight = { 0.3, 0.45, 0.29 },
		Foregrip = { 0.3, -0.03 },
	},
	Thumper = {
		Body = { -0.6, 0.6, 0, 0.45 },
		Stock = { -1.7, -0.6, -0.06, 0.42 },
		Grip = { -0.4, -0.22, 0.5 },
		Handguard = { 0.8, 1.5, -0.12, 0.26 },
		Barrel = { 0.6, 1.9, 0.1, 0.18 },
		Mag = { 0.6, -0.12, 0.13, 1.5 },
		MagKind = "Tube",
		Sight = { 2.3, 2.4, 0.22 },
		Foregrip = { 1.15, -0.25 },
	},
}

local function buildGun(gunId: string, skinId: string?, build: { [string]: string }): Model
	local shape = SHAPES[gunId] or SHAPES.Ranger
	local skin = (Cosmetics.find("GunSkin", skinId) or Cosmetics.GunSkins[1]) :: any
	local main = skin.Primary or Color3.fromRGB(46, 48, 52)
	local second = skin.Secondary or skin.Primary or Color3.fromRGB(88, 92, 98)
	local material = skin.Material or PLASTIC

	local model = Instance.new("Model")
	model.Name = "BenchGun"
	-- The camera looks along +Z, so screen-right is -X: the muzzle points right.
	local center = CFrame.new(origin + GUN_CENTER)
	local thick = 0.3
	local function at(f: number, u: number): CFrame
		return center * CFrame.new(-f, u, 0)
	end
	local function box(slot: string?, f0: number, f1: number, u: number, height: number, color: Color3, mat: Enum.Material, width: number?): Part
		local p = part(model, Vector3.new(math.abs(f1 - f0), height, width or thick), at((f0 + f1) / 2, u), color, mat)
		if slot then
			p:SetAttribute("Slot", slot)
		end
		return p
	end
	local function tube(slot: string?, f0: number, length: number, u: number, diameter: number, color: Color3, mat: Enum.Material): Part
		local p = part(model, Vector3.new(length, diameter, diameter), at(f0 + length / 2, u), color, mat, Enum.PartType.Cylinder)
		if slot then
			p:SetAttribute("Slot", slot)
		end
		return p
	end

	-- Body, stock, handguard, sight.
	box(nil, shape.Body[1], shape.Body[2], shape.Body[3], shape.Body[4], main, material)
	if shape.Stock then
		box(nil, shape.Stock[1], shape.Stock[2], shape.Stock[3], shape.Stock[4], second, material, thick * 0.9)
	end
	if shape.Handguard then
		box(nil, shape.Handguard[1], shape.Handguard[2], shape.Handguard[3], shape.Handguard[4], main, material, thick * 1.05)
	end
	box(nil, shape.Sight[1], shape.Sight[2], shape.Sight[3], 0.12, DARK, METAL, 0.12)
	-- Pistol grip, tilted back.
	local grip = part(model, Vector3.new(0.24, shape.Grip[3], thick * 0.85), at(shape.Grip[1], shape.Grip[2] - shape.Grip[3] / 2 + 0.1) * CFrame.Angles(0, 0, math.rad(-14)), second, material)
	grip.Name = "Grip"

	-- Barrel (BARREL slot).
	local f0, length, u, diameter = shape.Barrel[1], shape.Barrel[2], shape.Barrel[3], shape.Barrel[4]
	local barrel = build.Barrel
	if barrel == "ShortBarrel" then
		local short = length * 0.55
		tube("Barrel", f0, short, u, diameter, DARK, METAL)
		box("Barrel", f0 + short, f0 + short + 0.22, u, diameter * 1.9, Color3.fromRGB(52, 54, 58), METAL, diameter * 1.9)
	elseif barrel == "LongBarrel" then
		local long = length * 1.6
		tube("Barrel", f0, long, u, diameter, DARK, METAL)
		box("Barrel", f0 + long, f0 + long + 0.3, u, diameter * 1.6, Color3.fromRGB(44, 46, 50), METAL, diameter * 1.6)
		box("Barrel", f0 + long + 0.06, f0 + long + 0.1, u, diameter * 1.7, Color3.fromRGB(20, 20, 22), METAL, diameter * 1.7)
		box("Barrel", f0 + long + 0.18, f0 + long + 0.22, u, diameter * 1.7, Color3.fromRGB(20, 20, 22), METAL, diameter * 1.7)
	else
		tube("Barrel", f0, length, u, diameter, DARK, METAL)
	end

	-- Magazine (MAGAZINE slot).
	local mf, mu, mw, mh = shape.Mag[1], shape.Mag[2], shape.Mag[3], shape.Mag[4]
	local mag = build.Magazine
	local tabColor = Color3.fromRGB(150, 96, 60)
	if shape.MagKind == "Tube" then
		local scale = if mag == "ExtendedMag" then 1.3 elseif mag == "QuickMag" then 0.8 else 1
		tube("Magazine", mf, mh * scale, mu, mw, Color3.fromRGB(40, 40, 44), METAL)
		if mag == "QuickMag" then
			box("Magazine", mf + mh * scale, mf + mh * scale + 0.08, mu, mw * 1.4, tabColor, PLASTIC, mw * 1.4)
		end
	elseif shape.MagKind == "Pistol" then
		-- The mag sits in the grip: only the base shows, and a longer mag sticks out below.
		local extra = if mag == "ExtendedMag" then 0.38 elseif mag == "QuickMag" then 0.04 else 0
		box("Magazine", mf - mw / 2 - 0.02, mf + mw / 2 + 0.02, mu - extra / 2, mh + extra, Color3.fromRGB(40, 40, 44), METAL, thick * 0.8)
		if mag == "QuickMag" then
			box("Magazine", mf - 0.05, mf + 0.05, mu - mh / 2 - 0.12, 0.16, tabColor, PLASTIC, 0.08)
		end
	else
		local height = if mag == "ExtendedMag" then mh * 1.55 elseif mag == "QuickMag" then mh * 0.8 else mh
		local tilt = if mag == "ExtendedMag" then -12 else -6
		local p = part(model, Vector3.new(mw, height, thick * 0.8), at(mf, mu - height / 2) * CFrame.Angles(0, 0, math.rad(tilt)), Color3.fromRGB(40, 40, 44), METAL)
		p:SetAttribute("Slot", "Magazine")
		if mag == "QuickMag" then
			local tab = part(model, Vector3.new(0.1, 0.22, 0.08), at(mf + 0.04, mu - height - 0.08), tabColor, PLASTIC)
			tab:SetAttribute("Slot", "Magazine")
		end
	end

	-- Foregrip (GRIP slot).
	local gf, gu = shape.Foregrip[1], shape.Foregrip[2]
	if build.Grip == "SteadyGrip" then
		local p = part(model, Vector3.new(0.55, 0.18, 0.18), at(gf, gu - 0.27) * CFrame.Angles(0, 0, math.rad(90)), DARK, PLASTIC, Enum.PartType.Cylinder)
		p:SetAttribute("Slot", "Grip")
		box("Grip", gf - 0.12, gf + 0.12, gu - 0.02, 0.06, DARK, METAL, 0.2)
	elseif build.Grip == "LightGrip" then
		local p = part(model, Vector3.new(0.16, 0.32, 0.18), at(gf, gu - 0.14) * CFrame.Angles(0, 0, math.rad(35)), Color3.fromRGB(70, 72, 66), FABRIC)
		p:SetAttribute("Slot", "Grip")
	end

	model.Parent = room
	return model
end

-- Flashes the parts of a slot that just changed.
local function flash(model: Model, slot: string)
	local holder = Instance.new("Model")
	holder.Name = "Flash"
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and child:GetAttribute("Slot") == slot then
			child.Parent = holder
		end
	end
	if #holder:GetChildren() == 0 then
		holder:Destroy()
		return
	end
	holder.Parent = model
	local highlight = Instance.new("Highlight")
	highlight.FillColor = Color3.fromRGB(226, 180, 78)
	highlight.OutlineColor = Color3.fromRGB(255, 230, 160)
	highlight.FillTransparency = 0.4
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = holder
	task.spawn(function()
		for step = 1, 20 do
			task.wait(0.04)
			if not highlight.Parent then
				return
			end
			highlight.FillTransparency = 0.4 + 0.6 * step / 20
			highlight.OutlineTransparency = step / 20
		end
		highlight:Destroy()
	end)
end

-- Shows this gun, skin and build on the bench (only rebuilds when something changed).
function Workbench.show(stage: Vector3, gunId: string, skinId: string?, build: { [string]: string })
	if not room or not room.Parent then
		buildRoom(stage)
	end
	local key = `{gunId}|{skinId}|{Gunsmith.encode(build)}`
	if key == gunKey and gunModel and gunModel.Parent then
		return
	end
	gunKey = key
	if gunModel then
		gunModel:Destroy()
	end
	local model = buildGun(gunId, skinId, build)
	gunModel = model
	local center = CFrame.new(origin + GUN_CENTER)
	table.clear(rest)
	table.clear(slide)
	for _, child in model:GetDescendants() do
		if child:IsA("BasePart") then
			rest[child] = center:ToObjectSpace(child.CFrame)
		end
	end
	-- What changed since this gun was last shown slides into place and flashes.
	local SLIDE = { Barrel = Vector3.new(-0.9, 0, 0), Magazine = Vector3.new(0, -0.9, 0), Grip = Vector3.new(0, -0.7, 0) }
	local before = lastBuilds[gunId]
	if before then
		for _, slot in Gunsmith.Slots do
			if before[slot] ~= build[slot] then
				for _, child in model:GetChildren() do
					if child:IsA("BasePart") and child:GetAttribute("Slot") == slot then
						slide[child] = SLIDE[slot]
					end
				end
				flash(model, slot)
			end
		end
		slideStart = os.clock()
	end
	lastBuilds[gunId] = table.clone(build)
end

-- Every frame while the bench is on screen: the gun turns slowly on its rack so you can see
-- its depth, new attachments slide in, and the lamp hums.
function Workbench.update()
	local model = gunModel
	if not model or not model.Parent then
		return
	end
	local now = os.clock()
	local center = CFrame.new(origin + GUN_CENTER)
	local sway = center * CFrame.Angles(math.rad(4 * math.sin(now * 0.7)), math.rad(14 * math.sin(now * 0.45)), 0)
	local k = 1 - math.clamp((now - slideStart) / 0.4, 0, 1)
	k = k * k
	for p, at in rest do
		local offset = slide[p]
		p.CFrame = if offset and k > 0 then sway * at * CFrame.new(offset * k) else sway * at
	end
	if lampLight then
		lampLight.Brightness = 2.2 + 0.06 * math.sin(now * 23) * math.sin(now * 3.1)
	end
	if lampPart and lampBulb then
		local swing = CFrame.new(origin + Vector3.new(0, TABLE_TOP + 10.3, 0.4)) * CFrame.Angles(math.rad(1.2 * math.sin(now * 0.9)), 0, math.rad(1.5 * math.sin(now * 0.6)))
		lampPart.CFrame = swing * CFrame.new(0, -5.1, 0)
		lampBulb.CFrame = swing * CFrame.new(0, -5.3, 0)
	end
end

-- Where the camera should be to look at the gun. shift moves the view sideways (studs) so
-- the gun sits in the middle of the space left of the menu.
function Workbench.camera(shift: number): CFrame
	local center = origin + GUN_CENTER
	local target = center + Vector3.new(-shift, -0.35, 0)
	local eye = center + Vector3.new(-shift, 1.3, -5.6)
	return CFrame.lookAt(eye, target)
end

Workbench.Distance = 5.6

return Workbench
