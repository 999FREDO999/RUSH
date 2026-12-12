--!strict
-- OLD TOWN: an old market town that was evacuated years ago and left to rot.
--
-- No grid. A winding high street runs west to east through a cobbled market square.
-- Lanes branch off it to the landmarks, each one a different kind of fight:
--   * Market square: a crumbling CLOCK TOWER you can climb (lookout over the whole town),
--     a dry broken fountain, abandoned market stalls, a toppled war memorial and a burnt-out
--     army lorry behind sandbags.
--   * Church Lane (north): ST. ASHBY'S CHURCH, half its roof caved in, pews to hide behind,
--     a BELL TOWER to snipe from, and a graveyard with a crypt and the fallen spire.
--   * Mill Road (east): ASHFORD MILL, a big brick mill with a tall chimney and a ladder to its
--     roof, and a row of terraced workers' houses.
--   * Station Road (south): the old STATION with a long platform and a TRAIN that never left,
--     carriages you can run through, one derailed and lying on its side.
--   * The east end of the high street: an abandoned ARMY CHECKPOINT (barriers, sandbags,
--     a watchtower, a supply tent) with good loot.
--   * Quiet closes of old houses in the corners, some burnt out, some collapsed into ruins.
-- Everything is overgrown: ivy on walls, weeds in the cracks, dead trees, rubble and wrecks in
-- the streets for cover.
--
-- Houses and shops are still made by Kit.building, so FREDO's free models in
-- ServerStorage > PlaceModels > Old Town > Houses / Shops / Cars replace ours automatically.

local Kit = require(script.Parent.Kit)
local Streets = require(script.Parent.Streets)

local OldTown = {}

local C = Kit.Colors
local M = Enum.Material
local box, cylinder = Kit.box, Kit.cylinder
local V = Vector3.new

type Town = Streets.Town

-- Old, faded colours: soot-stained brick, grubby plaster, moss-green and rust roofs.
local OLD_WALLS = {
	Color3.fromRGB(138, 98, 80),
	Color3.fromRGB(120, 86, 72),
	Color3.fromRGB(160, 150, 130),
	Color3.fromRGB(150, 138, 118),
	Color3.fromRGB(128, 120, 104),
	Color3.fromRGB(112, 104, 96),
	Color3.fromRGB(146, 120, 92),
}
local OLD_ROOFS = {
	Color3.fromRGB(78, 66, 60),
	Color3.fromRGB(66, 70, 64),
	Color3.fromRGB(96, 70, 56),
	Color3.fromRGB(70, 72, 76),
}
local SHOP_SIGNS = {
	"BUTCHER", "PHARMACY", "BAKERY", "HARDWARE", "PAWN SHOP", "BOOKS", "TAILOR", "CAFE",
	"GROCER", "BARBER", "RADIO REPAIR", "PRINTERS", "TOBACCONIST", "IRONMONGER", "FISH & CHIPS",
	"CHEMIST", "TOYS", "SHOES", "OFF LICENCE", "LAUNDRETTE",
}
local GRAND_SIGNS = { "GRAND HOTEL", "TOWN HALL", "BANK", "THE CROWN", "POST OFFICE", "LIBRARY" }
local OLIVE = Color3.fromRGB(86, 92, 62)

---------------------------------------------------------------------------
-- Streets (local x/z from the town centre; +X east, +Z south)
---------------------------------------------------------------------------

local HIGH_W, HIGH_PAVE = 16, 3.5
local LANE_W, LANE_PAVE = 12, 3
local CLOSE_W, CLOSE_PAVE = 10, 2.5

local HIGH_WEST = { V(-200, 0, 40), V(-130, 0, 18), V(-60, 0, 4), V(-40, 0, 0) }
local HIGH_EAST = { V(40, 0, 0), V(110, 0, -14), V(170, 0, -34), V(198, 0, -44) }
local CHURCH_LANE = { V(0, 0, -40), V(-6, 0, -100), V(-24, 0, -150), V(-50, 0, -186) }
local STATION_ROAD = { V(0, 0, 40), V(6, 0, 100), V(10, 0, 126) }
local MILL_ROAD = { V(105, 0, -13), V(104, 0, -80), V(92, 0, -150) }
local WEST_CLOSE = { V(-110, 0, 14), V(-118, 0, -50), V(-112, 0, -105) }
local EAST_CLOSE = { V(5, 0, 88), V(70, 0, 96), V(126, 0, 82) }
local SOUTH_LANE = { V(3, 0, 68), V(-60, 0, 74), V(-135, 0, 100) }
local CIRCLE = 28

---------------------------------------------------------------------------
-- Market square
---------------------------------------------------------------------------

local function marketStall(town: Town, m: Instance, cf: CFrame)
	local r = town.Rng
	local wood = C.DarkWood
	for _, x in { -3.6, 3.6 } do
		for _, z in { -2, 2 } do
			box(m, cf * CFrame.new(x, 3.5, z), V(0.4, 7, 0.4), wood, M.Wood)
		end
	end
	box(m, cf * CFrame.new(0, 2.8, -1), V(8, 0.4, 2.6), C.Wood, M.WoodPlanks)
	box(m, cf * CFrame.new(0, 1.4, -2.2), V(8, 2.4, 0.2), C.Wood, M.WoodPlanks)
	-- Torn canopy sagging to one side.
	local cloth = Streets.pick(town, { Color3.fromRGB(120, 60, 52), Color3.fromRGB(64, 84, 96), Color3.fromRGB(110, 100, 70), Color3.fromRGB(80, 90, 70) })
	Kit.ghost(box(m, cf * CFrame.new(r:NextNumber(-1, 1), 7.2, 0) * CFrame.Angles(math.rad(r:NextNumber(-14, 14)), 0, math.rad(r:NextNumber(-10, 10))), V(r:NextNumber(5, 8.4), 0.15, 5), cloth, M.Fabric))
	Kit.crate(m, cf * CFrame.new(r:NextNumber(-3, 3), 0, 2.6) * Kit.anyYaw(), 2.4)
	Kit.addSpot((cf * CFrame.new(r:NextNumber(-2.5, 2.5), 3.6, -1)).Position, town.Tier)
end

local function sandbags(town: Town, m: Instance, cf: CFrame, length: number, rows: number?)
	local bag = Color3.fromRGB(150, 136, 104)
	local n = math.max(2, math.floor(length / 2.2))
	for row = 0, (rows or 3) - 1 do
		for k = 0, n - 1 - (row % 2) do
			local x = -length / 2 + 1.1 + k * 2.2 + (row % 2) * 1.1
			box(m, cf * CFrame.new(x, 0.45 + row * 0.85, 0) * CFrame.Angles(0, math.rad(town.Rng:NextNumber(-6, 6)), 0), V(2.1, 0.85, 1.3), bag:Lerp(Color3.fromRGB(110, 100, 78), town.Rng:NextNumber()), M.Fabric)
		end
	end
end

local function clockTower(town: Town, m: Instance)
	local cf = Streets.facing(town, 26, -26, 0, 0)
	local w = 18
	local tower, lookout = Streets.tower(town, m, cf, 44, { Width = w, Color = Color3.fromRGB(150, 134, 112), Material = M.Brick, Tier = "high" })
	tower.Name = "ClockTower"
	-- A clock face on each side, under the lookout. One is smashed; the rest stopped at
	-- different times.
	for k = 0, 3 do
		local face = cf * CFrame.Angles(0, k * math.pi / 2, 0) * CFrame.new(0, lookout - 7, -w / 2 - 0.3)
		local dial = Kit.log(tower, face * CFrame.Angles(0, math.rad(90), 0), 0.4, 9, if k == 2 then Color3.fromRGB(40, 40, 40) else Color3.fromRGB(205, 198, 176), M.SmoothPlastic)
		Kit.ghost(dial)
		Kit.ghost(Kit.log(tower, face * CFrame.new(0, 0, 0.1) * CFrame.Angles(0, math.rad(90), 0), 0.5, 10, Color3.fromRGB(60, 56, 50), M.Metal))
		if k ~= 2 then
			for _, hand in { { 3.4, town.Rng:NextNumber(0, 360) }, { 2.4, town.Rng:NextNumber(0, 360) } } do
				Kit.ghost(box(tower, face * CFrame.new(0, 0, -0.3) * CFrame.Angles(0, 0, math.rad(hand[2])) * CFrame.new(0, hand[1] / 2, 0), V(0.35, hand[1], 0.12), Color3.fromRGB(30, 28, 26), M.Metal))
			end
		end
	end
	-- Stepped slate cap on the roof.
	local roofY = 1 + lookout - 1 + 9
	for k = 1, 4 do
		box(tower, cf * CFrame.new(0, roofY + k * 1.6, 0), V(w + 1.5 - k * 4, 1.6, w + 1.5 - k * 4), Color3.fromRGB(64, 66, 70), M.Slate)
	end
	cylinder(tower, cf * CFrame.new(0, roofY + 9, 0), 4, 0.4, Color3.fromRGB(60, 60, 60), M.Metal)
end

local function marketSquare(town: Town, m: Instance)
	local r = town.Rng
	local centre = Streets.at(town, 0, 0)
	box(m, centre * CFrame.new(0, 0.24, 0), V(80, 0.48, 80), Color3.fromRGB(140, 134, 124), M.Cobblestone)
	Streets.keepClear(town, centre, 82, 82)
	-- Moss and weeds between the cobbles.
	for _ = 1, 26 do
		Streets.weeds(town, m, (centre * CFrame.new(r:NextNumber(-38, 38), 0.4, r:NextNumber(-38, 38))).Position, r:NextNumber(0.5, 1))
	end
	-- The fountain, long dry, its top tier broken off and lying in the basin.
	cylinder(m, centre * CFrame.new(0, 1.3, 0), 1.6, 20, C.Concrete, M.Concrete)
	cylinder(m, centre * CFrame.new(0, 1.6, 0), 1.2, 17, Color3.fromRGB(70, 72, 62), M.Ground)
	cylinder(m, centre * CFrame.new(0, 4, 0), 5, 2.4, C.Concrete, M.Concrete)
	Kit.log(m, centre * CFrame.new(3, 2.8, 2) * CFrame.Angles(0, math.rad(30), math.rad(12)), 6, 2, C.Concrete, M.Concrete)
	cylinder(m, centre * CFrame.new(-3.5, 2.6, -2.5) * CFrame.Angles(math.rad(25), 0, math.rad(15)), 0.6, 6, C.Concrete, M.Concrete)
	Kit.addSpot((centre * CFrame.new(0, 2.6, 5)).Position, town.Tier)
	-- Benches round it (practice dummies stand 22 studs out in Studio, kept clear).
	for k = 0, 3 do
		Kit.bench(m, centre * CFrame.Angles(0, k * math.pi / 2 + math.pi / 4, 0) * CFrame.new(0, 0.4, -14) * CFrame.Angles(0, math.pi, 0))
	end
	-- Market stalls.
	for _, p in { { -31, 12 }, { -31, -12 }, { -13, 31 }, { 13, 31 }, { -13, -31 } } do
		marketStall(town, m, Streets.facing(town, p[1], p[2], 0, 0))
	end
	-- Toppled war memorial: plinth, and the obelisk broken across the cobbles.
	local memo = Streets.at(town, -27, -27, 45)
	box(m, memo * CFrame.new(0, 1.5, 0), V(6, 3, 6), Color3.fromRGB(150, 148, 140), M.Granite)
	box(m, memo * CFrame.new(0, 3.4, 0), V(3.4, 0.8, 3.4), Color3.fromRGB(150, 148, 140), M.Granite)
	box(m, memo * CFrame.new(5, 1.5, 2) * CFrame.Angles(math.rad(90), math.rad(20), 0) * CFrame.Angles(0, 0, math.rad(4)), V(2.4, 9, 2.4), Color3.fromRGB(160, 158, 150), M.Granite)
	box(m, memo * CFrame.new(10.5, 1.1, 4.5) * CFrame.Angles(math.rad(90), math.rad(35), 0), V(2, 4, 2), Color3.fromRGB(160, 158, 150), M.Granite)
	-- The army's last stand: a burnt-out lorry behind a ring of sandbags, with loot.
	local camp = Streets.at(town, 26, 26, -45)
	local lorry = Kit.truck(m, camp * CFrame.new(0, 0, 0), "high", OLIVE)
	Streets.burn(town, lorry)
	for k = 0, 2 do
		sandbags(town, m, camp * CFrame.Angles(0, math.rad(-60 + k * 60), 0) * CFrame.new(0, 0, -15), 10)
	end
	Kit.addSpot((camp * CFrame.new(-6, 1.6, -12)).Position, "high")
	clockTower(town, m)
	-- A dead tree and planters gone wild in the corners.
	Streets.deadTree(town, m, (centre * CFrame.new(-34, 0.4, 34)).Position, 1.2)
	Kit.planter(m, centre * CFrame.new(34, 0, 36), 10, 4, false)
end

---------------------------------------------------------------------------
-- St. Ashby's Church and the graveyard
---------------------------------------------------------------------------

local function church(town: Town, m: Instance)
	local r = town.Rng
	-- Faces west onto Church Lane. Local: -Z = west (front), +X = north (graveyard side).
	local cf = Streets.facing(town, 50, -105, -100, -105)
	local L, W, H = 56, 24, 22
	local stone = Color3.fromRGB(146, 140, 128)
	local nave = Kit.model("Church", m)
	local base = cf * CFrame.new(0, 1, 0)
	box(nave, cf * CFrame.new(0, 0.5, 0), V(W + 1, 1, L + 1), Color3.fromRGB(110, 106, 100), M.Slate)
	local t = 1.4
	Streets.holedWall(nave, base * CFrame.new(0, 0, -L / 2 + t / 2), W, H, t, stone, M.Cobblestone, {
		{ X = 0, Width = 5, Bottom = 0, Top = 9 },
	})
	Streets.holedWall(nave, base * CFrame.new(0, 0, L / 2 - t / 2) * CFrame.Angles(0, math.pi, 0), W, H, t, stone, M.Cobblestone, {
		{ X = 0, Width = 6, Bottom = 7, Top = 18 },
	})
	for _, s in { -1, 1 } do
		local holes = {}
		for k = -2, 2 do
			if not (s > 0 and k == 0) then
				table.insert(holes, { X = k * 10, Width = 3, Bottom = 6, Top = 17 })
			end
		end
		if s > 0 then
			table.insert(holes, { X = 0, Width = 5, Bottom = 0, Top = 9 }) -- side door to the graveyard
		else
			table.insert(holes, { X = 0, Width = 5, Bottom = 0, Top = 9 }) -- and one to the south
		end
		Streets.holedWall(nave, base * CFrame.new(s * (W / 2 - t / 2), 0, 0) * CFrame.Angles(0, math.rad(-90 * s), 0), L - 2 * t, H, t, stone, M.Cobblestone, holes)
		-- Buttresses between the windows.
		for k = -2, 2 do
			if k ~= 0 then
				box(nave, base * CFrame.new(s * (W / 2 + 1.2), 6, k * 10 + 5), V(2.4, 12, 2), stone:Lerp(Color3.new(0, 0, 0), 0.1), M.Cobblestone)
			end
		end
	end
	-- The east half still has its roof; the west half fell in years ago.
	Kit.gableRoof(nave, base * CFrame.new(0, 0, L / 4) * CFrame.Angles(0, math.rad(90), 0), L / 2, W, H, 11, Color3.fromRGB(64, 66, 70), stone)
	for k = 1, 4 do
		local z = -L / 2 + 3 + k * 5.5
		local rafter = base * CFrame.new(r:NextNumber(-3, 3), H - r:NextNumber(0, 9), z) * CFrame.Angles(0, math.rad(r:NextNumber(-12, 12)), math.rad(r:NextNumber(-35, 35)))
		Kit.log(nave, rafter, W * r:NextNumber(0.6, 1.05), 1, C.DarkWood, M.Wood)
	end
	for _ = 1, 3 do
		Streets.rubble(town, nave, base * CFrame.new(r:NextNumber(-8, 8), 0, r:NextNumber(-L / 2 + 4, -2)), 3, 8)
	end
	box(nave, base * CFrame.new(-5, 2.5, -10) * CFrame.Angles(math.rad(20), math.rad(10), math.rad(25)), V(10, 0.8, 9), Color3.fromRGB(64, 66, 70), M.Slate)
	-- Pews either side of the aisle: low cover all the way down the nave.
	for z = -L / 2 + 6, L / 2 - 9, 4.4 do
		for _, x in { -6.2, 6.2 } do
			local tipped = z < 0 and r:NextNumber() < 0.35
			local pew = base * CFrame.new(x, 0, z) * (if tipped then CFrame.Angles(math.rad(r:NextNumber(-70, -40)), math.rad(r:NextNumber(-15, 15)), 0) else CFrame.new())
			box(nave, pew * CFrame.new(0, 1.6, 0), V(8.5, 0.4, 1.8), C.DarkWood, M.Wood)
			box(nave, pew * CFrame.new(0, 2.6, 0.85), V(8.5, 2.4, 0.3), C.DarkWood, M.Wood)
		end
	end
	-- Altar at the east end with the best loot in the church, candlesticks and a pulpit.
	local altar = base * CFrame.new(0, 0, L / 2 - 5)
	box(nave, altar * CFrame.new(0, 0.5, 0), V(14, 1, 6), Color3.fromRGB(120, 40, 40), M.Fabric)
	box(nave, altar * CFrame.new(0, 2.2, 0), V(8, 3.2, 3), Color3.fromRGB(200, 196, 186), M.Marble)
	Kit.addSpot((altar * CFrame.new(-2, 4.4, 0)).Position, "high")
	Kit.addSpot((altar * CFrame.new(2.5, 4.4, 0)).Position, "high")
	box(nave, base * CFrame.new(-W / 2 + 4, 2.5, L / 2 - 14), V(3, 5, 3), C.DarkWood, M.Wood)
	Kit.addSpot((base * CFrame.new(5, 1.6, -4)).Position, town.Tier)
	Kit.addSpot((base * CFrame.new(-5, 1.6, 12)).Position, town.Tier)
	Streets.claim(cf, W + 5, H + 11, L)
	-- Bell tower in front of the west end (door from the lane, door into the nave).
	local towerCf = cf * CFrame.new(0, 0, -L / 2 - 9)
	local tower, lookout = Streets.tower(town, m, towerCf, 50, { Width = 18, Color = stone, Material = M.Cobblestone, Tier = "high", BackDoor = true })
	tower.Name = "BellTower"
	-- The bell, still hanging, and the stump of the spire that broke off.
	local bellCf = towerCf * CFrame.new(0, 1 + lookout + 5.5, 0)
	Kit.ghost(Kit.log(tower, bellCf * CFrame.new(0, 2.6, 0), 12, 0.8, C.DarkWood, M.Wood))
	Kit.ghost(cylinder(tower, bellCf * CFrame.new(0, 0.6, 0), 3.2, 3.6, Color3.fromRGB(120, 96, 50), M.Metal))
	local roofTop = 1 + lookout - 1 + 9 + 1
	for k = 0, 3 do
		local corner = towerCf * CFrame.Angles(0, k * math.pi / 2, 0) * CFrame.new(6, roofTop + 2.5, 6)
		box(tower, corner * CFrame.Angles(math.rad(-8), 0, math.rad(8)), V(1.4, r:NextNumber(3, 6), 1.4), Color3.fromRGB(64, 66, 70), M.Slate)
	end
end

local function graveyard(town: Town, m: Instance)
	local r = town.Rng
	local g = Kit.model("Graveyard", m)
	-- The crypt: a stone vault with very good loot.
	local crypt = Kit.building(m, Streets.facing(town, 68, -160, 68, -100), {
		Size = V(14, 11, 16),
		Floors = 1,
		Loot = 2,
		Tier = "high",
		Color = Color3.fromRGB(118, 116, 110),
		RoofColor = Color3.fromRGB(80, 80, 82),
		Roof = "Flat",
		Windows = false,
		Furniture = false,
		Material = M.Slate,
		Locked = false,
		Interior = "None",
	})
	crypt.Name = "Crypt"
	-- The fallen spire, lying in pieces across the graves.
	local spire = Streets.at(town, 32, -148, 35) * CFrame.new(0, 2.6, 0)
	local slate = Color3.fromRGB(64, 66, 70)
	for k = 0, 2 do
		local s = 5 - k * 1.4
		box(g, spire * CFrame.new(0, -1.6 + s / 2 - 1, -k * 7.5) * CFrame.Angles(0, 0, math.rad(r:NextNumber(-12, 12))), V(s, s, 7.2), slate, M.Slate)
	end
	Kit.ghost(box(g, spire * CFrame.new(0, -1, -23), V(0.4, 3.2, 0.4), Color3.fromRGB(110, 90, 50), M.Metal))
	Kit.ghost(box(g, spire * CFrame.new(0, -0.4, -23), V(2, 0.4, 0.4), Color3.fromRGB(110, 90, 50), M.Metal))
	-- Rows of graves, leaning and sinking.
	for x = 14, 84, 6.5 do
		for z = -124, -182, -5.5 do
			local px, pz = x + r:NextNumber(-1, 1), z + r:NextNumber(-0.8, 0.8)
			local dx, dz = px - 68, pz + 160
			local sx, sz = px - 32, pz + 148
			local inCrypt = math.abs(dx) < 11 and math.abs(dz) < 12
			local onSpire = sx * sx + sz * sz < 18 * 18
			if not inCrypt and not onSpire and px * px + pz * pz < 196 * 196 and r:NextNumber() < 0.8 then
				local stone = Streets.at(town, px, pz, 90 + r:NextNumber(-8, 8)) * CFrame.Angles(math.rad(r:NextNumber(-14, 14)), 0, math.rad(r:NextNumber(-10, 10)))
				local col = Color3.fromRGB(120, 118, 112):Lerp(Color3.fromRGB(96, 104, 86), r:NextNumber(0, 0.6))
				if r:NextNumber() < 0.15 then
					-- A cross.
					box(g, stone * CFrame.new(0, 2.4, 0), V(0.6, 4.8, 0.6), col, M.Granite)
					box(g, stone * CFrame.new(0, 3.4, 0), V(0.6, 0.6, 2.6), col, M.Granite)
				else
					box(g, stone * CFrame.new(0, 1.4, 0), V(0.6, 2.8, 2.2), col, M.Granite)
				end
				if r:NextNumber() < 0.2 then
					Streets.weeds(town, g, (stone * CFrame.new(1.5, 0, 0)).Position, 0.6)
				end
			end
		end
	end
	for _, p in { { 20, -132 }, { 50, -176 }, { 82, -138 }, { 40, -126 } } do
		Streets.deadTree(town, g, (Streets.at(town, p[1], p[2])).Position)
	end
	Kit.addSpot((spire * CFrame.new(3, 0, -4)).Position, town.Tier)
end

---------------------------------------------------------------------------
-- The station and the train that never left
---------------------------------------------------------------------------

local RUST = Color3.fromRGB(110, 62, 42)

-- A railway carriage you can walk through (doors in both sides). Long axis = local Z.
local function carriage(town: Town, parent: Instance, cf: CFrame, color: Color3, withLoot: boolean): Model
	local r = town.Rng
	local m = Kit.model("Carriage", parent)
	local L, W, H = 24, 8, 8
	local body = cf * CFrame.new(0, 2.2, 0)
	box(m, cf * CFrame.new(0, 1, -L / 2 + 4), V(5, 2, 4), Color3.fromRGB(40, 38, 36), M.Metal)
	box(m, cf * CFrame.new(0, 1, L / 2 - 4), V(5, 2, 4), Color3.fromRGB(40, 38, 36), M.Metal)
	box(m, body * CFrame.new(0, 0.2, 0), V(W, 0.4, L), Color3.fromRGB(70, 60, 52), M.WoodPlanks)
	for _, s in { -1, 1 } do
		Streets.holedWall(m, body * CFrame.new(s * (W / 2 - 0.25), 0.4, 0) * CFrame.Angles(0, math.rad(-90 * s), 0), L, H, 0.5, color, M.CorrodedMetal, {
			{ X = -8.5, Width = 3.4, Bottom = 0, Top = 6.8 },
			{ X = 8.5, Width = 3.4, Bottom = 0, Top = 6.8 },
			{ X = -3.2, Width = 3, Bottom = 3, Top = 6 },
			{ X = 1, Width = 3, Bottom = 3, Top = 6 },
			{ X = 5, Width = 2, Bottom = 3, Top = 6 },
		})
	end
	for _, s in { -1, 1 } do
		Streets.holedWall(m, body * CFrame.new(0, 0.4, s * (L / 2 - 0.25)), W - 1, H, 0.5, color, M.CorrodedMetal, { { X = 0, Width = 2.6, Bottom = 0, Top = 6.6 } })
	end
	box(m, body * CFrame.new(0, H + 0.6, 0), V(W + 0.4, 0.5, L + 0.4), color:Lerp(Color3.new(0, 0, 0), 0.35), M.CorrodedMetal)
	-- Seats, facing pairs.
	for z = -5, 5, 3.4 do
		for _, x in { -2.4, 2.4 } do
			box(m, body * CFrame.new(x, 1.6, z), V(2.6, 0.5, 1.6), Color3.fromRGB(80, 50, 46), M.Fabric)
			box(m, body * CFrame.new(x, 2.8, z + 0.75), V(2.6, 2, 0.3), Color3.fromRGB(80, 50, 46), M.Fabric)
		end
	end
	if withLoot then
		Kit.addSpot((body * CFrame.new(r:NextNumber(-1, 1), 1.4, -8)).Position, town.Tier)
		Kit.addSpot((body * CFrame.new(r:NextNumber(-2, 2), 2.4, 3)).Position, town.Tier)
	end
	return m
end

local function locomotive(parent: Instance, cf: CFrame): Model
	local m = Kit.model("Locomotive", parent)
	local paint = Color3.fromRGB(70, 82, 70)
	local body = cf * CFrame.new(0, 2.2, 0)
	box(m, cf * CFrame.new(0, 1, -8), V(5, 2, 5), Color3.fromRGB(40, 38, 36), M.Metal)
	box(m, cf * CFrame.new(0, 1, 8), V(5, 2, 5), Color3.fromRGB(40, 38, 36), M.Metal)
	box(m, body * CFrame.new(0, 0.3, 0), V(8.4, 0.6, 26), Color3.fromRGB(40, 38, 36), M.Metal)
	-- Long bonnet with the cab at the back.
	box(m, body * CFrame.new(0, 3.6, -3), V(6, 6, 18), paint, M.CorrodedMetal)
	box(m, body * CFrame.new(0, 4.6, 9), V(8.2, 8, 6.4), paint, M.CorrodedMetal)
	Kit.ghost(box(m, body * CFrame.new(0, 6.4, 5.75), V(6.6, 2.6, 0.2), Color3.fromRGB(40, 50, 54), M.Glass))
	box(m, body * CFrame.new(0, 9, 9), V(8.8, 0.6, 7), paint:Lerp(Color3.new(0, 0, 0), 0.3), M.CorrodedMetal)
	-- Warning stripes on the nose and a big front lamp.
	for k = -2, 2 do
		Kit.ghost(box(m, body * CFrame.new(k * 1.2, 2.6, -12.05) * CFrame.Angles(0, 0, math.rad(45)), V(0.6, 3, 0.1), Color3.fromRGB(190, 160, 50), M.SmoothPlastic))
	end
	Kit.ghost(cylinder(m, body * CFrame.new(0, 6, -12.1) * CFrame.Angles(math.rad(90), 0, 0), 0.3, 1.6, Color3.fromRGB(180, 176, 160), M.Glass))
	-- Ladder up to the cab roof.
	Streets.ladder(m, body * CFrame.new(5.3, 0, 8), 10, Color3.fromRGB(60, 60, 60))
	return m
end

local function station(town: Town, m: Instance)
	local r = town.Rng
	-- Station building, facing up Station Road. Back door onto the platform.
	local cf = Streets.facing(town, 10, 140, 10, 0)
	local hall = Kit.building(m, cf, {
		Size = V(34, 14, 16),
		Floors = 1,
		Loot = 3,
		Tier = "high",
		Color = Color3.fromRGB(128, 76, 62),
		RoofColor = Color3.fromRGB(70, 72, 76),
		Roof = "Gable",
		Material = M.Brick,
		Interior = "Warehouse",
		DoorWidth = 7,
		Locked = false,
	})
	hall.Name = "Station"
	Kit.ghost(Kit.sign(hall, cf * CFrame.new(0, 12, -8.4), V(16, 2.4, 0.3), "OLD  TOWN", Color3.fromRGB(36, 48, 60), Color3.fromRGB(210, 205, 190)))
	Streets.keepClear(town, Streets.at(town, 10, 129), 34, 6)
	-- Long platform along the track, with a canopy and benches.
	local platform = Streets.at(town, 0, 152)
	box(m, platform * CFrame.new(0, 1, 0), V(220, 2, 8), Color3.fromRGB(140, 136, 128), M.Concrete)
	Kit.ghost(box(m, platform * CFrame.new(0, 2.03, 3.5), V(220, 0.06, 0.6), Color3.fromRGB(190, 160, 50), M.SmoothPlastic))
	Streets.claim(platform, 220, 2, 8)
	for x = -56, 70, 14 do
		box(m, platform * CFrame.new(x, 7.5, -2), V(0.6, 11, 0.6), Color3.fromRGB(60, 70, 66), M.Metal)
		if x % 28 == 0 then
			Kit.bench(m, platform * CFrame.new(x + 7, 2, -2.4) * CFrame.Angles(0, math.pi, 0))
		end
	end
	local canopy = box(m, platform * CFrame.new(7, 13.2, 0) * CFrame.Angles(math.rad(-4), 0, 0), V(130, 0.5, 10), Color3.fromRGB(70, 80, 76), M.CorrodedMetal)
	canopy.CastShadow = true
	-- A chunk of canopy has fallen onto the platform.
	box(m, platform * CFrame.new(-40, 3.4, 0) * CFrame.Angles(math.rad(10), 0, math.rad(14)), V(12, 0.5, 9), Color3.fromRGB(70, 80, 76), M.CorrodedMetal)
	-- The track: sleepers and rails, just ghost detail on the ground.
	local track = Streets.at(town, 0, 162)
	Streets.keepClear(town, track, 240, 12)
	for x = -118, 118, 3 do
		Kit.ghost(box(m, track * CFrame.new(x, 0.25, 0), V(1.2, 0.3, 8), Color3.fromRGB(70, 58, 46), M.Wood))
	end
	for _, z in { -2.4, 2.4 } do
		Kit.ghost(box(m, track * CFrame.new(0, 0.6, z), V(238, 0.5, 0.4), RUST, M.CorrodedMetal))
	end
	-- The train: locomotive and two carriages on the line, the third derailed on its side.
	local alongTrack = track * CFrame.Angles(0, math.rad(90), 0) -- local Z runs along the track (-X world)
	locomotive(m, alongTrack * CFrame.new(0, 0, -54))
	carriage(town, m, alongTrack * CFrame.new(0, 0, -27), Color3.fromRGB(96, 50, 44), true)
	carriage(town, m, alongTrack * CFrame.new(0, 0, -1), Color3.fromRGB(96, 50, 44), true)
	local tipped = Streets.at(town, -40, 173, 90 + 14) * CFrame.new(0, 4.4, 0) * CFrame.Angles(0, 0, math.rad(84)) * CFrame.new(0, -4.2, 0)
	carriage(town, m, tipped, Color3.fromRGB(96, 50, 44), false)
	Kit.addSpot((Streets.at(town, -40, 168)).Position + V(0, 1.6, 0), town.Tier)
	-- An open goods wagon further down with crates in it.
	local wagon = alongTrack * CFrame.new(0, 0, 66)
	box(m, wagon * CFrame.new(0, 2.4, 0), V(8, 0.4, 18), RUST, M.CorrodedMetal)
	for _, s in { -1, 1 } do
		box(m, wagon * CFrame.new(s * 3.8, 4.4, 0), V(0.4, 4, 18), RUST, M.CorrodedMetal)
		box(m, wagon * CFrame.new(0, 4.4, s * 8.8), V(8, 4, 0.4), RUST, M.CorrodedMetal)
	end
	Kit.crate(m, wagon * CFrame.new(-1.5, 2.6, -3) * Kit.anyYaw(), 3)
	Kit.addSpot((wagon * CFrame.new(1.5, 3.8, 3)).Position, town.Tier)
	-- Kit.claim for the train so nothing is built over it (track area is already kept clear).
	for _ = 1, 4 do
		Streets.weeds(town, m, (track * CFrame.new(r:NextNumber(-110, 110), 0, r:NextNumber(-4, 4))).Position)
	end
end

---------------------------------------------------------------------------
-- Ashford Mill
---------------------------------------------------------------------------

local function mill(town: Town, m: Instance)
	local cf = Streets.facing(town, 140, -100, 0, -100)
	local brick = Color3.fromRGB(116, 64, 52)
	local factory = Kit.building(m, cf, {
		Size = V(30, 18, 44),
		Floors = 1,
		Loot = 6,
		Tier = "high",
		Color = brick,
		RoofColor = Color3.fromRGB(70, 70, 74),
		Roof = "Flat",
		Material = M.Brick,
		Interior = "Warehouse",
		DoorWidth = 12,
	})
	factory.Name = "Mill"
	local top = 1 + 18
	-- Saw-tooth north lights on the roof (look only).
	for z = -18, 18, 9 do
		Kit.ghost(Kit.wedge(factory, cf * CFrame.new(0, top + 3, z) * CFrame.Angles(0, math.pi, 0), V(28, 4, 8), Color3.fromRGB(80, 80, 84), M.Slate))
		Kit.ghost(box(factory, cf * CFrame.new(0, top + 3, z - 4), V(28, 4, 0.3), Color3.fromRGB(60, 70, 74), M.Glass)).Transparency = 0.4
	end
	Kit.ghost(Kit.sign(factory, cf * CFrame.new(0, top - 3.2, -22.4), V(22, 3, 0.3), "ASHFORD MILL", brick:Lerp(Color3.new(0, 0, 0), 0.4), Color3.fromRGB(200, 190, 170)))
	-- Ladder up the side to the roof.
	Streets.ladder(factory, cf * CFrame.new(16.2, 0, -12), top + 3, Color3.fromRGB(60, 60, 60))
	Kit.addSpot((cf * CFrame.new(-6, top + 1.6, 8)).Position, "high")
	-- The chimney.
	local chimney = Streets.at(town, 128, -128)
	cylinder(m, chimney * CFrame.new(0, 36, 0), 72, 7, brick:Lerp(Color3.fromRGB(80, 50, 40), 0.3), M.Brick)
	cylinder(m, chimney * CFrame.new(0, 2.5, 0), 5, 9, brick, M.Brick)
	cylinder(m, chimney * CFrame.new(0, 71, 0), 1.6, 8, Color3.fromRGB(40, 36, 34), M.Brick)
	Streets.claim(chimney, 9, 72, 9)
	-- Yard in front of the mill: rusty drums, pallets, a broken-down lorry.
	local yard = Streets.at(town, 140, -72)
	Streets.keepClear(town, yard, 40, 16)
	for _ = 1, 6 do
		Kit.barrel(m, yard * CFrame.new(town.Rng:NextNumber(-17, -4), 0, town.Rng:NextNumber(-6, 6)), RUST)
	end
	for k = 0, 2 do
		Kit.pallet(m, yard * CFrame.new(4 + k * 3.6, 0, town.Rng:NextNumber(-5, 5)))
	end
	local lorry = Kit.truck(m, yard * CFrame.new(12, 0, 0) * CFrame.Angles(0, math.rad(90), 0), town.Tier, Color3.fromRGB(110, 70, 50))
	for _, d in lorry:GetDescendants() do
		if d:IsA("BasePart") and d.Material ~= M.Glass then
			d.Color = d.Color:Lerp(RUST, 0.45)
		end
	end
end

---------------------------------------------------------------------------
-- The army checkpoint at the east end of the high street
---------------------------------------------------------------------------

local function checkpoint(town: Town, m: Instance)
	local r = town.Rng
	-- Across the high street near its end, turned to the street.
	local a, b = HIGH_EAST[3], HIGH_EAST[4]
	local dir = (b - a).Unit
	local p = town.Place.Position + a + dir * 12
	local across = CFrame.lookAt(p, p + dir)
	-- Concrete barriers in a staggered line, a gap in the middle to drive through.
	for _, x in { -11, -6.5, 6.5, 11 } do
		box(m, across * CFrame.new(x, 1.6, if math.abs(x) > 8 then -3 else 0) * CFrame.Angles(0, math.rad(r:NextNumber(-8, 8)), 0), V(4.2, 3.2, 1.6), Color3.fromRGB(176, 172, 164), M.Concrete)
	end
	-- Striped barrier arm, snapped.
	Kit.ghost(box(m, across * CFrame.new(-1, 3.2, 3) * CFrame.Angles(0, 0, math.rad(-18)), V(8, 0.4, 0.4), Color3.fromRGB(200, 60, 50), M.SmoothPlastic))
	sandbags(town, m, across * CFrame.new(-16, 0, 6) * CFrame.Angles(0, math.rad(90), 0), 10)
	sandbags(town, m, across * CFrame.new(16, 0, 6) * CFrame.Angles(0, math.rad(-90), 0), 10)
	-- Watchtower on the north side, supply tent on the south side.
	local n = Vector3.new(-dir.Z, 0, dir.X)
	local towerPos = p - n * 24 + dir * 4
	Kit.watchtower(m, CFrame.lookAt(towerPos, towerPos + n), 16, "high")
	Streets.claim(CFrame.lookAt(towerPos, towerPos + n), 12, 24, 12)
	local tentPos = p + n * 24 + dir * 2
	local tent = CFrame.lookAt(tentPos, tentPos + dir)
	for _, s in { -1, 1 } do
		Kit.wedge(m, tent * CFrame.new(s * 3, 3.2, 0) * CFrame.Angles(0, math.rad(90 * s), 0), V(14, 6.4, 6), OLIVE, M.Fabric).CanCollide = true
	end
	Kit.crate(m, tent * CFrame.new(-1.5, 0, -3) * Kit.anyYaw(), 3)
	Kit.crate(m, tent * CFrame.new(1.5, 0, 3), 2.4)
	Kit.addSpot((tent * CFrame.new(0, 1.4, 0)).Position, "high")
	Kit.addSpot((tent * CFrame.new(1, 1.4, -4)).Position, "high")
	Streets.claim(tent, 13, 7, 15)
	local truckPos = p - dir * 26 - n * 2.5
	Kit.truck(m, CFrame.lookAt(truckPos, truckPos + dir), "high", OLIVE)
	-- Warning sign.
	local signPos = p - dir * 6 + n * 13
	local sign = CFrame.lookAt(signPos, signPos + dir)
	box(m, sign * CFrame.new(0, 2.5, 0), V(0.4, 5, 0.4), Color3.fromRGB(60, 60, 60), M.Metal)
	Kit.ghost(Kit.sign(m, sign * CFrame.new(0, 5.6, 0.25) * CFrame.Angles(0, math.pi, 0), V(7, 2.2, 0.2), "QUARANTINE ZONE", Color3.fromRGB(170, 40, 34), Color3.fromRGB(240, 230, 210)))
end

---------------------------------------------------------------------------
-- Behind the streets: the school, the bus depot and the fire station
---------------------------------------------------------------------------

local function school(town: Town, m: Instance)
	-- St. Mary's School: a long two-storey block with its playground out front.
	local cf = Streets.facing(town, -72, -84, -72, 0)
	local hall = Kit.building(m, cf, {
		Size = V(40, 13, 24),
		Floors = 2,
		Loot = 5,
		Tier = town.Tier,
		Color = Color3.fromRGB(150, 120, 96),
		RoofColor = Color3.fromRGB(70, 72, 76),
		Roof = "Flat",
		Material = M.Brick,
		Interior = "Warehouse",
		DoorWidth = 7,
		Locked = false,
	})
	hall.Name = "School"
	Kit.ghost(Kit.sign(hall, cf * CFrame.new(0, 24, -12.3), V(18, 2.4, 0.3), "ST MARY'S SCHOOL", Color3.fromRGB(40, 56, 80), Color3.fromRGB(220, 214, 196)))
	Streets.ivy(town, hall, cf, 40, 24, 27)
	Streets.ladder(hall, cf * CFrame.new(-21.2, 0, 6), 29, Color3.fromRGB(60, 60, 60))
	local yard = cf * CFrame.new(0, 0, -12 - 18) * CFrame.Angles(0, math.rad(90), 0)
	Kit.playground(m, yard)
	Streets.keepClear(town, yard, 40, 30)
	for _ = 1, 8 do
		Streets.weeds(town, m, (yard * CFrame.new(town.Rng:NextNumber(-18, 18), 0.2, town.Rng:NextNumber(-13, 13))).Position)
	end
end

local function bus(town: Town, parent: Instance, cf: CFrame, color: Color3)
	-- An old single-decker bus you can walk through (doors at the front and middle).
	local m = Kit.model("Bus", parent)
	local L, W, H = 30, 8, 8
	local body = cf * CFrame.new(0, 1.6, 0)
	for _, z in { -10, 9 } do
		for _, x in { -3.4, 3.4 } do
			Kit.ghost(Kit.log(m, cf * CFrame.new(x, 1.5, z), 1.2, 3, Color3.fromRGB(28, 28, 30), M.Rubber))
		end
	end
	box(m, body * CFrame.new(0, 0.2, 0), V(W, 0.4, L), Color3.fromRGB(60, 56, 52), M.Metal)
	Streets.holedWall(m, body * CFrame.new(-W / 2 + 0.2, 0.4, 0) * CFrame.Angles(0, math.rad(90), 0), L, H, 0.4, color, M.CorrodedMetal, {
		{ X = -11.5, Width = 3, Bottom = 0, Top = 6.6 },
		{ X = 1, Width = 3, Bottom = 0, Top = 6.6 },
		{ X = -6, Width = 4.5, Bottom = 3.2, Top = 6.4 },
		{ X = 7, Width = 4.5, Bottom = 3.2, Top = 6.4 },
		{ X = 12.5, Width = 3, Bottom = 3.2, Top = 6.4 },
	})
	Streets.holedWall(m, body * CFrame.new(W / 2 - 0.2, 0.4, 0) * CFrame.Angles(0, math.rad(-90), 0), L, H, 0.4, color, M.CorrodedMetal, {
		{ X = -10, Width = 6, Bottom = 3.2, Top = 6.4 },
		{ X = 0, Width = 6, Bottom = 3.2, Top = 6.4 },
		{ X = 10, Width = 6, Bottom = 3.2, Top = 6.4 },
	})
	Streets.holedWall(m, body * CFrame.new(0, 0.4, -L / 2 + 0.2), W - 0.8, H, 0.4, color, M.CorrodedMetal, { { X = 0, Width = 6, Bottom = 3, Top = 7 } })
	box(m, body * CFrame.new(0, 0.4 + H / 2, L / 2 - 0.2), V(W - 0.8, H, 0.4), color, M.CorrodedMetal)
	box(m, body * CFrame.new(0, H + 0.6, 0), V(W + 0.2, 0.5, L + 0.2), color:Lerp(Color3.fromRGB(200, 200, 196), 0.4), M.CorrodedMetal)
	for z = -6, 12, 3 do
		for _, x in { -2.4, 2.4 } do
			box(m, body * CFrame.new(x, 1.5, z), V(2.4, 0.5, 1.4), Color3.fromRGB(60, 70, 90), M.Fabric)
		end
	end
	Kit.addSpot((body * CFrame.new(0, 1.4, 4)).Position, town.Tier)
	return m
end

local function busDepot(town: Town, m: Instance)
	-- An open bus shed: a roof on steel posts with two buses still parked under it.
	local cf = Streets.at(town, 114, 37)
	local steel = Color3.fromRGB(80, 84, 86)
	box(m, cf * CFrame.new(0, 0.2, 0), V(38, 0.4, 22), Color3.fromRGB(96, 94, 90), M.Concrete)
	for x = -18, 18, 9 do
		for _, z in { -10, 10 } do
			box(m, cf * CFrame.new(x, 6.5, z), V(0.8, 13, 0.8), steel, M.Metal)
		end
	end
	box(m, cf * CFrame.new(0, 13.3, 0), V(39, 0.6, 23), Color3.fromRGB(78, 84, 80), M.CorrodedMetal)
	-- A hole rusted through the roof.
	Kit.ghost(box(m, cf * CFrame.new(-8, 13.7, 3), V(7, 0.2, 5), Color3.fromRGB(50, 46, 40), M.CorrodedMetal))
	bus(town, m, cf * CFrame.new(-8, 0.4, 0) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(130, 52, 44))
	local burnt = bus(town, m, cf * CFrame.new(9, 0.4, 1) * CFrame.Angles(0, math.rad(84), 0), Color3.fromRGB(60, 90, 70))
	Streets.burn(town, burnt)
	Streets.claim(cf, 38, 14, 22)
	Kit.ghost(Kit.sign(m, cf * CFrame.new(0, 11.4, -11.6), V(14, 2, 0.3), "BUS DEPOT", Color3.fromRGB(40, 40, 42), Color3.fromRGB(210, 200, 170)))
end

local function fireStation(town: Town, m: Instance)
	local cf = Streets.facing(town, 58, -60, 58, -140)
	local station = Kit.building(m, cf, {
		Size = V(24, 16, 22),
		Floors = 1,
		Loot = 4,
		Tier = "high",
		Color = Color3.fromRGB(150, 70, 56),
		RoofColor = Color3.fromRGB(70, 72, 76),
		Roof = "Flat",
		Material = M.Brick,
		Interior = "Warehouse",
		DoorWidth = 12,
	})
	station.Name = "FireStation"
	Kit.ghost(Kit.sign(station, cf * CFrame.new(0, 14.6, -11.3), V(14, 2.2, 0.3), "FIRE STATION", Color3.fromRGB(160, 40, 34), Color3.fromRGB(240, 230, 210)))
	local yard = cf * CFrame.new(0, 0, -11 - 10)
	Streets.keepClear(town, yard, 24, 18)
	local engine = Kit.truck(m, yard * CFrame.new(2, 0, 0) * CFrame.Angles(0, math.rad(160), 0), "high", Color3.fromRGB(150, 40, 34))
	Streets.burn(town, engine)
	-- A practice tower in the yard corner, climbable.
	Streets.ladder(m, yard * CFrame.new(-10, 0, -5), 20, Color3.fromRGB(70, 70, 72))
	box(m, yard * CFrame.new(-10, 20.5, -3.5), V(5, 1, 4), Color3.fromRGB(110, 110, 112), M.Metal)
	box(m, yard * CFrame.new(-10, 10, -2.2), V(4, 20, 1), Color3.fromRGB(110, 110, 112), M.Metal)
	Kit.addSpot((yard * CFrame.new(-10, 22, -3.5)).Position, "high")
end

---------------------------------------------------------------------------
-- Street life (or what's left of it)
---------------------------------------------------------------------------

local WRECK = Color3.fromRGB(38, 34, 30)

local function decay(town: Town)
	local r = town.Rng
	local m = town.Model
	local segs = town.Segments
	local function onStreet(spread: number): (CFrame, number)
		local seg = segs[r:NextInteger(1, #segs)]
		local z = r:NextNumber(-seg.Length / 2 + 4, seg.Length / 2 - 4)
		local x = r:NextNumber(-seg.Width / 2 + spread, seg.Width / 2 - spread)
		return seg.CFrame * CFrame.new(x, 0.34, z), seg.Width
	end
	-- Rubble heaps.
	for _ = 1, 34 do
		local cf = onStreet(2.5)
		Streets.rubble(town, m, cf * Kit.anyYaw(), 2.2, r:NextInteger(3, 6))
	end
	-- Burnt-out wrecks at odd angles: cover in street fights.
	for _ = 1, 11 do
		local cf = onStreet(3)
		local wreck = Kit.car(m, cf * CFrame.Angles(0, math.rad(r:NextNumber(-60, 60)), 0), WRECK, true)
		wreck.Name = "Wreck"
		for _, d in wreck:GetDescendants() do
			if d:IsA("BasePart") then
				if d.Material == M.Glass then
					d.Transparency = 1
				elseif d.Transparency < 0.5 then
					d.Color = d.Color:Lerp(WRECK, 0.7)
					d.Material = M.CorrodedMetal
				end
			end
		end
	end
	-- Barricades of crates, drums and tyres.
	for _ = 1, 6 do
		local cf = onStreet(4)
		local base = cf * CFrame.Angles(0, math.rad(r:NextNumber(-20, 20)), 0)
		Kit.crate(m, base * CFrame.new(-3, 0, 0) * Kit.anyYaw(), 4)
		Kit.crate(m, base * CFrame.new(1, 0, 0.5) * Kit.anyYaw(), 4)
		Kit.barrel(m, base * CFrame.new(4, 0, -1), RUST)
		Kit.tyrePile(m, base * CFrame.new(0, 0, 3))
	end
	-- Weeds along the kerbs, litter blowing about.
	for _ = 1, 150 do
		local seg = segs[r:NextInteger(1, #segs)]
		local side = if r:NextNumber() < 0.5 then 1 else -1
		local cf = seg.CFrame * CFrame.new(side * (seg.Width / 2 - r:NextNumber(0.3, 1.2)), 0.3, r:NextNumber(-seg.Length / 2, seg.Length / 2))
		Streets.weeds(town, m, cf.Position, r:NextNumber(0.5, 1.1))
	end
	for _ = 1, 50 do
		local cf = onStreet(1)
		Kit.ghost(box(m, cf * CFrame.new(0, 0.05, 0) * Kit.anyYaw(), V(r:NextNumber(0.6, 1.4), 0.04, r:NextNumber(0.8, 1.6)), Color3.fromRGB(200, 196, 180):Lerp(Color3.fromRGB(150, 140, 120), r:NextNumber()), M.SmoothPlastic)).CastShadow = false
	end
	-- Fires still smouldering in a few drums.
	for _ = 1, 3 do
		local cf = onStreet(4)
		local drum = cylinder(m, cf * CFrame.new(0, 1.8, 0), 3.6, 2.4, RUST, M.CorrodedMetal)
		local fire = Instance.new("Fire")
		fire.Size = 4
		fire.Heat = 6
		fire.Parent = drum
		local smoke = Instance.new("Smoke")
		smoke.Opacity = 0.08
		smoke.RiseVelocity = 4
		smoke.Size = 3
		smoke.Parent = drum
	end
end

-- The ground between the streets has gone wild: long grass, weeds, the odd dead tree, heaps
-- of rubble and an abandoned caravan or two.
local function wasteland(town: Town)
	local r = town.Rng
	local m = Kit.model("Overgrowth", town.Model)
	for x = -192, 192, 11 do
		for z = -192, 192, 11 do
			local px, pz = x + r:NextNumber(-4, 4), z + r:NextNumber(-4, 4)
			if px * px + pz * pz < 192 * 192 then
				local cf = Streets.at(town, px, pz)
				local roll = r:NextNumber()
				if roll < 0.5 and Streets.isFree(town, cf, 5, 5) then
					Streets.weeds(town, m, cf.Position, r:NextNumber(0.9, 1.8))
				elseif roll < 0.56 and Streets.isFree(town, cf, 8, 8) then
					Streets.deadTree(town, m, cf.Position)
				elseif roll < 0.6 and Streets.isFree(town, cf, 8, 8) then
					Streets.rubble(town, m, cf * Kit.anyYaw(), 2.5, 5)
				elseif roll < 0.615 then
					local van = cf * Kit.anyYaw()
					if Streets.isFree(town, van, 9, 18) then
						-- A caravan left to rot, door hanging open, loot inside.
						local body = Color3.fromRGB(196, 190, 176):Lerp(Color3.fromRGB(120, 110, 90), r:NextNumber(0.2, 0.7))
						local c = Kit.model("Caravan", m)
						box(c, van * CFrame.new(0, 1.2, 0), V(6.4, 0.6, 14), Color3.fromRGB(50, 50, 50), M.Metal)
						Streets.holedWall(c, van * CFrame.new(-3.4, 1.5, 0) * CFrame.Angles(0, math.rad(90), 0), 14, 7, 0.4, body, M.SmoothPlastic, { { X = 3, Width = 2.6, Bottom = 0, Top = 6 }, { X = -3, Width = 3, Bottom = 3, Top = 5 } })
						Streets.holedWall(c, van * CFrame.new(3.4, 1.5, 0) * CFrame.Angles(0, math.rad(-90), 0), 14, 7, 0.4, body, M.SmoothPlastic, { { X = 0, Width = 4, Bottom = 3, Top = 5 } })
						for _, sz in { -1, 1 } do
							box(c, van * CFrame.new(0, 5, sz * 7), V(6.4, 7, 0.4), body, M.SmoothPlastic)
						end
						box(c, van * CFrame.new(0, 8.7, 0), V(7.2, 0.4, 14.6), body:Lerp(Color3.new(0, 0, 0), 0.15), M.SmoothPlastic)
						Kit.ghost(Kit.log(c, van * CFrame.new(0, 0.9, 1), 7.4, 1.8, Color3.fromRGB(30, 30, 30), M.Rubber))
						Kit.addSpot((van * CFrame.new(0, 2.4, -3)).Position, town.Tier)
						Streets.claim(van, 7.2, 9, 14.6)
					end
				end
			end
		end
	end
end

-- Back gardens gone wild, and now and then a dead tree.
local function overgrownGarden(town: Town): (m: Model, cf: CFrame, w: number, d: number, h: number, kind: string) -> ()
	return function(built: Model, cf: CFrame, w: number, d: number, _h: number, _kind: string)
		local r = town.Rng
		for _ = 1, 3 do
			local p = cf * CFrame.new(r:NextNumber(-w / 2, w / 2), 0, -d / 2 - r:NextNumber(1.5, 5))
			Streets.weeds(town, built, p.Position, r:NextNumber(0.6, 1.3))
		end
		local back = cf * CFrame.new(r:NextNumber(-w / 3, w / 3), 0, d / 2 + 10)
		if r:NextNumber() < 0.35 and Streets.isFree(town, back, 6, 6) then
			Streets.deadTree(town, built, back.Position)
		end
	end
end

---------------------------------------------------------------------------

function OldTown.build(place: any, model: Model)
	local town = Streets.new(place, model, 18470, true)
	local m = town.Model

	-- 1. Streets first, so nothing is built on them.
	local street = { Cracked = true }
	local high = {}
	for _, s in Streets.street(town, HIGH_WEST, HIGH_W, { Pave = HIGH_PAVE, Cracked = true }) do
		table.insert(high, s)
	end
	for _, s in Streets.street(town, HIGH_EAST, HIGH_W, { Pave = HIGH_PAVE, Cracked = true }) do
		table.insert(high, s)
	end
	local lanes = {}
	for _, pts in { CHURCH_LANE, STATION_ROAD, MILL_ROAD } do
		local trim = if pts == MILL_ROAD then HIGH_W / 2 + HIGH_PAVE else 0
		for _, s in Streets.street(town, pts, LANE_W, { Pave = LANE_PAVE, Cracked = street.Cracked, TrimStart = trim }) do
			table.insert(lanes, s)
		end
	end
	local closes = {}
	local closeSpecs: { { points: { Vector3 }, trim: number } } = {
		{ points = WEST_CLOSE, trim = HIGH_W / 2 + HIGH_PAVE },
		{ points = EAST_CLOSE, trim = LANE_W / 2 + LANE_PAVE },
		{ points = SOUTH_LANE, trim = LANE_W / 2 + LANE_PAVE },
	}
	for _, spec in closeSpecs do
		for _, s in Streets.street(town, spec.points, CLOSE_W, { Pave = CLOSE_PAVE, Cracked = true, TrimStart = spec.trim, EndCircle = CIRCLE }) do
			table.insert(closes, s)
		end
	end

	-- 2. Landmarks.
	marketSquare(town, m)
	church(town, m)
	graveyard(town, m)
	station(town, m)
	mill(town, m)
	checkpoint(town, m)
	school(town, m)
	busDepot(town, m)
	fireStation(town, m)
	Kit.waterTower(m, Streets.at(town, -176, -40), "high")
	Streets.keepClear(town, Streets.at(town, -176, -40), 22, 22)

	-- The Regal: a burnt-out cinema on the high street with its sign hanging off.
	do
		local cf = Streets.alongFrame(town, HIGH_EAST, 1, 30, 1, HIGH_W / 2 + HIGH_PAVE + 0.5 + 17)
		local regal = Kit.building(m, cf, {
			Size = V(30, 20, 34),
			Floors = 1,
			Loot = 5,
			Tier = town.Tier,
			Color = Color3.fromRGB(150, 130, 110),
			Roof = "Flat",
			Material = M.Plaster,
			Interior = "Warehouse",
			DoorWidth = 8,
		})
		regal.Name = "Cinema"
		Streets.burn(town, regal)
		box(regal, cf * CFrame.new(0, 11, -18.6), V(26, 1, 4), Color3.fromRGB(60, 50, 44), M.Metal)
		Kit.ghost(Kit.sign(regal, cf * CFrame.new(0, 13, -17.3), V(20, 3, 0.4), "THE R GAL", Color3.fromRGB(30, 28, 26), Color3.fromRGB(200, 170, 110)))
		Kit.ghost(box(regal, cf * CFrame.new(-13, 17, -18.5) * CFrame.Angles(0, 0, math.rad(-20)), V(1, 10, 3), Color3.fromRGB(110, 40, 36), M.Metal))
		Kit.addSpot((cf * CFrame.new(0, 1.6, 10)).Position, "high")
	end

	-- 3. Buildings along the streets.
	local garden = overgrownGarden(town)
	local shops = { Kind = "Shops", Signs = SHOP_SIGNS, Floors = { 2, 3 }, RuinChance = 0.14, BurntChance = 0.12, Scaffold = 0.18, Ivy = 0.5, Walls = OLD_WALLS, Roofs = OLD_ROOFS }
	local houses = { Kind = "Houses", Floors = { 1, 2 }, RuinChance = 0.12, BurntChance = 0.14, Ivy = 0.6, Walls = OLD_WALLS, Roofs = OLD_ROOFS, OnBuilt = garden }
	local function with(base: { [string]: any }, extra: { [string]: any }): Streets.Frontage
		local t = table.clone(base)
		for k, v in extra do
			t[k] = v
		end
		return t :: any
	end
	-- Grand buildings round the square.
	local grand = with(shops, { Kind = "Grand", Signs = GRAND_SIGNS, Widths = { 18, 28 }, Depth = { 20, 22 }, Floors = { 3, 3 }, RuinChance = 0.05, Scaffold = 0.3, TrimStart = 1, TrimEnd = 1 })
	-- Each edge of the square: corner block first (from the corner), then fill toward the street.
	Streets.frontage(town, { V(-42, 0, -41), V(-12, 0, -41) }, -1, 0, 2, grand)
	Streets.frontage(town, { V(42, 0, -41), V(12, 0, -41) }, 1, 0, 2, grand)
	Streets.frontage(town, { V(-42, 0, 41), V(-12, 0, 41) }, 1, 0, 2, grand)
	Streets.frontage(town, { V(42, 0, 41), V(12, 0, 41) }, -1, 0, 2, grand)
	Streets.frontage(town, { V(-41, 0, -63), V(-41, 0, -14) }, 1, 0, 2, grand)
	Streets.frontage(town, { V(-41, 0, 63), V(-41, 0, 14) }, -1, 0, 2, grand)
	Streets.frontage(town, { V(41, 0, -63), V(41, 0, -14) }, -1, 0, 2, grand)
	Streets.frontage(town, { V(41, 0, 63), V(41, 0, 14) }, 1, 0, 2, grand)
	-- High street: shops near the square, houses towards the ends.
	local westShops = { HIGH_WEST[2], HIGH_WEST[3], HIGH_WEST[4] }
	local eastShops = { HIGH_EAST[1], HIGH_EAST[2], HIGH_EAST[3] }
	for _, side in { -1, 1 } do
		Streets.frontage(town, westShops, side, HIGH_W, HIGH_PAVE, with(shops, { TrimEnd = 6 }))
		Streets.frontage(town, eastShops, side, HIGH_W, HIGH_PAVE, with(shops, { TrimStart = 6 }))
		Streets.frontage(town, { HIGH_WEST[1], HIGH_WEST[2] }, side, HIGH_W, HIGH_PAVE, with(houses, { TrimStart = 10 }))
		Streets.frontage(town, { HIGH_EAST[3], HIGH_EAST[4] }, side, HIGH_W, HIGH_PAVE, with(houses, { TrimEnd = 34 }))
	end
	-- Church Lane: old cottages opposite the church.
	Streets.frontage(town, CHURCH_LANE, -1, LANE_W, LANE_PAVE, with(houses, { TrimStart = 12, Widths = { 22, 26 }, Setback = 3 }))
	Streets.frontage(town, CHURCH_LANE, 1, LANE_W, LANE_PAVE, with(houses, { TrimStart = 12, Widths = { 22, 26 }, Setback = 3 }))
	-- Station Road: a few shops, then houses.
	for _, side in { -1, 1 } do
		Streets.frontage(town, STATION_ROAD, side, LANE_W, LANE_PAVE, with(shops, { TrimStart = 12, TrimEnd = 8, Floors = { 2, 2 } }))
	end
	-- Mill Road: a terrace of narrow workers' houses on the west side.
	Streets.frontage(town, MILL_ROAD, -1, LANE_W, LANE_PAVE, with(houses, { TrimStart = 14, Widths = { 16, 18 }, Depth = { 20, 22 }, Gap = { 0.6, 1 }, Setback = 2, Floors = { 2, 2 } }))
	Streets.frontage(town, MILL_ROAD, 1, LANE_W, LANE_PAVE, with(houses, { TrimStart = 14 }))
	-- The quiet closes.
	for _, pts in { WEST_CLOSE, EAST_CLOSE, SOUTH_LANE } do
		for _, side in { -1, 1 } do
			Streets.frontage(town, pts, side, CLOSE_W, CLOSE_PAVE, with(houses, { TrimStart = 14, TrimEnd = CIRCLE / 2 + 4 }))
		end
	end
	local ring = with(houses, {})
	Streets.ringFrontage(town, town.Place.Position + WEST_CLOSE[#WEST_CLOSE], CIRCLE / 2 + CLOSE_PAVE, { -150, -90, -30, 180 }, ring)
	Streets.ringFrontage(town, town.Place.Position + EAST_CLOSE[#EAST_CLOSE], CIRCLE / 2 + CLOSE_PAVE, { -60, 0, 60 }, ring)
	Streets.ringFrontage(town, town.Place.Position + SOUTH_LANE[#SOUTH_LANE], CIRCLE / 2 + CLOSE_PAVE, { 120, 180, -120 }, ring)

	-- 4. Cars, lamps, and the mess.
	Streets.parkedCars(town, high, 0.22)
	Streets.parkedCars(town, lanes, 0.18)
	Streets.parkedCars(town, closes, 0.2)
	Streets.lamps(town, high, 28, HIGH_PAVE)
	Streets.lamps(town, lanes, 32, LANE_PAVE)
	Streets.lamps(town, closes, 34, CLOSE_PAVE)
	decay(town)
	wasteland(town)
end

return OldTown
