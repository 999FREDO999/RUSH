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

-- Builds the workshop the first time it's needed.
local function buildRoom(stage: Vector3)
	origin = stage + LIFT
	local model = Instance.new("Model")
	model.Name = "GunsmithWorkbench"
	local o = CFrame.new(origin)
	local concrete = Color3.fromRGB(78, 80, 84)
	local wood = Color3.fromRGB(96, 72, 52)
	-- Floor, back wall, side walls and ceiling (the camera looks along +Z).
	part(model, Vector3.new(40, 1, 30), o * CFrame.new(0, -0.5, 0), Color3.fromRGB(58, 56, 54), Enum.Material.Concrete)
	part(model, Vector3.new(40, 22, 1), o * CFrame.new(0, 10, 3.2), concrete, Enum.Material.Concrete)
	part(model, Vector3.new(1, 22, 30), o * CFrame.new(-14, 10, 0), concrete, Enum.Material.Concrete)
	part(model, Vector3.new(1, 22, 30), o * CFrame.new(14, 10, 0), concrete, Enum.Material.Concrete)
	part(model, Vector3.new(40, 1, 30), o * CFrame.new(0, 14, 0), Color3.fromRGB(40, 40, 42), Enum.Material.Concrete)
	-- Pegboard with a few tools on it.
	part(model, Vector3.new(9, 4.2, 0.15), o * CFrame.new(0, TABLE_TOP + 3.4, 2.62), Color3.fromRGB(150, 128, 98), Enum.Material.Cardboard)
	part(model, Vector3.new(0.12, 1.4, 0.12), o * CFrame.new(-3.2, TABLE_TOP + 3.8, 2.5), DARK, METAL)
	part(model, Vector3.new(0.5, 0.3, 0.14), o * CFrame.new(-3.2, TABLE_TOP + 4.5, 2.5), Color3.fromRGB(120, 50, 40), PLASTIC)
	part(model, Vector3.new(1.4, 0.12, 0.12), o * CFrame.new(3.1, TABLE_TOP + 4.6, 2.5), DARK, METAL)
	part(model, Vector3.new(0.12, 1.1, 0.12), o * CFrame.new(2.4, TABLE_TOP + 3.3, 2.5), Color3.fromRGB(170, 172, 176), METAL)
	part(model, Vector3.new(0.12, 0.9, 0.12), o * CFrame.new(2.75, TABLE_TOP + 3.4, 2.5), Color3.fromRGB(170, 172, 176), METAL)
	-- The workbench.
	part(model, Vector3.new(10, 0.35, 3.4), o * CFrame.new(0, TABLE_TOP - 0.175, 0.8), wood, Enum.Material.WoodPlanks)
	for _, x in { -4.6, 4.6 } do
		for _, z in { -0.6, 2.2 } do
			part(model, Vector3.new(0.35, TABLE_TOP - 0.35, 0.35), o * CFrame.new(x, (TABLE_TOP - 0.35) / 2, z), Color3.fromRGB(70, 54, 40), Enum.Material.Wood)
		end
	end
	-- Gun rack: a base and two padded arms the gun rests on.
	part(model, Vector3.new(3.4, 0.14, 0.9), o * CFrame.new(0, TABLE_TOP + 0.07, GUN_CENTER.Z), DARK, METAL)
	for _, x in { -0.9, 0.9 } do
		part(model, Vector3.new(0.14, 0.7, 0.14), o * CFrame.new(x, TABLE_TOP + 0.45, GUN_CENTER.Z + 0.3), DARK, METAL)
	end
	-- Props: a toolbox and an ammo can.
	part(model, Vector3.new(1.6, 0.8, 0.8), o * CFrame.new(-3.6, TABLE_TOP + 0.4, 1.6), Color3.fromRGB(110, 46, 40), METAL)
	part(model, Vector3.new(1.0, 0.6, 0.5), o * CFrame.new(3.7, TABLE_TOP + 0.3, 1.7), Color3.fromRGB(74, 80, 58), METAL)
	-- Lamp over the bench.
	local lamp = part(model, Vector3.new(1.4, 0.3, 1.4), o * CFrame.new(0, TABLE_TOP + 5.2, 0.4), DARK, METAL)
	local bulb = part(model, Vector3.new(0.9, 0.08, 0.9), o * CFrame.new(0, TABLE_TOP + 5.02, 0.4), Color3.fromRGB(255, 236, 200), Enum.Material.Neon)
	bulb.CastShadow = false
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Bottom
	spot.Angle = 80
	spot.Range = 14
	spot.Brightness = 2.2
	spot.Color = Color3.fromRGB(255, 236, 205)
	spot.Shadows = true
	spot.Parent = lamp
	local fill = Instance.new("PointLight")
	fill.Range = 16
	fill.Brightness = 0.8
	fill.Color = Color3.fromRGB(200, 210, 230)
	fill.Parent = part(model, Vector3.new(0.2, 0.2, 0.2), o * CFrame.new(0, TABLE_TOP + 2.5, -5), DARK, PLASTIC)
	model.Parent = workspace
	room = model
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
	-- Flash whatever changed since this gun was last shown.
	local before = lastBuilds[gunId]
	if before then
		for _, slot in Gunsmith.Slots do
			if before[slot] ~= build[slot] then
				flash(model, slot)
			end
		end
	end
	lastBuilds[gunId] = table.clone(build)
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
