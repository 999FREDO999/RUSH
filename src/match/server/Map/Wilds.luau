--!strict
-- Everything between the named places: forests, bushes, rocks, fallen logs, cabins,
-- little roadside stops, power lines and abandoned cars. This is what stops the
-- open ground feeling empty, and gives cover when you move between places.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapLayout = require(ReplicatedStorage.Shared.MapLayout)
local Kit = require(script.Parent.Kit)
local IslandTerrain = require(script.Parent.IslandTerrain)
local Elevation = require(script.Parent.Elevation)

local Wilds = {}

local rng = Kit.rng
local SEA = MapLayout.SeaLevel

-- How many of each thing to place. Raise these for an even denser island.
local COUNTS = {
	Trees = 1700,
	Bushes = 1400,
	Rocks = 480,
	Logs = 120,
	Cabins = 60,
	Hamlets = 15,
	Ruins = 12,
	Camps = 16,
	RoadsideStops = 12,
	RoadCars = 50,
	CrateStacks = 90,
	Farmsteads = 7,
	Scrapyards = 4,
	Nurseries = 4,
	WaterTowers = 6,
}

-- Trees, bushes and rocks may also grow in the outer part of these places (as a fraction
-- of the place's radius), so their edges blend into the countryside.
local NATURE_INSIDE = {
	Mall = 0.9,
	Power = 0.85,
	Tower = 0.7,
	Camp = 0.6,
	Sawmill = 0.85,
	Suburb = 0.92,
	Lighthouse = 0.85,
} :: { [string]: number }

-- Forests grow where this noise is high, so trees come in woods and clearings, not evenly.
-- Woods follow the real landform (Elevation.luau), like on the downs: trees fill the valleys
-- and hollows and cling to the steep scarps; the high open tops stay mostly grass.
local function forestDensity(x: number, z: number): number
	local n = math.noise(x / 260 + 5.3, z / 260 + 1.7) + math.noise(x / 90 + 2.1, z / 90 + 8.4) * 0.3
	local valley = math.clamp(Elevation.valley(x, z) / 8, -0.4, 0.45)
	local high = if Elevation.height(x, z) > 36 then -0.35 else 0
	local scarp = if Elevation.slope(x, z) > 18 then 0.15 else 0
	return n + valley + high + scarp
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
-- nature = true lets trees and bushes into the outer edge of some places.
local function isOpen(x: number, z: number, placeMargin: number, roadMargin: number, nature: boolean?): (boolean, number)
	for _, place in MapLayout.Places do
		local dx, dz = x - place.Position.X, z - place.Position.Z
		local inside = if nature then NATURE_INSIDE[place.Kind] or 1 else 1
		if dx * dx + dz * dz < (place.Radius * inside + placeMargin) ^ 2 then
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
local function scatter(count: number, placeMargin: number, roadMargin: number, accept: ((number, number) -> boolean)?, make: (Vector3) -> (), nature: boolean?)
	local placed, tries = 0, 0
	while placed < count and tries < count * 25 do
		tries += 1
		local x, z = randomPoint()
		local ok, h = isOpen(x, z, placeMargin, roadMargin, nature)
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


-- True if the ground within r of (x, z) is within tol studs of flat.
local function flatEnough(x: number, z: number, r: number, tol: number): boolean
	local lo, hi = math.huge, -math.huge
	for i = 0, 8 do
		local a = i / 8 * math.pi * 2
		local d = if i == 8 then 0 else r
		local h = groundAt(x + math.cos(a) * d, z + math.sin(a) * d)
		lo, hi = math.min(lo, h), math.max(hi, h)
	end
	return hi - lo <= tol
end

-- A farmstead: farmhouse, barn, silo, tractor, a fenced paddock and hay. Sometimes a
-- glasshouse or a water tower.
local function farmstead(parent: Instance, p: Vector3)
	local m = Kit.model("Farmstead", parent)
	local base = CFrame.new(p) * Kit.anyYaw()
	local function onGround(local_: CFrame): CFrame
		local w = base * local_
		return CFrame.new(w.X, groundAt(w.X, w.Z), w.Z) * (w - w.Position)
	end
	Kit.building(m, onGround(CFrame.new(-22, 0, -14)), { Size = Vector3.new(24, 11, 20), Floors = 2, Loot = 2, Tier = "medium", Foundation = 6, Interior = "Home" })
	Kit.building(m, onGround(CFrame.new(22, 0, -8) * CFrame.Angles(0, math.rad(90), 0)), {
		Size = Vector3.new(30, 15, 24),
		Loot = 3,
		Tier = "medium",
		Color = Color3.fromRGB(130, 52, 44),
		RoofColor = Color3.fromRGB(70, 70, 74),
		Roof = "Gable",
		Material = Enum.Material.WoodPlanks,
		DoorWidth = 12,
		Interior = "Warehouse",
		Foundation = 6,
	})
	Kit.silo(m, onGround(CFrame.new(42, -1, 18)))
	Kit.addFootprint(onGround(CFrame.new(42, 0, 18)), Vector3.new(12, 0, 12))
	Kit.tractor(m, onGround(CFrame.new(4, 0, 6) * Kit.anyYaw()))
	Kit.addFootprint(onGround(CFrame.new(4, 0, 6)), Vector3.new(8, 0, 10))
	-- Paddock fence and hay bales.
	local corners = { Vector3.new(-30, 0, 14), Vector3.new(8, 0, 14), Vector3.new(8, 0, 44), Vector3.new(-30, 0, 44) }
	for i = 1, 4 do
		local a = (base * CFrame.new(corners[i])).Position
		local b = (base * CFrame.new(corners[i % 4 + 1])).Position
		Kit.fence(m, Vector3.new(a.X, groundAt(a.X, a.Z), a.Z), Vector3.new(b.X, groundAt(b.X, b.Z), b.Z))
	end
	for _ = 1, 3 do
		Kit.hayBale(m, onGround(CFrame.new(rng:NextNumber(-24, 2), -0.3, rng:NextNumber(20, 38)) * Kit.anyYaw()))
	end
	Kit.addFootprint(base * CFrame.new(-11, 0, 29), Vector3.new(38, 0, 30))
	if rng:NextNumber() < 0.5 then
		Kit.greenhouse(m, onGround(CFrame.new(-40, 0, -46)), 18, 12, "medium")
	else
		Kit.waterTower(m, onGround(CFrame.new(-44, 0, -44)), "medium")
	end
	Kit.addSpot((onGround(CFrame.new(0, 1.5, -2))).Position, "low")
end

-- A scrapyard: a metal fence around piles of wrecked cars, tyres, a container and an office.
local function scrapyard(parent: Instance, p: Vector3)
	local m = Kit.model("Scrapyard", parent)
	local base = CFrame.new(p) * Kit.anyYaw()
	Kit.addFootprint(base, Vector3.new(70, 0, 56))
	local sheet = Color3.fromRGB(110, 104, 96)
	-- Corrugated fence with a gate gap at the front.
	for i = 0, 3 do
		local side = base * CFrame.Angles(0, i * math.pi / 2, 0)
		local half = if i % 2 == 0 then 28 else 35
		local length = if i % 2 == 0 then 70 else 56
		for x = -length / 2 + 3, length / 2 - 3, 6 do
			if not (i == 0 and math.abs(x) < 8) then
				local w = side * CFrame.new(x, 0, -half)
				local h = groundAt(w.X, w.Z)
				Kit.box(m, CFrame.new(w.X, h + 3.5, w.Z) * (w - w.Position), Vector3.new(6.1, 8, 0.3), sheet:Lerp(Color3.fromRGB(130, 90, 60), rng:NextNumber(0, 0.5)), Enum.Material.CorrodedMetal)
			end
		end
	end
	-- Wrecks: some in pairs, one on top of another.
	for i = 1, 7 do
		local local_ = CFrame.new(rng:NextNumber(-26, 26), 0, rng:NextNumber(-8, 20)) * Kit.anyYaw()
		local w = base * local_
		local cf = CFrame.new(w.X, groundAt(w.X, w.Z), w.Z) * (w - w.Position)
		Kit.car(m, cf, Color3.fromRGB(90, 70, 55):Lerp(Color3.fromRGB(70, 75, 80), rng:NextNumber()), true)
		if i <= 2 then
			-- Resting on the roof of the one below (so it is not snapped to the ground).
			Kit.car(m, cf * CFrame.new(0, 4.3, 0) * CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), 0), nil, true)
			table.remove(Kit.toSettle)
		end
	end
	for _ = 1, 4 do
		local w = base * CFrame.new(rng:NextNumber(-30, 30), 0, rng:NextNumber(-24, 24))
		Kit.tyrePile(m, CFrame.new(w.X, groundAt(w.X, w.Z) - 0.2, w.Z))
	end
	local cw = base * CFrame.new(-24, 0, -18) * CFrame.Angles(0, math.rad(90), 0)
	Kit.container(m, CFrame.new(cw.X, groundAt(cw.X, cw.Z) - 0.3, cw.Z) * (cw - cw.Position), "medium")
	local ow = base * CFrame.new(24, 0, -18)
	Kit.shed(m, CFrame.new(ow.X, groundAt(ow.X, ow.Z), ow.Z) * (ow - ow.Position), "medium", 4)
	Kit.addSpot((base * CFrame.new(0, 1.5, 0)).Position, "medium")
	Kit.addSpot((base * CFrame.new(10, 1.5, 14)).Position, "low")
end

-- A plant nursery: a few glasshouses, a potting shed and sometimes a water tower.
local function nursery(parent: Instance, p: Vector3)
	local m = Kit.model("Nursery", parent)
	local base = CFrame.new(p) * Kit.anyYaw()
	for i = 0, rng:NextInteger(1, 2) do
		local w = base * CFrame.new(-24 + i * 24, 0, 0)
		Kit.greenhouse(m, CFrame.new(w.X, groundAt(w.X, w.Z) - 0.3, w.Z) * (w - w.Position), 20, 14, "low")
	end
	local sw = base * CFrame.new(0, 0, 22) * CFrame.Angles(0, math.pi, 0)
	Kit.shed(m, CFrame.new(sw.X, groundAt(sw.X, sw.Z), sw.Z) * (sw - sw.Position), "low", 4)
	if rng:NextNumber() < 0.4 then
		local tw = base * CFrame.new(36, 0, 22)
		Kit.waterTower(m, CFrame.new(tw.X, groundAt(tw.X, tw.Z), tw.Z), "medium")
	end
end

-- Cars left by the side of the roads, some on their side. Good cover when crossing.
local function roadCars(parent: Instance, count: number)
	local segments = IslandTerrain.roadSegments()
	if #segments == 0 then
		return -- no roads between places (MapLayout.UseRoads = false)
	end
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
				Size = Vector3.new(rng:NextInteger(22, 26), 12, rng:NextInteger(20, 24)),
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
			local offset = Vector3.new(math.cos(a) * 38, 0, math.sin(a) * 38)
			local pos = p + offset
			local h = groundAt(pos.X, pos.Z)
			local face = CFrame.lookAt(Vector3.new(pos.X, h, pos.Z), Vector3.new(p.X, h, p.Z))
			Kit.building(m, face, {
				Size = Vector3.new(rng:NextInteger(24, 28), 12, rng:NextInteger(24, 28)),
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

	-- Farmsteads, scrapyards, plant nurseries and water towers fill the gaps between places.
	scatter(COUNTS.Farmsteads, 90, 20, function(x, z)
		return flatEnough(x, z, 45, 8) and forestDensity(x, z) < 0.2
	end, function(p)
		farmstead(buildings, p)
	end)
	scatter(COUNTS.Scrapyards, 70, 16, function(x, z)
		return flatEnough(x, z, 36, 5)
	end, function(p)
		scrapyard(buildings, p)
	end)
	scatter(COUNTS.Nurseries, 60, 14, function(x, z)
		return flatEnough(x, z, 34, 4)
	end, function(p)
		nursery(buildings, p)
	end)
	scatter(COUNTS.WaterTowers, 40, 14, function(x, z)
		return flatEnough(x, z, 12, 3)
	end, function(p)
		Kit.waterTower(buildings, CFrame.new(p) * Kit.anyYaw(), "medium")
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
	end, true)

	scatter(COUNTS.Bushes, 4, 2, nil, function(p)
		Kit.bush(undergrowth, p - Vector3.new(0, 0.5, 0))
	end, true)

	scatter(COUNTS.Rocks, 6, 3, nil, function(p)
		local big = rng:NextNumber() < 0.2
		Kit.rock(rocks, p - Vector3.new(0, 1, 0), if big then rng:NextNumber(10, 18) else rng:NextNumber(3, 8))
	end, true)

	scatter(COUNTS.Logs, 8, 3, function(x, z)
		return forestDensity(x, z) > 0
	end, function(p)
		Kit.fallenLog(undergrowth, CFrame.new(p - Vector3.new(0, 0.8, 0)) * Kit.anyYaw(), rng:NextNumber(10, 18))
	end)

	-- Terrain detail: rocky outcrops poking out of the steep scarps, and small patches of
	-- wildflowers in the open meadows. Uses its own Random so nothing above moves.
	local extra = Random.new(9127)
	local rockColor = Color3.fromRGB(150, 146, 136)
	local flowerColors = { Color3.fromRGB(228, 224, 210), Color3.fromRGB(214, 196, 110), Color3.fromRGB(168, 150, 190), Color3.fromRGB(196, 120, 110) }
	local outcrops, patches, tries = 0, 0, 0
	while (outcrops < 70 or patches < 110) and tries < 9000 do
		tries += 1
		if tries % 400 == 0 then
			task.wait()
		end
		local a = extra:NextNumber(0, math.pi * 2)
		local d = math.sqrt(extra:NextNumber()) * MapLayout.Radius
		local x, z = MapLayout.Center.X + math.cos(a) * d, MapLayout.Center.Z + math.sin(a) * d
		local ok = isOpen(x, z, 10, 4, true)
		if not ok then
			continue
		end
		local slope = Elevation.slope(x, z)
		if slope > 24 and outcrops < 70 then
			outcrops += 1
			local m = Kit.model("Outcrop", rocks)
			-- A few flat, tilted chalk slabs stepping down the slope.
			for i = 1, extra:NextInteger(3, 5) do
				local s = extra:NextNumber(4, 9)
				local p = Vector3.new(x + extra:NextNumber(-6, 6), 0, z + extra:NextNumber(-6, 6))
				p = Vector3.new(p.X, groundAt(p.X, p.Z) - s * 0.25, p.Z)
				local shade = extra:NextNumber(-0.06, 0.04)
				local c = Color3.new(rockColor.R + shade, rockColor.G + shade, rockColor.B + shade)
				local cf = CFrame.new(p) * CFrame.Angles(extra:NextNumber(-0.4, 0.4), extra:NextNumber(0, math.pi * 2), extra:NextNumber(-0.4, 0.4))
				Kit.box(m, cf, Vector3.new(s * extra:NextNumber(1, 1.6), s * extra:NextNumber(0.5, 0.8), s), c, Enum.Material.Limestone)
			end
		elseif slope < 10 and patches < 110 and forestDensity(x, z) < 0.05 and Kit.canPlant(x, z) then
			patches += 1
			local m = Kit.model("Flowers", undergrowth)
			local color = flowerColors[extra:NextInteger(1, #flowerColors)]
			for _ = 1, extra:NextInteger(5, 8) do
				local fx, fz = x + extra:NextNumber(-3.5, 3.5), z + extra:NextNumber(-3.5, 3.5)
				local fy = groundAt(fx, fz)
				local stem = extra:NextNumber(0.8, 1.5)
				Kit.ghost(Kit.box(m, CFrame.new(fx, fy + stem / 2, fz), Vector3.new(0.12, stem, 0.12), Color3.fromRGB(70, 96, 50), Enum.Material.Grass)).CastShadow = false
				Kit.ghost(Kit.box(m, CFrame.new(fx, fy + stem, fz) * CFrame.Angles(0, extra:NextNumber(0, 3), 0), Vector3.new(0.5, 0.15, 0.5), color, Enum.Material.SmoothPlastic)).CastShadow = false
			end
		end
	end
end

return Wilds
