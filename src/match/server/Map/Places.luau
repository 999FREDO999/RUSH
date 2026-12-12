--!strict
-- Builds every named place on the island. Each Kind in MapLayout has a builder here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapLayout = require(ReplicatedStorage.Shared.MapLayout)
local Kit = require(script.Parent.Kit)
local IslandTerrain = require(script.Parent.IslandTerrain)
local OldTown = require(script.Parent.OldTown)
local MapleGrove = require(script.Parent.MapleGrove)

local Places = {}

local rng = Kit.rng
local C = Kit.Colors
local M = Enum.Material
local box, cylinder, ball, log, model = Kit.box, Kit.cylinder, Kit.ball, Kit.log, Kit.model
local addSpot = Kit.addSpot

type Place = MapLayout.Place

local ROAD = Color3.fromRGB(64, 64, 70)
local LINE = Color3.fromRGB(240, 220, 120)

local function ground(x: number, z: number): number
	return (IslandTerrain.height(x, z))
end

-- Flat CFrame at the place's ground, plus an offset.
local function at(place: Place, x: number, z: number, yawDegrees: number?): CFrame
	return CFrame.new(place.Position + Vector3.new(x, 0, z)) * CFrame.Angles(0, math.rad(yawDegrees or 0), 0)
end

-- Yaw (degrees) that turns a building's front (-Z) to face from (x, z) toward (tx, tz).
local function faceToward(x: number, z: number, tx: number, tz: number): number
	return math.deg(math.atan2(x - tx, z - tz))
end

-- A road made of parts, with a dashed middle line. Runs along the cframe's Z axis.
-- lift raises it a touch so crossing roads don't flicker where they overlap.
local function roadStrip(parent: Instance, cframe: CFrame, length: number, width: number, lift: number?)
	local y = 0.15 + (lift or 0)
	box(parent, cframe * CFrame.new(0, y, 0), Vector3.new(width, 0.3, length), ROAD, M.Asphalt)
	for z = -length / 2 + 4, length / 2 - 4, 12 do
		Kit.ghost(box(parent, cframe * CFrame.new(0, y + 0.17, z), Vector3.new(0.6, 0.05, 5), LINE))
	end
end

-- Walks from a point outward (away from the island center) until the ground is under the sea.
-- Returns how far it walked, and the outward direction.
local function findShore(from: Vector3): (number, Vector3)
	local out = Vector3.new(from.X - MapLayout.Center.X, 0, from.Z - MapLayout.Center.Z).Unit
	for d = 0, 600, 4 do
		local p = from + out * d
		if ground(p.X, p.Z) < MapLayout.SeaLevel - 0.5 then
			return d, out
		end
	end
	return 600, out
end

-- A little boat floating at the water line, front facing -Z.
local function boat(parent: Instance, cframe: CFrame, color: Color3)
	local m = model("Boat", parent)
	local y = MapLayout.SeaLevel
	local cf = CFrame.new(cframe.X, y, cframe.Z) * (cframe - cframe.Position)
	box(m, cf * CFrame.new(0, 1, 2), Vector3.new(8, 3, 14), color, M.Wood)
	Kit.wedge(m, cf * CFrame.new(0, 1, -7) * CFrame.Angles(0, math.pi, 0), Vector3.new(8, 3, 4), color, M.Wood)
	box(m, cf * CFrame.new(0, 2.6, 2), Vector3.new(7, 0.3, 13), C.Wood, M.WoodPlanks)
	box(m, cf * CFrame.new(0, 5, 5), Vector3.new(5, 4.5, 5), C.Trim)
	box(m, cf * CFrame.new(0, 7.4, 5), Vector3.new(6, 0.4, 6), color)
	addSpot((cf * CFrame.new(0, 4, -1)).Position, "medium")
end

-- A wooden pier from the land out over the water. cframe at the land end, pointing -Z.
local function pier(parent: Instance, cframe: CFrame, length: number, width: number)
	local m = model("Pier", parent)
	local deckY = MapLayout.SeaLevel + 4
	local cf = CFrame.new(cframe.X, deckY, cframe.Z) * (cframe - cframe.Position)
	box(m, cf * CFrame.new(0, 0, -length / 2), Vector3.new(width, 1, length), C.Wood, M.WoodPlanks)
	for z = 0, length, 12 do
		for _, x in { -width / 2 + 0.6, width / 2 - 0.6 } do
			cylinder(m, cf * CFrame.new(x, -6, -z), 12, 1.2, C.DarkWood, M.Wood)
		end
	end
	return cf
end

---------------------------------------------------------------------------
-- Old Town: a planned town on a street grid. 3 x 3 blocks separated by streets with
-- pavements. Houses sit in rows facing the street with front gardens and back yards,
-- the two middle blocks are a high street of shops, and the centre is the town square.
---------------------------------------------------------------------------

local STREET_LINES = { -180, -60, 60, 180 }
local STREET_W = 14
local BLOCK_HALF = 53 -- from block centre to the street edge
local PAVE_W = 4
local LOT_HALF = BLOCK_HALF - PAVE_W -- 49: the buildable part of a block
local PAVEMENT = Color3.fromRGB(168, 164, 156)
local KERB = Color3.fromRGB(130, 128, 124)
local LAWN = Color3.fromRGB(96, 128, 70)

-- Yaw that turns a building's front (-Z) toward one side of its block.
local SIDE_YAW = { N = 0, S = 180, W = 90, E = -90 }

local function sideFrame(block: CFrame, side: string, along: number, depth: number): CFrame
	-- depth = distance from the block centre toward that side.
	if side == "N" then
		return block * CFrame.new(along, 0, -depth) * CFrame.Angles(0, math.rad(SIDE_YAW.N), 0)
	elseif side == "S" then
		return block * CFrame.new(-along, 0, depth) * CFrame.Angles(0, math.rad(SIDE_YAW.S), 0)
	elseif side == "W" then
		return block * CFrame.new(-depth, 0, -along) * CFrame.Angles(0, math.rad(SIDE_YAW.W), 0)
	end
	return block * CFrame.new(depth, 0, along) * CFrame.Angles(0, math.rad(SIDE_YAW.E), 0)
end

local function pavementRing(m: Instance, block: CFrame, rundown: boolean?)
	local len = BLOCK_HALF * 2
	for _, side in { "N", "S" } do
		local cf = sideFrame(block, side, 0, BLOCK_HALF - PAVE_W / 2)
		box(m, cf * CFrame.new(0, 0.3, 0), Vector3.new(len, 0.6, PAVE_W), PAVEMENT, M.Concrete)
		box(m, cf * CFrame.new(0, 0.32, -PAVE_W / 2 + 0.2), Vector3.new(len, 0.6, 0.4), KERB, M.Concrete)
	end
	for _, side in { "W", "E" } do
		local cf = sideFrame(block, side, 0, BLOCK_HALF - PAVE_W / 2)
		box(m, cf * CFrame.new(0, 0.3, 0), Vector3.new(len - PAVE_W * 2, 0.6, PAVE_W), PAVEMENT, M.Concrete)
		box(m, cf * CFrame.new(0, 0.32, -PAVE_W / 2 + 0.2), Vector3.new(len - PAVE_W * 2 - 0.1, 0.6, 0.4), KERB, M.Concrete)
	end
	-- Street lamps along every side.
	for _, side in { "N", "S", "W", "E" } do
		for _, along in { -36, 0, 36 } do
			if not rundown then
				Kit.lamp(m, sideFrame(block, side, along, BLOCK_HALF - 1.2))
			elseif rng:NextNumber() < 0.55 then
				-- Old Town: half the lamps are gone, the rest lean where cars hit them.
				local lean = CFrame.Angles(math.rad(rng:NextNumber(-12, 12)), 0, math.rad(rng:NextNumber(-12, 12)))
				Kit.lamp(m, sideFrame(block, side, along, BLOCK_HALF - 1.2) * lean)
			end
		end
	end
end

local function houseRow(m: Instance, block: CFrame, tier: string)
	-- Back yards: lawn over the whole inside of the block.
	box(m, block * CFrame.new(0, 0.15, 0), Vector3.new(LOT_HALF * 2, 0.3, LOT_HALF * 2), LAWN, M.Grass)
	-- One roomy house per side (bigger houses fit their furniture properly).
	for _, side in { "N", "S", "W", "E" } do
		for _, along in { 0 } do
			-- 30 wide, 24 deep; the front stays on the same line as before.
			local lot = sideFrame(block, side, along, LOT_HALF - 5 - 12)
			local tall = rng:NextNumber() < 0.6
			Kit.building(m, lot, {
				Size = Vector3.new(30, 12, 24),
				Floors = if tall then 2 else 1,
				Loot = 3,
				Tier = tier,
				Roof = "Gable",
			})
			-- Front garden: path to the door, a low fence with a gap for the gate, a bush.
			local front = lot * CFrame.new(0, 0, -12)
			box(m, front * CFrame.new(0, 0.32, -2.5), Vector3.new(3, 0.1, 5), PAVEMENT, M.Concrete)
			Kit.fence(m, (front * CFrame.new(-14, 0, -4.6)).Position, (front * CFrame.new(-2, 0, -4.6)).Position, Color3.fromRGB(230, 228, 220))
			Kit.fence(m, (front * CFrame.new(2, 0, -4.6)).Position, (front * CFrame.new(14, 0, -4.6)).Position, Color3.fromRGB(230, 228, 220))
			Kit.bush(m, (front * CFrame.new(-8, 0, -2)).Position, 0.7)
			Kit.bush(m, (front * CFrame.new(8, 0, -2)).Position, 0.7)
		end
	end
	-- Fences splitting the back yards, a shed and a washing line.
	-- Back yards meet in the middle: fences on the diagonals, a shed, a crate and a barrel.
	for _, s in { -1, 1 } do
		Kit.fence(m, (block * CFrame.new(s * 2, 0, -15)).Position, (block * CFrame.new(s * 2, 0, 15)).Position)
	end
	Kit.shed(m, block * CFrame.new(-11, 0, 0) * Kit.randomYaw(), tier)
	Kit.crate(m, block * CFrame.new(9, 0, -6) * Kit.anyYaw(), 4)
	Kit.barrel(m, block * CFrame.new(8, 0, 7))
end

local SHOP_SIGNS = {
	Color3.fromRGB(150, 50, 45),
	Color3.fromRGB(45, 80, 120),
	Color3.fromRGB(60, 100, 70),
	Color3.fromRGB(120, 95, 50),
	Color3.fromRGB(90, 60, 100),
}

local function shopRow(m: Instance, block: CFrame, tier: string)
	box(m, block * CFrame.new(0, 0.15, 0), Vector3.new(LOT_HALF * 2, 0.3, LOT_HALF * 2), Color3.fromRGB(120, 118, 114), M.Asphalt)
	local rows: { [string]: { number } } = {
		N = { -33.9, -11.3, 11.3, 33.9 },
		S = { -33.9, -11.3, 11.3, 33.9 },
		W = { -11.3, 11.3 },
		E = { -11.3, 11.3 },
	}
	for side, alongs in rows do
		for _, along in alongs do
			local lot = sideFrame(block, side, along, LOT_HALF - 9)
			local sign = Kit.pick(SHOP_SIGNS)
			local shop = Kit.building(m, lot, {
				Size = Vector3.new(22, 12, 18),
				Floors = 2,
				Loot = 2,
				Tier = tier,
				Roof = "Flat",
				Interior = "Shop",
				DoorWidth = 7,
				RoofColor = Color3.fromRGB(90, 90, 95),
			})
			-- Shop front: a striped awning and a sign board.
			box(shop, lot * CFrame.new(0, 10.6, -10.4), Vector3.new(20, 0.4, 3), sign, M.Fabric)
			box(shop, lot * CFrame.new(0, 12.2, -9.15), Vector3.new(14, 2.2, 0.3), sign:Lerp(Color3.new(0, 0, 0), 0.3), M.SmoothPlastic)
		end
	end
	-- Delivery yard behind the shops.
	for _ = 1, 4 do
		Kit.crate(m, block * CFrame.new(rng:NextNumber(-18, 18), 0, rng:NextNumber(-12, 12)) * Kit.anyYaw(), 4)
	end
	Kit.car(m, block * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, math.rad(90), 0))
	addSpot((block * CFrame.new(-8, 1.8, 6)).Position, tier)
end

local function townSquare(m: Instance, block: CFrame, tier: string)
	box(m, block * CFrame.new(0, 0.2, 0), Vector3.new(LOT_HALF * 2, 0.4, LOT_HALF * 2), Color3.fromRGB(176, 170, 158), M.Cobblestone)
	-- Fountain.
	cylinder(m, block * CFrame.new(0, 1.2, 0), 1.6, 24, C.Concrete, M.Concrete)
	local water = cylinder(m, block * CFrame.new(0, 1.9, 0), 0.4, 21, Color3.fromRGB(70, 110, 130), M.Glass)
	water.Transparency = 0.3
	cylinder(m, block * CFrame.new(0, 4.5, 0), 5, 3, C.Concrete, M.Concrete)
	cylinder(m, block * CFrame.new(0, 7.2, 0), 0.6, 8, C.Concrete, M.Concrete)
	-- Lawns with trees in the four corners, benches facing the fountain.
	for i = 0, 3 do
		local corner = block * CFrame.Angles(0, i * math.pi / 2, 0)
		box(m, corner * CFrame.new(30, 0.45, 30), Vector3.new(28, 0.3, 28), LAWN, M.Grass)
		Kit.oak(m, (corner * CFrame.new(32, 0.6, 32)).Position, 0.9)
		Kit.bench(m, corner * CFrame.new(0, 0.4, 17) * CFrame.Angles(0, math.pi, 0))
		Kit.lamp(m, corner * CFrame.new(16, 0.4, 16))
	end
	-- Bandstand: a little round roof on posts, with loot.
	local stand = block * CFrame.new(0, 0, -32)
	cylinder(m, stand * CFrame.new(0, 1, 0), 1.2, 16, C.Concrete, M.Concrete)
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		box(m, stand * CFrame.new(math.cos(a) * 6.5, 5.5, math.sin(a) * 6.5), Vector3.new(0.6, 8, 0.6), C.Trim)
	end
	cylinder(m, stand * CFrame.new(0, 9.7, 0), 0.6, 17, Color3.fromRGB(70, 80, 100))
	addSpot((stand * CFrame.new(0, 2.8, 0)).Position, tier)
	addSpot((block * CFrame.new(14, 1.8, 0)).Position, tier)
	addSpot((block * CFrame.new(-14, 1.8, 0)).Position, tier)
end

local function gasStation(m: Instance, block: CFrame, tier: string)
	box(m, block * CFrame.new(0, 0.15, 0), Vector3.new(LOT_HALF * 2, 0.3, LOT_HALF * 2), Color3.fromRGB(70, 70, 74), M.Asphalt)
	local canopy = block * CFrame.new(0, 0, -20)
	box(m, canopy * CFrame.new(0, 13, 0), Vector3.new(40, 1.4, 20), Color3.fromRGB(200, 200, 196), M.Metal)
	box(m, canopy * CFrame.new(0, 13.9, 0), Vector3.new(40.4, 0.6, 20.4), Color3.fromRGB(150, 50, 45), M.Metal)
	for _, x in { -14, 0, 14 } do
		box(m, canopy * CFrame.new(x, 6.2, 0), Vector3.new(1.2, 12.4, 1.2), C.Trim, M.Metal)
		box(m, canopy * CFrame.new(x, 2.4, 3), Vector3.new(2, 4.8, 3), Color3.fromRGB(200, 200, 196), M.Metal)
	end
	Kit.car(m, canopy * CFrame.new(-7, 0.3, 4))
	Kit.building(m, block * CFrame.new(0, 0, 24) * CFrame.Angles(0, 0, 0), { Size = Vector3.new(30, 12, 18), Loot = 3, Tier = tier, Roof = "Flat", Interior = "Shop", Color = Color3.fromRGB(205, 200, 190) })
	addSpot((canopy * CFrame.new(7, 1.8, 4)).Position, tier)
end

-- Old Town is old and abandoned (FREDO): rubble and broken kerbs in the streets, burnt-out
-- wrecks and barricades to hide behind, weeds pushing up along the kerbs. All of it sits on
-- the streets (never inside buildings), so it also gives cover in street fights.
local RUBBLE = { Color3.fromRGB(120, 116, 108), Color3.fromRGB(96, 84, 74), Color3.fromRGB(132, 92, 72), Color3.fromRGB(80, 78, 74) }
local WEEDS = { Color3.fromRGB(78, 92, 54), Color3.fromRGB(96, 104, 60), Color3.fromRGB(70, 80, 50) }

local function decayTown(m: Instance, place: Place)
	local function streetSpot(): (number, number, number)
		-- A random point on one of the streets: (x, z, yaw along the street).
		local v = STREET_LINES[rng:NextInteger(1, #STREET_LINES)]
		local d = rng:NextNumber(-175, 175)
		local across = rng:NextNumber(-8.5, 8.5)
		if rng:NextNumber() < 0.5 then
			return v + across, d, 0
		end
		return d, v + across, 90
	end
	-- Rubble heaps: a few broken blocks leaning on each other.
	for _ = 1, 46 do
		local x, z, yaw = streetSpot()
		local base = at(place, x, z, yaw + rng:NextNumber(-40, 40))
		for _ = 1, rng:NextInteger(3, 6) do
			local s = Vector3.new(rng:NextNumber(0.8, 3.2), rng:NextNumber(0.5, 1.6), rng:NextNumber(0.8, 2.6))
			local p = box(m, base * CFrame.new(rng:NextNumber(-2.2, 2.2), 0.4 + s.Y / 2 - 0.3, rng:NextNumber(-2.2, 2.2))
				* CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, math.pi), rng:NextNumber(-0.4, 0.4)), s, Kit.pick(RUBBLE), if rng:NextNumber() < 0.5 then M.Concrete else M.Brick)
			if s.Magnitude < 2.2 then
				Kit.ghost(p)
			end
		end
	end
	-- Burnt-out wrecks across the road, at odd angles: good cover.
	for _ = 1, 9 do
		local x, z, yaw = streetSpot()
		local wreck = Kit.car(m, at(place, x, z, yaw + rng:NextNumber(-55, 55)) * CFrame.new(0, 0.3, 0), Color3.fromRGB(46, 40, 36), true)
		for _, d in wreck:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 0.5 and d.Material ~= M.Glass then
				d.Color = d.Color:Lerp(Color3.fromRGB(38, 34, 30), 0.7)
				d.Material = if d.Material == M.Glass then d.Material else M.CorrodedMetal
			elseif d:IsA("BasePart") and d.Material == M.Glass then
				d.Transparency = 1 -- windows long gone
			end
		end
	end
	-- Barricades at some junctions: crates, barrels and tyres.
	for i, v in STREET_LINES do
		local w = STREET_LINES[(i % #STREET_LINES) + 1]
		local base = at(place, v, w + (if rng:NextNumber() < 0.5 then 16 else -16), rng:NextNumber(-20, 20))
		Kit.crate(m, base * CFrame.new(-3, 0, 0) * Kit.anyYaw(), 4)
		Kit.crate(m, base * CFrame.new(1, 0, 0.5) * Kit.anyYaw(), 4)
		Kit.barrel(m, base * CFrame.new(4, 0, -1), Color3.fromRGB(90, 60, 40))
		Kit.tyrePile(m, base * CFrame.new(0, 0, 3))
	end
	-- Weeds along the kerbs.
	for _ = 1, 160 do
		local v = STREET_LINES[rng:NextInteger(1, #STREET_LINES)]
		local d = rng:NextNumber(-178, 178)
		local side = if rng:NextNumber() < 0.5 then 1 else -1
		local edge = v + side * rng:NextNumber(6.2, 7.4)
		local x, z = if rng:NextNumber() < 0.5 then edge else d, if rng:NextNumber() < 0.5 then d else edge
		local s = rng:NextNumber(0.6, 1.5)
		Kit.ghost(box(m, at(place, x, z, rng:NextNumber(0, 90)) * CFrame.new(0, 0.35 + s * 0.3, 0), Vector3.new(s * 1.6, s * 0.6, s * 1.4), Kit.pick(WEEDS), M.LeafyGrass))
	end
end

local function buildTown(place: Place)
	local m = model(place.Name)
	if place.Style == "Rundown" then
		-- Old Town has its own layout now (winding streets and landmarks, see OldTown.luau).
		OldTown.build(place, m)
		return
	end
	local extent = 191
	-- Streets: north-south ones, then east-west ones sitting a hair higher where they cross.
	for _, v in STREET_LINES do
		roadStrip(m, at(place, v, 0), extent * 2, STREET_W)
		roadStrip(m, at(place, 0, v, 90), extent * 2, STREET_W, 0.04)
		-- Zebra crossings next to each junction.
		for _, w in STREET_LINES do
			for k = -2, 2 do
				Kit.ghost(box(m, at(place, v + k * 2.6, w - 12) * CFrame.new(0, 0.37, 0), Vector3.new(1.3, 0.05, 6), Color3.fromRGB(225, 225, 220)))
			end
		end
	end
	-- Parked cars along the kerbs, facing along the street.
	for _, v in STREET_LINES do
		for d = -170, 170, 24 do
			local nearJunction = false
			for _, w in STREET_LINES do
				if math.abs(d - w) < 16 then
					nearJunction = true
				end
			end
			if not nearJunction and rng:NextNumber() < 0.22 then
				local s = if rng:NextNumber() < 0.5 then 1 else -1
				Kit.car(m, at(place, v + s * 4.2, d, if s > 0 then 0 else 180) * CFrame.new(0, 0.3, 0), nil, place.Style == "Rundown")
			end
			if not nearJunction and rng:NextNumber() < 0.22 then
				local s = if rng:NextNumber() < 0.5 then 1 else -1
				Kit.car(m, at(place, d, v + s * 4.2, if s > 0 then -90 else 90) * CFrame.new(0, 0.34, 0), nil, place.Style == "Rundown")
			end
		end
	end

	local kinds = {
		["0,0"] = "Square",
		["0,-120"] = "Shops",
		["0,120"] = "Shops",
		["120,-120"] = "Gas",
	}
	for _, bx in { -120, 0, 120 } do
		for _, bz in { -120, 0, 120 } do
			local block = at(place, bx, bz)
			local kind = kinds[`{bx},{bz}`] or "Houses"
			pavementRing(m, block, place.Style == "Rundown")
			if kind == "Square" then
				townSquare(m, block, place.Tier)
			elseif kind == "Shops" then
				shopRow(m, block, place.Tier)
			elseif kind == "Gas" then
				gasStation(m, block, place.Tier)
			else
				houseRow(m, block, place.Tier)
			end
		end
	end
	if place.Style == "Rundown" then
		decayTown(m, place)
	end
end

---------------------------------------------------------------------------
-- Harbor: docks, boats, cranes, stacks of containers and warehouses.
---------------------------------------------------------------------------

local function buildPort(place: Place)
	local m = model(place.Name)
	local shoreDist, out = findShore(place.Position)
	local edge = place.Position + out * (shoreDist - 6)
	local facing = CFrame.lookAt(Vector3.new(edge.X, place.Position.Y, edge.Z), Vector3.new(edge.X, place.Position.Y, edge.Z) + out)
	-- From here on, -Z of facing points out to sea and the quay edge is at z = 0.

	-- Concrete quay along the water.
	box(m, facing * CFrame.new(0, -3, 8), Vector3.new(260, 7, 18), C.Concrete, M.Concrete)
	for x = -120, 120, 20 do
		box(m, facing * CFrame.new(x, 1, -0.4), Vector3.new(1.6, 1.4, 1.6), Color3.fromRGB(240, 200, 50), M.Metal) -- bollards
	end

	-- Piers with boats.
	for i, x in { -90, -20, 60 } do
		local pcf = pier(m, facing * CFrame.new(x, 0, 0), 120, 12)
		boat(m, pcf * CFrame.new(14, 0, -40 - i * 10) * CFrame.Angles(0, math.rad(180), 0), Color3.fromHSV(rng:NextNumber(), 0.3, 0.65))
		Kit.crate(m, pcf * CFrame.new(-3, 0.5, -100), 4)
		addSpot((pcf * CFrame.new(0, 2, -110)).Position, place.Tier)
	end

	-- Container yard: rows, some stacked two high.
	for row = 0, 3 do
		for col = -4, 4 do
			if rng:NextNumber() < 0.72 then
				local cf = facing * CFrame.new(col * 14, 0, 40 + row * 30) * CFrame.Angles(0, if rng:NextNumber() < 0.5 then 0 else math.pi, 0)
				Kit.container(m, cf, place.Tier)
				if rng:NextNumber() < 0.3 then
					local top = model("ContainerTop", m)
					box(top, cf * CFrame.new(0, 15.75, 0), Vector3.new(10, 10.5, 24), Color3.fromHSV(rng:NextNumber(), 0.4, 0.5), M.CorrodedMetal)
				end
			end
		end
	end

	-- Two gantry cranes over the quay.
	for _, x in { -60, 50 } do
		local crane = model("Crane", m)
		local cf = facing * CFrame.new(x, 0, 12)
		for _, lx in { -9, 9 } do
			for _, lz in { -8, 8 } do
				box(crane, cf * CFrame.new(lx, 22, lz), Vector3.new(2, 44, 2), Color3.fromRGB(200, 160, 60), M.Metal)
			end
		end
		box(crane, cf * CFrame.new(0, 45, -15), Vector3.new(4, 4, 70), Color3.fromRGB(200, 160, 60), M.Metal)
		box(crane, cf * CFrame.new(0, 42, -30), Vector3.new(6, 3, 6), Color3.fromRGB(60, 60, 60), M.Metal)
		Kit.ghost(box(crane, cf * CFrame.new(0, 30, -30), Vector3.new(0.3, 22, 0.3), Color3.fromRGB(40, 40, 40)))
	end

	-- Warehouses and an office.
	Kit.building(m, facing * CFrame.new(-80, 0, 175), { Size = Vector3.new(60, 18, 40), Loot = 6, Tier = place.Tier, Color = Color3.fromRGB(150, 160, 175), Roof = "Flat", DoorWidth = 12 })
	Kit.building(m, facing * CFrame.new(10, 0, 175), { Size = Vector3.new(50, 18, 36), Loot = 5, Tier = place.Tier, Color = Color3.fromRGB(180, 140, 110), Roof = "Flat", DoorWidth = 12 })
	Kit.building(m, facing * CFrame.new(90, 0, 160), { Size = Vector3.new(26, 12, 26), Floors = 2, Loot = 2, Tier = place.Tier, Color = Color3.fromRGB(230, 230, 235) })

	-- Fuel tanks.
	for i = 0, 1 do
		local cf = facing * CFrame.new(120, 0, 60 + i * 30)
		cylinder(m, cf * CFrame.new(0, 9, 0), 18, 22, Color3.fromRGB(235, 235, 235), M.Metal)
		cylinder(m, cf * CFrame.new(0, 18.5, 0), 1, 22.5, Color3.fromRGB(200, 60, 50), M.Metal)
	end
	for _ = 1, 14 do
		local cf = facing * CFrame.new(rng:NextNumber(-120, 120), 0, rng:NextNumber(20, 150)) * Kit.anyYaw()
		if rng:NextNumber() < 0.5 then
			Kit.barrel(m, cf)
		else
			Kit.crate(m, cf)
		end
	end

	-- Filling the big empty concrete either side of the yard (FREDO: "way too open").
	local fill = Random.new(4410)
	local function forklift(cf: CFrame)
		local f = model("Forklift", m)
		local yellow = Color3.fromRGB(196, 150, 50)
		box(f, cf * CFrame.new(0, 1.6, 0.6), Vector3.new(3.6, 2.2, 5), yellow, M.Metal)
		box(f, cf * CFrame.new(0, 3.9, 1.4), Vector3.new(3.4, 0.3, 3.2), Color3.fromRGB(40, 40, 42), M.Metal) -- roof
		for _, x in { -1.6, 1.6 } do
			Kit.ghost(box(f, cf * CFrame.new(x, 2.8, 2.8), Vector3.new(0.25, 2.4, 0.25), Color3.fromRGB(40, 40, 42), M.Metal))
			box(f, cf * CFrame.new(x * 0.6, 2.4, -2.2), Vector3.new(0.4, 4.6, 0.4), Color3.fromRGB(50, 50, 52), M.Metal) -- mast
			box(f, cf * CFrame.new(x * 0.5, 0.35, -3.4), Vector3.new(0.5, 0.2, 2.6), Color3.fromRGB(60, 60, 62), M.Metal) -- forks
		end
		for _, x in { -1.9, 1.9 } do
			for _, z in { -1, 2.2 } do
				Kit.ghost(log(f, cf * CFrame.new(x, 0.7, z), 0.6, 1.4, Color3.fromRGB(25, 25, 25), M.Rubber))
			end
		end
	end
	-- West side: a second container block, two high in places, with lanes between.
	for col = 0, 3 do
		for row = 0, 2 do
			if fill:NextNumber() < 0.8 then
				local cf = facing * CFrame.new(-96 - col * 15, 0, 30 + row * 32) * CFrame.Angles(0, if fill:NextNumber() < 0.5 then 0 else math.pi, 0)
				Kit.container(m, cf, place.Tier, Color3.fromHSV(fill:NextNumber(), 0.35, 0.5))
				if fill:NextNumber() < 0.4 then
					local top = model("ContainerTop", m)
					box(top, cf * CFrame.new(0, 15.75, 0), Vector3.new(10, 10.5, 24), Color3.fromHSV(fill:NextNumber(), 0.35, 0.48), M.CorrodedMetal)
				end
			end
		end
	end
	-- East side: site offices by the fuel tanks, a parked lorry and a dumpster.
	Kit.building(m, facing * CFrame.new(150, 0, 20), { Size = Vector3.new(20, 10, 12), Loot = 1, Tier = place.Tier, Color = Color3.fromRGB(205, 205, 200), Roof = "Flat" })
	Kit.building(m, facing * CFrame.new(130, 0, 128) * CFrame.Angles(0, math.rad(-90), 0), { Size = Vector3.new(20, 10, 12), Loot = 1, Tier = place.Tier, Color = Color3.fromRGB(190, 196, 200), Roof = "Flat" })
	Kit.truck(m, facing * CFrame.new(160, 0, 70) * CFrame.Angles(0, math.rad(8), 0), place.Tier)
	Kit.dumpster(m, facing * CFrame.new(140, 0, 40) * CFrame.Angles(0, math.rad(90), 0))
	-- Forklifts, stacked pallets, tyre piles and lamps across the yard.
	for _, p in { Vector2.new(-70, 145), Vector2.new(70, 20), Vector2.new(-150, 140), Vector2.new(100, 130) } do
		forklift(facing * CFrame.new(p.X, 0, p.Y) * CFrame.Angles(0, fill:NextNumber(0, math.pi * 2), 0))
	end
	for _ = 1, 10 do
		local x = fill:NextNumber(-160, 160)
		local z = fill:NextNumber(15, 160)
		local inWestBlock = x < -88 and x > -150 and z < 112
		local nearTanks = x > 105 and x < 135 and z > 45 and z < 105
		local nearTruck = x > 150 and z > 50 and z < 92
		if (math.abs(x) > 62 or z > 135) and not inWestBlock and not nearTanks and not nearTruck and z < 150 then
			local cf = facing * CFrame.new(x, 0, z) * CFrame.Angles(0, fill:NextNumber(0, math.pi * 2), 0)
			Kit.pallet(m, cf)
			if fill:NextNumber() < 0.4 then
				Kit.pallet(m, cf * CFrame.new(0, 3.2, 0))
			end
			if fill:NextNumber() < 0.3 then
				addSpot((cf * CFrame.new(0, 1.5, 3)).Position, place.Tier)
			end
		end
	end
	Kit.tyrePile(m, facing * CFrame.new(-150, 0, 110))
	Kit.tyrePile(m, facing * CFrame.new(165, 0, 100))
	for _, p in { Vector2.new(-150, 15), Vector2.new(-80, 20), Vector2.new(80, 20), Vector2.new(150, 50), Vector2.new(-150, 125), Vector2.new(0, 145), Vector2.new(120, 150) } do
		Kit.lamp(m, facing * CFrame.new(p.X, 0, p.Y))
	end
end

---------------------------------------------------------------------------
-- Haybrook Farm: barn with a hay loft, silo, farmhouse, windmill, fields.
---------------------------------------------------------------------------

local function buildFarm(place: Place)
	local m = model(place.Name)
	local red = Color3.fromRGB(140, 58, 48)

	local barnCf = at(place, 0, -20, 180)
	local barn = Kit.building(m, barnCf, { Size = Vector3.new(46, 22, 36), Loot = 4, Tier = place.Tier, Color = red, RoofColor = Color3.fromRGB(70, 70, 75), Roof = "Gable", DoorWidth = 12, Windows = true })
	-- Hay loft at the back, with stairs up.
	box(barn, barnCf * CFrame.new(0, 11.5, 10), Vector3.new(44, 1, 14), C.Wood, M.WoodPlanks)
	Kit.stairs(barn, barnCf * CFrame.new(-18, 0, -15), 5, 11)
	for i = 1, 4 do
		Kit.hayBale(barn, barnCf * CFrame.new(-14 + i * 6, 12, 12))
	end
	addSpot((barnCf * CFrame.new(10, 13.5, 10)).Position, place.Tier)
	addSpot((barnCf * CFrame.new(-6, 13.5, 10)).Position, place.Tier)

	-- Silo.
	local silo = at(place, 40, -40)
	cylinder(m, silo * CFrame.new(0, 20, 0), 40, 16, Color3.fromRGB(190, 190, 200), M.Metal)
	ball(m, (silo * CFrame.new(0, 40, 0)).Position, 16, Color3.fromRGB(150, 60, 50), M.Metal)

	-- Farmhouse.
	Kit.building(m, at(place, -80, -70, 90), { Size = Vector3.new(30, 12, 26), Floors = 2, Loot = 2, Tier = place.Tier, Color = Color3.fromRGB(245, 235, 210), RoofColor = Color3.fromRGB(80, 110, 150) })
	Kit.fence(m, (at(place, -105, -100)).Position, (at(place, -55, -100)).Position)

	-- Windmill.
	local mill = at(place, -110, 40)
	box(m, mill * CFrame.new(0, 18, 0), Vector3.new(10, 36, 10), Color3.fromRGB(235, 230, 220), M.WoodPlanks)
	local hub = mill * CFrame.new(0, 34, -5.5)
	for i = 0, 3 do
		Kit.ghost(box(m, hub * CFrame.Angles(0, 0, i * math.pi / 2 + 0.3) * CFrame.new(0, 9, 0), Vector3.new(3, 18, 0.4), Color3.fromRGB(240, 240, 240), M.WoodPlanks))
	end
	Kit.watchtower(m, at(place, 70, 60), 14, place.Tier)

	-- Fields with crop rows, scarecrows and hay bales.
	for i = 0, 2 do
		local field = at(place, -70 + i * 75, 110)
		box(m, field * CFrame.new(0, 0.15, 0), Vector3.new(64, 0.3, 80), Color3.fromRGB(130, 95, 60), M.Ground)
		local crop = if i == 1 then Color3.fromRGB(190, 170, 90) else Color3.fromRGB(100, 140, 62)
		for x = -27, 27, 6 do
			Kit.ghost(box(m, field * CFrame.new(x, 1.5, 0), Vector3.new(2.5, 3, 74), crop, M.Grass))
		end
		for _ = 1, 3 do
			Kit.hayBale(m, field * CFrame.new(rng:NextNumber(-26, 26), 0, rng:NextNumber(-34, 34)) * Kit.anyYaw())
		end
		Kit.fence(m, (field * CFrame.new(-33, 0, -41)).Position, (field * CFrame.new(33, 0, -41)).Position)
		addSpot((field * CFrame.new(rng:NextNumber(-20, 20), 1.5, rng:NextNumber(-30, 30))).Position, place.Tier)
	end

	-- A tractor (a chunky car) and a chicken coop.
	local tractor = model("Tractor", m)
	local tcf = at(place, 60, 10, 30)
	box(tractor, tcf * CFrame.new(0, 3, 0), Vector3.new(6, 4, 10), Color3.fromRGB(60, 150, 70))
	box(tractor, tcf * CFrame.new(0, 7, 2), Vector3.new(5, 4, 4), Color3.fromRGB(60, 150, 70))
	log(tractor, tcf * CFrame.new(-3.5, 3.5, 3), 1.5, 7, Color3.fromRGB(30, 30, 30), M.Rubber)
	log(tractor, tcf * CFrame.new(3.5, 3.5, 3), 1.5, 7, Color3.fromRGB(30, 30, 30), M.Rubber)
	log(tractor, tcf * CFrame.new(-3.2, 2, -3.5), 1.2, 4, Color3.fromRGB(30, 30, 30), M.Rubber)
	log(tractor, tcf * CFrame.new(3.2, 2, -3.5), 1.2, 4, Color3.fromRGB(30, 30, 30), M.Rubber)
	Kit.shed(m, at(place, 100, -60, -90), place.Tier)
	Kit.shed(m, at(place, -20, -100, 0), place.Tier)
end

---------------------------------------------------------------------------
-- Grit Quarry: a pit with rock spires, scaffolding, a conveyor and trucks.
---------------------------------------------------------------------------

local function buildQuarry(place: Place)
	local m = model(place.Name)
	local yellow = Color3.fromRGB(200, 165, 60)
	-- Its own seeded Random, so the rest of the island stays where it was.
	local q = Random.new(5150)
	local ROCKS = { Color3.fromRGB(176, 150, 112), Color3.fromRGB(160, 140, 112), Color3.fromRGB(150, 146, 136), Color3.fromRGB(188, 168, 134) }
	local function rockColor(): Color3
		return ROCKS[q:NextInteger(1, #ROCKS)]
	end

	-- Rock faces: clusters of tilted slabs with ledges (not single blocks), like a worked face.
	for i = 1, 9 do
		local a = i / 9 * math.pi * 2 + q:NextNumber(-0.3, 0.3)
		local d = q:NextNumber(70, 115)
		local cf = at(place, math.cos(a) * d, math.sin(a) * d) * CFrame.Angles(0, -a + math.pi / 2, 0)
		local hgt = q:NextNumber(14, 26)
		for k = 0, q:NextInteger(3, 5) do
			local w = q:NextNumber(6, 12)
			local h = hgt * q:NextNumber(0.5, 1)
			local slab = cf * CFrame.new(q:NextNumber(-10, 10), h / 2 - 1, q:NextNumber(-3, 3) + k * 0.6) * CFrame.Angles(q:NextNumber(-0.12, 0.12), q:NextNumber(-0.4, 0.4), q:NextNumber(-0.12, 0.12))
			box(m, slab, Vector3.new(w, h, q:NextNumber(5, 9)), rockColor(), if q:NextNumber() < 0.5 then M.Sandstone else M.Limestone)
		end
		-- A ledge of loose stones at the foot.
		for _ = 1, 3 do
			Kit.rock(m, (cf * CFrame.new(q:NextNumber(-12, 12), 0, -q:NextNumber(5, 9))).Position, q:NextNumber(2, 4.5))
		end
	end
	for _ = 1, 22 do
		Kit.rock(m, (at(place, q:NextNumber(-100, 100), q:NextNumber(-100, 100))).Position, q:NextNumber(2.5, 7))
	end

	-- Stockpiles of crushed stone and sand.
	for i = 1, 6 do
		local cf = at(place, q:NextNumber(-80, 80), q:NextNumber(-80, 60)) * CFrame.Angles(0, q:NextNumber(0, math.pi), 0)
		local r = q:NextNumber(9, 14)
		local color = if i % 2 == 0 then Color3.fromRGB(196, 178, 140) else Color3.fromRGB(138, 132, 122)
		local pile = Kit.ball(m, (cf * CFrame.new(0, -r * 0.45, 0)).Position, r * 2, color, M.Pebble)
		pile.Size = Vector3.new(r * 2.2, r * 1.3, r * 2)
	end

	-- Scaffolding towers with stairs (loot on top).
	for i = 0, 2 do
		local cf = at(place, -60 + i * 60, q:NextNumber(-40, 40)) * CFrame.Angles(0, math.rad(q:NextInteger(0, 3) * 90), 0)
		for _, x in { -7, 7 } do
			for _, z in { -7, 7 } do
				box(m, cf * CFrame.new(x, 8, z), Vector3.new(0.8, 16, 0.8), yellow, M.Metal)
			end
		end
		for _, y in { 5, 10.5 } do
			for _, side in { -7, 7 } do
				Kit.ghost(box(m, cf * CFrame.new(0, y, side) * CFrame.Angles(0, 0, math.rad(32)), Vector3.new(16, 0.3, 0.3), yellow, M.Metal))
			end
		end
		box(m, cf * CFrame.new(0, 16.5, 0), Vector3.new(16, 1, 16), C.Wood, M.WoodPlanks)
		for _, side in { -7.8, 7.8 } do
			Kit.ghost(box(m, cf * CFrame.new(side, 18, 0), Vector3.new(0.25, 0.25, 16), yellow, M.Metal))
		end
		Kit.stairs(m, cf * CFrame.new(0, 0, -34), 5, 16)
		addSpot((cf * CFrame.new(0, 18, 0)).Position, place.Tier)
	end

	-- Conveyor from the pit up to the rim: belt, side rails, rollers and legs.
	local conv = at(place, 40, 80, 20)
	local length = 120
	local slope = CFrame.Angles(math.rad(-12), 0, 0)
	local beltCf = conv * CFrame.new(0, 10, length / 2) * slope
	box(m, beltCf, Vector3.new(5, 0.6, length), Color3.fromRGB(40, 40, 44), M.Rubber)
	for _, x in { -2.8, 2.8 } do
		box(m, beltCf * CFrame.new(x, 0.5, 0), Vector3.new(0.4, 1.2, length), Color3.fromRGB(110, 112, 116), M.Metal)
	end
	for z = -length / 2 + 4, length / 2 - 4, 4 do
		Kit.ghost(log(m, beltCf * CFrame.new(0, -0.5, z), 5.4, 0.5, Color3.fromRGB(110, 112, 116), M.Metal))
	end
	for z = 10, length - 10, 20 do
		local y = 10 + (z - length / 2) * math.tan(math.rad(12)) + length / 2 * math.tan(math.rad(12)) - 12
		for _, x in { -2.4, 2.4 } do
			box(m, conv * CFrame.new(x, y / 2, z), Vector3.new(0.8, math.max(y, 2), 0.8), yellow, M.Metal)
		end
	end
	-- Hopper at the bottom of the conveyor.
	box(m, conv * CFrame.new(0, 4, -2), Vector3.new(9, 8, 9), Color3.fromRGB(110, 112, 116), M.CorrodedMetal)

	-- Crusher building, site office, cabins, fuel tank and lamp towers.
	Kit.building(m, at(place, -40, 90, 180), { Size = Vector3.new(36, 18, 28), Loot = 4, Tier = place.Tier, Color = Color3.fromRGB(150, 150, 160), Roof = "Flat", DoorWidth = 10, Interior = "Warehouse" })
	Kit.building(m, at(place, 70, -60, -60), { Size = Vector3.new(20, 11, 16), Loot = 2, Tier = place.Tier, Color = Color3.fromRGB(240, 220, 120) })
	for i = 0, 1 do
		local cabin = at(place, 92, -20 + i * 14, 90)
		box(m, cabin * CFrame.new(0, 4.5, 0), Vector3.new(22, 8, 9), Color3.fromRGB(150, 160, 150), M.CorrodedMetal)
		for x = -8, 8, 5.5 do
			local w = Kit.glass(m, cabin * CFrame.new(x, 5.5, -4.55), Vector3.new(3, 2.4, 0.2))
			w.Transparency = 0.45
		end
		box(m, cabin * CFrame.new(0, 0.5, 0), Vector3.new(23, 1, 10), Color3.fromRGB(70, 70, 72), M.Concrete)
		addSpot((cabin * CFrame.new(q:NextNumber(-8, 8), 1.5, -6)).Position, place.Tier)
	end
	local tank = at(place, 80, 40)
	log(m, tank * CFrame.new(0, 4.5, 0), 14, 7, Color3.fromRGB(70, 96, 70), M.Metal)
	for _, x in { -5, 5 } do
		box(m, tank * CFrame.new(x, 1.2, 0), Vector3.new(1, 2.4, 6), Color3.fromRGB(60, 60, 62), M.Metal)
	end
	for i = 1, 4 do
		local a = i / 4 * math.pi * 2 + 0.4
		local lamp = at(place, math.cos(a) * 60, math.sin(a) * 60)
		box(m, lamp * CFrame.new(0, 1.2, 0), Vector3.new(4, 2.4, 6), yellow, M.Metal)
		box(m, lamp * CFrame.new(0, 9, 0), Vector3.new(0.6, 14, 0.6), Color3.fromRGB(110, 112, 116), M.Metal)
		box(m, lamp * CFrame.new(0, 16, 0), Vector3.new(5, 1.4, 0.8), Color3.fromRGB(40, 40, 44), M.Metal)
	end
	-- Haul road barriers (concrete blocks) and warning signs.
	for i = 1, 14 do
		local a = i / 14 * math.pi * 2
		local cf = at(place, math.cos(a) * 125, math.sin(a) * 125) * CFrame.Angles(0, -a, 0)
		box(m, cf * CFrame.new(0, 1, 0), Vector3.new(2, 2, 5), Color3.fromRGB(178, 176, 170), M.Concrete)
	end
	for i = 1, 3 do
		local cf = at(place, -110 + i * 55, -118) * Kit.anyYaw()
		box(m, cf * CFrame.new(0, 2.5, 0), Vector3.new(0.3, 5, 0.3), Color3.fromRGB(110, 112, 116), M.Metal)
		box(m, cf * CFrame.new(0, 4.5, -0.2), Vector3.new(3, 2, 0.1), Color3.fromRGB(220, 180, 40), M.SmoothPlastic)
	end

	-- Machines: excavators at the rock faces, haul trucks waiting to be loaded.
	for i = 1, 2 do
		local a = i * 2.4
		Kit.excavator(m, at(place, math.cos(a) * 55, math.sin(a) * 55) * CFrame.Angles(0, -a - math.pi / 2, 0))
	end
	for i = 1, 3 do
		local cf = at(place, q:NextNumber(-70, 70), q:NextNumber(-70, 30)) * CFrame.Angles(0, q:NextNumber(0, math.pi * 2), 0)
		Kit.haulTruck(m, cf)
		addSpot((cf * CFrame.new(3, 1.5, -12)).Position, place.Tier)
	end

	for _ = 1, 8 do
		Kit.crate(m, at(place, q:NextNumber(-90, 90), q:NextNumber(-90, 90)) * Kit.anyYaw())
		addSpot(place.Position + Vector3.new(q:NextNumber(-90, 90), 1.5, q:NextNumber(-90, 90)), place.Tier)
	end
end

---------------------------------------------------------------------------
-- Signal Hill: radio mast on a mountain top, with a bunker and satellite dishes.
---------------------------------------------------------------------------

local function buildTower(place: Place)
	local m = model(place.Name)
	local origin = place.Position
	local height = 120

	for _, corner in { Vector3.new(-6, 0, -6), Vector3.new(6, 0, -6), Vector3.new(-6, 0, 6), Vector3.new(6, 0, 6) } do
		local leg = Instance.new("TrussPart")
		leg.Anchored = true
		leg.Size = Vector3.new(2, height, 2)
		leg.CFrame = CFrame.new(origin + corner + Vector3.new(0, height / 2, 0))
		leg.Color = Color3.fromRGB(210, 60, 60)
		leg.Parent = m
	end
	for y = 30, height - 10, 30 do
		box(m, CFrame.new(origin + Vector3.new(0, y, 0)), Vector3.new(14, 0.6, 14), Color3.fromRGB(235, 235, 235), M.Metal)
	end
	box(m, CFrame.new(origin + Vector3.new(0, height + 0.5, 0)), Vector3.new(20, 1, 20), Color3.fromRGB(100, 100, 100), M.DiamondPlate)
	Kit.ghost(box(m, CFrame.new(origin + Vector3.new(0, height + 12, 0)), Vector3.new(1, 24, 1), Color3.fromRGB(220, 220, 220), M.Metal))
	Kit.ghost(ball(m, origin + Vector3.new(0, height + 24.5, 0), 2, Color3.fromRGB(255, 60, 60), M.Neon))
	local ladder = Instance.new("TrussPart")
	ladder.Anchored = true
	ladder.Size = Vector3.new(2, height + 4, 2)
	ladder.CFrame = CFrame.new(origin + Vector3.new(11, (height + 4) / 2, 0))
	ladder.Color = Color3.fromRGB(230, 230, 230)
	ladder.Parent = m
	addSpot(origin + Vector3.new(3, height + 1.5, 3), "high")
	addSpot(origin + Vector3.new(-3, height + 1.5, -3), "high")

	-- Bunker half dug into the hill.
	Kit.building(m, at(place, 30, 25, 180), { Size = Vector3.new(24, 10, 18), Loot = 3, Tier = place.Tier, Color = Color3.fromRGB(120, 130, 110), Roof = "Flat", Windows = false })
	Kit.building(m, at(place, -35, -15, 90), { Size = Vector3.new(16, 10, 14), Loot = 2, Tier = place.Tier, Color = Color3.fromRGB(230, 230, 230) })

	-- Satellite dishes.
	for _, offset in { Vector3.new(-30, 0, 30), Vector3.new(35, 0, -30) } do
		local cf = CFrame.new(origin + offset) * Kit.anyYaw()
		box(m, cf * CFrame.new(0, 3, 0), Vector3.new(2, 6, 2), C.Metal, M.Metal)
		local dish = cylinder(m, cf * CFrame.new(0, 9, 0) * CFrame.Angles(math.rad(50), 0, 0), 1, 14, Color3.fromRGB(240, 240, 240), M.Metal)
		dish.CanCollide = true
	end
	for _ = 1, 8 do
		Kit.rock(m, origin + Vector3.new(rng:NextNumber(-60, 60), 0, rng:NextNumber(-60, 60)), rng:NextNumber(4, 8))
	end
	for _ = 1, 5 do
		Kit.crate(m, CFrame.new(origin + Vector3.new(rng:NextNumber(-45, 45), 0, rng:NextNumber(-45, 45))) * Kit.anyYaw(), 4)
	end
end

---------------------------------------------------------------------------
-- Megamart: a retail park. The big store and a row of shops face one large car park,
-- with a loading yard behind the store, a diner, an auto shop, a garden centre with
-- glasshouses, a playground and a used-car lot around the edges.
---------------------------------------------------------------------------

-- Short asphalt links from a place's car park out to where the country roads stop.
-- innerDistance(dir) says how far from the middle the link starts.
local function linkRoads(parent: Instance, place: Place, innerDistance: (Vector3) -> number)
	local centre = place.Position
	for _, seg in IslandTerrain.roadSegments() do
		local other: Vector3? = nil
		if math.abs(seg.AX - centre.X) < 1 and math.abs(seg.AZ - centre.Z) < 1 then
			other = Vector3.new(seg.BX, centre.Y, seg.BZ)
		elseif math.abs(seg.BX - centre.X) < 1 and math.abs(seg.BZ - centre.Z) < 1 then
			other = Vector3.new(seg.AX, centre.Y, seg.AZ)
		end
		if other then
			local dir = (other - centre).Unit
			local a = centre + dir * innerDistance(dir)
			local b = centre + dir * (place.Radius * 0.6 + 4)
			local len = (b - a).Magnitude
			local cf = CFrame.lookAt(a, b) * CFrame.new(0, 0, -len / 2)
			local width = IslandTerrain.RoadHalfWidth * 2
			box(parent, cf * CFrame.new(0, 0.17, 0), Vector3.new(width, 0.8, len), ROAD, M.Asphalt)
			for z = -len / 2 + 4, len / 2 - 8, 12 do
				Kit.ghost(box(parent, cf * CFrame.new(0, 0.59, z), Vector3.new(0.4, 0.04, 6), LINE))
			end
			for _, sx in { -1, 1 } do
				Kit.ghost(box(parent, cf * CFrame.new(sx * (width / 2 - 1), 0.59, -2), Vector3.new(0.4, 0.04, len - 4), Color3.fromRGB(225, 225, 220)))
			end
		end
	end
end

-- A shop with an awning and a painted sign over the door. Front faces -Z.
local function shopFront(m: Instance, cf: CFrame, size: Vector3, name: string, tier: string, color: Color3)
	Kit.building(m, cf, {
		Size = size,
		Loot = 2,
		Tier = tier,
		Roof = "Flat",
		Interior = "Shop",
		Color = color,
		Material = Kit.pick({ M.Brick, M.Plaster }),
		DoorWidth = 8,
	})
	local front = -size.Z / 2
	local awning = Kit.pick({ Color3.fromRGB(130, 50, 45), Color3.fromRGB(50, 80, 110), Color3.fromRGB(70, 100, 70), Color3.fromRGB(150, 120, 60) })
	box(m, cf * CFrame.new(0, 9.6, front - 1.6) * CFrame.Angles(math.rad(-14), 0, 0), Vector3.new(size.X - 4, 0.3, 3.4), awning, M.Fabric)
	Kit.sign(m, cf * CFrame.new(0, 11.4, front - 0.15), Vector3.new(math.min(size.X - 4, 18), 2.2, 0.3), name, Color3.fromRGB(40, 42, 46))
end

local function buildMall(place: Place)
	local m = model(place.Name)
	local tier = place.Tier
	local function addPad(cf: CFrame, size: Vector3, color: Color3, material: Enum.Material)
		box(m, cf * CFrame.new(0, 0.2, 0), Vector3.new(size.X, 0.8, size.Z), color, material)
		Kit.addFootprint(cf, Vector3.new(size.X, 0, size.Z))
	end
	local PAVE = Color3.fromRGB(150, 146, 140)

	-- The car park in the middle: three rows of bays, a planted strip with lamps.
	local LOT_X, LOT_Z = 80, 48
	local lot = at(place, 0, 0)
	addPad(lot, Vector3.new(LOT_X * 2, 0, LOT_Z * 2), ROAD, M.Asphalt)
	local rows = { -40, -6, 14 }
	for rowIndex, rz in rows do
		for i = 0, 15 do
			Kit.ghost(box(m, lot * CFrame.new(-75 + i * 10, 0.62, rz), Vector3.new(0.4, 0.04, 15), Color3.fromRGB(230, 230, 226)))
		end
		for i = 0, 14 do
			local x = -70 + i * 10
			local bay = lot * CFrame.new(x, 0, rz)
			if (rowIndex == 1 and i == 3) or (rowIndex == 3 and i == 11) then
				Kit.trolleyBay(m, bay * CFrame.new(0, 0.6, 0))
			elseif rng:NextNumber() < 0.45 then
				Kit.car(m, bay * CFrame.Angles(0, if rng:NextNumber() < 0.5 then 0 else math.pi, 0))
				if rng:NextNumber() < 0.3 then
					addSpot((bay * CFrame.new(5, 1.5, 0)).Position, tier)
				end
			end
		end
	end
	-- Planted strip between the back-to-back rows, with double lamps.
	for _, x in { -56, -18, 18, 56 } do
		Kit.planter(m, lot * CFrame.new(x, 0.6, 4) * CFrame.Angles(0, math.rad(90), 0), 30, 3.6, true)
	end
	for _, x in { -37, 0, 37 } do
		Kit.lamp(m, lot * CFrame.new(x, 0.6, 4), true)
	end
	-- A few trolleys left in the lanes.
	for _ = 1, 5 do
		Kit.trolley(m, lot * CFrame.new(rng:NextNumber(-70, 70), 0.6, Kit.pick({ -23, 31 })) * Kit.anyYaw())
	end
	-- Roads in from the country roads.
	linkRoads(m, place, function(dir)
		local tx = if math.abs(dir.X) > 1e-3 then LOT_X / math.abs(dir.X) else math.huge
		local tz = if math.abs(dir.Z) > 1e-3 then LOT_Z / math.abs(dir.Z) else math.huge
		return math.min(tx, tz) - 4
	end)

	-- The Megamart itself, facing the car park.
	local storeCf = at(place, -10, -100, 180)
	local store = Kit.building(m, storeCf, {
		Size = Vector3.new(120, 14, 56),
		Floors = 2,
		Loot = 8,
		Tier = tier,
		Color = Color3.fromRGB(196, 188, 172),
		RoofColor = Color3.fromRGB(110, 110, 116),
		Roof = "Flat",
		DoorWidth = 16,
		Interior = "Shop",
		Material = M.Brick,
	})
	Kit.sign(store, storeCf * CFrame.new(0, 12.4, -28.3), Vector3.new(40, 4, 0.6), "MEGAMART", Color3.fromRGB(140, 46, 42))
	-- Entrance canopy.
	for _, x in { -11, 11 } do
		cylinder(store, storeCf * CFrame.new(x, 5.2, -36), 9.2, 0.9, C.Concrete, M.Concrete)
	end
	box(store, storeCf * CFrame.new(0, 10.1, -32), Vector3.new(26, 0.7, 9), Color3.fromRGB(70, 72, 78), M.Metal)
	-- Plaza between the store and the car park.
	addPad(at(place, -15, -60), Vector3.new(140, 0, 24), PAVE, M.Pavement)
	for _, x in { -70, -45, 25, 48 } do
		Kit.planter(m, at(place, x, -62, 90) * CFrame.new(0, 0.6, 0), 9, 3.4, x == -45 or x == 25)
	end
	Kit.bench(m, at(place, -58, -54, 180) * CFrame.new(0, 0.6, 0))
	Kit.bench(m, at(place, 37, -54, 180) * CFrame.new(0, 0.6, 0))
	Kit.trolleyBay(m, at(place, 10, -58, 90) * CFrame.new(0, 0.6, 0))
	Kit.busStop(m, at(place, -80, -62, 90) * CFrame.new(0, 0.6, 0))
	addSpot((at(place, -30, -58)).Position + Vector3.new(0, 2.1, 0), tier)
	addSpot((at(place, 40, -66)).Position + Vector3.new(0, 2.1, 0), tier)

	-- Loading yard behind the store: lorries backed up to the dock, containers, pallets, bins.
	addPad(at(place, -10, -142), Vector3.new(132, 0, 26), C.Concrete, M.Concrete)
	for _, x in { -48, -22 } do
		Kit.truck(m, at(place, x, -143) * CFrame.new(0, 0.6, 0), tier)
		-- Roller door on the store's back wall.
		Kit.ghost(box(m, at(place, x, -128.25) * CFrame.new(0, 5.6, 0), Vector3.new(10, 9, 0.4), Color3.fromRGB(110, 112, 116), M.DiamondPlate))
	end
	Kit.container(m, at(place, 14, -143, 90) * CFrame.new(0, 0.6, 0), tier, Color3.fromRGB(150, 70, 50))
	Kit.container(m, at(place, 14, -143, 90) * CFrame.new(0, 11.1, 0), "medium", Color3.fromRGB(60, 90, 120))
	for i = 0, 3 do
		Kit.pallet(m, at(place, 32 + (i % 2) * 6, -134 - math.floor(i / 2) * 6) * CFrame.new(0, 0.6, 0) * Kit.randomYaw())
	end
	Kit.dumpster(m, at(place, 46, -150, 90) * CFrame.new(0, 0.6, 0))
	Kit.dumpster(m, at(place, -70, -150, 90) * CFrame.new(0, 0.6, 0))

	-- A row of shops along the south side, facing the car park, with a pavement in front.
	addPad(at(place, -8, 52), Vector3.new(164, 0, 8), PAVE, M.Pavement)
	local names = { "PHARMACY", "HARDWARE", "BAKERY", "SPORTS", "BOOKS" }
	for i, name in names do
		local x = -72 + (i - 1) * 32
		shopFront(m, at(place, x, 67), Vector3.new(26, 12, 22), name, tier, Kit.pick(C.Walls))
	end
	for _, x in { -56, -24, 8, 40 } do
		Kit.lamp(m, at(place, x, 54) * CFrame.new(0, 0.6, 0))
	end

	-- West: a roadside diner with tables outside.
	local dinerCf = at(place, -122, 38, faceToward(-122, 38, 0, 0))
	shopFront(m, dinerCf, Vector3.new(26, 12, 20), "DINER", tier, Color3.fromRGB(170, 150, 120))
	addPad(dinerCf * CFrame.new(0, 0, -16), Vector3.new(26, 0, 10), PAVE, M.Pavement)
	for _, x in { -8, 8 } do
		local t = dinerCf * CFrame.new(x, 0.6, -16)
		box(m, t * CFrame.new(0, 2.6, 0), Vector3.new(4, 0.3, 4), C.Wood, M.WoodPlanks)
		cylinder(m, t * CFrame.new(0, 1.3, 0), 2.6, 0.5, C.Metal, M.Metal)
		Kit.ghost(cylinder(m, t * CFrame.new(0, 6, 0), 6, 0.3, C.Metal, M.Metal))
		Kit.ghost(cylinder(m, t * CFrame.new(0, 9, 0), 0.4, 7, Color3.fromRGB(150, 60, 50), M.Fabric))
	end

	-- North-west: an auto shop with cars waiting outside.
	local garageCf = at(place, -122, -82, -90)
	Kit.building(m, garageCf, {
		Size = Vector3.new(32, 12, 26),
		Loot = 3,
		Tier = tier,
		Roof = "Flat",
		Interior = "Warehouse",
		DoorWidth = 12,
		Color = Color3.fromRGB(150, 155, 160),
		Material = M.Concrete,
	})
	Kit.sign(m, garageCf * CFrame.new(0, 11.2, -13.15), Vector3.new(16, 2.2, 0.3), "AUTO REPAIR", Color3.fromRGB(45, 60, 85))
	addPad(garageCf * CFrame.new(0, 0, -24), Vector3.new(32, 0, 20), C.Concrete, M.Concrete)
	Kit.car(m, garageCf * CFrame.new(-8, 0.6, -24), nil, true)
	Kit.car(m, garageCf * CFrame.new(8, 0.6, -24) * CFrame.Angles(0, math.rad(10), 0))
	Kit.tyrePile(m, garageCf * CFrame.new(15, 0.6, -15))
	Kit.tyrePile(m, garageCf * CFrame.new(17, 0.6, -19))

	-- East: a garden centre with two glasshouses and a yard of pallets.
	Kit.greenhouse(m, at(place, 122, -10, 90), 30, 18, tier)
	Kit.greenhouse(m, at(place, 122, -48, 90), 22, 14, tier)
	Kit.sign(m, at(place, 100, -28, 90) * CFrame.new(0, 7, 0), Vector3.new(14, 2.4, 0.3), "GARDEN CENTRE", Color3.fromRGB(50, 80, 55))
	for _, z in { -24, -32 } do
		cylinder(m, at(place, 100, z) * CFrame.new(0, 3, 0), 6, 0.5, C.Metal, M.Metal)
	end
	for i = 0, 3 do
		Kit.pallet(m, at(place, 140, -30 + i * 6) * Kit.randomYaw())
	end

	-- South: a playground and a used-car lot.
	Kit.playground(m, at(place, -48, 112))
	local carLot = at(place, 42, 114)
	addPad(carLot, Vector3.new(60, 0, 36), ROAD, M.Asphalt)
	Kit.building(m, carLot * CFrame.new(-22, 0.6, 8), { Size = Vector3.new(14, 10, 12), Loot = 1, Tier = tier, Roof = "Flat", Interior = "Shop", Color = Color3.fromRGB(205, 200, 190) })
	for i = 0, 3 do
		Kit.car(m, carLot * CFrame.new(-4 + i * 9, 0.6, -6) * CFrame.Angles(0, math.pi, 0))
	end
	for i = 0, 1 do
		Kit.car(m, carLot * CFrame.new(10 + i * 9, 0.6, 10))
	end
	-- Bunting over the lot.
	for i = 0, 9 do
		Kit.ghost(box(m, carLot * CFrame.new(-25 + i * 5.5, 8, -17), Vector3.new(1.2, 1.2, 0.1), Kit.pick({ Color3.fromRGB(170, 60, 50), Color3.fromRGB(200, 180, 80), Color3.fromRGB(60, 100, 150) })))
	end
	for _, x in { -27, 27 } do
		cylinder(m, carLot * CFrame.new(x, 4, -17), 8, 0.4, C.Metal, M.Metal)
	end

	-- Trees and hedges around the edges, so the retail park sits in green, not a sea of grey.
	local origin = place.Position
	for _ = 1, 90 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(60, place.Radius * 0.95)
		local x, z = origin.X + math.cos(a) * d, origin.Z + math.sin(a) * d
		if Kit.canPlant(x, z) and IslandTerrain.roadDistance(x, z) > IslandTerrain.RoadHalfWidth + 7 then
			Kit.tree(m, Vector3.new(x, ground(x, z) - 0.5, z), Kit.pick({ "Oak", "Oak", "Birch" }))
		end
	end
	for _ = 1, 40 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(70, place.Radius)
		local x, z = origin.X + math.cos(a) * d, origin.Z + math.sin(a) * d
		if not Kit.isBlocked(x, z) and IslandTerrain.roadDistance(x, z) > IslandTerrain.RoadHalfWidth + 4 then
			Kit.bush(m, Vector3.new(x, ground(x, z) - 0.4, z))
		end
	end
end

---------------------------------------------------------------------------
-- Pinewood Camp: tents and cabins in a thick pine forest.
---------------------------------------------------------------------------

local function buildCamp(place: Place)
	local m = model(place.Name)
	local origin = place.Position

	for i = 1, 6 do
		local a = i / 6 * math.pi * 2
		local pos = origin + Vector3.new(math.cos(a) * 24, 0, math.sin(a) * 24)
		local cf = CFrame.lookAt(pos, origin)
		local color = Color3.fromHSV(rng:NextNumber(), 0.35, 0.6)
		box(m, cf * CFrame.new(-2.6, 3, 0) * CFrame.Angles(0, 0, math.rad(-50)), Vector3.new(7.5, 0.4, 10), color, M.Fabric)
		box(m, cf * CFrame.new(2.6, 3, 0) * CFrame.Angles(0, 0, math.rad(50)), Vector3.new(7.5, 0.4, 10), color, M.Fabric)
		addSpot(pos + Vector3.new(0, 1.5, 0), place.Tier)
	end
	-- Campfire with log seats.
	cylinder(m, CFrame.new(origin + Vector3.new(0, 0.5, 0)), 1, 7, Color3.fromRGB(80, 70, 60), M.Slate)
	Kit.ghost(ball(m, origin + Vector3.new(0, 1.8, 0), 2.5, Color3.fromRGB(255, 140, 40), M.Neon))
	for i = 0, 2 do
		Kit.fallenLog(m, CFrame.new(origin) * CFrame.Angles(0, i * math.pi * 2 / 3, 0) * CFrame.new(0, -0.6, 12), 9)
	end

	-- Cabins and a ranger lookout.
	Kit.building(m, at(place, 0, -70), { Size = Vector3.new(24, 11, 18), Loot = 3, Tier = place.Tier, Color = C.Wood, RoofColor = Color3.fromRGB(70, 100, 60) })
	Kit.building(m, at(place, 60, 40, -120), { Size = Vector3.new(18, 10, 16), Loot = 2, Tier = place.Tier, Color = Color3.fromRGB(120, 85, 60) })
	Kit.building(m, at(place, -65, 30, 120), { Size = Vector3.new(18, 10, 16), Loot = 2, Tier = place.Tier, Color = Color3.fromRGB(150, 105, 70) })
	Kit.watchtower(m, at(place, 40, -40), 24, place.Tier)
	for _ = 1, 3 do
		local cf = at(place, rng:NextNumber(-40, 40), rng:NextNumber(-40, 40)) * Kit.anyYaw()
		Kit.bench(m, cf)
	end
	-- The forest goes in last, so no tree grows inside a cabin.
	for _ = 1, 70 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(40, 150)
		local x, z = origin.X + math.cos(a) * d, origin.Z + math.sin(a) * d
		if not Kit.isBlocked(x, z) then
			Kit.tree(m, Vector3.new(x, ground(x, z) - 0.5, z), if rng:NextNumber() < 0.75 then "Pine" else "Birch")
		end
	end
end

---------------------------------------------------------------------------
-- Maple Grove: a suburb of houses with gardens around a loop road.
---------------------------------------------------------------------------

local function buildSuburb(place: Place)
	local m = model(place.Name)
	if place.Style == "Posh" then
		-- Maple Grove has its own layout now (gated estate, manor, maze, club: MapleGrove.luau).
		MapleGrove.build(place, m)
		return
	end
	-- Loop road.
	for i = 0, 23 do
		local a = i / 24 * math.pi * 2
		local cf = at(place, math.cos(a) * 80, math.sin(a) * 80) * CFrame.Angles(0, -a, 0)
		box(m, cf * CFrame.new(0, 0.15 + (i % 2) * 0.03, 0), Vector3.new(14, 0.3, 22), ROAD, M.Asphalt)
	end
	-- Houses outside the loop, facing in; a park inside.
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2 + 0.13
		local x, z = math.cos(a) * 125, math.sin(a) * 125
		local cf = at(place, x, z, faceToward(x, z, 0, 0))
		local posh = place.Style == "Posh"
		Kit.building(m, cf, {
			Size = if posh then Vector3.new(rng:NextInteger(33, 36), 13, rng:NextInteger(30, 34)) else Vector3.new(rng:NextInteger(28, 32), 12, rng:NextInteger(26, 30)),
			Floors = if posh then 2 elseif i % 3 == 0 then 1 else 2,
			Loot = if posh then 3 else 2,
			Tier = place.Tier,
		})
		-- Garden: fence (a clipped hedge for the posh houses) at the back, a tree, a car on the drive.
		local back1 = (cf * CFrame.new(-18, 0, 24)).Position
		local back2 = (cf * CFrame.new(18, 0, 24)).Position
		if posh then
			for k = 0, 6 do
				Kit.bush(m, back1:Lerp(back2, k / 6) + Vector3.new(0, 0, 0), 0.9)
			end
			-- Paved drive with a second car, and a gate light either side of the path.
			box(m, cf * CFrame.new(21, 0.2, -18), Vector3.new(8, 0.25, 16), Color3.fromRGB(150, 146, 138), M.Pavement)
			Kit.car(m, cf * CFrame.new(21, 0, -13))
			Kit.lamp(m, cf * CFrame.new(-10, 0, -24))
		else
			Kit.fence(m, back1, back2, Color3.fromRGB(245, 245, 245))
		end
		Kit.tree(m, (cf * CFrame.new(rng:NextNumber(-14, 14), 0, 36)).Position, "Oak")
		Kit.car(m, cf * CFrame.new(21, 0, -21))
		Kit.bush(m, (cf * CFrame.new(-10, 0, -18)).Position)
		box(m, cf * CFrame.new(-6, 1.8, -22), Vector3.new(0.4, 3.6, 0.4), C.DarkWood, M.Wood)
		box(m, cf * CFrame.new(-6, 3.8, -22), Vector3.new(1.2, 1, 2), Color3.fromHSV(rng:NextNumber(), 0.35, 0.6), M.Metal) -- mailbox
	end
	for _ = 1, 6 do
		Kit.tree(m, (at(place, rng:NextNumber(-45, 45), rng:NextNumber(-45, 45))).Position, "Oak")
	end
	-- A playground in the middle.
	local p = at(place, 0, 0)
	box(m, p * CFrame.new(0, 6, 0), Vector3.new(10, 1, 10), Color3.fromRGB(150, 70, 60))
	for _, x in { -4.5, 4.5 } do
		for _, z in { -4.5, 4.5 } do
			box(m, p * CFrame.new(x, 3, z), Vector3.new(0.8, 6, 0.8), Color3.fromRGB(70, 100, 140), M.Metal)
		end
	end
	Kit.wedge(m, p * CFrame.new(0, 3, -9) * CFrame.Angles(0, math.pi, 0), Vector3.new(3, 6, 8), Color3.fromRGB(190, 160, 70)).CanCollide = false
	Kit.stairs(m, p * CFrame.new(0, 0, 6) * CFrame.Angles(0, math.pi, 0), 3, 6)
	addSpot((p * CFrame.new(2, 7.5, 2)).Position, place.Tier)
end

---------------------------------------------------------------------------
-- Fort Rook: walls, watchtowers, barracks, a hangar and sandbags. Best loot.
---------------------------------------------------------------------------

local function buildFort(place: Place)
	local m = model(place.Name)
	local olive = Color3.fromRGB(110, 120, 80)
	local size = 220
	-- Perimeter walls with a gate in the middle of each side.
	for _, side in { 0, 90, 180, 270 } do
		local cf = at(place, 0, 0, side) * CFrame.new(0, 0, -size / 2)
		for _, s in { -1, 1 } do
			box(m, cf * CFrame.new(s * (size / 4 + 7), 6, 0), Vector3.new(size / 2 - 14, 12, 3), C.Concrete, M.Concrete)
		end
	end
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			Kit.watchtower(m, at(place, x * (size / 2 - 8), z * (size / 2 - 8)), 18, place.Tier)
		end
	end
	-- Barracks.
	for i = 0, 2 do
		Kit.building(m, at(place, -60, -60 + i * 42, 90), { Size = Vector3.new(46, 12, 22), Loot = 3, Tier = place.Tier, Color = olive, RoofColor = Color3.fromRGB(80, 85, 70), Roof = "Gable" })
	end
	-- Hangar (big, open front).
	Kit.building(m, at(place, 55, 40, 180), { Size = Vector3.new(60, 22, 50), Loot = 5, Tier = place.Tier, Color = Color3.fromRGB(150, 155, 150), Roof = "Flat", DoorWidth = 30, Windows = false })
	-- Command post, two floors.
	Kit.building(m, at(place, 55, -50), { Size = Vector3.new(30, 12, 26), Floors = 2, Loot = 3, Tier = place.Tier, Color = Color3.fromRGB(190, 180, 150) })
	-- Helipad.
	local pad = at(place, 0, 60)
	cylinder(m, pad * CFrame.new(0, 0.3, 0), 0.6, 30, Color3.fromRGB(80, 80, 85), M.Concrete)
	Kit.ghost(box(m, pad * CFrame.new(0, 0.65, 0), Vector3.new(8, 0.1, 2), C.Trim))
	Kit.ghost(box(m, pad * CFrame.new(-4, 0.65, 0), Vector3.new(2, 0.1, 12), C.Trim))
	Kit.ghost(box(m, pad * CFrame.new(4, 0.65, 0), Vector3.new(2, 0.1, 12), C.Trim))
	-- Sandbag walls and crates scattered around the yard.
	for _ = 1, 16 do
		local cf = at(place, rng:NextNumber(-90, 90), rng:NextNumber(-90, 90)) * Kit.anyYaw()
		if rng:NextNumber() < 0.5 then
			for row = 0, 1 do
				box(m, cf * CFrame.new(0, 1 + row * 1.8, 0), Vector3.new(12 - row, 1.8, 2.5), Color3.fromRGB(190, 170, 120), M.Fabric)
			end
		else
			Kit.crate(m, cf, 5)
			Kit.crate(m, cf * CFrame.new(5.2, 0, 0), 5)
			Kit.crate(m, cf * CFrame.new(2.6, 5, 0), 5)
			addSpot((cf * CFrame.new(2.6, 11, 0)).Position, place.Tier)
		end
	end
	-- A cartoon tank.
	local tank = model("Tank", m)
	local tcf = at(place, -10, -20, 30)
	box(tank, tcf * CFrame.new(0, 3, 0), Vector3.new(12, 4, 18), olive, M.Metal)
	for _, x in { -6.5, 6.5 } do
		box(tank, tcf * CFrame.new(x, 2, 0), Vector3.new(3, 4, 19), Color3.fromRGB(50, 50, 50), M.Metal)
	end
	box(tank, tcf * CFrame.new(0, 6.5, 1), Vector3.new(8, 3, 8), olive, M.Metal)
	log(tank, tcf * CFrame.new(0, 6.5, -8) * CFrame.Angles(0, math.rad(90), 0), 12, 1.4, olive, M.Metal)
end

---------------------------------------------------------------------------
-- Timber Yard: sawmill shed, log piles, plank stacks and trucks.
---------------------------------------------------------------------------

local function buildSawmill(place: Place)
	local m = model(place.Name)
	local bark = Color3.fromRGB(110, 78, 52)

	-- Open-sided mill shed: a roof on posts with a saw bench inside.
	local shed = at(place, 0, 0, 20)
	for x = -30, 30, 15 do
		for _, z in { -18, 18 } do
			box(m, shed * CFrame.new(x, 9, z), Vector3.new(1.5, 18, 1.5), C.DarkWood, M.Wood)
		end
	end
	box(m, shed * CFrame.new(0, 18.5, 0), Vector3.new(64, 1, 40), Color3.fromRGB(140, 60, 50), M.CorrodedMetal)
	box(m, shed * CFrame.new(0, 2, 0), Vector3.new(40, 4, 6), C.Metal, M.Metal)
	Kit.ghost(cylinder(m, shed * CFrame.new(0, 5, 0) * CFrame.Angles(math.rad(90), 0, 0), 0.3, 6, Color3.fromRGB(200, 200, 210), M.Metal))
	addSpot((shed * CFrame.new(10, 1.5, 8)).Position, place.Tier)
	addSpot((shed * CFrame.new(-12, 1.5, -8)).Position, place.Tier)

	-- Log piles (good cover).
	for i = 0, 4 do
		local cf = at(place, -70 + i * 30, 70, rng:NextNumber(-10, 10))
		for row = 0, 2 do
			for k = 0, 3 - row do
				log(m, cf * CFrame.new(0, 1.6 + row * 2.8, (k - (3 - row) / 2) * 3.1) , 22, 3, bark, M.Wood)
			end
		end
	end
	-- Plank stacks.
	for _ = 1, 6 do
		local cf = at(place, rng:NextNumber(-90, 90), rng:NextNumber(-90, -40)) * Kit.anyYaw()
		box(m, cf * CFrame.new(0, 2, 0), Vector3.new(6, 4, 16), Color3.fromRGB(214, 176, 120), M.WoodPlanks)
	end
	Kit.building(m, at(place, 80, -20, -90), { Size = Vector3.new(24, 11, 20), Floors = 2, Loot = 2, Tier = place.Tier, Color = C.Wood })
	Kit.building(m, at(place, -85, -10, 90), { Size = Vector3.new(30, 14, 24), Loot = 3, Tier = place.Tier, Color = Color3.fromRGB(160, 110, 80), Roof = "Gable" })
	Kit.watchtower(m, at(place, 60, 70), 16, place.Tier)
	for _ = 1, 2 do
		Kit.car(m, at(place, rng:NextNumber(-60, 60), rng:NextNumber(-60, 60)) * Kit.anyYaw(), Color3.fromRGB(70, 110, 170))
	end
	for _ = 1, 8 do
		local x, z = place.Position.X + rng:NextNumber(-130, 130), place.Position.Z + rng:NextNumber(-130, 130)
		if not Kit.isBlocked(x, z) then
			Kit.tree(m, Vector3.new(x, ground(x, z) - 0.5, z), "Pine")
		end
	end
end

---------------------------------------------------------------------------
-- Sunny Sands: beach huts, umbrellas, a lifeguard tower, a pier and a hotel.
---------------------------------------------------------------------------

local function palm(parent: Instance, position: Vector3, scale: number)
	local m = model("Palm", parent)
	local trunk = Color3.fromRGB(150, 115, 80)
	local cf = CFrame.new(position) * Kit.anyYaw()
	for i = 0, 5 do
		cf = cf * CFrame.new(0, 2.6 * scale, 0) * CFrame.Angles(math.rad(5), 0, 0)
		cylinder(m, cf, 2.8 * scale, (1.8 - i * 0.12) * scale, trunk, M.Wood)
	end
	local top = cf * CFrame.new(0, 1.5 * scale, 0)
	for i = 0, 6 do
		local leaf = top * CFrame.Angles(0, i * math.pi * 2 / 7, 0) * CFrame.Angles(math.rad(-20), 0, 0) * CFrame.new(0, 0, -5 * scale)
		Kit.ghost(box(m, leaf, Vector3.new(2.6 * scale, 0.3, 10 * scale), Color3.fromRGB(70, 160, 60), M.Grass))
	end
	Kit.ghost(ball(m, (top * CFrame.new(0, -1, 0)).Position, 1.6 * scale, Color3.fromRGB(110, 80, 50)))
end

local function buildBeach(place: Place)
	local m = model(place.Name)
	local shoreDist, out = findShore(place.Position)
	local shore = place.Position + out * shoreDist
	local facing = CFrame.lookAt(Vector3.new(shore.X, place.Position.Y, shore.Z), Vector3.new(shore.X, place.Position.Y, shore.Z) + out)
	-- facing: -Z points out to sea, z = 0 is the water's edge.

	local function onSand(x: number, z: number): CFrame
		local p = (facing * CFrame.new(x, 0, z)).Position
		return CFrame.new(p.X, ground(p.X, p.Z), p.Z) * (facing - facing.Position)
	end

	-- Beach huts in a row.
	for i = -3, 3 do
		local cf = onSand(i * 22, 45)
		Kit.building(m, cf, { Size = Vector3.new(12, 9, 12), Loot = 1, Tier = place.Tier, Color = Kit.pick(C.Walls), Foundation = 4 })
	end
	-- Umbrellas and towels.
	for _ = 1, 14 do
		local cf = onSand(rng:NextNumber(-90, 90), rng:NextNumber(10, 30))
		local color = Color3.fromHSV(rng:NextNumber(), 0.4, 0.75)
		Kit.ghost(cylinder(m, cf * CFrame.new(0, 4, 0), 8, 0.4, C.Trim))
		Kit.ghost(cylinder(m, cf * CFrame.new(0, 8, 0), 0.6, 9, color, M.Fabric))
		Kit.ghost(box(m, cf * CFrame.new(2, 0.1, 2) * Kit.anyYaw(), Vector3.new(3, 0.2, 6), Color3.fromHSV(rng:NextNumber(), 0.35, 0.75), M.Fabric))
	end
	-- Palms.
	for _ = 1, 16 do
		local x, z = rng:NextNumber(-130, 130), rng:NextNumber(20, 110)
		local p = (facing * CFrame.new(x, 0, z)).Position
		palm(m, Vector3.new(p.X, ground(p.X, p.Z) - 0.5, p.Z), rng:NextNumber(0.9, 1.2))
	end
	-- Lifeguard towers.
	for _, x in { -60, 60 } do
		local t = Kit.watchtower(m, onSand(x, 15), 10, place.Tier)
		for _, part in t:GetChildren() do
			if part:IsA("BasePart") and part.Size.Y < 2 and part.Size.X > 8 then
				part.Color = Color3.fromRGB(230, 70, 60)
			end
		end
	end
	-- Pier with a snack shack at the end.
	local pcf = pier(m, facing * CFrame.new(0, 0, 6), 110, 14)
	Kit.building(m, pcf * CFrame.new(0, 0.5, -100), { Size = Vector3.new(14, 9, 12), Loot = 2, Tier = "medium", Color = Color3.fromRGB(210, 185, 120), Interior = "Shop" })
	boat(m, pcf * CFrame.new(-16, 0, -60), Color3.fromRGB(240, 240, 240))
	-- Volleyball net.
	local net = onSand(-30, 30)
	for _, x in { -8, 8 } do
		box(m, net * CFrame.new(x, 4, 0), Vector3.new(0.5, 8, 0.5), C.Trim)
	end
	Kit.ghost(box(m, net * CFrame.new(0, 6, 0), Vector3.new(16, 3, 0.1), Color3.fromRGB(240, 240, 240))).Transparency = 0.5
	-- Beach hotel set back from the sand.
	Kit.building(m, onSand(40, 120), { Size = Vector3.new(44, 12, 28), Floors = 3, Loot = 3, Tier = place.Tier, Color = Color3.fromRGB(250, 235, 210), RoofColor = Color3.fromRGB(60, 150, 170), Roof = "Flat", Foundation = 6 })
end

---------------------------------------------------------------------------
-- Volt Station: cooling towers, a transformer yard and a control building.
---------------------------------------------------------------------------

local function buildPower(place: Place)
	local m = model(place.Name)
	-- Cooling towers (wider at the bottom and top, like the real thing).
	for i, offset in { Vector2.new(-60, 50), Vector2.new(10, 70) } do
		local cf = at(place, offset.X, offset.Y)
		local d = 44 - i * 4
		cylinder(m, cf * CFrame.new(0, 10, 0), 20, d, Color3.fromRGB(220, 220, 215), M.Concrete)
		cylinder(m, cf * CFrame.new(0, 30, 0), 20, d * 0.85, Color3.fromRGB(225, 225, 220), M.Concrete)
		cylinder(m, cf * CFrame.new(0, 48, 0), 16, d * 0.9, Color3.fromRGB(230, 230, 225), M.Concrete)
		cylinder(m, cf * CFrame.new(0, 56.5, 0), 1, d * 0.92, Color3.fromRGB(200, 70, 60), M.Concrete)
	end
	-- Transformer yard behind a fence.
	local yard = at(place, 50, -40)
	for x = -30, 30, 15 do
		for z = -20, 20, 20 do
			box(m, yard * CFrame.new(x, 4, z), Vector3.new(7, 8, 6), Color3.fromRGB(120, 130, 140), M.Metal)
			for k = -1, 1 do
				Kit.ghost(cylinder(m, yard * CFrame.new(x + k * 2, 9.5, z), 3, 0.8, Color3.fromRGB(190, 120, 70), M.Metal))
			end
		end
	end
	for _, s in { -1, 1 } do
		Kit.fence(m, (yard * CFrame.new(-40, 0, s * 32)).Position, (yard * CFrame.new(40, 0, s * 32)).Position, Color3.fromRGB(160, 160, 160))
	end
	addSpot((yard * CFrame.new(-7.5, 1.5, -10)).Position, place.Tier)
	addSpot((yard * CFrame.new(7.5, 1.5, 10)).Position, place.Tier)
	-- Big pipes.
	for i = 0, 2 do
		log(m, at(place, -10, -10 + i * 7) * CFrame.new(0, 3 + i % 2, 0), 90, 4, Color3.fromRGB(200, 170, 60), M.Metal)
	end
	-- Control building and a workshop.
	Kit.building(m, at(place, -70, -50, 90), { Size = Vector3.new(34, 12, 28), Floors = 2, Loot = 3, Tier = place.Tier, Color = Color3.fromRGB(200, 210, 220), Roof = "Flat" })
	Kit.building(m, at(place, 0, -90), { Size = Vector3.new(28, 14, 22), Loot = 3, Tier = place.Tier, Color = Color3.fromRGB(230, 200, 120), Roof = "Flat", DoorWidth = 10, Interior = "Warehouse" })
	-- Electricity pylons.
	for i = 0, 2 do
		local cf = at(place, 100, -100 + i * 90)
		local steel = Color3.fromRGB(170, 170, 175)
		for _, x in { -3, 3 } do
			box(m, cf * CFrame.new(x, 20, 0), Vector3.new(1, 40, 1), steel, M.Metal)
		end
		box(m, cf * CFrame.new(0, 34, 0), Vector3.new(18, 1, 1), steel, M.Metal)
		box(m, cf * CFrame.new(0, 28, 0), Vector3.new(14, 1, 1), steel, M.Metal)
	end
	for _ = 1, 10 do
		local cf = at(place, rng:NextNumber(-110, 110), rng:NextNumber(-110, 110)) * Kit.anyYaw()
		if rng:NextNumber() < 0.5 then
			Kit.barrel(m, cf)
		else
			Kit.crate(m, cf)
		end
	end
end

---------------------------------------------------------------------------
-- Gull Point: a lighthouse on the rocky coast with a keeper's cottage.
---------------------------------------------------------------------------

local function buildLighthouse(place: Place)
	local m = model(place.Name)
	local shoreDist, out = findShore(place.Position)
	local spot = place.Position + out * math.max(shoreDist - 40, 0)
	local base = CFrame.new(spot.X, ground(spot.X, spot.Z), spot.Z)
	local height = 70
	for i = 0, 6 do
		local color = if i % 2 == 0 then Color3.fromRGB(240, 240, 240) else Color3.fromRGB(210, 60, 55)
		cylinder(m, base * CFrame.new(0, i * 10 + 5, 0), 10, 16 - i, color, M.SmoothPlastic)
	end
	cylinder(m, base * CFrame.new(0, height + 0.5, 0), 1, 16, Color3.fromRGB(60, 60, 60), M.Metal)
	Kit.ghost(cylinder(m, base * CFrame.new(0, height + 4, 0), 6, 7, Color3.fromRGB(255, 240, 160), M.Neon))
	ball(m, (base * CFrame.new(0, height + 8, 0)).Position, 8, Color3.fromRGB(210, 60, 55))
	local ladder = Instance.new("TrussPart")
	ladder.Anchored = true
	ladder.Size = Vector3.new(2, height + 4, 2)
	ladder.CFrame = base * CFrame.new(0, (height + 4) / 2, -9)
	ladder.Color = Color3.fromRGB(60, 60, 60)
	ladder.Parent = m
	addSpot((base * CFrame.new(4, height + 2, 4)).Position, "high")
	addSpot((base * CFrame.new(-4, height + 2, -4)).Position, "medium")

	Kit.building(m, at(place, 0, 0, faceToward(place.Position.X, place.Position.Z, spot.X, spot.Z)), { Size = Vector3.new(24, 11, 20), Floors = 2, Loot = 2, Tier = place.Tier, Color = Color3.fromRGB(240, 240, 235), RoofColor = Color3.fromRGB(60, 90, 140) })
	Kit.shed(m, at(place, 35, 25, 45), place.Tier)
	for _ = 1, 14 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(20, 80)
		local x, z = spot.X + math.cos(a) * d, spot.Z + math.sin(a) * d
		Kit.rock(m, Vector3.new(x, ground(x, z) - 1, z), rng:NextNumber(5, 12))
	end
end

---------------------------------------------------------------------------
-- Mirror Lake: fishing cabins, a jetty and rowboats around a lake.
---------------------------------------------------------------------------

local function buildLake(place: Place)
	local m = model(place.Name)
	local origin = place.Position
	local level = IslandTerrain.LakeLevel
	-- Cabins on the shore, facing the water.
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2 + 0.4
		local x, z = math.cos(a) * (place.Radius + 22), math.sin(a) * (place.Radius + 22)
		local wx, wz = origin.X + x, origin.Z + z
		local cf = CFrame.new(wx, ground(wx, wz), wz) * CFrame.Angles(0, math.rad(faceToward(x, z, 0, 0)), 0)
		Kit.building(m, cf, { Size = Vector3.new(18, 10, 16), Loot = 2, Tier = place.Tier, Color = Kit.pick({ C.Wood, Color3.fromRGB(120, 90, 70), Color3.fromRGB(80, 110, 120) }), Foundation = 6 })
	end
	-- Jetty out onto the water, with rowboats.
	local jettyStart = Vector3.new(origin.X, level + 2.5, origin.Z - place.Radius - 10)
	local jetty = CFrame.lookAt(jettyStart, Vector3.new(origin.X, level + 2.5, origin.Z))
	box(m, jetty * CFrame.new(0, 0, -30), Vector3.new(8, 1, 60), C.Wood, M.WoodPlanks)
	for z = 0, 60, 10 do
		for _, x in { -3.6, 3.6 } do
			cylinder(m, jetty * CFrame.new(x, -5, -z), 10, 0.9, C.DarkWood, M.Wood)
		end
	end
	addSpot((jetty * CFrame.new(0, 1.5, -55)).Position, place.Tier)
	for i = 0, 2 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(20, place.Radius - 30)
		local cf = CFrame.new(origin.X + math.cos(a) * d, level + 0.4, origin.Z + math.sin(a) * d) * Kit.anyYaw()
		local color = Kit.pick({ Color3.fromRGB(200, 80, 60), Color3.fromRGB(60, 120, 180), Color3.fromRGB(240, 240, 240) })
		box(m, cf, Vector3.new(4, 1.6, 10), color, M.Wood)
		box(m, cf * CFrame.new(0, 0.6, 0), Vector3.new(3.4, 0.4, 9), C.Wood, M.WoodPlanks)
		if i == 0 then
			addSpot((cf * CFrame.new(0, 2, 0)).Position, place.Tier)
		end
	end
	-- Reeds and trees around the shore.
	for _ = 1, 40 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = place.Radius + rng:NextNumber(-12, 8)
		local x, z = origin.X + math.cos(a) * d, origin.Z + math.sin(a) * d
		local y = math.max(ground(x, z), level)
		for _ = 1, 3 do
			Kit.ghost(box(m, CFrame.new(x + rng:NextNumber(-1.5, 1.5), y + 2, z + rng:NextNumber(-1.5, 1.5)), Vector3.new(0.3, 4, 0.3), Color3.fromRGB(110, 150, 60), M.Grass))
		end
	end
	for _ = 1, 18 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = place.Radius + rng:NextNumber(30, 70)
		local x, z = origin.X + math.cos(a) * d, origin.Z + math.sin(a) * d
		if not Kit.isBlocked(x, z) then
			Kit.tree(m, Vector3.new(x, ground(x, z) - 0.5, z))
		end
	end
	for _ = 1, 4 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = place.Radius + rng:NextNumber(14, 24)
		local x, z = origin.X + math.cos(a) * d, origin.Z + math.sin(a) * d
		Kit.bench(m, CFrame.new(x, ground(x, z), z) * CFrame.Angles(0, math.rad(faceToward(0, 0, math.cos(a), math.sin(a))), 0))
	end
end

---------------------------------------------------------------------------
-- The Armory: a lone concrete bunker on a hilltop. Four armory lockers inside always hold
-- an Epic gun (server/GunLockers.luau), so it's worth fighting over. Open doorways front and
-- back, slit windows, sandbag cover outside.
---------------------------------------------------------------------------

local function buildArmory(place: Place)
	local m = model(place.Name)
	-- Its own seeded random, so adding the Armory doesn't reshuffle the rest of the island.
	local arng = Random.new(7340)
	local w, d, h, wall = 46, 30, 13, 1.5
	local concrete = Color3.fromRGB(128, 128, 122)
	local origin = at(place, 0, 0, arng:NextNumber(0, 360))
	local foundation = 8
	box(m, origin * CFrame.new(0, 0.5 - foundation / 2, 0), Vector3.new(w + 2, 1 + foundation, d + 2), C.Concrete, M.Concrete)
	local base = origin * CFrame.new(0, 1, 0)
	local doorway = { { X = 0, Width = 8, Bottom = 0, Top = 9 } }
	local slits = { { X = -8, Width = 5, Bottom = 8.5, Top = 10.5 }, { X = 8, Width = 5, Bottom = 8.5, Top = 10.5 } }
	Kit.wall(m, base * CFrame.new(0, 0, -d / 2 + wall / 2), w, h, wall, concrete, doorway, M.Concrete)
	Kit.wall(m, base * CFrame.new(0, 0, d / 2 - wall / 2) * CFrame.Angles(0, math.pi, 0), w, h, wall, concrete, { { X = 0, Width = 8, Bottom = 0, Top = 9 } }, M.Concrete)
	Kit.wall(m, base * CFrame.new(-w / 2 + wall / 2, 0, 0) * CFrame.Angles(0, math.rad(90), 0), d - 2 * wall, h, wall, concrete, slits, M.Concrete, true)
	Kit.wall(m, base * CFrame.new(w / 2 - wall / 2, 0, 0) * CFrame.Angles(0, math.rad(-90), 0), d - 2 * wall, h, wall, concrete, { { X = -8, Width = 5, Bottom = 8.5, Top = 10.5 }, { X = 8, Width = 5, Bottom = 8.5, Top = 10.5 } }, M.Concrete, true)
	-- Flat roof with a lip, and a dim light inside.
	box(m, base * CFrame.new(0, h + 0.5, 0), Vector3.new(w + 1, 1, d + 1), C.Roof, M.Concrete)
	for _, sx in { -1, 1 } do
		box(m, base * CFrame.new(sx * (w / 2 + 0.25), h + 1.5, 0), Vector3.new(0.5, 1, d + 1), concrete, M.Concrete)
	end
	local lamp = Kit.ghost(box(m, base * CFrame.new(0, h - 0.3, 0), Vector3.new(6, 0.3, 1), Color3.fromRGB(230, 225, 200), M.Neon))
	local light = Instance.new("PointLight")
	light.Range = 30
	light.Brightness = 0.8
	light.Color = Color3.fromRGB(255, 240, 210)
	light.Parent = lamp
	Kit.sign(m, base * CFrame.new(0, 10.6, -d / 2 - 0.2), Vector3.new(14, 2.2, 0.3), "ARMORY", Color3.fromRGB(46, 50, 44), Color3.fromRGB(215, 190, 110))
	-- Four armory lockers, two on each side wall, facing the middle.
	for _, sx in { -1, 1 } do
		for _, z in { -6, 6 } do
			Kit.gunLocker(m, base * CFrame.new(sx * (w / 2 - wall - 1.4), 0, z) * CFrame.Angles(0, math.rad(-90 * sx), 0), "Armory")
		end
	end
	-- Crates down the middle (cover, and good loot on top).
	for _, x in { -9, 9 } do
		local cf = base * CFrame.new(x, 0, 0) * CFrame.Angles(0, math.rad(arng:NextNumber(-10, 10)), 0)
		Kit.crate(m, cf, 4)
		Kit.crate(m, cf * CFrame.new(0, 0, 4.2), 4)
		addSpot((cf * CFrame.new(0, 4.8, 0)).Position, place.Tier)
		addSpot((cf * CFrame.new(0, 4.8, 4.2)).Position, place.Tier)
	end
	addSpot((base * CFrame.new(0, 1, 4)).Position, place.Tier)
	-- Sandbag cover outside both doorways.
	for _, side in { -1, 1 } do
		for _, x in { -10, 10 } do
			local cf = base * CFrame.new(x, -1, side * (d / 2 + 12)) * CFrame.Angles(0, math.rad(arng:NextNumber(-15, 15)), 0)
			for row = 0, 1 do
				box(m, cf * CFrame.new(0, 1 + row * 1.8, 0), Vector3.new(10 - row, 1.8, 2.5), Color3.fromRGB(150, 138, 105), M.Fabric)
			end
		end
	end
	-- A watchtower and a few crates on the hill around it.
	Kit.watchtower(m, origin * CFrame.new(-34, 0, 26), 14, place.Tier)
	for _ = 1, 4 do
		local a = arng:NextNumber(0, math.pi * 2)
		local r = arng:NextNumber(32, 44)
		local cf = origin * CFrame.new(math.cos(a) * r, 0, math.sin(a) * r) * CFrame.Angles(0, arng:NextNumber(0, math.pi * 2), 0)
		Kit.crate(m, cf, 5)
		addSpot((cf * CFrame.new(0, 6, 0)).Position, "medium")
	end
	Kit.addFootprint(base, Vector3.new(w, h, d))
	table.insert(Kit.interiors, { CFrame = base * CFrame.new(0, h / 2, 0), Size = Vector3.new(w - 2 * wall - 0.4, h, d - 2 * wall - 0.4) })
end

---------------------------------------------------------------------------

local BUILDERS: { [string]: (Place) -> () } = {
	Town = buildTown,
	Port = buildPort,
	Farm = buildFarm,
	Quarry = buildQuarry,
	Tower = buildTower,
	Mall = buildMall,
	Camp = buildCamp,
	Suburb = buildSuburb,
	Fort = buildFort,
	Sawmill = buildSawmill,
	Beach = buildBeach,
	Power = buildPower,
	Lighthouse = buildLighthouse,
	Lake = buildLake,
	Armory = buildArmory,
}

-- FREDO builds some places by hand: a Folder (or Model) inside Workspace > MyBuilds named
-- after a place (e.g. "Old Town", spaces and capitals don't matter) switches the game's own
-- buildings off there, as soon as something is put in it. The ground is still levelled and the roads still run to it.
local function squash(name: string): string
	return (string.gsub(string.lower(name), "[^%a%d]", ""))
end

function Places.handBuilt(placeName: string): Instance?
	local mine = workspace:FindFirstChild("MyBuilds")
	if not mine then
		return nil
	end
	local wanted = squash(placeName)
	for _, child in mine:GetChildren() do
		-- Only once something is in it: an empty folder leaves the game's town in place.
		if (child:IsA("Folder") or child:IsA("Model")) and squash(child.Name) == wanted and child:FindFirstChildWhichIsA("PVInstance", true) then
			return child
		end
	end
	return nil
end

function Places.buildAll()
	for _, place in MapLayout.Places do
		local builder = BUILDERS[place.Kind]
		Kit.setActivePlace(place.Name)
		if Places.handBuilt(place.Name) then
			print(`[RUSH] {place.Name} is built by hand (MyBuilds > {place.Name}), so the game adds no buildings there.`)
		elseif builder then
			builder(place)
		else
			warn(`[RUSH] No builder for place kind "{place.Kind}" ({place.Name}).`)
		end
	end
	Kit.setActivePlace(nil)
end

return Places
