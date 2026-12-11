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
local function publishMapData()
	local n = MapLayout.MapGridSize
	local half = MapLayout.MapHalfWidth
	local rows = table.create(n)
	for row = 1, n do
		local z = MapLayout.Center.Z - half + (row - 0.5) * (2 * half / n)
		local cells = table.create(n)
		for col = 1, n do
			local x = MapLayout.Center.X - half + (col - 0.5) * (2 * half / n)
			local cell = IslandTerrain.mapCell(x, z)
			-- Darker green where the woods are thick.
			if cell == "d" and Wilds.forestDensity(x, z) > 0.12 then
				cell = "k"
			end
			cells[col] = cell
		end
		rows[row] = table.concat(cells)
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
	local radius = 70
	local terrain = workspace.Terrain
	local rng = Random.new(42)

	-- Island body: a grassy disc on a cone of rock (the original look).
	terrain:FillCylinder(CFrame.new(top - Vector3.new(0, 3, 0)), 6, radius, Enum.Material.Grass)
	terrain:FillCylinder(CFrame.new(top - Vector3.new(0, 7, 0)), 4, radius - 2, Enum.Material.Ground)
	for i = 1, 7 do
		local r = radius * (1 - i / 8)
		terrain:FillBall(top - Vector3.new(0, 6 + i * 7, 0), r, Enum.Material.Rock)
	end
	for _ = 1, 10 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(10, radius - 16)
		terrain:FillBall(top + Vector3.new(math.cos(a) * d, -14 - rng:NextNumber(0, 18), math.sin(a) * d), rng:NextNumber(8, 16), Enum.Material.Slate)
	end
	-- The big rock balls bulge up through the top (that was the "rock over the spawn"),
	-- so clear everything above the surface, then lay the grass and earth again.
	-- The grass sits half a stud under the plaza and paths so it doesn't swallow them.
	terrain:FillCylinder(CFrame.new(top + Vector3.new(0, 39.5, 0)), 80, radius + 30, Enum.Material.Air)
	terrain:FillCylinder(CFrame.new(top - Vector3.new(0, 3.5, 0)), 6, radius, Enum.Material.Grass)
	terrain:FillCylinder(CFrame.new(top - Vector3.new(0, 8.5, 0)), 4, radius - 2, Enum.Material.Ground)
	-- An invisible solid floor just under the grass, so nobody can ever drop through the island.
	local floor = Kit.cylinder(lobby, CFrame.new(top - Vector3.new(0, 2, 0)), 3, (radius - 2) * 2, Color3.new(1, 1, 1))
	floor.Transparency = 1
	floor.Name = "SafetyFloor"

	-- A ring of invisible walls (and a ceiling) so nobody falls off while waiting.
	for i = 0, 31 do
		local a = i / 32 * math.pi * 2
		local cf = CFrame.new(top + Vector3.new(math.cos(a) * (radius - 4), 20, math.sin(a) * (radius - 4))) * CFrame.Angles(0, -a, 0)
		local wall = Kit.box(lobby, cf, Vector3.new(2, 44, radius * 2 * math.pi / 32 + 2), Color3.new(1, 1, 1))
		wall.Transparency = 1
		wall.Name = "Wall"
	end
	Kit.box(lobby, CFrame.new(top + Vector3.new(0, 60, 0)), Vector3.new(radius * 2, 2, radius * 2), Color3.new(1, 1, 1)).Transparency = 1

	-- A low stone wall and fence just inside the edge, so the edge looks finished.
	for i = 0, 39 do
		local a = i / 40 * math.pi * 2
		local cf = CFrame.new(top + Vector3.new(math.cos(a) * (radius - 6), 0.9, math.sin(a) * (radius - 6))) * CFrame.Angles(0, -a, 0)
		Kit.box(lobby, cf, Vector3.new(1.6, 1.8, radius * 2 * math.pi / 40 + 0.2), Color3.fromRGB(140, 136, 128), Enum.Material.Cobblestone)
	end

	-- Cobbled plaza in the middle with the spawn pad, and paths out to the edge. They're thick
	-- slabs reaching down into the ground, and the tall grass blades are cleared off them.
	Kit.cylinder(lobby, CFrame.new(top + Vector3.new(0, -0.6, 0)), 1.8, 44, Color3.fromRGB(150, 145, 136), Enum.Material.Cobblestone)
	Kit.addFootprint(CFrame.new(top), Vector3.new(46, 0, 46))
	for i = 0, 3 do
		local a = i * math.pi / 2 + math.pi / 4
		local cf = CFrame.new(top) * CFrame.Angles(0, a, 0) * CFrame.new(0, -0.6, -40)
		Kit.box(lobby, cf, Vector3.new(6, 1.68, 36), Color3.fromRGB(150, 145, 136), Enum.Material.Cobblestone)
		-- In short pieces, so only the path loses its grass (not a big square around it).
		for k = -2, 2 do
			Kit.addFootprint(cf * CFrame.new(0, 0, k * 8), Vector3.new(2, 0, 2))
		end
	end

	-- Trees, benches, lamps, a hut and crates around the plaza.
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2 + 0.2
		local d = rng:NextNumber(34, 52)
		Kit.oak(lobby, top + Vector3.new(math.cos(a) * d, -0.5, math.sin(a) * d), rng:NextNumber(0.8, 1.1))
	end
	for i = 0, 3 do
		local a = i * math.pi / 2
		local cf = CFrame.new(top) * CFrame.Angles(0, a, 0)
		Kit.bench(lobby, cf * CFrame.new(0, 0.3, -26))
		Kit.lamp(lobby, cf * CFrame.new(8, 0.3, -24))
		Kit.bush(lobby, (cf * CFrame.new(-10, 0, -30)).Position, 0.9)
	end
	Kit.building(lobby, CFrame.new(top + Vector3.new(-30, 0, 30)) * CFrame.Angles(0, math.rad(135), 0), {
		Size = Vector3.new(14, 10, 12),
		Loot = 0,
		Tier = "low",
		Color = Color3.fromRGB(125, 95, 70),
	})
	-- Three crates: two side by side (with a gap) and one on top, all facing the same way.
	local stack = CFrame.new(top + Vector3.new(30, 0, -24)) * CFrame.Angles(0, math.rad(40), 0)
	for _, offset in { Vector3.new(-2.5, 0, 0), Vector3.new(2.5, 0, 0), Vector3.new(0, 4.55, 0) } do
		Kit.crate(lobby, stack * CFrame.new(offset), 4.5)
	end

	-- A big sign with the game name, facing the plaza.
	local signCf = CFrame.new(top + Vector3.new(0, 0, 50)) * CFrame.Angles(0, math.pi, 0)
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
	-- Flags on the wall.
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		local cf = CFrame.new(top + Vector3.new(math.cos(a) * (radius - 9), 0, math.sin(a) * (radius - 9)))
		Kit.cylinder(lobby, cf * CFrame.new(0, 7, 0), 14, 0.4, Color3.fromRGB(200, 200, 196), Enum.Material.Metal)
		Kit.ghost(Kit.box(lobby, cf * CFrame.new(0, 12.5, -2), Vector3.new(0.1, 3, 4), Color3.fromRGB(160, 60, 50), Enum.Material.Fabric))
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

	setLighting()
	IslandTerrain.build()
	Places.buildAll()
	Roads.build(mapFolder)
	Wilds.build(mapFolder)
	buildLobby()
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
