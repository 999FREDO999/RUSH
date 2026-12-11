--!strict
-- Everything between the named places: forests, bushes, rocks, fallen logs, cabins,
-- little roadside stops, power lines and abandoned cars. This is what stops the
-- open ground feeling empty, and gives cover when you move between places.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapLayout = require(ReplicatedStorage.Shared.MapLayout)
local Kit = require(script.Parent.Kit)
local IslandTerrain = require(script.Parent.IslandTerrain)

local Wilds = {}

local rng = Kit.rng
local SEA = MapLayout.SeaLevel

-- How many of each thing to place. Raise these for an even denser island.
local COUNTS = {
	Trees = 1300,
	Bushes = 1000,
	Rocks = 380,
	Logs = 90,
	Cabins = 44,
	Hamlets = 9,
	Ruins = 8,
	Camps = 14,
	RoadsideStops = 8,
	RoadCars = 40,
	CrateStacks = 70,
}

-- Forests grow where this noise is high, so trees come in woods and clearings, not evenly.
local function forestDensity(x: number, z: number): number
	return math.noise(x / 260 + 5.3, z / 260 + 1.7) + math.noise(x / 90 + 2.1, z / 90 + 8.4) * 0.3
end
Wilds.forestDensity = forestDensity

local function groundAt(x: number, z: number): number
	return (IslandTerrain.height(x, z))
end

local function randomPoint(): (number, number)
	local a = rng:NextNumber(0, math.pi * 2)
	local d = math.sqrt(rng:NextNumber()) * MapLayout.Radius
	return MapLayout.Center.X + math.cos(a) * d, MapLayout.Center.Z + math.sin(a) * d
end

-- Is this spot free to put something on? Not in a place, not on a road, not underwater.
local function isOpen(x: number, z: number, placeMargin: number, roadMargin: number): (boolean, number)
	for _, place in MapLayout.Places do
		local dx, dz = x - place.Position.X, z - place.Position.Z
		if dx * dx + dz * dz < (place.Radius + placeMargin) ^ 2 then
			return false, 0
		end
	end
	if IslandTerrain.roadDistance(x, z) < IslandTerrain.RoadHalfWidth + roadMargin then
		return false, 0
	end
	if Kit.isBlocked(x, z) then
		return false, 0
	end
	local h = IslandTerrain.height(x, z)
	if h < SEA + 2 then
		return false, 0
	end
	return true, h
end

-- Tries random spots until it has placed `count` things (or gives up).
local function scatter(count: number, placeMargin: number, roadMargin: number, accept: ((number, number) -> boolean)?, make: (Vector3) -> ())
	local placed, tries = 0, 0
	while placed < count and tries < count * 25 do
		tries += 1
		local x, z = randomPoint()
		local ok, h = isOpen(x, z, placeMargin, roadMargin)
		if ok and (accept == nil or accept(x, z)) then
			make(Vector3.new(x, h, z))
			placed += 1
		end
		if tries % 400 == 0 then
			task.wait()
		end
	end
end

-- A small cluster of tents and a campfire in the woods.
local function campsite(parent: Instance, position: Vector3)
	local m = Kit.model("Campsite", parent)
	Kit.addFootprint(CFrame.new(position), Vector3.new(22, 0, 22))
	for i = 1, 3 do
		local a = i / 3 * math.pi * 2
		local p = position + Vector3.new(math.cos(a) * 9, 0, math.sin(a) * 9)
		local cf = CFrame.lookAt(p, position)
		local color = Color3.fromHSV(rng:NextNumber(), 0.3, 0.6)
		Kit.box(m, cf * CFrame.new(-2.4, 2.6, 0) * CFrame.Angles(0, 0, math.rad(-50)), Vector3.new(6.5, 0.3, 8), color, Enum.Material.Fabric)
		Kit.box(m, cf * CFrame.new(2.4, 2.6, 0) * CFrame.Angles(0, 0, math.rad(50)), Vector3.new(6.5, 0.3, 8), color, Enum.Material.Fabric)
		Kit.addSpot(p + Vector3.new(0, 1.5, 0), "low")
	end
	Kit.cylinder(m, CFrame.new(position + Vector3.new(0, 0.4, 0)), 0.8, 5, Color3.fromRGB(80, 75, 70), Enum.Material.Slate)
	Kit.crate(m, CFrame.new(position + Vector3.new(4, 0, -4)) * Kit.anyYaw(), 3.5)
end

-- A tiny roadside stop: a small shop with a canopy, pumps and a car.
local function roadsideStop(parent: Instance, position: Vector3, yaw: number)
	local m = Kit.model("RoadsideStop", parent)
	local cf = CFrame.new(position) * CFrame.Angles(0, yaw, 0)
	Kit.box(m, cf * CFrame.new(0, 0.15, -8), Vector3.new(36, 0.3, 26), Color3.fromRGB(70, 70, 74), Enum.Material.Asphalt)
	Kit.building(m, cf * CFrame.new(0, 0, 10), { Size = Vector3.new(22, 11, 16), Loot = 2, Tier = "medium", Color = Color3.fromRGB(200, 196, 186), Roof = "Flat", Foundation = 4, Interior = "Shop" })
	Kit.box(m, cf * CFrame.new(0, 11, -10), Vector3.new(26, 1, 12), Color3.fromRGB(150, 60, 50), Enum.Material.Metal)
	for _, x in { -10, 10 } do
		Kit.box(m, cf * CFrame.new(x, 5.5, -10), Vector3.new(1, 11, 1), Color3.fromRGB(220, 220, 215), Enum.Material.Metal)
		Kit.box(m, cf * CFrame.new(x * 0.4, 2.3, -10), Vector3.new(1.8, 4.6, 2.6), Color3.fromRGB(220, 220, 215), Enum.Material.Metal)
	end
	local carCf = cf * CFrame.new(-12, 0, -16) * CFrame.Angles(0, math.rad(80), 0)
	Kit.car(m, carCf + Vector3.new(0, Kit.carHeight(groundAt, carCf) - carCf.Position.Y, 0))
end

-- Wooden power poles every so often along each road, with wires between them.
local function powerLines(parent: Instance)
	local m = Kit.model("PowerLines", parent)
	local wood = Color3.fromRGB(100, 80, 62)
	for _, s in IslandTerrain.roadSegments() do
		local a = Vector3.new(s.AX, 0, s.AZ)
		local b = Vector3.new(s.BX, 0, s.BZ)
		local dir = (b - a).Unit
		local side = Vector3.new(-dir.Z, 0, dir.X) * (IslandTerrain.RoadHalfWidth + 5)
		local len = (b - a).Magnitude
		local previousTop: Vector3? = nil
		for d = 60, len - 60, 70 do
			local p = a + dir * d + side
			local ok, h = isOpen(p.X, p.Z, 10, -IslandTerrain.RoadHalfWidth)
			if ok then
				local base = CFrame.lookAt(Vector3.new(p.X, h - 1, p.Z), Vector3.new(p.X, h - 1, p.Z) + dir)
				Kit.cylinder(m, base * CFrame.new(0, 11, 0), 24, 1, wood, Enum.Material.Wood)
				Kit.ghost(Kit.box(m, base * CFrame.new(0, 21.5, 0), Vector3.new(6, 0.5, 0.5), wood, Enum.Material.Wood))
				local top = (base * CFrame.new(0, 21.8, 0)).Position
				if previousTop and (top - previousTop).Magnitude < 90 then
					local mid = (top + previousTop) / 2
					local wire = Kit.box(m, CFrame.lookAt(mid, top), Vector3.new(0.15, 0.15, (top - previousTop).Magnitude), Color3.fromRGB(35, 35, 35))
					Kit.ghost(wire)
				end
				previousTop = top
			else
				previousTop = nil
			end
		end
	end
end

-- Cars left by the side of the roads, some on their side. Good cover when crossing.
local function roadCars(parent: Instance, count: number)
	local segments = IslandTerrain.roadSegments()
	for _ = 1, count do
		local s = segments[rng:NextInteger(1, #segments)]
		local t = rng:NextNumber(0.15, 0.85)
		local x, z = s.AX + (s.BX - s.AX) * t, s.AZ + (s.BZ - s.AZ) * t
		local dir = Vector3.new(s.BX - s.AX, 0, s.BZ - s.AZ).Unit
		local offset = Vector3.new(-dir.Z, 0, dir.X) * rng:NextNumber(-6, 6)
		local p = Vector3.new(x, 0, z) + offset
		local ok = isOpen(p.X, p.Z, 5, -IslandTerrain.RoadHalfWidth)
		if ok then
			local h = IslandTerrain.height(p.X, p.Z)
			local cf = CFrame.lookAt(Vector3.new(p.X, h, p.Z), Vector3.new(p.X, h, p.Z) + dir) * CFrame.Angles(0, rng:NextNumber(-0.5, 0.5), 0)
			cf = cf + Vector3.new(0, Kit.carHeight(groundAt, cf) - h, 0)
			Kit.car(parent, cf, nil, rng:NextNumber() < 0.5)
			Kit.addFootprint(cf, Vector3.new(8, 0, 16))
			if rng:NextNumber() < 0.4 then
				Kit.addSpot((cf * CFrame.new(6, 1.5, 0)).Position, "low")
			end
		end
	end
end

function Wilds.build(parent: Instance)
	local wilds = Kit.model("Wilds", parent)
	local forest = Kit.model("Forest", wilds)
	local undergrowth = Kit.model("Undergrowth", wilds)
	local rocks = Kit.model("Rocks", wilds)
	local buildings = Kit.model("Cabins", wilds)

	-- Cabins and sheds in the open, so crossing between places is worth it.
	scatter(COUNTS.Cabins, 50, 14, nil, function(p)
		local yaw = Kit.anyYaw()
		if rng:NextNumber() < 0.35 then
			Kit.building(buildings, CFrame.new(p) * yaw, {
				Size = Vector3.new(rng:NextInteger(18, 24), 11, rng:NextInteger(16, 20)),
				Loot = 2,
				Tier = "low",
				Color = Color3.fromRGB(rng:NextInteger(120, 175), rng:NextInteger(95, 130), rng:NextInteger(70, 100)),
				Foundation = 6,
			})
		else
			Kit.shed(buildings, CFrame.new(p) * yaw, "low", 6)
		end
		-- A couple of crates and a barrel around it.
		Kit.crate(buildings, CFrame.new(p + Vector3.new(rng:NextNumber(10, 14), -0.4, rng:NextNumber(-6, 6))) * Kit.anyYaw(), 4)
		if rng:NextNumber() < 0.5 then
			Kit.barrel(buildings, CFrame.new(p + Vector3.new(rng:NextNumber(-14, -10), -0.4, rng:NextNumber(-6, 6))))
		end
	end)

	-- Hamlets: two to four houses together with a yard, a car and a fence.
	scatter(COUNTS.Hamlets, 80, 16, nil, function(p)
		local m = Kit.model("Hamlet", buildings)
		local houses = rng:NextInteger(2, 4)
		local yaw = Kit.anyYaw()
		for i = 1, houses do
			local a = (i / houses) * math.pi * 2
			local offset = Vector3.new(math.cos(a) * 34, 0, math.sin(a) * 34)
			local pos = p + offset
			local h = groundAt(pos.X, pos.Z)
			local face = CFrame.lookAt(Vector3.new(pos.X, h, pos.Z), Vector3.new(p.X, h, p.Z))
			Kit.building(m, face, {
				Size = Vector3.new(rng:NextInteger(20, 26), 11, rng:NextInteger(22, 25)),
				Floors = if rng:NextNumber() < 0.5 then 2 else 1,
				Loot = 2,
				Tier = "low",
				Foundation = 8,
			})
		end
		local carCf = CFrame.new(p) * yaw
		Kit.car(m, carCf + Vector3.new(0, Kit.carHeight(groundAt, carCf) - p.Y, 0))
		Kit.addFootprint(carCf, Vector3.new(8, 0, 16))
		Kit.fence(m, p + (yaw * CFrame.new(-20, 0, 14)).Position, p + (yaw * CFrame.new(20, 0, 14)).Position)
	end)

	-- Ruins: broken stone walls to fight around.
	scatter(COUNTS.Ruins, 40, 14, nil, function(p)
		local m = Kit.model("Ruin", wilds)
		local cf = CFrame.new(p - Vector3.new(0, 1, 0)) * Kit.anyYaw()
		Kit.addFootprint(cf, Vector3.new(26, 0, 26))
		local stone = Color3.fromRGB(150, 145, 135)
		for i = 0, 3 do
			local side = cf * CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(0, 0, -11)
			local segments = rng:NextInteger(2, 4)
			for k = 1, segments do
				local x = -10 + (k - 0.5) * 20 / segments
				local hgt = rng:NextNumber(3, 10)
				Kit.box(m, side * CFrame.new(x, hgt / 2, 0), Vector3.new(20 / segments - rng:NextNumber(0.5, 2.5), hgt, 1.6), stone, Enum.Material.Cobblestone)
			end
		end
		Kit.addSpot((cf * CFrame.new(0, 2.5, 0)).Position, "medium")
		Kit.addSpot((cf * CFrame.new(5, 2.5, -4)).Position, "low")
	end)

	scatter(COUNTS.Camps, 40, 20, function(x, z)
		return forestDensity(x, z) > 0.15
	end, function(p)
		campsite(wilds, p)
	end)

	-- Crate stacks and hay out in the fields: loot and cover.
	scatter(COUNTS.CrateStacks, 20, 6, nil, function(p)
		local cf = CFrame.new(p - Vector3.new(0, 0.4, 0)) * Kit.anyYaw()
		Kit.addFootprint(cf, Vector3.new(12, 0, 12))
		if rng:NextNumber() < 0.5 then
			Kit.crate(wilds, cf, 5)
			Kit.crate(wilds, cf * CFrame.new(5.2, 0, 0), 5)
			Kit.crate(wilds, cf * CFrame.new(2.6, 5, 0), 4)
		else
			Kit.hayBale(wilds, cf)
			Kit.hayBale(wilds, cf * CFrame.new(0, 0, 5.5))
			Kit.hayBale(wilds, cf * CFrame.new(0, 4.5, 2.75))
		end
		Kit.addSpot(p + Vector3.new(0, 1.5, -6), "low")
	end)

	-- Roadside stops: next to roads, away from places.
	local segments = IslandTerrain.roadSegments()
	local stops = 0
	for i, s in segments do
		if stops >= COUNTS.RoadsideStops then
			break
		end
		if i % 2 == 1 then
			local dir = Vector3.new(s.BX - s.AX, 0, s.BZ - s.AZ)
			if dir.Magnitude > 400 then
				dir = dir.Unit
				local mid = Vector3.new((s.AX + s.BX) / 2, 0, (s.AZ + s.BZ) / 2) + Vector3.new(-dir.Z, 0, dir.X) * 32
				local ok, h = isOpen(mid.X, mid.Z, 60, 4)
				if ok then
					local yaw = math.atan2(-dir.Z, dir.X) -- front faces the road
					roadsideStop(wilds, Vector3.new(mid.X, h, mid.Z), yaw)
					stops += 1
				end
			end
		end
	end

	powerLines(wilds)
	roadCars(wilds, COUNTS.RoadCars)

	-- Nature goes in last, so it never grows inside a building.
	-- Trees: thick in the woods, a few dotted across the fields.
	scatter(COUNTS.Trees, 12, 4, function(x, z)
		local density = forestDensity(x, z)
		return (density > 0.1 or rng:NextNumber() < 0.18) and Kit.canPlant(x, z)
	end, function(p)
		local h = p.Y
		local kind = if h > 30 then "Pine" elseif forestDensity(p.X, p.Z) > 0.35 then Kit.pick({ "Pine", "Oak" }) else nil
		Kit.tree(forest, p - Vector3.new(0, 0.6, 0), kind)
	end)

	scatter(COUNTS.Bushes, 4, 2, nil, function(p)
		Kit.bush(undergrowth, p - Vector3.new(0, 0.5, 0))
	end)

	scatter(COUNTS.Rocks, 6, 3, nil, function(p)
		local big = rng:NextNumber() < 0.2
		Kit.rock(rocks, p - Vector3.new(0, 1, 0), if big then rng:NextNumber(10, 18) else rng:NextNumber(3, 8))
	end)

	scatter(COUNTS.Logs, 8, 3, function(x, z)
		return forestDensity(x, z) > 0
	end, function(p)
		Kit.fallenLog(undergrowth, CFrame.new(p - Vector3.new(0, 0.8, 0)) * Kit.anyYaw(), rng:NextNumber(10, 18))
	end)
end

return Wilds
