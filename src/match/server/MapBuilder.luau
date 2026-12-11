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
local Places = require(script.Parent.Map.Places)
local Wilds = require(script.Parent.Map.Wilds)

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
	Lighting.ClockTime = 14.5
	Lighting.Brightness = 2.2
	Lighting.Ambient = Color3.fromRGB(70, 70, 75)
	Lighting.OutdoorAmbient = Color3.fromRGB(120, 122, 128)
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.4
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
	atmosphere.Density = 0.32
	atmosphere.Offset = 0.1
	atmosphere.Color = Color3.fromRGB(199, 206, 214)
	atmosphere.Decay = Color3.fromRGB(110, 118, 128)
	atmosphere.Glare = 0.2
	atmosphere.Haze = 1.4

	local grade = ensure("ColorCorrectionEffect", "RushGrade") :: ColorCorrectionEffect
	grade.Saturation = -0.12
	grade.Contrast = 0.06
	grade.Brightness = 0
	grade.TintColor = Color3.fromRGB(255, 250, 242)

	local bloom = ensure("BloomEffect", "RushBloom") :: BloomEffect
	bloom.Intensity = 0.4
	bloom.Size = 20
	bloom.Threshold = 1.6
end

---------------------------------------------------------------------------
-- Warm-up island and place labels
---------------------------------------------------------------------------

local function buildLobby()
	local lobby = Kit.model("WarmupIsland", mapFolder)
	local top = MapLayout.LobbyPosition
	local size = 140

	local floor = Kit.box(lobby, CFrame.new(top - Vector3.new(0, 2, 0)), Vector3.new(size, 4, size), Color3.fromRGB(100, 140, 80), Enum.Material.Grass)
	floor.Name = "Floor"

	-- Invisible walls so nobody falls off while waiting.
	for _, dir in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		local wall = Kit.box(lobby, CFrame.new(top + dir * (size / 2) + Vector3.new(0, 20, 0)), Vector3.new(
			if dir.X ~= 0 then 2 else size,
			40,
			if dir.Z ~= 0 then 2 else size
		), Color3.new(1, 1, 1))
		wall.Transparency = 1
		wall.Name = "Wall"
	end
	Kit.box(lobby, CFrame.new(top + Vector3.new(0, 60, 0)), Vector3.new(size, 2, size), Color3.new(1, 1, 1)).Transparency = 1

	for _ = 1, 8 do
		Kit.rock(lobby, top + Vector3.new(Kit.rng:NextNumber(-55, 55), 0, Kit.rng:NextNumber(-55, 55)), Kit.rng:NextNumber(3, 6))
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "WarmupSpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0 -- no force field
	spawn.Size = Vector3.new(16, 1, 16)
	spawn.CFrame = CFrame.new(top + Vector3.new(0, 0.5, 0))
	spawn.Color = Color3.fromRGB(200, 170, 90)
	spawn.Material = Enum.Material.SmoothPlastic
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

	local old = workspace:FindFirstChild("RushMap")
	if old then
		old:Destroy()
	end
	mapFolder = Instance.new("Folder")
	mapFolder.Name = "RushMap"
	Kit.root = mapFolder
	Kit.spots = {}
	Kit.footprints = {}

	setLighting()
	IslandTerrain.build()
	Places.buildAll()
	Wilds.build(mapFolder)
	IslandTerrain.clearGrassUnder(Kit.footprints)
	publishMapData()
	buildLobby()
	-- Parent at the end: much faster than adding thousands of parts to the live workspace one by one.
	mapFolder.Parent = workspace

	local parts = 0
	for _, d in mapFolder:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		end
	end
	print(`[RUSH] Map built in {string.format("%.1f", os.clock() - started)} s: {#Kit.spots} loot spots, {parts} parts.`)
	return Kit.spots
end

return MapBuilder
