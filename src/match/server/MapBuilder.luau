--!strict
-- Builds the RUSH island from code when the match server starts.
--
-- The island is Roblox Terrain (hills, beaches, water, roads) with 14 named places and
-- thousands of trees, bushes, rocks, cabins and props between them. Because it is built
-- from code you don't need to save anything in Studio, and no Creator Store assets are used.
--
-- The work is split into smaller files in the Map folder:
--   Map/IslandTerrain  the ground shape, water and roads
--   Map/Kit            parts, buildings, trees and props
--   Map/Places         one builder per named place (Old Town, Harbor, Fort Rook, ...)
--   Map/Wilds          forests and everything between places
--
-- It returns the list of loot spots (where floor loot can appear).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local MapLayout = require(ReplicatedStorage.Shared.MapLayout)
local Kit = require(script.Parent.Map.Kit)
local IslandTerrain = require(script.Parent.Map.IslandTerrain)
local Doors = require(script.Parent.Doors)
local GunLockers = require(script.Parent.GunLockers)
local Places = require(script.Parent.Map.Places)
local Wilds = require(script.Parent.Map.Wilds)
local Roads = require(script.Parent.Map.Roads)

local MapBuilder = {}

export type LootSpot = Kit.LootSpot

local mapFolder: Folder

-- Samples the island into a small grid of letters for the players' map screen.
local SHADED = { d = true, e = true, f = true, k = true, j = true, c = true }

local function publishMapData()
	local n = MapLayout.MapGridSize
	local half = MapLayout.MapHalfWidth
	local step = 2 * half / n
	-- Map details drawn as crisp shapes on top of the picture: every building's outline
	-- and every road (MapView.client draws them). Set before MapData, which the client watches.
	local buildings = {}
	local seen: { [string]: boolean } = {}
	for _, f in Kit.footprints do
		local p = f.CFrame.Position
		local size = math.max(f.Size.X, f.Size.Z)
		local key = `{math.round(p.X / 2)},{math.round(p.Z / 2)}`
		if size >= 8 and size <= 160 and math.abs(p.X - MapLayout.Center.X) < half and math.abs(p.Z - MapLayout.Center.Z) < half and not seen[key] then
			seen[key] = true
			local _, yaw = f.CFrame:ToOrientation()
			table.insert(buildings, { math.round(p.X), math.round(p.Z), math.round(f.Size.X), math.round(f.Size.Z), math.round(math.deg(yaw)) })
		end
	end
	local roads = {}
	for _, s in IslandTerrain.roadSegments() do
		table.insert(roads, { math.round(s.AX), math.round(s.AZ), math.round(s.BX), math.round(s.BZ) })
	end
	local detail = ReplicatedStorage:FindFirstChild("MapDetail") :: StringValue?
	if not detail then
		local created = Instance.new("StringValue")
		created.Name = "MapDetail"
		created.Parent = ReplicatedStorage
		detail = created
	end
	(detail :: StringValue).Value = HttpService:JSONEncode({ b = buildings, r = roads, w = IslandTerrain.RoadHalfWidth * 2 })

	local rows = table.create(n)
	for row = 1, n do
		local z = MapLayout.Center.Z - half + (row - 0.5) * step
		local cells = table.create(n)
		for col = 1, n do
			local x = MapLayout.Center.X - half + (col - 0.5) * step
			local cell = IslandTerrain.mapCell(x, z)
			-- Roads are drawn as lines on top, so the cells under them show the ground.
			if cell == "g" then
				cell = "d"
			end
			-- Darker green where the woods are thick.
			if cell == "d" and Wilds.forestDensity(x, z) > 0.12 then
				cell = "k"
			end
			-- Hill shading: slopes facing away from the light (north-west) are drawn darker
			-- (upper-case letter), so hills and valleys show on the map.
			if SHADED[cell] then
				local fall = IslandTerrain.height(x + step, z + step) - IslandTerrain.height(x - step, z - step)
				if fall < -step * 0.22 then
					cell = string.upper(cell)
				end
			end
			cells[col] = cell
		end
		rows[row] = table.concat(cells)
		if row % 15 == 0 then
			task.wait()
		end
	end
	local value = ReplicatedStorage:FindFirstChild("MapData") :: StringValue?
	if not value then
		local created = Instance.new("StringValue")
		created.Name = "MapData"
		created.Parent = ReplicatedStorage
		value = created
	end
	(value :: StringValue).Value = table.concat(rows)
end

-- Soft daylight with a little haze, so far-off hills fade into the distance.
-- Kept natural rather than bright and saturated.
local function setLighting()
	-- Early afternoon sun, slightly warm, with soft shadows.
	Lighting.ClockTime = 13.8
	Lighting.GeographicLatitude = 41
	Lighting.Brightness = 3
	Lighting.Ambient = Color3.fromRGB(58, 60, 66)
	Lighting.OutdoorAmbient = Color3.fromRGB(128, 130, 138)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 244, 225)
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 0.6
	Lighting.ShadowSoftness = 0.25
	Lighting.GlobalShadows = true

	local function ensure(className: string, name: string): Instance
		local existing = Lighting:FindFirstChild(name)
		if existing and existing.ClassName == className then
			return existing
		end
		local inst = Instance.new(className)
		inst.Name = name
		inst.Parent = Lighting
		return inst
	end

	local atmosphere = ensure("Atmosphere", "RushAtmosphere") :: Atmosphere
	-- Light blue-white haze: near things are crisp, distant hills and trees fade out.
	atmosphere.Density = 0.3
	atmosphere.Offset = 0.25
	atmosphere.Color = Color3.fromRGB(205, 215, 228)
	atmosphere.Decay = Color3.fromRGB(120, 135, 155)
	atmosphere.Glare = 0.45
	atmosphere.Haze = 1.9

	-- Real sky: Roblox's built-in sky plus big soft clouds.
	ensure("Sky", "RushSky")
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = 0.62
	clouds.Density = 0.55
	clouds.Color = Color3.fromRGB(245, 245, 248)
	clouds.Parent = workspace.Terrain

	local grade = ensure("ColorCorrectionEffect", "RushGrade") :: ColorCorrectionEffect
	grade.Saturation = 0.02
	grade.Contrast = 0.1
	grade.Brightness = 0.01
	grade.TintColor = Color3.fromRGB(255, 251, 244)

	local bloom = ensure("BloomEffect", "RushBloom") :: BloomEffect
	bloom.Intensity = 0.35
	bloom.Size = 24
	bloom.Threshold = 1.4

	local rays = ensure("SunRaysEffect", "RushSunRays") :: SunRaysEffect
	rays.Intensity = 0.06
	rays.Spread = 0.6

	-- A very gentle blur far away only, for depth (never blurs anything you can shoot).
	local depth = ensure("DepthOfFieldEffect", "RushDepth") :: DepthOfFieldEffect
	depth.FarIntensity = 0.12
	depth.FocusDistance = 400
	depth.InFocusRadius = 300
	depth.NearIntensity = 0
end

---------------------------------------------------------------------------
-- Warm-up island and place labels
---------------------------------------------------------------------------

-- The warm-up island: a small floating island where everyone waits before the drop.
-- Made of terrain (grass on top, rock hanging underneath) with a few things to look at.
local function buildLobby()
	local lobby = Kit.model("WarmupIsland", mapFolder)
	local top = MapLayout.LobbyPosition
	-- Bigger and busier than it used to be (FREDO: players spend a lot of time here).
	local radius = 120
	local terrain = workspace.Terrain
	local rng = Random.new(42)
	local STONE = Color3.fromRGB(150, 145, 136)
	local WOOD = Color3.fromRGB(120, 90, 64)
	local DARK_WOOD = Color3.fromRGB(78, 60, 44)
	local function at(x: number, z: number, yaw: number?): CFrame
		return CFrame.new(top + Vector3.new(x, 0, z)) * CFrame.Angles(0, math.rad(yaw or 0), 0)
	end

	-- Island body: a grassy disc on a cone of rock (the original floating look).
	terrain:FillCylinder(CFrame.new(top - Vector3.new(0, 3, 0)), 6, radius, Enum.Material.Grass)
	terrain:FillCylinder(CFrame.new(top - Vector3.new(0, 7, 0)), 4, radius - 2, Enum.Material.Ground)
	for i = 1, 8 do
		local r = radius * (1 - i / 9)
		terrain:FillBall(top - Vector3.new(0, 6 + i * 9, 0), r, Enum.Material.Rock)
	end
	for _ = 1, 18 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(14, radius - 20)
		terrain:FillBall(top + Vector3.new(math.cos(a) * d, -16 - rng:NextNumber(0, 24), math.sin(a) * d), rng:NextNumber(10, 22), Enum.Material.Slate)
	end
	-- Clear anything that bulged above the surface, then lay the grass and earth again.
	-- The grass sits half a stud under the plaza and paths so it doesn't swallow them.
	terrain:FillCylinder(CFrame.new(top + Vector3.new(0, 39.5, 0)), 80, radius + 30, Enum.Material.Air)
	terrain:FillCylinder(CFrame.new(top - Vector3.new(0, 3.5, 0)), 6, radius, Enum.Material.Grass)
	terrain:FillCylinder(CFrame.new(top - Vector3.new(0, 8.5, 0)), 4, radius - 2, Enum.Material.Ground)
	-- Patches of flowers-and-earth so the grass isn't one flat colour.
	for _ = 1, 10 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(30, radius - 20)
		terrain:FillCylinder(CFrame.new(top + Vector3.new(math.cos(a) * d, -3.5, math.sin(a) * d)), 6, rng:NextNumber(5, 10), Enum.Material.LeafyGrass)
	end
	-- An invisible solid floor just under the grass, so nobody can ever drop through the island.
	local floor = Kit.cylinder(lobby, CFrame.new(top - Vector3.new(0, 2, 0)), 3, (radius - 2) * 2, Color3.new(1, 1, 1))
	floor.Transparency = 1
	floor.Name = "SafetyFloor"

	-- A ring of invisible walls (and a ceiling) so nobody falls off while waiting.
	local segments = 48
	for i = 0, segments - 1 do
		local a = i / segments * math.pi * 2
		local cf = CFrame.new(top + Vector3.new(math.cos(a) * (radius - 4), 20, math.sin(a) * (radius - 4))) * CFrame.Angles(0, -a, 0)
		local wall = Kit.box(lobby, cf, Vector3.new(2, 44, radius * 2 * math.pi / segments + 2), Color3.new(1, 1, 1))
		wall.Transparency = 1
		wall.Name = "Wall"
	end
	Kit.box(lobby, CFrame.new(top + Vector3.new(0, 60, 0)), Vector3.new(radius * 2, 2, radius * 2), Color3.new(1, 1, 1)).Transparency = 1

	-- A low stone wall just inside the edge, so the edge looks finished, with flags.
	for i = 0, 63 do
		local a = i / 64 * math.pi * 2
		local cf = CFrame.new(top + Vector3.new(math.cos(a) * (radius - 6), 0.9, math.sin(a) * (radius - 6))) * CFrame.Angles(0, -a, 0)
		Kit.box(lobby, cf, Vector3.new(1.6, 1.8, radius * 2 * math.pi / 64 + 0.2), Color3.fromRGB(140, 136, 128), Enum.Material.Cobblestone)
	end
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2 + 0.15
		local cf = CFrame.new(top + Vector3.new(math.cos(a) * (radius - 9), 0, math.sin(a) * (radius - 9)))
		Kit.cylinder(lobby, cf * CFrame.new(0, 7, 0), 14, 0.4, Color3.fromRGB(200, 200, 196), Enum.Material.Metal)
		Kit.ghost(Kit.box(lobby, cf * CFrame.new(0, 12.5, -2), Vector3.new(0.1, 3, 4), Color3.fromRGB(160, 60, 50), Enum.Material.Fabric))
	end

	-- Cobbled plaza in the middle with the spawn pad and a fountain ring; four paths out.
	Kit.cylinder(lobby, CFrame.new(top + Vector3.new(0, -0.6, 0)), 1.8, 52, STONE, Enum.Material.Cobblestone)
	Kit.addFootprint(CFrame.new(top), Vector3.new(54, 0, 54))
	for i = 0, 3 do
		local a = i * math.pi / 2 + math.pi / 4
		local cf = CFrame.new(top) * CFrame.Angles(0, a, 0) * CFrame.new(0, -0.6, -62)
		Kit.box(lobby, cf, Vector3.new(7, 1.68, 76), STONE, Enum.Material.Cobblestone)
		-- In short pieces, so only the path loses its grass (not a big square around it).
		for k = -4, 4 do
			Kit.addFootprint(cf * CFrame.new(0, 0, k * 8.5), Vector3.new(2, 0, 2))
		end
		-- Lamps along each path.
		for _, z in { -18, 18 } do
			Kit.lamp(lobby, CFrame.new(top) * CFrame.Angles(0, a, 0) * CFrame.new(5.5, 0.3, -62 + z))
		end
	end
	for i = 0, 3 do
		local cf = CFrame.new(top) * CFrame.Angles(0, i * math.pi / 2, 0)
		Kit.bench(lobby, cf * CFrame.new(0, 0.3, -30))
		Kit.bush(lobby, (cf * CFrame.new(-10, 0, -33)).Position, 0.9)
		Kit.bush(lobby, (cf * CFrame.new(10, 0, -33)).Position, 0.8)
	end

	-- NORTH: a practice range. Firing line with a roof, lanes, and targets down range.
	do
		local range = at(0, -62)
		Kit.box(lobby, range * CFrame.new(0, -0.55, 0), Vector3.new(46, 1.7, 10), Color3.fromRGB(120, 116, 110), Enum.Material.Concrete)
		Kit.addFootprint(range, Vector3.new(46, 0, 10))
		for _, x in { -22, 22 } do
			for _, z in { -4, 4 } do
				Kit.box(lobby, range * CFrame.new(x, 4.5, z), Vector3.new(0.8, 9, 0.8), DARK_WOOD, Enum.Material.Wood)
			end
		end
		Kit.box(lobby, range * CFrame.new(0, 9.3, 0), Vector3.new(48, 0.6, 11), Color3.fromRGB(96, 70, 54), Enum.Material.WoodPlanks)
		-- Counter along the firing line.
		Kit.box(lobby, range * CFrame.new(0, 1.8, -4.6), Vector3.new(44, 0.4, 1.6), WOOD, Enum.Material.WoodPlanks)
		for lane = -2, 2 do
			local x = lane * 8.5
			if lane < 2 then
				Kit.ghost(Kit.box(lobby, range * CFrame.new(x + 4.25, 1.1, -5.4), Vector3.new(0.3, 2.2, 0.3), DARK_WOOD, Enum.Material.Wood))
			end
			-- Target board: a post and rings.
			local target = range * CFrame.new(x, 0, -34 - (lane % 2) * 6)
			Kit.box(lobby, target * CFrame.new(0, 2.5, 0), Vector3.new(0.5, 5, 0.5), DARK_WOOD, Enum.Material.Wood)
			local board = Kit.box(lobby, target * CFrame.new(0, 5.5, 0), Vector3.new(4.4, 4.4, 0.3), Color3.fromRGB(225, 218, 200), Enum.Material.Wood)
			local ringSizes = { 3.4, 2.2, 1.0 }
			local ringColors = { Color3.fromRGB(170, 60, 50), Color3.fromRGB(225, 218, 200), Color3.fromRGB(170, 60, 50) }
			for k = 1, 3 do
				Kit.ghost(Kit.cylinder(lobby, board.CFrame * CFrame.new(0, 0, 0.17 + k * 0.01) * CFrame.Angles(math.rad(90), 0, 0), 0.05, ringSizes[k], ringColors[k], Enum.Material.SmoothPlastic))
			end
		end
		-- Sandbags at the far end.
		for x = -20, 20, 4 do
			Kit.box(lobby, range * CFrame.new(x, 1, -46), Vector3.new(3.8, 2, 2), Color3.fromRGB(160, 145, 110), Enum.Material.Fabric)
			Kit.box(lobby, range * CFrame.new(x + 2, 3, -46), Vector3.new(3.8, 2, 2), Color3.fromRGB(150, 136, 104), Enum.Material.Fabric)
		end
		Kit.sign(lobby, range * CFrame.new(0, 11.4, 5.4) * CFrame.Angles(0, math.pi, 0), Vector3.new(16, 3, 0.3), "PRACTICE RANGE", Color3.fromRGB(50, 52, 56), Color3.fromRGB(235, 225, 200))
	end

	-- EAST: an obstacle course of crates, ramps, a log beam and a climbing tower.
	do
		local base = at(66, 0, -90)
		local heights = { 1, 2, 3, 4, 3 }
		for i, h in heights do
			for y = 1, h do
				Kit.crate(lobby, base * CFrame.new(-24 + i * 7, (y - 1) * 4.55, -10), 4.5)
			end
		end
		for i = 0, 2 do
			Kit.wedge(lobby, base * CFrame.new(-18 + i * 14, 1.5, 8) * CFrame.Angles(0, math.pi, 0), Vector3.new(6, 3 + i * 2, 10), WOOD, Enum.Material.WoodPlanks)
		end
		Kit.fallenLog(lobby, base * CFrame.new(20, 1.2, 4) * CFrame.Angles(0, math.rad(90), 0), 20)
		for _, p in { Vector3.new(-26, 0, 18), Vector3.new(-20, 0, 20), Vector3.new(-23, 2.6, 19) } do
			Kit.hayBale(lobby, base * CFrame.new(p))
		end
		-- Climbing tower with a truss ladder and a lookout deck (no loot: it's the warm-up).
		local tower = base * CFrame.new(30, 0, -16)
		for _, x in { -4, 4 } do
			for _, z in { -4, 4 } do
				Kit.box(lobby, tower * CFrame.new(x, 8, z), Vector3.new(1, 16, 1), DARK_WOOD, Enum.Material.Wood)
			end
		end
		Kit.box(lobby, tower * CFrame.new(0, 16.5, 0), Vector3.new(11, 1, 11), WOOD, Enum.Material.WoodPlanks)
		for _, s in { -1, 1 } do
			Kit.box(lobby, tower * CFrame.new(s * 5.25, 18.5, 0), Vector3.new(0.5, 3, 11), WOOD, Enum.Material.WoodPlanks)
		end
		Kit.box(lobby, tower * CFrame.new(0, 18.5, 5.25), Vector3.new(11, 3, 0.5), WOOD, Enum.Material.WoodPlanks)
		local ladder = Instance.new("TrussPart")
		ladder.Anchored = true
		ladder.Size = Vector3.new(2, 20, 2)
		ladder.CFrame = tower * CFrame.new(0, 10, -6.5)
		ladder.Color = DARK_WOOD
		ladder.Parent = lobby
	end

	-- WEST: a little village square: two cottages, market stalls, a well, picnic tables.
	do
		local square = at(-68, 0, 90)
		Kit.building(lobby, square * CFrame.new(-16, 0, 20) * CFrame.Angles(0, math.pi, 0), {
			Size = Vector3.new(18, 11, 14), Loot = 0, Tier = "low", Color = Color3.fromRGB(196, 186, 166), Roof = "Gable",
		})
		Kit.building(lobby, square * CFrame.new(18, 0, 22) * CFrame.Angles(0, math.pi, 0), {
			Size = Vector3.new(14, 10, 12), Loot = 0, Tier = "low", Color = Color3.fromRGB(125, 95, 70), Roof = "Gable",
		})
		local awnings = { Color3.fromRGB(150, 60, 52), Color3.fromRGB(60, 96, 120), Color3.fromRGB(176, 150, 80) }
		for i = 0, 2 do
			local stall = square * CFrame.new(-14 + i * 14, 0, -14)
			Kit.box(lobby, stall * CFrame.new(0, 1.6, 0), Vector3.new(8, 3.2, 3), WOOD, Enum.Material.WoodPlanks)
			for _, x in { -3.8, 3.8 } do
				Kit.box(lobby, stall * CFrame.new(x, 3.5, 1.2), Vector3.new(0.4, 7, 0.4), DARK_WOOD, Enum.Material.Wood)
			end
			Kit.ghost(Kit.box(lobby, stall * CFrame.new(0, 7, 0.4) * CFrame.Angles(math.rad(-14), 0, 0), Vector3.new(9, 0.2, 4.6), awnings[i + 1], Enum.Material.Fabric))
			for k = -1, 1 do
				Kit.ghost(Kit.box(lobby, stall * CFrame.new(k * 2.4, 3.6, 0), Vector3.new(1.4, 0.9, 1.4), Color3.fromHSV(rng:NextNumber(0, 0.15), 0.5, 0.7), Enum.Material.SmoothPlastic))
			end
		end
		-- Well.
		local well = square * CFrame.new(0, 0, 4)
		Kit.cylinder(lobby, well * CFrame.new(0, 1.4, 0), 2.8, 7, Color3.fromRGB(130, 126, 118), Enum.Material.Cobblestone)
		Kit.ghost(Kit.cylinder(lobby, well * CFrame.new(0, 2.6, 0), 0.4, 5.6, Color3.fromRGB(50, 80, 92), Enum.Material.Glass)).Transparency = 0.2
		for _, x in { -3, 3 } do
			Kit.box(lobby, well * CFrame.new(x, 4, 0), Vector3.new(0.5, 5, 0.5), DARK_WOOD, Enum.Material.Wood)
		end
		Kit.ghost(Kit.wedge(lobby, well * CFrame.new(0, 7.2, 0), Vector3.new(7, 1.6, 4), Color3.fromRGB(110, 60, 48), Enum.Material.WoodPlanks))
		-- Picnic tables.
		for _, p in { Vector3.new(-26, 0, -2), Vector3.new(26, 0, -2) } do
			local t = square * CFrame.new(p)
			Kit.box(lobby, t * CFrame.new(0, 2.6, 0), Vector3.new(6, 0.3, 3), WOOD, Enum.Material.WoodPlanks)
			for _, z in { -2.4, 2.4 } do
				Kit.box(lobby, t * CFrame.new(0, 1.5, z), Vector3.new(6, 0.3, 1), WOOD, Enum.Material.WoodPlanks)
			end
			for _, x in { -2.4, 2.4 } do
				Kit.box(lobby, t * CFrame.new(x, 1.2, 0), Vector3.new(0.4, 2.4, 5.6), DARK_WOOD, Enum.Material.Wood)
			end
		end
		Kit.planter(lobby, square * CFrame.new(-30, 0, 14) * CFrame.Angles(0, math.rad(90), 0), 10, 3)
		Kit.planter(lobby, square * CFrame.new(32, 0, 14) * CFrame.Angles(0, math.rad(90), 0), 10, 3)
	end

	-- SOUTH: the big RUSH sign, a campfire circle with log seats and a few tents.
	do
		local signCf = at(0, 96, 180)
		for _, x in { -11, 11 } do
			Kit.box(lobby, signCf * CFrame.new(x, 6, 0), Vector3.new(1, 12, 1), Color3.fromRGB(90, 70, 52), Enum.Material.Wood)
		end
		local board = Kit.box(lobby, signCf * CFrame.new(0, 10, 0), Vector3.new(24, 6, 0.6), Color3.fromRGB(40, 42, 46), Enum.Material.WoodPlanks)
		local surface = Instance.new("SurfaceGui")
		surface.Face = Enum.NormalId.Front
		surface.PixelsPerStud = 40
		surface.LightInfluence = 0.3
		surface.Parent = board
		local title = Instance.new("TextLabel")
		title.Size = UDim2.fromScale(1, 1)
		title.BackgroundTransparency = 1
		title.Text = "RUSH"
		title.Font = Enum.Font.GothamBlack
		title.TextScaled = true
		title.TextColor3 = Color3.fromRGB(235, 225, 200)
		title.Parent = surface

		local fire = at(62, 70)
		Kit.cylinder(lobby, fire * CFrame.new(0, 0.3, 0), 0.6, 6, Color3.fromRGB(90, 86, 80), Enum.Material.Cobblestone)
		for k = 0, 4 do
			Kit.ghost(Kit.log(lobby, fire * CFrame.Angles(0, k * math.pi * 2 / 5, 0) * CFrame.new(0, 1, 0) * CFrame.Angles(math.rad(35), 0, 0), 0.4, 3.2, DARK_WOOD, Enum.Material.Wood))
		end
		local flame = Kit.ghost(Kit.ball(lobby, (fire * CFrame.new(0, 1.6, 0)).Position, 1.6, Color3.fromRGB(255, 150, 60), Enum.Material.Neon))
		flame.Transparency = 0.3
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 160, 80)
		light.Range = 16
		light.Brightness = 1.4
		light.Shadows = false
		light.Parent = flame
		for k = 0, 3 do
			Kit.fallenLog(lobby, fire * CFrame.Angles(0, k * math.pi / 2 + 0.4, 0) * CFrame.new(0, 0.6, -7) * CFrame.Angles(0, math.rad(90), 0), 6)
		end
		for k = 0, 2 do
			local tent = fire * CFrame.Angles(0, math.rad(200 + k * 50), 0) * CFrame.new(0, 0, -18)
			Kit.wedge(lobby, tent * CFrame.new(0, 2.2, -1.6), Vector3.new(6, 4.4, 3.2), Color3.fromHSV(0.25 + k * 0.08, 0.35, 0.45), Enum.Material.Fabric)
			Kit.wedge(lobby, tent * CFrame.new(0, 2.2, 1.6) * CFrame.Angles(0, math.pi, 0), Vector3.new(6, 4.4, 3.2), Color3.fromHSV(0.25 + k * 0.08, 0.35, 0.42), Enum.Material.Fabric)
		end
	end

	-- Trees all round the outer ring, with bushes and rocks between them.
	local kinds = { "oak", "pine", "birch", "oak" }
	for i = 0, 27 do
		local a = i / 28 * math.pi * 2 + rng:NextNumber(-0.05, 0.05)
		local d = rng:NextNumber(84, radius - 14)
		local p = top + Vector3.new(math.cos(a) * d, -0.5, math.sin(a) * d)
		local kind = kinds[i % #kinds + 1]
		if kind == "oak" then
			Kit.oak(lobby, p, rng:NextNumber(0.8, 1.15))
		elseif kind == "pine" then
			Kit.pine(lobby, p, rng:NextNumber(0.8, 1.1))
		else
			Kit.birch(lobby, p, rng:NextNumber(0.8, 1.1))
		end
	end
	for _ = 1, 22 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(76, radius - 12)
		local p = top + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
		if rng:NextNumber() < 0.6 then
			Kit.bush(lobby, p, rng:NextNumber(0.7, 1.1))
		else
			Kit.rock(lobby, p, rng:NextNumber(2, 4))
		end
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "WarmupSpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0 -- no force field
	spawn.Size = Vector3.new(16, 1, 16)
	spawn.CFrame = CFrame.new(top + Vector3.new(0, 0.5, 0))
	spawn.Color = Color3.fromRGB(170, 150, 100)
	spawn.Material = Enum.Material.Slate
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = lobby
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

-- Smoother loading (FREDO saw the map "loading in and out"): with instance streaming, Roblox
-- sends the world to each player in pieces around them. Every tree, car, prop and house is
-- made "Atomic", so it always arrives and leaves as one whole thing instead of part by part
-- (no half-built houses or floating leaves). Big containers (whole places) stay normal so
-- they still stream bit by bit. Nothing on the map uses Touched, so touch checks are off.
local function optimiseForStreaming()
	local atomic = 0
	for _, d in mapFolder:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanTouch = false
		elseif d:IsA("Model") then
			local ok, size = pcall(d.GetExtentsSize, d)
			if ok and math.max(size.X, size.Z) <= 140 then
				local set = pcall(function()
					d.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
				end)
				if set then
					atomic += 1
				end
			end
		end
	end
	print(`[RUSH] {atomic} models stream in whole.`)
end

-- Your own builds (FREDO): anything in Workspace > MyBuilds stays in every match. The
-- game keeps its own trees and buildings away from them, shows them on the map, and any
-- Part named "LootSpot" inside becomes an invisible spot where loot can appear (give it a
-- text attribute Tier = low / medium / high / vault to change how good; medium if not set).
local function registerMyBuilds()
	local folder = workspace:FindFirstChild("MyBuilds")
	if not folder then
		return
	end
	local spots, things = 0, 0
	for _, d in folder:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy() -- free models can hide scripts; never run them
		elseif d:IsA("BasePart") and d.Name == "LootSpot" then
			local tier = d:GetAttribute("Tier")
			Kit.addSpot(d.Position + Vector3.new(0, 0.5 - d.Size.Y / 2, 0), if type(tier) == "string" and tier ~= "" then string.lower(tier) else "medium")
			d.Transparency = 1
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			spots += 1
		end
	end
	-- Folders are just for tidying: what's inside them counts as if it were at the top.
	local things_: { Instance } = {}
	local function collect(parent: Instance)
		for _, child in parent:GetChildren() do
			if child:IsA("Folder") then
				collect(child)
			else
				table.insert(things_, child)
			end
		end
	end
	collect(folder)
	-- Places FREDO builds by hand: if he put no LootSpot parts there, loot appears on the
	-- floors of his builds by itself (more for bigger builds).
	for _, place in MapLayout.Places do
		local own = Places.handBuilt(place.Name)
		if own then
			local hasSpots = false
			for _, d in own:GetDescendants() do
				if d:IsA("BasePart") and d.Name == "LootSpot" then
					hasSpots = true
					break
				end
			end
			if not hasSpots then
				local before = #Kit.spots
				local models: { Instance } = if own:IsA("Model") then { own :: Instance } else own:GetDescendants()
				for _, m in models do
					if m:IsA("Model") and (m == own or not (m.Parent and m.Parent:IsA("Model"))) then
						local _, size = m:GetBoundingBox()
						local count = math.clamp(math.floor(size.X * size.Z / 250), 2, 12)
						Kit.lootOnFloors(m, count, place.Tier)
					end
				end
				print(`[RUSH] {place.Name}: {#Kit.spots - before} loot spots put on the floors of your builds.`)
			end
		end
	end
	for _, child in things_ do
		local ok, cframe, size = pcall(function()
			if child:IsA("Model") then
				return child:GetBoundingBox()
			elseif child:IsA("BasePart") then
				return child.CFrame, child.Size
			end
			error("skip")
		end)
		if ok and child.Name ~= "LootSpot" then
			local _, yaw = cframe:ToOrientation()
			Kit.addFootprint(CFrame.new(cframe.Position) * CFrame.Angles(0, yaw, 0), size)
			things += 1
			if child:IsA("Model") then
				pcall(function()
					child.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
				end)
			end
		end
	end
	print(`[RUSH] MyBuilds: {things} of your builds kept clear, {spots} loot spots.`)
end

function MapBuilder.build(): { LootSpot }
	local started = os.clock()
	removeTemplateParts()
	Doors.init()
	GunLockers.init()

	local old = workspace:FindFirstChild("RushMap")
	if old then
		old:Destroy()
	end
	mapFolder = Instance.new("Folder")
	mapFolder.Name = "RushMap"
	Kit.root = mapFolder
	Kit.spots = {}
	Kit.footprints = {}
	Kit.interiors = {}
	Kit.buildingRects = {}
	Kit.doorZones = {}
	table.clear(Kit.toSettle)
	local templates = Kit.loadTreeTemplates(game:GetService("ServerStorage"):FindFirstChild("TreeModels"))
	if templates > 0 then
		print(`[RUSH] Using {templates} tree models from ServerStorage.TreeModels.`)
	end

	local houses = Kit.loadHouseTemplates(game:GetService("ServerStorage"):FindFirstChild("HouseModels"))
	if houses > 0 then
		print(`[RUSH] Using {houses} house models from ServerStorage.HouseModels.`)
	end
	local own = Kit.loadPlaceModels(game:GetService("ServerStorage"):FindFirstChild("PlaceModels"))
	if own > 0 then
		print(`[RUSH] Using {own} models from ServerStorage.PlaceModels (each place its own).`)
	end
	local shops = Kit.loadShopTemplates(game:GetService("ServerStorage"):FindFirstChild("ShopModels"))
	if shops > 0 then
		print(`[RUSH] Using {shops} shop models from ServerStorage.ShopModels.`)
	end
	local rocks = Kit.loadRockTemplates(game:GetService("ServerStorage"):FindFirstChild("RockModels"))
	if rocks > 0 then
		print(`[RUSH] Using {rocks} rock models from ServerStorage.RockModels.`)
	end
	local cars = Kit.loadCarTemplates(game:GetService("ServerStorage"):FindFirstChild("CarModels"))
	if cars > 0 then
		print(`[RUSH] Using {cars} car models from ServerStorage.CarModels.`)
	end

	setLighting()
	registerMyBuilds()
	IslandTerrain.build()
	Places.buildAll()
	Roads.build(mapFolder)
	Wilds.build(mapFolder)
	buildLobby()
	local clashes = Kit.clearClashes(mapFolder)
	if clashes > 0 then
		print(`[RUSH] Took away {clashes} cars that were inside buildings.`)
	end
	IslandTerrain.clearGrassUnder(Kit.footprints)
	IslandTerrain.clearInteriors(Kit.interiors)
	publishMapData()
	-- Smoother game: small details and see-through decoration (handles, trims, plates,
	-- small pieces) don't cast shadows. Thousands of tiny shadows cost a lot each frame and
	-- add almost nothing to the look.
	local shadowsOff = 0
	for _, d in mapFolder:GetDescendants() do
		if d:IsA("BasePart") and d.CastShadow then
			local size = d.Size
			local biggest = math.max(size.X, size.Y, size.Z)
			if biggest < 2.5 or (not d.CanCollide and biggest < 6) or d.Transparency > 0.2 then
				d.CastShadow = false
				shadowsOff += 1
			end
		end
	end
	print(`[RUSH] Shadows turned off on {shadowsOff} small parts.`)
	optimiseForStreaming()
	-- Parent at the end: much faster than adding thousands of parts to the live workspace one by one.
	mapFolder.Parent = workspace
	-- Now that everything is in the world, snap the cars onto the real ground.
	task.wait()
	local settled = Kit.settleAll()

	local parts = 0
	for _, d in mapFolder:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		end
	end
	print(`[RUSH] Map built in {string.format("%.1f", os.clock() - started)} s: {#Kit.spots} loot spots, {parts} parts, {settled} cars lifted onto the ground.`)
	return Kit.spots
end

return MapBuilder
