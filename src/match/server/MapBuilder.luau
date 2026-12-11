--!strict
-- Builds the grey-box island from code when the server starts.
--
-- Grey-box means plain blocks only: the shapes and sizes are right for testing how the
-- match plays, and real art replaces them later (design doc, Phase 4). Because it is
-- built from code, you don't need to save anything in Studio for it to work.
--
-- It returns the list of loot spots (where floor loot can appear).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapLayout = require(ReplicatedStorage.Shared.MapLayout)

local MapBuilder = {}

export type LootSpot = {
	Position: Vector3,
	Tier: string,
}

local COLORS = {
	Grass = Color3.fromRGB(110, 170, 90),
	Sand = Color3.fromRGB(225, 210, 160),
	Sea = Color3.fromRGB(60, 130, 200),
	Road = Color3.fromRGB(70, 70, 75),
	Floor = Color3.fromRGB(150, 140, 130),
	Roof = Color3.fromRGB(90, 90, 100),
	Rock = Color3.fromRGB(130, 130, 135),
	Wood = Color3.fromRGB(140, 100, 70),
	Leaves = Color3.fromRGB(60, 120, 60),
	Walls = {
		Color3.fromRGB(220, 210, 190),
		Color3.fromRGB(200, 180, 160),
		Color3.fromRGB(180, 200, 210),
		Color3.fromRGB(210, 190, 200),
		Color3.fromRGB(190, 210, 180),
	},
}

local DOOR_WIDTH = 6
local DOOR_HEIGHT = 9
local WALL = 1

-- Same seed every time, so the island looks the same in every match.
local rng = Random.new(20261211)

local mapFolder: Folder
local spots: { LootSpot } = {}

---------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------

local function box(parent: Instance, cframe: CFrame, size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = material or Enum.Material.SmoothPlastic
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Parent = parent
	return p
end

local function cylinder(parent: Instance, position: Vector3, height: number, diameter: number, color: Color3, material: Enum.Material?): Part
	local p = box(parent, CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(height, diameter, diameter), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ball(parent: Instance, position: Vector3, diameter: number, color: Color3, material: Enum.Material?): Part
	local p = box(parent, CFrame.new(position), Vector3.new(diameter, diameter, diameter), color, material)
	p.Shape = Enum.PartType.Ball
	return p
end

local function model(name: string, parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent or mapFolder
	return m
end

local function addSpot(position: Vector3, tier: string)
	table.insert(spots, { Position = position, Tier = tier })
end

local function randomYaw(): CFrame
	return CFrame.Angles(0, math.rad(90 * rng:NextInteger(0, 3)), 0)
end

local function pickWallColor(): Color3
	return COLORS.Walls[rng:NextInteger(1, #COLORS.Walls)]
end

---------------------------------------------------------------------------
-- A hollow building with a doorway on its front (-Z) side.
-- cframe is the center of the floor. Adds lootCount loot spots inside.
---------------------------------------------------------------------------

local function building(parent: Instance, cframe: CFrame, size: Vector3, lootCount: number, tier: string, color: Color3?): Model
	local m = model("Building", parent)
	local w, h, d = size.X, size.Y, size.Z
	local wallColor = color or pickWallColor()

	box(m, cframe * CFrame.new(0, 0.5, 0), Vector3.new(w, 1, d), COLORS.Floor)
	box(m, cframe * CFrame.new(0, h / 2, d / 2 - WALL / 2), Vector3.new(w, h, WALL), wallColor)
	box(m, cframe * CFrame.new(-w / 2 + WALL / 2, h / 2, 0), Vector3.new(WALL, h, d), wallColor)
	box(m, cframe * CFrame.new(w / 2 - WALL / 2, h / 2, 0), Vector3.new(WALL, h, d), wallColor)

	-- Front wall, split around the doorway.
	local side = (w - DOOR_WIDTH) / 2
	local frontZ = -d / 2 + WALL / 2
	box(m, cframe * CFrame.new(-(DOOR_WIDTH / 2 + side / 2), h / 2, frontZ), Vector3.new(side, h, WALL), wallColor)
	box(m, cframe * CFrame.new(DOOR_WIDTH / 2 + side / 2, h / 2, frontZ), Vector3.new(side, h, WALL), wallColor)
	box(m, cframe * CFrame.new(0, DOOR_HEIGHT + (h - DOOR_HEIGHT) / 2, frontZ), Vector3.new(DOOR_WIDTH, h - DOOR_HEIGHT, WALL), wallColor)

	-- A window hole on the back wall would need more parts; a doorway is enough for grey-box.
	box(m, cframe * CFrame.new(0, h + 0.5, 0), Vector3.new(w + 2, 1, d + 2), COLORS.Roof)

	for _ = 1, lootCount do
		local x = rng:NextNumber(-w / 2 + 3, w / 2 - 3)
		local z = rng:NextNumber(-d / 2 + 3, d / 2 - 3)
		addSpot((cframe * CFrame.new(x, 1.5, z)).Position, tier)
	end
	return m
end

-- Stairs going up along +Z from the given CFrame (bottom step).
local function stairs(parent: Instance, cframe: CFrame, width: number, rise: number)
	for i = 1, rise do
		box(parent, cframe * CFrame.new(0, i - 0.5, (i - 1) * 2), Vector3.new(width, 1, 2), COLORS.Wood, Enum.Material.WoodPlanks)
	end
end

local function tree(parent: Instance, position: Vector3, scale: number)
	local trunkHeight = 14 * scale
	cylinder(parent, position + Vector3.new(0, trunkHeight / 2, 0), trunkHeight, 2.5 * scale, COLORS.Wood, Enum.Material.Wood)
	ball(parent, position + Vector3.new(0, trunkHeight + 4 * scale, 0), 14 * scale, COLORS.Leaves, Enum.Material.Grass)
end

local function rock(parent: Instance, position: Vector3, size: number)
	local cf = CFrame.new(position + Vector3.new(0, size * 0.3, 0))
		* CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.3, 0.3))
	box(parent, cf, Vector3.new(size * rng:NextNumber(0.8, 1.4), size, size * rng:NextNumber(0.8, 1.4)), COLORS.Rock, Enum.Material.Slate)
end

---------------------------------------------------------------------------
-- Named places
---------------------------------------------------------------------------

local function buildTown(place: MapLayout.Place)
	local m = model(place.Name)
	local origin = place.Position
	-- Roads in a plus shape.
	box(m, CFrame.new(origin + Vector3.new(0, 0.1, 0)), Vector3.new(260, 0.2, 16), COLORS.Road)
	box(m, CFrame.new(origin + Vector3.new(0, 0.1, 0)), Vector3.new(16, 0.2, 260), COLORS.Road)

	for gx = -2, 1 do
		for gz = -2, 1 do
			local x = (gx + 0.5) * 62
			local z = (gz + 0.5) * 62
			local size = Vector3.new(rng:NextInteger(24, 34), rng:NextInteger(12, 15), rng:NextInteger(22, 30))
			-- Face the doorway toward the nearest road.
			local yaw = if math.abs(x) < math.abs(z) then (if x > 0 then 90 else -90) else (if z > 0 then 0 else 180)
			local cf = CFrame.new(origin + Vector3.new(x, 0, z)) * CFrame.Angles(0, math.rad(yaw), 0)
			building(m, cf, size, 3, place.Tier)
		end
	end
	-- A fountain-like plaza block in the middle for cover.
	cylinder(m, origin + Vector3.new(0, 2, 0), 4, 18, COLORS.Rock, Enum.Material.Concrete)
	addSpot(origin + Vector3.new(14, 1, 14), place.Tier)
	addSpot(origin + Vector3.new(-14, 1, -14), place.Tier)
end

local function buildPort(place: MapLayout.Place)
	local m = model(place.Name)
	local origin = place.Position
	local outward = Vector3.new(origin.X, 0, origin.Z).Unit
	local facing = CFrame.lookAt(origin, origin + outward)

	-- Two docks reaching out over the sea.
	for _, offset in { -40, 40 } do
		local dockCenter = facing * CFrame.new(offset, 0, -260)
		box(m, dockCenter, Vector3.new(18, 1, 220), COLORS.Wood, Enum.Material.WoodPlanks)
		addSpot((dockCenter * CFrame.new(0, 1, -90)).Position, place.Tier)
	end

	-- Shipping containers: open at one end, so you can loot inside.
	for i = 1, 10 do
		local cf = facing * CFrame.new(rng:NextNumber(-110, 110), 0, rng:NextNumber(-130, 40)) * randomYaw()
		local color = Color3.fromHSV(rng:NextNumber(), 0.6, 0.75)
		local c = model("Container", m)
		box(c, cf * CFrame.new(0, 0.25, 0), Vector3.new(10, 0.5, 24), color, Enum.Material.Metal)
		box(c, cf * CFrame.new(0, 10.25, 0), Vector3.new(10, 0.5, 24), color, Enum.Material.Metal)
		box(c, cf * CFrame.new(-4.75, 5.25, 0), Vector3.new(0.5, 10, 24), color, Enum.Material.Metal)
		box(c, cf * CFrame.new(4.75, 5.25, 0), Vector3.new(0.5, 10, 24), color, Enum.Material.Metal)
		box(c, cf * CFrame.new(0, 5.25, 11.75), Vector3.new(10, 10, 0.5), color, Enum.Material.Metal)
		addSpot((cf * CFrame.new(0, 1.5, 4)).Position, place.Tier)
	end

	-- Two warehouses.
	building(m, facing * CFrame.new(-70, 0, 90) * CFrame.Angles(0, math.rad(180), 0), Vector3.new(50, 18, 36), 5, place.Tier)
	building(m, facing * CFrame.new(70, 0, 90) * CFrame.Angles(0, math.rad(180), 0), Vector3.new(44, 18, 32), 4, place.Tier)
end

local function buildFarm(place: MapLayout.Place)
	local m = model(place.Name)
	local origin = place.Position

	-- Big red barn with a hay loft reached by stairs.
	local barnCf = CFrame.new(origin) * CFrame.Angles(0, math.rad(rng:NextInteger(0, 3) * 90), 0)
	building(m, barnCf, Vector3.new(44, 24, 34), 4, place.Tier, Color3.fromRGB(170, 60, 50))
	box(m, barnCf * CFrame.new(0, 11.5, 12), Vector3.new(40, 1, 8), COLORS.Wood, Enum.Material.WoodPlanks)
	stairs(m, barnCf * CFrame.new(-16, 0, -15), 5, 12)
	addSpot((barnCf * CFrame.new(5, 13, 12)).Position, place.Tier)
	addSpot((barnCf * CFrame.new(-8, 13, 12)).Position, place.Tier)

	-- Farmhouse.
	building(m, CFrame.new(origin + Vector3.new(80, 0, -40)) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(28, 13, 24), 3, place.Tier)

	-- Fields with hay bales for cover.
	for i = 1, 3 do
		local field = origin + Vector3.new(-90 + (i - 1) * 70, 0.15, 110)
		box(m, CFrame.new(field), Vector3.new(60, 0.3, 80), Color3.fromRGB(150, 110, 70), Enum.Material.Ground)
		for _ = 1, 4 do
			local bale = field + Vector3.new(rng:NextNumber(-25, 25), 2.5, rng:NextNumber(-35, 35))
			cylinder(m, bale, 6, 5, Color3.fromRGB(220, 190, 100), Enum.Material.Fabric)
		end
	end
	addSpot(origin + Vector3.new(-90, 1, 110), place.Tier)
	addSpot(origin + Vector3.new(50, 1, 110), place.Tier)
end

local function buildQuarry(place: MapLayout.Place)
	local m = model(place.Name)
	local origin = place.Position

	box(m, CFrame.new(origin + Vector3.new(0, 0.2, 0)), Vector3.new(180, 0.4, 180), Color3.fromRGB(150, 140, 120), Enum.Material.Pebble)

	-- A ring of cliffs with gaps to walk through.
	for i = 0, 15 do
		if i % 4 ~= 0 then
			local angle = i / 16 * math.pi * 2
			local radius = rng:NextNumber(95, 115)
			local height = rng:NextNumber(25, 55)
			local pos = origin + Vector3.new(math.cos(angle) * radius, height / 2, math.sin(angle) * radius)
			box(m, CFrame.new(pos) * CFrame.Angles(0, -angle, 0), Vector3.new(30, height, 40), COLORS.Rock, Enum.Material.Slate)
		end
	end

	-- Scaffolding platforms with stairs, and crates.
	for i = 1, 3 do
		local cf = CFrame.new(origin + Vector3.new(-50 + (i - 1) * 50, 0, rng:NextNumber(-30, 30))) * randomYaw()
		box(m, cf * CFrame.new(0, 10.5, 12), Vector3.new(16, 1, 16), COLORS.Wood, Enum.Material.WoodPlanks)
		stairs(m, cf * CFrame.new(0, 0, -16), 5, 11)
		addSpot((cf * CFrame.new(0, 12, 12)).Position, place.Tier)
	end
	for _ = 1, 8 do
		local pos = origin + Vector3.new(rng:NextNumber(-70, 70), 2.5, rng:NextNumber(-70, 70))
		box(m, CFrame.new(pos) * randomYaw(), Vector3.new(5, 5, 5), COLORS.Wood, Enum.Material.WoodPlanks)
		addSpot(pos + Vector3.new(0, 3.5, 0), place.Tier)
	end
	building(m, CFrame.new(origin + Vector3.new(0, 0, -60)), Vector3.new(26, 12, 20), 3, place.Tier)
end

local function buildTower(place: MapLayout.Place)
	local m = model(place.Name)
	local origin = place.Position
	local height = 120

	-- A tall truss tower: the legs are climbable truss parts.
	for _, corner in { Vector3.new(-6, 0, -6), Vector3.new(6, 0, -6), Vector3.new(-6, 0, 6), Vector3.new(6, 0, 6) } do
		local leg = Instance.new("TrussPart")
		leg.Anchored = true
		leg.Size = Vector3.new(2, height, 2)
		leg.CFrame = CFrame.new(origin + corner + Vector3.new(0, height / 2, 0))
		leg.Color = Color3.fromRGB(200, 60, 60)
		leg.Parent = m
	end
	box(m, CFrame.new(origin + Vector3.new(0, height + 0.5, 0)), Vector3.new(20, 1, 20), Color3.fromRGB(100, 100, 100), Enum.Material.DiamondPlate)
	-- The ladder sits just outside the platform so you can climb up and step onto it.
	local ladder = Instance.new("TrussPart")
	ladder.Anchored = true
	ladder.Size = Vector3.new(2, height + 4, 2)
	ladder.CFrame = CFrame.new(origin + Vector3.new(11, (height + 4) / 2, 0))
	ladder.Color = Color3.fromRGB(230, 230, 230)
	ladder.Parent = m
	addSpot(origin + Vector3.new(3, height + 1.5, 3), place.Tier)
	addSpot(origin + Vector3.new(-3, height + 1.5, -3), place.Tier)

	building(m, CFrame.new(origin + Vector3.new(30, 0, 20)) * CFrame.Angles(0, math.rad(180), 0), Vector3.new(20, 11, 16), 2, place.Tier)
	building(m, CFrame.new(origin + Vector3.new(-35, 0, -15)) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(16, 10, 14), 2, place.Tier)
	for _ = 1, 6 do
		rock(m, origin + Vector3.new(rng:NextNumber(-80, 80), 0, rng:NextNumber(-80, 80)), rng:NextNumber(5, 10))
	end
end

local function buildMall(place: MapLayout.Place)
	local m = model(place.Name)
	local origin = place.Position
	local cf = CFrame.new(origin) * CFrame.Angles(0, math.rad(180), 0)

	-- One big two-floor building with stairs inside.
	building(m, cf, Vector3.new(90, 26, 70), 10, place.Tier, Color3.fromRGB(235, 225, 210))
	box(m, cf * CFrame.new(0, 12.5, 18), Vector3.new(88, 1, 34), COLORS.Floor)
	stairs(m, cf * CFrame.new(-36, 0, -24), 8, 13)
	for i = 1, 6 do
		addSpot((cf * CFrame.new(-35 + i * 11, 14.5, 18 + rng:NextNumber(-10, 10))).Position, place.Tier)
	end
	-- Pillars and shelves for cover.
	for x = -30, 30, 20 do
		box(m, cf * CFrame.new(x, 6.5, -10), Vector3.new(3, 12, 3), Color3.fromRGB(200, 200, 200), Enum.Material.Concrete)
	end

	-- Parking lot with a few car-sized blocks.
	box(m, cf * CFrame.new(0, 0.1, -80), Vector3.new(110, 0.2, 70), COLORS.Road)
	for _ = 1, 8 do
		local car = cf * CFrame.new(rng:NextNumber(-45, 45), 2.5, rng:NextNumber(-105, -55)) * randomYaw()
		box(m, car, Vector3.new(7, 5, 14), Color3.fromHSV(rng:NextNumber(), 0.5, 0.8), Enum.Material.Metal)
	end
	addSpot((cf * CFrame.new(0, 1, -80)).Position, place.Tier)
end

local function buildCamp(place: MapLayout.Place)
	local m = model(place.Name)
	local origin = place.Position

	for _ = 1, 45 do
		local angle = rng:NextNumber(0, math.pi * 2)
		local dist = rng:NextNumber(40, 140)
		tree(m, origin + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist), rng:NextNumber(1, 1.6))
	end

	-- Tents (two sloped boards each) around a campfire.
	for i = 1, 5 do
		local angle = i / 5 * math.pi * 2
		local pos = origin + Vector3.new(math.cos(angle) * 22, 0, math.sin(angle) * 22)
		local cf = CFrame.lookAt(pos, origin)
		local color = Color3.fromHSV(rng:NextNumber(), 0.5, 0.8)
		box(m, cf * CFrame.new(-2.5, 3, 0) * CFrame.Angles(0, 0, math.rad(-50)), Vector3.new(7, 0.4, 10), color, Enum.Material.Fabric)
		box(m, cf * CFrame.new(2.5, 3, 0) * CFrame.Angles(0, 0, math.rad(50)), Vector3.new(7, 0.4, 10), color, Enum.Material.Fabric)
		addSpot(pos + Vector3.new(0, 1, 0), place.Tier)
	end
	cylinder(m, origin + Vector3.new(0, 0.5, 0), 1, 6, Color3.fromRGB(80, 60, 50), Enum.Material.Slate)
	building(m, CFrame.new(origin + Vector3.new(0, 0, -60)), Vector3.new(22, 11, 18), 3, place.Tier, COLORS.Wood)
end

local BUILDERS: { [string]: (MapLayout.Place) -> () } = {
	Town = buildTown,
	Port = buildPort,
	Farm = buildFarm,
	Quarry = buildQuarry,
	Tower = buildTower,
	Mall = buildMall,
	Camp = buildCamp,
}

---------------------------------------------------------------------------
-- Island, sea, open fields and the warm-up island
---------------------------------------------------------------------------

local function farFromPlaces(position: Vector3, minDistance: number): boolean
	for _, place in MapLayout.Places do
		local flat = Vector3.new(position.X - place.Position.X, 0, position.Z - place.Position.Z)
		if flat.Magnitude < minDistance then
			return false
		end
	end
	return true
end

local function randomIslandPoint(edgeMargin: number): Vector3
	local angle = rng:NextNumber(0, math.pi * 2)
	local dist = math.sqrt(rng:NextNumber()) * (MapLayout.Radius - edgeMargin)
	return MapLayout.Center + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
end

local function buildGround()
	local radius = MapLayout.Radius
	local ground = model("Ground")

	-- Island top surface is at Y = 0.
	cylinder(ground, MapLayout.Center + Vector3.new(0, -10, 0), 20, radius * 2, COLORS.Grass, Enum.Material.Grass).Name = "Island"
	cylinder(ground, MapLayout.Center + Vector3.new(0, -10.6, 0), 20, radius * 2 + 80, COLORS.Sand, Enum.Material.Sand).Name = "Beach"

	-- The sea is solid in this prototype so anyone who walks off the edge can walk back.
	local tile = 2048
	for x = -1, 1 do
		for z = -1, 1 do
			local sea = box(
				ground,
				CFrame.new(MapLayout.Center + Vector3.new(x * tile, MapLayout.SeaLevel - 1, z * tile)),
				Vector3.new(tile, 2, tile),
				COLORS.Sea,
				Enum.Material.SmoothPlastic
			)
			sea.Name = "Sea"
			sea.Transparency = 0.15
		end
	end

	-- Gentle hills.
	local hills = 0
	while hills < 10 do
		local pos = randomIslandPoint(200)
		if farFromPlaces(pos, 220) then
			local diameter = rng:NextNumber(180, 320)
			local top = rng:NextNumber(14, 30)
			ball(ground, pos + Vector3.new(0, top - diameter / 2, 0), diameter, COLORS.Grass, Enum.Material.Grass).Name = "Hill"
			hills += 1
		end
	end
end

local function buildWilds()
	local wilds = model("Wilds")
	local trees, rocks, sheds = 0, 0, 0
	while trees < 140 do
		local pos = randomIslandPoint(30)
		if farFromPlaces(pos, 150) then
			tree(wilds, pos, rng:NextNumber(0.9, 1.5))
			trees += 1
		end
	end
	while rocks < 90 do
		local pos = randomIslandPoint(20)
		if farFromPlaces(pos, 130) then
			rock(wilds, pos, rng:NextNumber(4, 12))
			rocks += 1
		end
	end
	-- Small sheds in the open with a little loot, so crossing fields is worth it.
	while sheds < 18 do
		local pos = randomIslandPoint(80)
		if farFromPlaces(pos, 180) then
			building(wilds, CFrame.new(pos) * randomYaw(), Vector3.new(12, 10, 12), 1, "low", COLORS.Wood)
			sheds += 1
		end
	end
end

local function buildLobby()
	local lobby = model("WarmupIsland")
	local top = MapLayout.LobbyPosition
	local size = 140

	local floor = box(lobby, CFrame.new(top - Vector3.new(0, 2, 0)), Vector3.new(size, 4, size), COLORS.Grass, Enum.Material.Grass)
	floor.Name = "Floor"

	-- Invisible walls so nobody falls off while waiting.
	for _, dir in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		local wall = box(lobby, CFrame.new(top + dir * (size / 2) + Vector3.new(0, 20, 0)), Vector3.new(
			if dir.X ~= 0 then 2 else size,
			40,
			if dir.Z ~= 0 then 2 else size
		), Color3.new(1, 1, 1))
		wall.Transparency = 1
		wall.Name = "Wall"
	end
	box(lobby, CFrame.new(top + Vector3.new(0, 60, 0)), Vector3.new(size, 2, size), Color3.new(1, 1, 1)).Transparency = 1

	for _ = 1, 8 do
		rock(lobby, top + Vector3.new(rng:NextNumber(-55, 55), 0, rng:NextNumber(-55, 55)), rng:NextNumber(3, 6))
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "WarmupSpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0 -- no force field
	spawn.Size = Vector3.new(16, 1, 16)
	spawn.CFrame = CFrame.new(top + Vector3.new(0, 0.5, 0))
	spawn.Color = Color3.fromRGB(255, 200, 60)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = lobby
end

local function labelPlaces()
	local labels = model("PlaceLabels")
	for _, place in MapLayout.Places do
		local anchor = box(labels, CFrame.new(place.Position + Vector3.new(0, 70, 0)), Vector3.new(1, 1, 1), Color3.new(1, 1, 1))
		anchor.Transparency = 1
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.CanTouch = false
		anchor.Name = place.Name

		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromOffset(300, 50)
		gui.MaxDistance = 2500
		gui.LightInfluence = 0
		gui.Parent = anchor
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Text = place.Name
		text.TextScaled = true
		text.Font = Enum.Font.GothamBlack
		text.TextColor3 = Color3.new(1, 1, 1)
		text.TextStrokeTransparency = 0.3
		text.Parent = gui
	end
end

-- Removes the default Baseplate and SpawnLocation from a fresh Studio template,
-- since the game builds its own ground and spawn.
local function removeTemplateParts()
	for _, name in { "Baseplate", "SpawnLocation" } do
		local thing = workspace:FindFirstChild(name)
		if thing and thing:IsA("BasePart") then
			thing:Destroy()
			print(`[RUSH] Removed the template {name}; the match builds its own map.`)
		end
	end
end

---------------------------------------------------------------------------

function MapBuilder.build(): { LootSpot }
	removeTemplateParts()

	local old = workspace:FindFirstChild("RushMap")
	if old then
		old:Destroy()
	end
	mapFolder = Instance.new("Folder")
	mapFolder.Name = "RushMap"
	mapFolder.Parent = workspace
	spots = {}

	buildGround()
	for _, place in MapLayout.Places do
		local builder = BUILDERS[place.Kind]
		if builder then
			builder(place)
		end
	end
	buildWilds()
	buildLobby()
	labelPlaces()

	print(`[RUSH] Map built with {#spots} loot spots.`)
	return spots
end

return MapBuilder
