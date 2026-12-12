--!strict
-- MAPLE GROVE: a rich gated estate. Big houses, the best loot outside the Fort and Armory,
-- and fights that feel nothing like Old Town: open lawns, hedges and big windows.
--
--   * The GATEHOUSE on the east road in, with stone pillars and a barrier.
--   * MAPLE AVENUE: a wide tree-lined avenue of big detached villas with drives, sports cars,
--     hedges round the gardens and pools out the back.
--   * THE CRESCENT: a curved road of villas round the north side.
--   * The COUNTRY CLUB in the middle: clubhouse, outdoor pool and a tennis court.
--   * WILLOW CLOSE: a quiet cul-de-sac to the south.
--   * HILLTOP MANOR at the west end of the avenue: a three-storey mansion with two wings, a
--     fountain on its drive and vault loot on the top floor, and behind it a HEDGE MAZE with a
--     prize in the middle.
--   * A GOLF GREEN with bunkers and an abandoned buggy in the south-east.
--
-- Villas are made by Kit.building, so FREDO's free models in
-- ServerStorage > PlaceModels > Maple Grove > Houses / Cars replace ours automatically.

local Kit = require(script.Parent.Kit)
local Streets = require(script.Parent.Streets)

local MapleGrove = {}

local M = Enum.Material
local box, cylinder = Kit.box, Kit.cylinder
local V = Vector3.new

type Town = Streets.Town

local POSH_WALLS = {
	Color3.fromRGB(232, 228, 218),
	Color3.fromRGB(222, 214, 196),
	Color3.fromRGB(208, 206, 200),
	Color3.fromRGB(196, 186, 168),
	Color3.fromRGB(170, 120, 96),
	Color3.fromRGB(214, 206, 186),
}
local POSH_ROOFS = {
	Color3.fromRGB(52, 54, 60),
	Color3.fromRGB(64, 60, 58),
	Color3.fromRGB(44, 48, 54),
	Color3.fromRGB(90, 62, 50),
}
local HEDGE = Color3.fromRGB(58, 86, 50)
local LAWN = Color3.fromRGB(92, 132, 66)
local STONE = Color3.fromRGB(200, 194, 180)
local WATER = Color3.fromRGB(70, 150, 175)
local C_WOOD = Kit.Colors.Wood

local AVE_W, AVE_PAVE = 14, 3
local ROAD_W, ROAD_PAVE = 11, 2.5

local AVENUE = { V(178, 0, 8), V(120, 0, 0), V(40, 0, -6), V(-40, 0, -4), V(-112, 0, 4) }
local CRESCENT = { V(88, 0, -3), V(76, 0, -60), V(30, 0, -98), V(-30, 0, -98), V(-76, 0, -60), V(-90, 0, -4) }
local WILLOW = { V(24, 0, -5), V(30, 0, 60), V(14, 0, 112) }

local CIRCLE = 30

---------------------------------------------------------------------------
-- Garden pieces
---------------------------------------------------------------------------

-- A clipped hedge from a to b (local points are already world here). Solid: real cover.
local function hedge(town: Town, parent: Instance, a: Vector3, b: Vector3, height: number?, thick: number?)
	local len = (b - a).Magnitude
	if len < 1 then
		return
	end
	local h = height or 5
	local t = thick or 2.6
	local cf = CFrame.lookAt((a + b) / 2, (a + b) / 2 + (b - a).Unit)
	local shade = HEDGE:Lerp(Color3.fromRGB(70, 100, 56), town.Rng:NextNumber(0, 0.5))
	box(parent, cf * CFrame.new(0, h / 2, 0), V(t, h, len), shade, M.LeafyGrass)
end

local function pool(town: Town, parent: Instance, cf: CFrame, w: number, d: number)
	-- A raised pool: stone rim, blue water you can wade through, two loungers.
	box(parent, cf * CFrame.new(0, 0.3, 0), V(w + 6, 0.6, d + 6), STONE, M.Limestone)
	for _, s in { -1, 1 } do
		box(parent, cf * CFrame.new(s * (w / 2 + 0.6), 1.2, 0), V(1.2, 1.2, d + 2.4), STONE, M.Limestone)
		box(parent, cf * CFrame.new(0, 1.2, s * (d / 2 + 0.6)), V(w, 1.2, 1.2), STONE, M.Limestone)
	end
	box(parent, cf * CFrame.new(0, 0.65, 0), V(w, 0.1, d), Color3.fromRGB(110, 170, 190), M.SmoothPlastic)
	local water = Kit.ghost(box(parent, cf * CFrame.new(0, 1.4, 0), V(w, 0.2, d), WATER, M.Glass))
	water.Transparency = 0.35
	water.Reflectance = 0.15
	for _, x in { -w / 4, w / 4 } do
		local lounger = cf * CFrame.new(x, 0.6, -d / 2 - 2.4)
		box(parent, lounger * CFrame.new(0, 0.8, 0), V(2, 0.3, 5), Color3.fromRGB(235, 235, 230), M.Fabric)
		box(parent, lounger * CFrame.new(0, 1.4, 2.2) * CFrame.Angles(math.rad(-50), 0, 0), V(2, 0.3, 2), Color3.fromRGB(235, 235, 230), M.Fabric)
	end
	Kit.addSpot((cf * CFrame.new(-w / 4, 1.8, -d / 2 - 2.4)).Position, town.Tier)
end

-- Drive, car, hedges, gate lamps, back-garden pool or summer house for each villa.
local function poshGarden(town: Town, setback: number): (m: Model, cf: CFrame, w: number, d: number, h: number, kind: string) -> ()
	return function(built: Model, cf: CFrame, w: number, d: number, _h: number, _kind: string)
		local r = town.Rng
		local side = if r:NextNumber() < 0.5 then 1 else -1
		-- Paved drive from the road to beside the house, with a car on it.
		local driveX = side * (w / 2 + 3.5)
		box(town.Model, cf * CFrame.new(driveX, 0.2, -d / 2 - setback / 2 + 4), V(8, 0.3, setback + 8), Color3.fromRGB(160, 154, 144), M.Pavement)
		Kit.car(town.Model, cf * CFrame.new(driveX, 0.36, -d / 2 + 1) * CFrame.Angles(0, if r:NextNumber() < 0.5 then 0 else math.pi, 0))
		-- Front lawn and a clipped hedge along the road with a gap for the path.
		local front = -d / 2 - setback + 1.2
		box(town.Model, cf * CFrame.new(-side * 2, 0.15, -d / 2 - setback / 2), V(w - 4, 0.25, setback - 1), LAWN, M.Grass)
		hedge(town, town.Model, (cf * CFrame.new(-side * (w / 2), 0, front)).Position, (cf * CFrame.new(-side * 3, 0, front)).Position, 3.2, 2)
		hedge(town, town.Model, (cf * CFrame.new(side * 2.5, 0, front)).Position, (cf * CFrame.new(side * (w / 2 - 1), 0, front)).Position, 3.2, 2)
		box(town.Model, cf * CFrame.new(0, 0.32, -d / 2 - setback / 2), V(3, 0.1, setback - 1), Color3.fromRGB(190, 184, 172), M.Pavement)
		for _, s in { -1, 1 } do
			cylinder(town.Model, cf * CFrame.new(s * 2.4, 2, front), 4, 1.4, STONE, M.Limestone)
			Kit.ghost(Kit.ball(town.Model, (cf * CFrame.new(s * 2.4, 4.4, front)).Position, 1.1, Color3.fromRGB(250, 236, 200), M.Neon))
		end
		-- Tall hedges down the sides of the back garden.
		local back = cf * CFrame.new(0, 0, d / 2)
		for _, s in { -1, 1 } do
			local a = (back * CFrame.new(s * (w / 2 + 6), 0, 2)).Position
			local b = (back * CFrame.new(s * (w / 2 + 6), 0, 24)).Position
			if Streets.isFree(town, CFrame.lookAt((a + b) / 2, b), 3, 22) then
				hedge(town, town.Model, a, b, 6, 2.6)
			end
		end
		-- Pool or summer house out the back.
		local spot = back * CFrame.new(r:NextNumber(-w / 6, w / 6), 0, 14)
		if r:NextNumber() < 0.55 then
			if Streets.isFree(town, spot, 22, 16) then
				pool(town, town.Model, spot, 16, 9)
				Streets.claim(spot, 22, 2, 16)
			end
		elseif Streets.isFree(town, spot, 14, 12) then
			Kit.building(town.Model, spot * CFrame.Angles(0, math.pi, 0), { Size = V(12, 10, 10), Loot = 1, Tier = town.Tier, Color = Streets.pick(town, POSH_WALLS), Roof = "Gable", Interior = "Shop", Locked = false })
		end
		-- A garden tree.
		local tree = back * CFrame.new(-side * (w / 2 - 2), 0, r:NextNumber(18, 26))
		if Streets.isFree(town, tree, 6, 6) then
			Kit.tree(town.Model, tree.Position, "Oak", true)
		end
	end
end

---------------------------------------------------------------------------
-- Landmarks
---------------------------------------------------------------------------

local function gatehouse(town: Town, m: Instance)
	local a, b = AVENUE[1], AVENUE[2]
	local dir = (b - a).Unit
	local p = town.Place.Position + a + dir * 10
	local gate = CFrame.lookAt(p, p + dir)
	-- Stone pillars either side of the road, an iron arch, a barrier arm.
	for _, s in { -1, 1 } do
		box(m, gate * CFrame.new(s * (AVE_W / 2 + AVE_PAVE + 1.5), 5, 0), V(3, 10, 3), STONE, M.Limestone)
		box(m, gate * CFrame.new(s * (AVE_W / 2 + AVE_PAVE + 1.5), 10.4, 0), V(3.6, 0.8, 3.6), STONE, M.Limestone)
		Kit.ghost(Kit.ball(m, (gate * CFrame.new(s * (AVE_W / 2 + AVE_PAVE + 1.5), 11.6, 0)).Position, 1.6, STONE, M.Limestone))
		-- Low stone walls running off from the pillars, with hedges behind.
		box(m, gate * CFrame.new(s * (AVE_W / 2 + AVE_PAVE + 13), 1.6, 0), V(20, 3.2, 1.6), STONE, M.Limestone)
	end
	Kit.ghost(box(m, gate * CFrame.new(0, 11, 0), V(AVE_W + AVE_PAVE * 2 + 3, 0.5, 0.5), Color3.fromRGB(40, 40, 42), M.Metal))
	Kit.ghost(Kit.sign(m, gate * CFrame.new(0, 12.6, -0.3), V(14, 2, 0.3), "MAPLE GROVE", Color3.fromRGB(30, 46, 36), Color3.fromRGB(220, 200, 140)))
	Kit.ghost(box(m, gate * CFrame.new(-2, 3.4, 1.5), V(AVE_W - 4, 0.5, 0.5), Color3.fromRGB(220, 220, 215), M.SmoothPlastic))
	-- The guard hut, on the north side just inside.
	local n = Vector3.new(-dir.Z, 0, dir.X)
	local hutPos = p - n * (AVE_W / 2 + AVE_PAVE + 7.5) + dir * 9
	local hut = Kit.building(m, CFrame.lookAt(hutPos, hutPos + n), {
		Size = V(12, 10, 10),
		Floors = 1,
		Loot = 2,
		Tier = town.Tier,
		Color = STONE,
		RoofColor = Color3.fromRGB(52, 54, 60),
		Roof = "Flat",
		Interior = "Shop",
		Locked = false,
	})
	hut.Name = "Gatehouse"
end

local function countryClub(town: Town, m: Instance)
	local cf = Streets.facing(town, 0, -46, 0, 0)
	local club = Kit.building(m, cf, {
		Size = V(40, 14, 24),
		Floors = 2,
		Loot = 5,
		Tier = "high",
		Color = Color3.fromRGB(236, 232, 222),
		RoofColor = Color3.fromRGB(46, 70, 56),
		Roof = "Flat",
		Material = M.Plaster,
		Interior = "Shop",
		DoorWidth = 8,
		Locked = false,
	})
	club.Name = "CountryClub"
	Kit.ghost(Kit.sign(club, cf * CFrame.new(0, 13, -12.4), V(22, 2.4, 0.3), "MAPLE GROVE COUNTRY CLUB", Color3.fromRGB(30, 50, 40), Color3.fromRGB(225, 205, 140)))
	-- Columns along the front and a terrace on the roof (ladder at the side).
	for x = -16, 16, 8 do
		cylinder(m, cf * CFrame.new(x, 7.5, -14.5), 13, 1.4, Color3.fromRGB(240, 238, 230), M.Marble)
	end
	box(m, cf * CFrame.new(0, 14.6, -14.5), V(38, 1, 4), Color3.fromRGB(240, 238, 230), M.Marble)
	Streets.ladder(club, cf * CFrame.new(21.2, 0, 4), 31, Color3.fromRGB(230, 230, 226))
	Kit.addSpot((cf * CFrame.new(-8, 30.8, 4)).Position, "high")
	box(m, cf * CFrame.new(0, 0.2, -10), V(48, 0.4, 14), Color3.fromRGB(196, 190, 178), M.Pavement)
	Streets.keepClear(town, cf * CFrame.new(0, 0, -10), 48, 14)
	-- Outdoor pool to the west, tennis court to the east.
	local poolCf = cf * CFrame.new(32, 0, 0)
	pool(town, m, poolCf * CFrame.Angles(0, math.rad(90), 0), 24, 12)
	Streets.claim(poolCf, 18, 2, 30)
	local court = cf * CFrame.new(-34, 0, 0)
	box(m, court * CFrame.new(0, 0.2, 0), V(22, 0.4, 40), Color3.fromRGB(70, 110, 90), M.SmoothPlastic)
	box(m, court * CFrame.new(0, 0.25, 0), V(16, 0.4, 34), Color3.fromRGB(150, 90, 70), M.SmoothPlastic)
	for _, x in { -8, 8 } do
		Kit.ghost(box(m, court * CFrame.new(x, 0.47, 0), V(0.3, 0.05, 34), Color3.fromRGB(240, 240, 240)))
	end
	for _, z in { -17, 17, 0 } do
		Kit.ghost(box(m, court * CFrame.new(0, 0.47, z), V(16, 0.05, 0.3), Color3.fromRGB(240, 240, 240)))
	end
	local net = box(m, court * CFrame.new(0, 1.9, 0), V(18, 2.8, 0.15), Color3.fromRGB(30, 30, 30), M.Fabric)
	net.Transparency = 0.4
	Streets.claim(court, 22, 3, 40)
	Kit.addSpot((court * CFrame.new(-9.5, 1.4, 6)).Position, town.Tier)
end

-- The hedge maze: a grid of cells with a path carved through it (depth-first), hedges as
-- tall as a player and solid, a statue and very good loot in the middle.
local function hedgeMaze(town: Town, m: Instance, centre: CFrame)
	local r = town.Rng
	local n, cell = 8, 6
	local half = n * cell / 2
	local maze = Kit.model("HedgeMaze", m)
	box(maze, centre * CFrame.new(0, 0.15, 0), V(n * cell + 4, 0.3, n * cell + 4), Color3.fromRGB(150, 140, 120), M.Ground)
	local visited: { [number]: boolean } = {}
	local openE: { [number]: boolean } = {} -- wall on the +x side of a cell removed
	local openS: { [number]: boolean } = {} -- wall on the +z side removed
	local function key(i: number, j: number): number
		return i * 100 + j
	end
	local stack = { { 0, 0 } }
	visited[key(0, 0)] = true
	while #stack > 0 do
		local top = stack[#stack]
		local i, j = top[1], top[2]
		local options = {}
		for _, dvec in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local ni, nj = i + dvec[1], j + dvec[2]
			if ni >= 0 and nj >= 0 and ni < n and nj < n and not visited[key(ni, nj)] then
				table.insert(options, { ni, nj })
			end
		end
		if #options == 0 then
			table.remove(stack)
		else
			local nxt = options[r:NextInteger(1, #options)]
			local ni, nj = nxt[1], nxt[2]
			if ni > i then
				openE[key(i, j)] = true
			elseif ni < i then
				openE[key(ni, nj)] = true
			elseif nj > j then
				openS[key(i, j)] = true
			else
				openS[key(ni, nj)] = true
			end
			visited[key(ni, nj)] = true
			table.insert(stack, { ni, nj })
		end
	end
	-- Open up the four middle cells into a little courtyard, and an extra loop or two so it
	-- isn't a death trap with one way out.
	local mid = n / 2
	openE[key(mid - 1, mid - 1)] = true
	openE[key(mid - 1, mid)] = true
	openS[key(mid - 1, mid - 1)] = true
	openS[key(mid, mid - 1)] = true
	for _ = 1, 6 do
		openE[key(r:NextInteger(0, n - 2), r:NextInteger(0, n - 1))] = true
	end
	local h, t = 7, 2.2
	local function wall(x0: number, z0: number, x1: number, z1: number)
		hedge(town, maze, (centre * CFrame.new(x0, 0, z0)).Position, (centre * CFrame.new(x1, 0, z1)).Position, h, t)
	end
	-- Outer walls with an entrance on the east and west sides.
	for k = 0, n - 1 do
		local a, b = -half + k * cell, -half + (k + 1) * cell
		wall(a, -half, b, -half)
		wall(a, half, b, half)
		if k ~= 0 then
			wall(-half, a, -half, b)
		end
		if k ~= n - 1 then
			wall(half, a, half, b)
		end
	end
	for i = 0, n - 1 do
		for j = 0, n - 1 do
			local x, z = -half + i * cell, -half + j * cell
			if i < n - 1 and not openE[key(i, j)] then
				wall(x + cell, z, x + cell, z + cell)
			end
			if j < n - 1 and not openS[key(i, j)] then
				wall(x, z + cell, x + cell, z + cell)
			end
		end
	end
	-- Statue on a plinth in the middle, with the prize.
	box(maze, centre * CFrame.new(0, 1.5, 0), V(3, 3, 3), STONE, M.Marble)
	box(maze, centre * CFrame.new(0, 5.5, 0), V(1.6, 5, 1.6), Color3.fromRGB(120, 140, 120), M.Metal)
	Kit.ball(maze, (centre * CFrame.new(0, 8.6, 0)).Position, 1.8, Color3.fromRGB(120, 140, 120), M.Metal)
	Kit.addSpot((centre * CFrame.new(2.6, 1.4, 2.6)).Position, "vault")
	Kit.addSpot((centre * CFrame.new(-2.6, 1.4, -2.6)).Position, "high")
	Streets.claim(centre, n * cell + 4, h, n * cell + 4)
end

local function manor(town: Town, m: Instance)
	-- Faces east, down the avenue, across a fountain circle at the avenue's end.
	local cf = Streets.facing(town, -150, 4, 0, 4)
	local white = Color3.fromRGB(236, 232, 222)
	local house = Kit.building(m, cf, {
		Size = V(36, 13, 26),
		Floors = 3,
		Loot = 4,
		Tier = "high",
		Color = white,
		RoofColor = Color3.fromRGB(44, 48, 54),
		Roof = "Flat",
		Material = M.Plaster,
		Interior = "Home",
		DoorWidth = 7,
		Locked = false,
	})
	house.Name = "Manor"
	local top = 1 + 3 * 13
	-- Grand portico: four columns and a pediment.
	for _, x in { -7.5, -2.5, 2.5, 7.5 } do
		cylinder(m, cf * CFrame.new(x, 13, -16.2), 26, 1.8, white, M.Marble)
	end
	box(m, cf * CFrame.new(0, 26.6, -16.2), V(20, 1.4, 6), white, M.Marble)
	Kit.wedge(m, cf * CFrame.new(-5, 29, -16.2) * CFrame.Angles(0, math.rad(-90), 0), V(6, 3.4, 10), white, M.Marble)
	Kit.wedge(m, cf * CFrame.new(5, 29, -16.2) * CFrame.Angles(0, math.rad(90), 0), V(6, 3.4, 10), white, M.Marble)
	box(m, cf * CFrame.new(0, 0.6, -16.2), V(22, 1.2, 7), STONE, M.Marble)
	-- The vault loot on the top floor, and a rooftop with a ladder up the back.
	for _, x in { -10, 0, 10 } do
		Kit.addSpot((cf * CFrame.new(x, 1 + 2 * 13 + 1.6, 6)).Position, "vault")
	end
	Streets.ladder(house, cf * CFrame.new(0, 0, 14.2), top + 2, Color3.fromRGB(230, 230, 226))
	Kit.addSpot((cf * CFrame.new(-8, top + 1.6, 0)).Position, "high")
	-- Two wings.
	for _, s in { -1, 1 } do
		local wing = cf * CFrame.new(s * 28, 0, 4)
		local w = Kit.building(m, wing, {
			Size = V(20, 13, 20),
			Floors = 2,
			Loot = 3,
			Tier = "high",
			Color = white,
			RoofColor = Color3.fromRGB(44, 48, 54),
			Roof = "Gable",
			Material = M.Plaster,
			Interior = "Shop",
			Locked = false,
		})
		w.Name = "ManorWing"
	end
	-- Fountain on the drive circle in front.
	local fountain = Streets.at(town, -112, 4)
	cylinder(m, fountain * CFrame.new(0, 1, 0), 2, 14, STONE, M.Limestone)
	local water = Kit.ghost(cylinder(m, fountain * CFrame.new(0, 1.9, 0), 0.3, 12.4, WATER, M.Glass))
	water.Transparency = 0.3
	cylinder(m, fountain * CFrame.new(0, 3.5, 0), 3, 2, STONE, M.Limestone)
	cylinder(m, fountain * CFrame.new(0, 5.2, 0), 0.6, 6, STONE, M.Limestone)
	Kit.ghost(Kit.ball(m, (fountain * CFrame.new(0, 6.4, 0)).Position, 1.8, STONE, M.Limestone))
	-- Hedge maze in the south garden.
	hedgeMaze(town, m, Streets.at(town, -112, 82))
end

local function golfGreen(town: Town, m: Instance)
	local cf = Streets.at(town, 104, 88)
	local green = cylinder(m, cf * CFrame.new(0, 0.2, 0), 0.4, 40, Color3.fromRGB(100, 150, 72), M.Grass)
	green.Size = V(0.4, 40, 30)
	cylinder(m, cf * CFrame.new(18, 0.22, 16), 0.4, 14, Color3.fromRGB(214, 196, 150), M.Sand)
	cylinder(m, cf * CFrame.new(-20, 0.22, -12), 0.4, 10, Color3.fromRGB(214, 196, 150), M.Sand)
	Kit.ghost(box(m, cf * CFrame.new(4, 4.5, 2), V(0.25, 9, 0.25), Color3.fromRGB(230, 230, 230), M.Metal))
	Kit.ghost(box(m, cf * CFrame.new(5.1, 8.2, 2), V(2, 1.4, 0.1), Color3.fromRGB(190, 40, 40), M.Fabric))
	-- An abandoned golf buggy.
	local buggy = cf * CFrame.new(-6, 0, 12) * CFrame.Angles(0, math.rad(30), 0)
	box(m, buggy * CFrame.new(0, 1.6, 0), V(4, 1.2, 7), Color3.fromRGB(235, 235, 230), M.SmoothPlastic)
	box(m, buggy * CFrame.new(0, 2.8, 1.2), V(3.6, 1.6, 0.4), Color3.fromRGB(40, 40, 42), M.Fabric)
	box(m, buggy * CFrame.new(0, 5.4, 0), V(4.4, 0.3, 5.4), Color3.fromRGB(235, 235, 230), M.SmoothPlastic)
	for _, x in { -1.8, 1.8 } do
		box(m, buggy * CFrame.new(x, 4, -2.4), V(0.25, 2.8, 0.25), Color3.fromRGB(60, 60, 60), M.Metal)
		box(m, buggy * CFrame.new(x, 4, 2.4), V(0.25, 2.8, 0.25), Color3.fromRGB(60, 60, 60), M.Metal)
	end
	Kit.addSpot((buggy * CFrame.new(0, 2.6, -1.6)).Position, town.Tier)
	Streets.keepClear(town, cf, 42, 34)
end

local function pondAndGazebo(town: Town, m: Instance)
	-- An ornamental pond with a little island gazebo reached by a footbridge.
	local cf = Streets.at(town, -48, 58)
	local pond = cylinder(m, cf * CFrame.new(0, 0.2, 0), 0.4, 46, Color3.fromRGB(120, 112, 96), M.Ground)
	pond.Size = V(0.4, 46, 34)
	local water = Kit.ghost(cylinder(m, cf * CFrame.new(0, 0.9, 0), 0.2, 43, WATER:Lerp(Color3.fromRGB(40, 70, 60), 0.4), M.Glass))
	water.Size = V(0.2, 43, 31)
	water.Transparency = 0.25
	water.Reflectance = 0.2
	cylinder(m, cf * CFrame.new(6, 1, 0), 2, 16, STONE, M.Limestone)
	local g = cf * CFrame.new(6, 2, 0)
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2
		cylinder(m, g * CFrame.new(math.cos(a) * 6, 4, math.sin(a) * 6), 8, 0.7, Color3.fromRGB(240, 238, 230), M.Marble)
	end
	cylinder(m, g * CFrame.new(0, 8.4, 0), 0.8, 15, Color3.fromRGB(46, 70, 56), M.Slate)
	cylinder(m, g * CFrame.new(0, 9.6, 0), 1.6, 9, Color3.fromRGB(46, 70, 56), M.Slate)
	Kit.addSpot((g * CFrame.new(0, 1.4, 0)).Position, "high")
	-- Footbridge from the west bank.
	box(m, cf * CFrame.new(-10, 1.4, 0), V(18, 0.6, 4), C_WOOD, M.WoodPlanks)
	for _, z in { -2, 2 } do
		Kit.ghost(box(m, cf * CFrame.new(-10, 3, z), V(18, 0.3, 0.3), C_WOOD, M.Wood))
	end
	for _ = 1, 5 do
		local a = town.Rng:NextNumber(0, math.pi * 2)
		Kit.bush(m, (cf * CFrame.new(math.cos(a) * 24, 0, math.sin(a) * 18)).Position, 0.8)
	end
	Streets.claim(cf, 48, 2, 36)
end

local function helipad(town: Town, m: Instance)
	-- The manor's helipad with its helicopter still parked on it (loot inside).
	local cf = Streets.at(town, -150, -56, 70)
	cylinder(m, cf * CFrame.new(0, 0.3, 0), 0.6, 30, Color3.fromRGB(70, 72, 76), M.Concrete)
	cylinder(m, cf * CFrame.new(0, 0.62, 0), 0.05, 26, Color3.fromRGB(230, 200, 60))
	cylinder(m, cf * CFrame.new(0, 0.64, 0), 0.05, 24.6, Color3.fromRGB(70, 72, 76), M.Concrete)
	for _, x in { -3, 3 } do
		Kit.ghost(box(m, cf * CFrame.new(x, 0.68, 0), V(1.2, 0.05, 9), Color3.fromRGB(240, 240, 240)))
	end
	Kit.ghost(box(m, cf * CFrame.new(0, 0.68, 0), V(6, 0.05, 1.2), Color3.fromRGB(240, 240, 240)))
	local heli = Kit.model("Helicopter", m)
	local body = cf * CFrame.new(0, 0.6, 2) * CFrame.Angles(0, math.rad(20), 0)
	local paint = Color3.fromRGB(30, 36, 44)
	for _, x in { -2.8, 2.8 } do
		box(heli, body * CFrame.new(x, 0.4, 0), V(0.5, 0.5, 10), Color3.fromRGB(40, 40, 40), M.Metal)
	end
	box(heli, body * CFrame.new(0, 1.6, 2), V(6, 0.4, 9), paint, M.Metal)
	Streets.holedWall(heli, body * CFrame.new(-3, 1.8, 2) * CFrame.Angles(0, math.rad(90), 0), 9, 5, 0.3, paint, M.Metal, { { X = 0.5, Width = 3.6, Bottom = 0, Top = 4.4 } })
	Streets.holedWall(heli, body * CFrame.new(3, 1.8, 2) * CFrame.Angles(0, math.rad(-90), 0), 9, 5, 0.3, paint, M.Metal, { { X = -0.5, Width = 3.6, Bottom = 0, Top = 4.4 } })
	box(heli, body * CFrame.new(0, 4.2, 6.4), V(6, 5, 0.3), paint, M.Metal)
	local nose = Kit.ghost(box(heli, body * CFrame.new(0, 4, -2.6), V(5.6, 4.4, 0.3), Color3.fromRGB(60, 80, 90), M.Glass))
	nose.Transparency = 0.4
	box(heli, body * CFrame.new(0, 6.9, 2), V(6.2, 0.4, 9.4), paint, M.Metal)
	box(heli, body * CFrame.new(0, 5.6, 14), V(1.2, 1.2, 15), paint, M.Metal)
	box(heli, body * CFrame.new(0.7, 7, 20.6), V(0.2, 4, 1.2), Color3.fromRGB(60, 60, 60), M.Metal)
	cylinder(heli, body * CFrame.new(0, 7.8, 2), 1.2, 1, Color3.fromRGB(60, 60, 60), M.Metal)
	for k = 0, 3 do
		Kit.ghost(box(heli, body * CFrame.new(0, 8.4, 2) * CFrame.Angles(0, k * math.pi / 2 + 0.3, 0) * CFrame.new(0, 0, -8), V(0.9, 0.15, 16), Color3.fromRGB(40, 40, 40), M.Metal))
	end
	Kit.addSpot((body * CFrame.new(-1, 2.6, 3)).Position, "vault")
	Kit.addSpot((body * CFrame.new(1.4, 2.6, 0.5)).Position, "high")
	Streets.claim(cf, 30, 9, 30)
end

---------------------------------------------------------------------------

function MapleGrove.build(place: any, model: Model)
	local town = Streets.new(place, model, 77031, false)
	local m = town.Model
	local opts = { Pave = AVE_PAVE, Color = Color3.fromRGB(58, 58, 62), EndCircle = 34 }
	local ave = Streets.street(town, AVENUE, AVE_W, opts)
	local roads = {}
	for _, s in Streets.street(town, CRESCENT, ROAD_W, { Pave = ROAD_PAVE, TrimStart = AVE_W / 2 + AVE_PAVE, TrimEnd = AVE_W / 2 + AVE_PAVE }) do
		table.insert(roads, s)
	end
	for _, pts in { WILLOW } do
		for _, s in Streets.street(town, pts, ROAD_W, { Pave = ROAD_PAVE, TrimStart = AVE_W / 2 + AVE_PAVE, EndCircle = CIRCLE }) do
			table.insert(roads, s)
		end
	end
	-- White edge lines on the avenue.
	for _, seg in ave do
		for _, s in { -1, 1 } do
			Kit.ghost(box(m, seg.CFrame * CFrame.new(s * (AVE_W / 2 - 1), 0.36, 0), V(0.4, 0.04, seg.Length - 2), Color3.fromRGB(225, 225, 220)))
		end
	end

	gatehouse(town, m)
	countryClub(town, m)
	manor(town, m)
	golfGreen(town, m)
	pondAndGazebo(town, m)
	helipad(town, m)

	-- Neat young trees along the avenue verges (first, so villas leave room for them).
	for _, seg in ave do
		for z = -seg.Length / 2 + 10, seg.Length / 2 - 10, 30 do
			for _, s in { -1, 1 } do
				local p = seg.CFrame * CFrame.new(s * (AVE_W / 2 + AVE_PAVE + 2.5), 0, z)
				if Streets.isFree(town, p, 1, 1) then
					Kit.oak(m, p.Position, town.Rng:NextNumber(0.5, 0.62))
				end
			end
		end
	end

	local setback = 14
	local villas: Streets.Frontage = {
		Kind = "Houses",
		Widths = { 32, 36 },
		Depth = { 26, 30 },
		Floors = { 2, 2 },
		Gap = { 14, 20 },
		Setback = setback,
		Walls = POSH_WALLS,
		Roofs = POSH_ROOFS,
		Tier = town.Tier,
		OnBuilt = poshGarden(town, setback),
	}
	for _, side in { -1, 1 } do
		Streets.frontage(town, AVENUE, side, AVE_W, AVE_PAVE + 3, (function()
			local t = table.clone(villas)
			t.TrimStart = 26
			t.TrimEnd = 14
			return t
		end)())
		Streets.frontage(town, CRESCENT, side, ROAD_W, ROAD_PAVE, (function()
			local t = table.clone(villas)
			t.TrimStart = 14
			t.TrimEnd = 14
			return t
		end)())
		for _, pts in { WILLOW } do
			Streets.frontage(town, pts, side, ROAD_W, ROAD_PAVE, (function()
				local t = table.clone(villas)
				t.Widths = { 28, 32 }
				t.Depth = { 24, 26 }
				t.Setback = 10
				t.OnBuilt = poshGarden(town, 10)
				t.TrimStart = 14
				t.TrimEnd = CIRCLE / 2 + 4
				return t
			end)())
		end
	end
	local ring = table.clone(villas)
	ring.Widths = { 28, 30 }
	ring.Depth = { 24, 26 }
	ring.Setback = 8
	ring.OnBuilt = poshGarden(town, 8)
	Streets.ringFrontage(town, town.Place.Position + WILLOW[#WILLOW], CIRCLE / 2 + ROAD_PAVE, { 30, 90, 150 }, ring)

	Streets.lamps(town, ave, 24, AVE_PAVE)
	Streets.lamps(town, roads, 30, ROAD_PAVE)
	Streets.parkedCars(town, roads, 0.12)
	-- Clipped hedges and topiary dotted on the verges of the crescent.
	for _, seg in roads do
		for z = -seg.Length / 2 + 6, seg.Length / 2 - 6, 16 do
			for _, s in { -1, 1 } do
				local p = seg.CFrame * CFrame.new(s * (seg.Width / 2 + ROAD_PAVE + 2.5), 0, z)
				if town.Rng:NextNumber() < 0.5 then
					Kit.ghost(Kit.ball(m, p.Position + V(0, 2.2, 0), 3.6, HEDGE, M.LeafyGrass))
					cylinder(m, p * CFrame.new(0, 0.6, 0), 1.2, 2.4, Color3.fromRGB(150, 110, 80), M.Brick)
				end
			end
		end
	end
end

return MapleGrove
