--!strict
--!native
-- Builds the island out of Roblox Terrain: rolling hills, a rocky mountain, beaches,
-- real water you can swim in, a lake, a quarry pit, and roads painted on the ground.
--
-- The shape comes from one function, IslandTerrain.height(x, z). The same function is
-- used to stand trees, rocks and sheds on the ground, so nothing floats or sinks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapLayout = require(ReplicatedStorage.Shared.MapLayout)
local Elevation = require(script.Parent.Elevation)

local IslandTerrain = {}

local RADIUS = MapLayout.Radius
local CENTER = MapLayout.Center
local SEA = MapLayout.SeaLevel
local SEA_FLOOR = -28 -- deepest the sea gets (multiple of 4)
local VOXEL = 4
local CHUNK = 64 -- voxels per chunk side (256 studs)
local EXTENT = math.ceil(RADIUS * 1.16 / (CHUNK * VOXEL)) * CHUNK * VOXEL -- half-width of the built area
local OCEAN = 3200 -- half-width of the open sea around everything
local ROAD_HALF_WIDTH = 9 -- the road surface (built from parts in Roads.luau)
local ROAD_BLEND = 26 -- how far out the ground is levelled to meet the road (on flat ground)
-- On hills the cut or bank beside a road is spread wider, so it never gets steeper than
-- about 1 in 1.6 (like a real road cutting or embankment).
local CUT_SPREAD = 1.6
local MAX_EXTRA_BLEND = 44
-- Where the hills fade down to the shore (as a share of the way from the middle to the coast).
local COAST_FADE_START, COAST_FADE_END = 0.82, 0.97
local PROFILE_STEP = 16

-- Fixed offsets into the noise, so the island looks the same in every match.
local NX, NZ = 37.17, 91.53

local M = Enum.Material

---------------------------------------------------------------------------
-- Shape
---------------------------------------------------------------------------

local function smoothstep(edge0: number, edge1: number, x: number): number
	local t = math.clamp((x - edge0) / (edge1 - edge0), 0, 1)
	return t * t * (3 - 2 * t)
end

-- How far the coast is from the middle, in a given direction. Wobbly, not a circle.
local function coastRadius(cosA: number, sinA: number): number
	local n = math.noise(cosA * 1.4 + NX, sinA * 1.4 + NZ) * 0.11 + math.noise(cosA * 3.7 + NZ, sinA * 3.7 + NX) * 0.05
	return RADIUS * math.clamp(0.93 + n, 0.86, 1.0)
end

-- Real hills (Elevation): each place is levelled to the real ground height around it,
-- instead of a fixed height. The lake keeps its own level; the quarry stays a pit; hilltop
-- places (the radio tower and the Armory) are raised into a hill if the ground there is low.
-- Near the coast the hills fade out (as in baseHeight below), so beaches stay at sea level.
do
	local HILLTOP = { Tower = 44, Armory = 26 }
	for _, place in MapLayout.Places do
		if place.Kind ~= "Lake" then
			local px, pz = place.Position.X, place.Position.Z
			local function landAt(x: number, z: number): number
				local dx, dz = x - CENTER.X, z - CENTER.Z
				local dist = math.sqrt(dx * dx + dz * dz)
				local t = if dist < 1 then 0 else dist / coastRadius(dx / dist, dz / dist)
				local inland = 1 - smoothstep(COAST_FADE_START, COAST_FADE_END, t)
				return Elevation.height(x, z) * inland
			end
			local sum, n = landAt(px, pz), 1
			for k = 0, 7 do
				local a = k / 8 * math.pi * 2
				sum += landAt(px + math.cos(a) * place.Radius * 0.6, pz + math.sin(a) * place.Radius * 0.6)
				n += 1
			end
			local ground = math.floor(sum / n + 0.5)
			local y = if place.Kind == "Quarry" then ground - 16 else math.max(ground, HILLTOP[place.Kind] or 0)
			place.Position = Vector3.new(px, y, pz)
		end
	end
end

-- Places and roads as flat lists, for speed.
type Flat = { X: number, Z: number, Y: number, R: number, Fall: number, Kind: string }
local flats: { Flat } = {}
for _, place in MapLayout.Places do
	local fall = if place.Kind == "Quarry" then 40 elseif place.Kind == "Lake" then 60 else 140
	table.insert(flats, {
		X = place.Position.X,
		Z = place.Position.Z,
		Y = place.Position.Y,
		R = place.Radius,
		Fall = fall,
		Kind = place.Kind,
	})
end

type Segment = { AX: number, AZ: number, BX: number, BZ: number, MinX: number, MaxX: number, MinZ: number, MaxZ: number, Length: number, Profile: { number }, Road: number }
local segments: { Segment } = {}

local function stopPosition(stop: any): Vector3
	if typeof(stop) == "Vector3" then
		return stop
	end
	local place = MapLayout.findPlace(stop)
	assert(place, `Road stop "{stop}" is not a place in MapLayout.Places`)
	return place.Position
end

for roadIndex, road in MapLayout.Roads do
	for i = 1, #road - 1 do
		local a, b = stopPosition(road[i]), stopPosition(road[i + 1])
		local pad = ROAD_BLEND + MAX_EXTRA_BLEND + 2
		table.insert(segments, {
			Length = (Vector3.new(b.X, 0, b.Z) - Vector3.new(a.X, 0, a.Z)).Magnitude,
			Profile = {},
			Road = roadIndex,
			AX = a.X,
			AZ = a.Z,
			BX = b.X,
			BZ = b.Z,
			MinX = math.min(a.X, b.X) - pad,
			MaxX = math.max(a.X, b.X) + pad,
			MinZ = math.min(a.Z, b.Z) - pad,
			MaxZ = math.max(a.Z, b.Z) + pad,
		})
	end
end

-- Distance from (x, z) to the nearest road, plus that road segment and how far along it (0..1).
function IslandTerrain.roadDistance(x: number, z: number): (number, Segment?, number)
	local best = math.huge
	local bestSeg: Segment? = nil
	local bestT = 0
	for _, s in segments do
		if x >= s.MinX and x <= s.MaxX and z >= s.MinZ and z <= s.MaxZ then
			local dx, dz = s.BX - s.AX, s.BZ - s.AZ
			local len2 = dx * dx + dz * dz
			local t = math.clamp(((x - s.AX) * dx + (z - s.AZ) * dz) / len2, 0, 1)
			local px, pz = s.AX + dx * t - x, s.AZ + dz * t - z
			local d = math.sqrt(px * px + pz * pz)
			if d < best then
				best = d
				bestSeg = s
				bestT = t
			end
		end
	end
	return best, bestSeg, bestT
end

-- Height of the road surface at a point along a segment (smoothed, so roads don't follow every bump).
function IslandTerrain.roadHeight(s: Segment, t: number): number
	local profile = s.Profile
	local f = t * (#profile - 1) + 1
	local i = math.clamp(math.floor(f), 1, #profile)
	local j = math.min(i + 1, #profile)
	return profile[i] + (profile[j] - profile[i]) * (f - i)
end

function IslandTerrain.roadSegments(): { Segment }
	return segments
end

-- 0 in the middle of the island, 1 at the coast.
function IslandTerrain.coastFraction(x: number, z: number): number
	local dx, dz = x - CENTER.X, z - CENTER.Z
	local dist = math.sqrt(dx * dx + dz * dz)
	if dist < 1 then
		return 0
	end
	return dist / coastRadius(dx / dist, dz / dist)
end

-- Ground height before roads are cut in. Also returns which flat place (if any) owns it most,
-- and how far toward the coast the point is (0 = middle, 1 = coast).
local function baseHeight(x: number, z: number): (number, string?, number)
	local t = IslandTerrain.coastFraction(x, z)
	if t > 1.12 then
		return SEA_FLOOR + 2, nil, t -- open sea, nothing to work out
	end

	-- Base: flat land that slopes down into the sea past the coast.
	local h
	if t < 0.88 then
		h = 0
	elseif t < 1 then
		h = -(t - 0.88) / 0.12 * 6 -- reaches about -6 at the waterline
	else
		h = math.max(-6 - (t - 1) * 260, SEA_FLOOR + 2)
	end

	-- Hills and valleys from real elevation data (Elevation.luau), fading out near the beach.
	-- The fade is short, so high chalk near the sea ends in steep slopes down to the shore.
	local inland = 1 - smoothstep(COAST_FADE_START, COAST_FADE_END, t)
	if inland > 0 then
		h += Elevation.height(x, z) * inland
		-- Small rolls and dips (finer than the data), so open fields aren't smooth.
		h += (math.noise(x / 45 + NZ, z / 45 + NX) * 1.6 + math.noise(x / 18 + NX, z / 18) * 0.6) * inland
	end

	-- Flatten the ground where places are built.
	local owner: string? = nil
	local strongest = 0
	for _, f in flats do
		local fx, fz = x - f.X, z - f.Z
		local d = math.sqrt(fx * fx + fz * fz)
		if d < f.R + f.Fall then
			local w = 1 - smoothstep(f.R, f.R + f.Fall, d)
			if f.Kind == "Lake" then
				-- A bowl: shore at the place height, dipping about 20 studs deep in the middle.
				local bowl = f.Y - 24 * (1 - smoothstep(0, f.R, d))
				h = h + (bowl - h) * w
			else
				h = h + (f.Y - h) * w
			end
			if w > strongest then
				strongest = w
				owner = f.Kind
			end
		end
	end

	return h, if strongest > 0.5 then owner else nil, t
end

-- Work out each road's height along its length, smoothed, never under the lake or sea.
for _, seg in segments do
	local samples = math.max(2, math.ceil(seg.Length / PROFILE_STEP) + 1)
	local raw = table.create(samples)
	for k = 1, samples do
		local t = (k - 1) / (samples - 1)
		local h = baseHeight(seg.AX + (seg.BX - seg.AX) * t, seg.AZ + (seg.BZ - seg.AZ) * t)
		raw[k] = math.max(h, SEA + 3)
	end
	for k = 1, samples do
		local sum, n = 0, 0
		for o = -3, 3 do
			local v = raw[math.clamp(k + o, 1, samples)]
			sum += v
			n += 1
		end
		-- Keep the ends exactly where the places are, so roads meet them cleanly.
		seg.Profile[k] = if k == 1 or k == samples then raw[k] else sum / n
	end
end

-- Ground height at a point, with the ground levelled where roads run.
function IslandTerrain.height(x: number, z: number): (number, string?, number)
	local h, owner, t = baseHeight(x, z)
	if t > 1.05 or owner == "Lake" then
		return h, owner, t
	end
	local d, seg, along = IslandTerrain.roadDistance(x, z)
	if seg and d < ROAD_BLEND + MAX_EXTRA_BLEND then
		local roadH = IslandTerrain.roadHeight(seg, along)
		-- Bigger height difference = a wider, gentler cutting or embankment.
		local blend = ROAD_BLEND + math.min(math.abs(roadH - h) * CUT_SPREAD, MAX_EXTRA_BLEND)
		if d < blend then
			local w = 1 - smoothstep(ROAD_HALF_WIDTH + 2, blend, d)
			h = h + (roadH - h) * w
		end
	end
	return h, owner, t
end

-- True if this point is under the lake's water.
local LAKE_LEVEL = 0
local function inLake(x: number, z: number): boolean
	for _, f in flats do
		if f.Kind == "Lake" then
			local fx, fz = x - f.X, z - f.Z
			if fx * fx + fz * fz < (f.R + f.Fall) ^ 2 then
				return true
			end
		end
	end
	return false
end

IslandTerrain.LakeLevel = LAKE_LEVEL

---------------------------------------------------------------------------
-- Ground materials
---------------------------------------------------------------------------

-- Roads stop at the edge of a place; the place has its own streets or car park.
function IslandTerrain.insidePlace(x: number, z: number): boolean
	for _, place in MapLayout.Places do
		local dx, dz = x - place.Position.X, z - place.Position.Z
		if place.Kind == "Town" then
			-- The town's street grid is a square.
			if math.abs(dx) < place.Radius - 18 and math.abs(dz) < place.Radius - 18 then
				return true
			end
		else
			local stop = if place.Kind == "Lake" then place.Radius + 50 else place.Radius * 0.6
			if dx * dx + dz * dz < stop * stop then
				return true
			end
		end
	end
	return false
end

-- How far into a place a point is: 0 in the middle, 1 at its edge. The town and the fort
-- are laid out as squares, so they measure square.
local flatByKind: { [string]: Flat } = {}
for _, f in flats do
	flatByKind[f.Kind] = f
end
local function placeDepth(x: number, z: number, kind: string): number
	local f = flatByKind[kind]
	if not f then
		return 2
	end
	local dx, dz = x - f.X, z - f.Z
	if kind == "Town" or kind == "Fort" then
		return math.max(math.abs(dx), math.abs(dz)) / f.R
	end
	return math.sqrt(dx * dx + dz * dz) / f.R
end

local function surfaceMaterial(x: number, z: number, h: number, owner: string?, t: number): Enum.Material
	if h < SEA + 3 and t > 0.8 then
		-- Shingle and wet rock along parts of the waterline.
		if h < SEA + 1.2 and math.noise(x / 40, z / 40 + NZ) > 0.15 then
			return M.Slate
		end
		return M.Sand
	end
	if owner == "Lake" and h < LAKE_LEVEL + 2.5 then
		return if h < LAKE_LEVEL - 3 then M.Mud else M.Sand
	end
	if owner == "Beach" then
		return M.Sand
	end
	local roadD = if IslandTerrain.insidePlace(x, z) then math.huge else IslandTerrain.roadDistance(x, z)
	if roadD < ROAD_HALF_WIDTH - 1 then
		return M.Asphalt -- hidden under the road parts
	elseif roadD < ROAD_HALF_WIDTH + 2.5 + (math.noise(x / 9, z / 9 + NX) + 0.5) * 3 then
		-- A ragged dirt and gravel verge along the road (not a ruler-straight strip).
		return if math.noise(x / 6 + NZ, z / 6) > 0.25 then M.Slate else M.Ground
	end
	if owner == "Quarry" then
		return if math.noise(x / 30, z / 30 + NX) > 0 then M.Sandstone else M.Ground
	end
	-- Hard ground only in the built-up middle of a place; grass and dirt around its edges.
	local depth = if owner then placeDepth(x, z, owner) else 2
	if (owner == "Port" or owner == "Power") and depth < 0.8 then
		return M.Concrete
	end
	if owner == "Armory" and depth < 0.75 then
		return M.Ground
	end
	if owner == "Fort" and depth < 0.8 then
		return M.Mud
	end
	if owner == "Town" and depth < 0.93 then
		return M.Pavement
	end
	if owner == "Mall" and depth < 0.85 then
		return M.Grass -- the car park, paths and plazas are built from parts on top
	end
	-- From the real landform: bare chalk on the steepest scarps, worn earth on steep banks,
	-- short grass on the open downs, lusher grass and mud down in the valley bottoms.
	if not owner then
		local slope = Elevation.slope(x, z)
		if slope > 30 then
			local n = math.noise(x / 24, z / 24 + NX)
			return if n > 0.35 then M.Slate elseif n > -0.2 then M.Limestone else M.Ground
		elseif slope > 20 and math.noise(x / 30 + NZ, z / 30) > 0.1 then
			return M.Ground
		end
		local valley = Elevation.valley(x, z)
		if valley > 2.5 and h < 14 then
			return if math.noise(x / 16, z / 16 + NZ) > 0.3 then M.Mud else M.LeafyGrass
		end
		if valley < -2 and h > 30 then
			return M.Grass -- open downland tops
		end
	end
	if h > 58 then
		return M.Rock
	end
	if owner == "Farm" or owner == "Sawmill" then
		return if math.noise(x / 50, z / 50 + NZ) > 0.15 then M.Ground else M.Grass
	end
	-- Meadows: mostly grass, with darker leafy patches, bare earth and the odd muddy dip,
	-- mixed at two sizes so it doesn't look like big flat blobs.
	local n = math.noise(x / 90 + NZ, z / 90 + NX) + math.noise(x / 22 + NX, z / 22 + NZ) * 0.35
	if n > 0.42 then
		return if math.noise(x / 14, z / 14 + NX) > 0.25 then M.Mud else M.Ground
	elseif n > 0.18 then
		return M.LeafyGrass
	elseif n < -0.45 then
		return M.LeafyGrass
	end
	return M.Grass
end

---------------------------------------------------------------------------
-- Building the voxels
---------------------------------------------------------------------------

local function writeChunk(terrain: Terrain, cx0: number, cz0: number)
	-- Heights of every column in this chunk, first.
	local heights: { { number } } = table.create(CHUNK)
	local mats: { { Enum.Material } } = table.create(CHUNK)
	local fractions: { { number } } = table.create(CHUNK)
	local maxH = SEA
	for i = 1, CHUNK do
		local hRow = table.create(CHUNK)
		local mRow = table.create(CHUNK)
		local tRow = table.create(CHUNK)
		local x = cx0 + (i - 0.5) * VOXEL
		for k = 1, CHUNK do
			local z = cz0 + (k - 0.5) * VOXEL
			local h, owner, t = IslandTerrain.height(x, z)
			hRow[k] = h
			tRow[k] = t
			mRow[k] = if t > 1.12 then M.Sand else surfaceMaterial(x, z, h, owner, t)
			if h > maxH then
				maxH = h
			end
		end
		heights[i] = hRow
		mats[i] = mRow
		fractions[i] = tRow
	end

	local yMin = SEA_FLOOR
	local layers = math.ceil((maxH + VOXEL - yMin) / VOXEL)
	local materials = table.create(CHUNK)
	local occupancy = table.create(CHUNK)
	for i = 1, CHUNK do
		local mPlane = table.create(layers)
		local oPlane = table.create(layers)
		for j = 1, layers do
			mPlane[j] = table.create(CHUNK)
			oPlane[j] = table.create(CHUNK)
		end
		local x = cx0 + (i - 0.5) * VOXEL
		for k = 1, CHUNK do
			local h = heights[i][k]
			local surface = mats[i][k]
			local z = cz0 + (k - 0.5) * VOXEL
			-- Near the coast, anything below sea level fills with sea water.
			local coastal = fractions[i][k] > 0.86
			local lake = not coastal and inLake(x, z)
			for j = 1, layers do
				local y0 = yMin + (j - 1) * VOXEL
				local occ = math.clamp((h - y0) / VOXEL, 0, 1)
				if occ > 0.02 then
					mPlane[j][k] = if h - y0 > 10 then M.Rock elseif h - y0 > 5 and surface ~= M.Sand then M.Ground else surface
					oPlane[j][k] = occ
				elseif (coastal and y0 + VOXEL <= SEA) or (lake and y0 + VOXEL <= LAKE_LEVEL) then
					mPlane[j][k] = M.Water
					oPlane[j][k] = 1
				else
					mPlane[j][k] = M.Air
					oPlane[j][k] = 0
				end
			end
		end
		materials[i] = mPlane
		occupancy[i] = oPlane
	end

	local region = Region3.new(
		Vector3.new(cx0, yMin, cz0),
		Vector3.new(cx0 + CHUNK * VOXEL, yMin + layers * VOXEL, cz0 + CHUNK * VOXEL)
	)
	terrain:WriteVoxels(region, VOXEL, materials, occupancy)
end

local function setLooks(terrain: Terrain)
	-- Natural, slightly muted colours.
	-- Natural greens and earthy browns (like a real summer field, not a cartoon).
	terrain:SetMaterialColor(M.Grass, Color3.fromRGB(104, 128, 62))
	terrain:SetMaterialColor(M.LeafyGrass, Color3.fromRGB(82, 108, 52))
	terrain:SetMaterialColor(M.Ground, Color3.fromRGB(112, 90, 66))
	terrain:SetMaterialColor(M.Sand, Color3.fromRGB(198, 182, 142))
	terrain:SetMaterialColor(M.Rock, Color3.fromRGB(112, 110, 108))
	terrain:SetMaterialColor(M.Slate, Color3.fromRGB(104, 104, 98))
	terrain:SetMaterialColor(M.Limestone, Color3.fromRGB(196, 190, 172))
	terrain:SetMaterialColor(M.Asphalt, Color3.fromRGB(70, 70, 74))
	terrain:SetMaterialColor(M.Pavement, Color3.fromRGB(145, 140, 134))
	terrain:SetMaterialColor(M.Concrete, Color3.fromRGB(140, 140, 138))
	terrain:SetMaterialColor(M.Sandstone, Color3.fromRGB(170, 145, 110))
	terrain:SetMaterialColor(M.Mud, Color3.fromRGB(88, 70, 52))
	terrain.WaterColor = Color3.fromRGB(38, 96, 118)
	terrain.WaterTransparency = 0.6
	terrain.WaterReflectance = 0.4
	terrain.WaterWaveSize = 0.12
	terrain.WaterWaveSpeed = 8
	-- Animated grass blades. Some Studio versions don't let scripts change this, so it's optional.
	pcall(function()
		(terrain :: any).Decoration = true
	end)
end

function IslandTerrain.build()
	local started = os.clock()
	local terrain = workspace.Terrain
	terrain:Clear()
	setLooks(terrain)

	-- Open sea all around, then the island over the middle.
	local depth = SEA - SEA_FLOOR
	terrain:FillBlock(CFrame.new(CENTER.X, SEA_FLOOR + depth / 2, CENTER.Z), Vector3.new(OCEAN * 2, depth, OCEAN * 2), M.Water)
	terrain:FillBlock(CFrame.new(CENTER.X, SEA_FLOOR - 8, CENTER.Z), Vector3.new(OCEAN * 2, 16, OCEAN * 2), M.Sand)

	local size = CHUNK * VOXEL
	for cx = CENTER.X - EXTENT, CENTER.X + EXTENT - size, size do
		for cz = CENTER.Z - EXTENT, CENTER.Z + EXTENT - size, size do
			-- Skip chunks that are all open sea (the ocean fill already covers them).
			local nx = math.clamp(CENTER.X, cx, cx + size) - CENTER.X
			local nz = math.clamp(CENTER.Z, cz, cz + size) - CENTER.Z
			if math.sqrt(nx * nx + nz * nz) < RADIUS * 1.13 then
				writeChunk(terrain, cx, cz)
			end
		end
		task.wait() -- let the server breathe between rows
	end
	print(`[RUSH] Terrain built in {string.format("%.1f", os.clock() - started)} s.`)
end

-- Swaps grass for bare ground under every building, so the animated grass blades
-- don't poke up through floors.
-- Empties terrain out of the inside of every building, so ground never shows through floors.
function IslandTerrain.clearInteriors(spaces: { { CFrame: CFrame, Size: Vector3 } })
	local terrain = workspace.Terrain
	for i, space in spaces do
		terrain:FillBlock(space.CFrame, space.Size, M.Air)
		if i % 100 == 0 then
			task.wait()
		end
	end
end

function IslandTerrain.clearGrassUnder(footprints: { { CFrame: CFrame, Size: Vector3 } })
	local terrain = workspace.Terrain
	for i, fp in footprints do
		local cf, size = fp.CFrame, fp.Size
		local hx, hz = size.X / 2 + 3, size.Z / 2 + 3
		local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
		for _, corner in { Vector3.new(-hx, 0, -hz), Vector3.new(hx, 0, -hz), Vector3.new(-hx, 0, hz), Vector3.new(hx, 0, hz) } do
			local p = cf:PointToWorldSpace(corner)
			minX, maxX = math.min(minX, p.X), math.max(maxX, p.X)
			minZ, maxZ = math.min(minZ, p.Z), math.max(maxZ, p.Z)
		end
		local y = cf.Position.Y
		local region = Region3.new(Vector3.new(minX, y - 12, minZ), Vector3.new(maxX, y + 8, maxZ)):ExpandToGrid(VOXEL)
		terrain:ReplaceMaterial(region, VOXEL, M.Grass, M.Ground)
		terrain:ReplaceMaterial(region, VOXEL, M.LeafyGrass, M.Ground)
		if i % 100 == 0 then
			task.wait()
		end
	end
end

-- One letter per map cell, for the paper map players see (M key and minimap).
-- a deep sea, b shallow sea, c sand, d grass, e high grass, f rock, g road, h town ground, i lake, j quarry
function IslandTerrain.mapCell(x: number, z: number): string
	local h, owner, t = IslandTerrain.height(x, z)
	if t > 0.86 and h < SEA then
		return if h < SEA - 8 then "a" else "b"
	end
	if owner == "Lake" and h < LAKE_LEVEL - 2 then
		return "i"
	end
	local mat = surfaceMaterial(x, z, h, owner, t)
	if mat == M.Sand then
		return "c"
	elseif mat == M.Asphalt then
		return "g"
	elseif mat == M.Pavement or mat == M.Concrete or mat == M.Mud then
		return "h"
	elseif mat == M.Sandstone or owner == "Quarry" then
		return "j"
	elseif mat == M.Rock or mat == M.Slate then
		return "f"
	elseif h > 22 then
		return "e"
	end
	return "d"
end

IslandTerrain.RoadHalfWidth = ROAD_HALF_WIDTH

return IslandTerrain
