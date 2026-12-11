--!strict
-- The Locker scene: a changing room only you can see (built on your device), with your
-- character alone in front of a row of steel lockers. It sits high
-- above your lobby stage (and below the Gunsmith workshop). The lobby moves your character
-- here (on your screen only) while the Locker or Store is open.

local LockerRoom = {}

local LIFT = Vector3.new(0, 360, 0)
-- No podium here: you stand on the floor. (The lobby keeps your height above the stage
-- podium, whose top is 1.5 up, so spot() is 1.5 below the floor's surface.)
local STAGE_PODIUM_TOP = 1.5

local room: Model? = nil
local origin = Vector3.zero

local METAL = Enum.Material.Metal
local PLASTIC = Enum.Material.SmoothPlastic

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

local function cylinder(parent: Instance, at: Vector3, height: number, diameter: number, color: Color3, material: Enum.Material): Part
	return part(parent, Vector3.new(height, diameter, diameter), CFrame.new(at) * CFrame.Angles(0, 0, math.rad(90)), color, material, Enum.PartType.Cylinder)
end

-- One tall steel locker: door with vents, a handle and a number plate. `at` is the middle of
-- its base, facing -Z (toward the camera).
local function locker(model: Model, at: CFrame, color: Color3, number: number, open: boolean)
	local w, h, d = 1.9, 7, 1.8
	part(model, Vector3.new(w, h, d), at * CFrame.new(0, h / 2, 0), color:Lerp(Color3.new(0, 0, 0), 0.25), METAL)
	if open then
		-- Door swung open, a jacket hanging inside.
		part(model, Vector3.new(w - 0.2, h - 0.3, 0.1), at * CFrame.new(-w / 2, h / 2, -d / 2) * CFrame.Angles(0, math.rad(-110), 0) * CFrame.new(w / 2 - 0.1, 0, 0), color, METAL)
		part(model, Vector3.new(w - 0.25, h - 0.25, 0.05), at * CFrame.new(0, h / 2, -d / 2 + 0.05), Color3.fromRGB(26, 26, 28), PLASTIC)
		part(model, Vector3.new(1.2, 2.4, 0.4), at * CFrame.new(0, h - 2.2, 0), Color3.fromRGB(70, 74, 60), Enum.Material.Fabric)
		part(model, Vector3.new(w - 0.3, 0.08, d - 0.3), at * CFrame.new(0, h - 0.8, 0), color, METAL)
	else
		local door = part(model, Vector3.new(w - 0.12, h - 0.2, 0.08), at * CFrame.new(0, h / 2, -d / 2 - 0.04), color, METAL)
		door.Reflectance = 0.05
		for i = 0, 4 do
			part(model, Vector3.new(w * 0.55, 0.06, 0.04), at * CFrame.new(0, h - 0.7 - i * 0.22, -d / 2 - 0.09), Color3.fromRGB(30, 30, 32), PLASTIC)
		end
		for i = 0, 4 do
			part(model, Vector3.new(w * 0.55, 0.06, 0.04), at * CFrame.new(0, 0.8 + i * 0.22, -d / 2 - 0.09), Color3.fromRGB(30, 30, 32), PLASTIC)
		end
		part(model, Vector3.new(0.1, 0.7, 0.12), at * CFrame.new(w / 2 - 0.3, h * 0.5, -d / 2 - 0.12), Color3.fromRGB(170, 172, 176), METAL)
		local plate = part(model, Vector3.new(0.5, 0.3, 0.04), at * CFrame.new(0, h - 0.35, -d / 2 - 0.1), Color3.fromRGB(196, 190, 170), PLASTIC)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.CanvasSize = Vector2.new(100, 60)
		gui.LightInfluence = 1
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.BuilderSansBold
		label.TextScaled = true
		label.Text = string.format("%02d", number)
		label.TextColor3 = Color3.fromRGB(40, 40, 44)
		label.Parent = gui
		gui.Parent = plate
	end
end

local function build(stage: Vector3)
	origin = stage + LIFT
	local model = Instance.new("Model")
	model.Name = "LockerRoom"
	local o = CFrame.new(origin)
	local concrete = Color3.fromRGB(62, 62, 64)
	local wall = Color3.fromRGB(52, 56, 62)
	local steel = Color3.fromRGB(78, 88, 96)

	-- Floor, walls and ceiling (the camera looks along +Z from the -Z side).
	-- The floor and podium are solid, so your character knows it's standing (otherwise Roblox
	-- plays its falling animation and you look like you're hanging in the air).
	local floor = part(model, Vector3.new(44, 1, 40), o * CFrame.new(0, -0.5, -6), concrete, Enum.Material.Concrete)
	floor.CanCollide = true
	floor.CanQuery = true
	part(model, Vector3.new(44, 20, 1), o * CFrame.new(0, 10, 9.5), wall, Enum.Material.Concrete)
	part(model, Vector3.new(1, 20, 40), o * CFrame.new(-21, 10, -6), wall, Enum.Material.Concrete)
	part(model, Vector3.new(1, 20, 40), o * CFrame.new(21, 10, -6), wall, Enum.Material.Concrete)
	part(model, Vector3.new(44, 1, 40), o * CFrame.new(0, 18, -6), Color3.fromRGB(36, 36, 38), Enum.Material.Concrete)
	part(model, Vector3.new(44, 1, 1), o * CFrame.new(0, 10, -26), wall, Enum.Material.Concrete)
	-- A painted stripe along the walls, and a skirting board.
	part(model, Vector3.new(42, 0.5, 0.1), o * CFrame.new(0, 8.6, 8.95), Color3.fromRGB(150, 120, 60), PLASTIC)
	part(model, Vector3.new(42, 0.4, 0.2), o * CFrame.new(0, 0.2, 8.9), Color3.fromRGB(30, 30, 32), PLASTIC)

	-- A row of lockers along the back wall, one standing open.
	local count = 13
	for i = 0, count - 1 do
		local x = (i - (count - 1) / 2) * 2
		local tint = if i % 4 == 1 then steel:Lerp(Color3.fromRGB(110, 60, 50), 0.35) else steel
		locker(model, o * CFrame.new(x, 0, 8), tint, i + 1, i == 9)
	end
	-- Benches in front of the lockers, either side of the podium.
	for _, x in { -8.5, 8.5 } do
		part(model, Vector3.new(6, 0.25, 1.2), o * CFrame.new(x, 1.5, 5.4), Color3.fromRGB(110, 82, 58), Enum.Material.WoodPlanks)
		for _, dx in { -2.5, 2.5 } do
			part(model, Vector3.new(0.2, 1.4, 0.9), o * CFrame.new(x + dx, 0.7, 5.4), Color3.fromRGB(40, 40, 42), METAL)
		end
	end
	-- Kit left out: a duffel bag, a pair of boots and a helmet on the bench.
	part(model, Vector3.new(2, 0.9, 0.9), o * CFrame.new(-9.5, 2.1, 5.4) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(60, 66, 52), Enum.Material.Fabric, Enum.PartType.Cylinder)
	for _, dx in { -0.35, 0.35 } do
		part(model, Vector3.new(0.5, 0.7, 1), o * CFrame.new(7 + dx, 0.35, 4.2), Color3.fromRGB(46, 38, 30), PLASTIC)
	end
	local helmet = part(model, Vector3.new(1.3, 0.9, 1.4), o * CFrame.new(9.8, 2.05, 5.4), Color3.fromRGB(84, 88, 70), PLASTIC)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = helmet

	-- Pipes along the ceiling and a hanging lamp row.
	for _, z in { 7.5, 6.6 } do
		part(model, Vector3.new(42, 0.4, 0.4), o * CFrame.new(0, 16.8, z) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, math.rad(-90), 0), Color3.fromRGB(90, 92, 96), METAL, Enum.PartType.Cylinder)
	end
	for _, x in { -12, 0, 12 } do
		part(model, Vector3.new(0.08, 2, 0.08), o * CFrame.new(x, 16.5, 0), Color3.fromRGB(30, 30, 32), METAL)
		part(model, Vector3.new(4, 0.2, 0.7), o * CFrame.new(x, 15.4, 0), Color3.fromRGB(40, 40, 44), METAL)
		local tube = part(model, Vector3.new(3.6, 0.12, 0.3), o * CFrame.new(x, 15.25, 0), Color3.fromRGB(235, 236, 240), Enum.Material.Neon)
		tube.CastShadow = false
		local light = Instance.new("SurfaceLight")
		light.Face = Enum.NormalId.Bottom
		light.Brightness = 1.2
		light.Range = 18
		light.Angle = 80
		light.Color = Color3.fromRGB(235, 236, 240)
		light.Parent = tube
	end

	-- Rubber mat and your podium in the middle, with the same glowing trim as the stage.
	part(model, Vector3.new(9, 0.06, 9), o * CFrame.new(0, 0.03, 0), Color3.fromRGB(28, 28, 30), Enum.Material.Rubber)
	-- A soft glowing ring on the floor where you stand.
	local trim = cylinder(model, origin + Vector3.new(0, 0.07, 0), 0.02, 5.6, Color3.fromRGB(235, 238, 245), Enum.Material.Neon)
	trim.Transparency = 0.55
	trim.CastShadow = false
	cylinder(model, origin + Vector3.new(0, 0.075, 0), 0.03, 5.2, Color3.fromRGB(28, 28, 30), Enum.Material.Rubber)

	-- Three-point lighting on the character, like the stage.
	local chest = origin + Vector3.new(0, 3, 0)
	local function spot(position: Vector3, aim: Vector3, color: Color3, brightness: number, range: number, angle: number, shadows: boolean)
		local holder = part(model, Vector3.new(0.5, 0.5, 0.5), CFrame.lookAt(position, aim), Color3.new(1, 1, 1), PLASTIC)
		holder.Transparency = 1
		holder.CastShadow = false
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Front
		light.Color = color
		light.Brightness = brightness
		light.Range = range
		light.Angle = angle
		light.Shadows = shadows
		light.Parent = holder
	end
	spot(origin + Vector3.new(6, 11, -9), chest, Color3.fromRGB(255, 232, 204), 3, 28, 45, true) -- key
	spot(origin + Vector3.new(-7, 6, -8), chest, Color3.fromRGB(196, 208, 230), 0.8, 22, 60, false) -- fill
	spot(origin + Vector3.new(-2, 11, 6), chest + Vector3.new(0, 1, 0), Color3.fromRGB(170, 192, 255), 3.5, 20, 55, false) -- rim
	spot(origin + Vector3.new(2, 10, 6), chest + Vector3.new(0, 1, 0), Color3.fromRGB(170, 192, 255), 2.2, 20, 55, false)

	model.Parent = workspace
	room = model
end

-- Builds the room the first time it's needed (or again if it was removed).
function LockerRoom.ensure(stage: Vector3)
	if not room or not room.Parent then
		build(stage)
	end
end

-- Where the lobby puts your feet (see STAGE_PODIUM_TOP).
function LockerRoom.spot(): Vector3
	return origin - Vector3.new(0, STAGE_PODIUM_TOP, 0)
end

return LockerRoom
