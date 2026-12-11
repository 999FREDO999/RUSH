--!strict
-- The building kit: small helpers that make parts, houses, trees, rocks and props.
-- Everything is plain parts made from code (no Creator Store assets), in a bright cartoony style.

local Kit = {}

export type LootSpot = {
	Position: Vector3,
	Tier: string,
}

-- Same seed every time, so the island looks the same in every match.
Kit.rng = Random.new(20261211)
Kit.spots = {} :: { LootSpot }
Kit.root = nil :: Instance?

local rng = Kit.rng
local M = Enum.Material

-- Grounded, slightly muted colours: stylised shapes, but not toy-bright.
Kit.Colors = {
	Floor = Color3.fromRGB(150, 135, 115),
	Roof = Color3.fromRGB(80, 80, 86),
	Trim = Color3.fromRGB(215, 210, 200),
	Wood = Color3.fromRGB(125, 95, 70),
	DarkWood = Color3.fromRGB(88, 66, 50),
	Rock = Color3.fromRGB(122, 120, 118),
	Metal = Color3.fromRGB(135, 138, 142),
	Concrete = Color3.fromRGB(160, 158, 152),
	Walls = {
		Color3.fromRGB(205, 195, 175),
		Color3.fromRGB(176, 140, 112),
		Color3.fromRGB(150, 165, 170),
		Color3.fromRGB(190, 175, 160),
		Color3.fromRGB(165, 175, 150),
		Color3.fromRGB(200, 180, 130),
		Color3.fromRGB(160, 105, 90),
	},
	Roofs = {
		Color3.fromRGB(130, 70, 60),
		Color3.fromRGB(70, 80, 100),
		Color3.fromRGB(72, 72, 78),
		Color3.fromRGB(70, 95, 80),
		Color3.fromRGB(115, 90, 70),
	},
	Leaves = {
		Color3.fromRGB(78, 120, 62),
		Color3.fromRGB(92, 130, 66),
		Color3.fromRGB(64, 104, 60),
		Color3.fromRGB(108, 132, 70),
	},
}

-- Walls get a real material (brick, plaster, wood planks) instead of shiny plastic.
Kit.WallMaterials = { Enum.Material.Brick, Enum.Material.Plaster, Enum.Material.Plaster, Enum.Material.WoodPlanks }

local C = Kit.Colors

---------------------------------------------------------------------------
-- Basic shapes
---------------------------------------------------------------------------

function Kit.box(parent: Instance, cframe: CFrame, size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = material or M.SmoothPlastic
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Parent = parent
	return p
end

-- A cylinder standing upright (Roblox cylinders lie along X, so it is turned).
function Kit.cylinder(parent: Instance, cframe: CFrame, height: number, diameter: number, color: Color3, material: Enum.Material?): Part
	local p = Kit.box(parent, cframe * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(height, diameter, diameter), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- A cylinder lying along the cframe's X axis.
function Kit.log(parent: Instance, cframe: CFrame, length: number, diameter: number, color: Color3, material: Enum.Material?): Part
	local p = Kit.box(parent, cframe, Vector3.new(length, diameter, diameter), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

function Kit.ball(parent: Instance, position: Vector3, diameter: number, color: Color3, material: Enum.Material?): Part
	local p = Kit.box(parent, CFrame.new(position), Vector3.new(diameter, diameter, diameter), color, material)
	p.Shape = Enum.PartType.Ball
	return p
end

-- A wedge: full height at its back (+Z), sloping down to its front (-Z).
function Kit.wedge(parent: Instance, cframe: CFrame, size: Vector3, color: Color3, material: Enum.Material?): WedgePart
	local p = Instance.new("WedgePart")
	p.Anchored = true
	p.Material = material or M.SmoothPlastic
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Parent = parent
	return p
end

function Kit.model(name: string, parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent or Kit.root
	return m
end

-- Makes a part purely decorative: you can walk and shoot through it.
function Kit.ghost(p: BasePart): BasePart
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	return p
end

-- A breakable glass pane. Bullets smash it (see Breakables.luau).
function Kit.glass(parent: Instance, cframe: CFrame, size: Vector3): Part
	local g = Kit.box(parent, cframe, size, Color3.fromRGB(170, 195, 205), M.Glass)
	g.Name = "Window"
	g.Transparency = 0.55
	g.Reflectance = 0.1
	g.CastShadow = false
	g:SetAttribute("Breakable", "Glass")
	return g
end

---------------------------------------------------------------------------
-- Footprints: where buildings stand. Used to clear terrain grass from under floors
-- and to keep trees and rocks from growing inside buildings.
---------------------------------------------------------------------------

export type Footprint = { CFrame: CFrame, Size: Vector3 }
Kit.footprints = {} :: { Footprint }
local CELL = 32
local blockedCells: { [number]: boolean } = {}

local function cellKey(cx: number, cz: number): number
	return (cx + 1000) * 4000 + (cz + 1000)
end

function Kit.addFootprint(cframe: CFrame, size: Vector3)
	table.insert(Kit.footprints, { CFrame = cframe, Size = size })
	-- Mark every grid cell the (rotated) footprint touches, with a little margin.
	local r = math.sqrt(size.X * size.X + size.Z * size.Z) / 2 + 9
	local p = cframe.Position
	for cx = math.floor((p.X - r) / CELL), math.floor((p.X + r) / CELL) do
		for cz = math.floor((p.Z - r) / CELL), math.floor((p.Z + r) / CELL) do
			blockedCells[cellKey(cx, cz)] = true
		end
	end
end

-- True if something is already built near this point.
function Kit.isBlocked(x: number, z: number): boolean
	return blockedCells[cellKey(math.floor(x / CELL), math.floor(z / CELL))] == true
end

function Kit.addSpot(position: Vector3, tier: string)
	table.insert(Kit.spots, { Position = position, Tier = tier })
end

function Kit.randomYaw(): CFrame
	return CFrame.Angles(0, math.rad(90 * rng:NextInteger(0, 3)), 0)
end

function Kit.anyYaw(): CFrame
	return CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
end

function Kit.pick<T>(list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

---------------------------------------------------------------------------
-- Walls with doors and windows
---------------------------------------------------------------------------

export type Opening = {
	X: number, -- center, along the wall (0 = middle)
	Width: number,
	Bottom: number,
	Top: number,
}

-- A straight wall along the cframe's X axis, standing on the cframe (bottom-center).
-- Openings are holes for doors and windows.
function Kit.wall(parent: Instance, cframe: CFrame, length: number, height: number, thickness: number, color: Color3, openings: { Opening }, material: Enum.Material?)
	table.sort(openings, function(a, b)
		return a.X < b.X
	end)
	local cursor = -length / 2
	local function piece(x0: number, x1: number, y0: number, y1: number)
		if x1 - x0 > 0.05 and y1 - y0 > 0.05 then
			Kit.box(parent, cframe * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, 0), Vector3.new(x1 - x0, y1 - y0, thickness), color, material)
		end
	end
	for _, o in openings do
		local left, right = o.X - o.Width / 2, o.X + o.Width / 2
		piece(cursor, left, 0, height)
		piece(left, right, 0, o.Bottom)
		piece(left, right, o.Top, height)
		if o.Bottom > 0.5 then
			-- A window: sill, frame, and a glass pane that smashes when shot.
			local mid = (o.Bottom + o.Top) / 2
			local tall = o.Top - o.Bottom
			Kit.box(parent, cframe * CFrame.new(o.X, o.Bottom - 0.2, 0), Vector3.new(o.Width + 0.6, 0.4, thickness + 0.6), C.Trim)
			Kit.box(parent, cframe * CFrame.new(o.X, o.Top + 0.15, 0), Vector3.new(o.Width + 0.4, 0.3, thickness + 0.2), C.Trim)
			for _, sx in { -1, 1 } do
				Kit.box(parent, cframe * CFrame.new(o.X + sx * (o.Width / 2 - 0.12), mid, 0), Vector3.new(0.24, tall, thickness + 0.2), C.Trim)
			end
			Kit.ghost(Kit.box(parent, cframe * CFrame.new(o.X, mid, 0), Vector3.new(0.16, tall, thickness + 0.1), C.Trim))
			Kit.glass(parent, cframe * CFrame.new(o.X, mid, 0), Vector3.new(o.Width - 0.4, tall, 0.2))
		end
		cursor = right
	end
	piece(cursor, length / 2, 0, height)
end

-- Evenly spaced windows along a wall, skipping the middle if a door goes there.
local function windowRow(length: number, bottom: number, top: number, skipMiddle: boolean): { Opening }
	local list: { Opening } = {}
	local count = math.max(1, math.floor(length / 11))
	for i = 1, count do
		local x = -length / 2 + (i - 0.5) * length / count
		if not (skipMiddle and math.abs(x) < 6) and math.abs(x) < length / 2 - 3 then
			table.insert(list, { X = x, Width = 4, Bottom = bottom, Top = top })
		end
	end
	return list
end

---------------------------------------------------------------------------
-- Houses and buildings
---------------------------------------------------------------------------

export type BuildingOptions = {
	Size: Vector3, -- width, height per floor, depth
	Floors: number?,
	Loot: number?, -- loot spots per floor
	Tier: string,
	Color: Color3?,
	RoofColor: Color3?,
	Roof: string?, -- "Gable", "Flat" or "None"
	Windows: boolean?,
	Furniture: boolean?,
	Foundation: number?, -- how far down to extend the floor, for sloped ground
	DoorWidth: number?,
	Material: Enum.Material?,
	Interior: string?, -- "Home", "Shop", "Warehouse" or "None"
}

local WALL = 1

-- A gable (pointed) roof over a w x d box whose top is at y = top, ridge along X.
function Kit.gableRoof(parent: Instance, cframe: CFrame, w: number, d: number, top: number, rise: number, color: Color3, wallColor: Color3)
	local half = d / 2
	local angle = math.atan2(rise, half)
	local slope = math.sqrt(rise * rise + half * half) + 1.5
	for _, side in { -1, 1 } do
		local cf = cframe
			* CFrame.new(0, top + rise / 2, side * half / 2)
			* CFrame.Angles(side * angle, 0, 0)
			* CFrame.new(0, 0.5, side * 0.6)
		Kit.box(parent, cf, Vector3.new(w + 2, 1, slope), color)
	end
	-- Triangle ends.
	for _, x in { -w / 2 + WALL / 2, w / 2 - WALL / 2 } do
		Kit.wedge(parent, cframe * CFrame.new(x, top + rise / 2, -half / 2), Vector3.new(WALL, rise, half), wallColor)
		Kit.wedge(parent, cframe * CFrame.new(x, top + rise / 2, half / 2) * CFrame.Angles(0, math.pi, 0), Vector3.new(WALL, rise, half), wallColor)
	end
end

-- Stairs going up along +Z from the cframe (center of the bottom step).
function Kit.stairs(parent: Instance, cframe: CFrame, width: number, rise: number, color: Color3?)
	local steps = math.ceil(rise)
	for i = 1, steps do
		Kit.box(parent, cframe * CFrame.new(0, i - 0.5, (i - 1) * 1.6), Vector3.new(width, 1, 1.6), color or C.Wood, M.WoodPlanks)
	end
end

-- Furniture. Each piece returns the points on its top surfaces where loot can sit.
local FABRICS = {
	Color3.fromRGB(120, 90, 80),
	Color3.fromRGB(80, 95, 110),
	Color3.fromRGB(110, 115, 90),
	Color3.fromRGB(140, 125, 105),
	Color3.fromRGB(95, 80, 100),
}

-- All furniture CFrames are on the floor, with the piece's back against a wall at +Z.
local function counter(parent: Instance, cf: CFrame, length: number): { Vector3 }
	local top = Color3.fromRGB(200, 195, 185)
	local body = Kit.pick({ Color3.fromRGB(110, 85, 65), Color3.fromRGB(170, 170, 165), Color3.fromRGB(90, 105, 100) })
	Kit.box(parent, cf * CFrame.new(0, 1.6, 0), Vector3.new(length, 3.2, 2.6), body, M.Wood)
	Kit.box(parent, cf * CFrame.new(0, 3.35, -0.1), Vector3.new(length + 0.2, 0.3, 2.9), top, M.Marble)
	-- Cupboard doors and handles.
	for x = -length / 2 + 1.5, length / 2 - 1.5, 3 do
		Kit.ghost(Kit.box(parent, cf * CFrame.new(x, 1.6, -1.36), Vector3.new(2.6, 2.6, 0.08), body:Lerp(Color3.new(1, 1, 1), 0.12), M.Wood))
		Kit.ghost(Kit.box(parent, cf * CFrame.new(x + 0.9, 2.4, -1.48), Vector3.new(0.15, 0.6, 0.12), C.Metal, M.Metal))
	end
	-- Wall cupboards above.
	Kit.box(parent, cf * CFrame.new(0, 7.2, 0.4), Vector3.new(length, 2.4, 1.6), body, M.Wood)
	-- Sink.
	Kit.ghost(Kit.box(parent, cf * CFrame.new(length / 2 - 2, 3.45, 0), Vector3.new(2, 0.1, 1.6), C.Metal, M.Metal))
	local spots = {}
	for x = -length / 2 + 1.5, length / 2 - 3.5, 3.5 do
		table.insert(spots, (cf * CFrame.new(x, 4.6, -0.3)).Position)
	end
	return spots
end

local function fridge(parent: Instance, cf: CFrame)
	Kit.box(parent, cf * CFrame.new(0, 3.6, 0), Vector3.new(3, 7.2, 2.8), Color3.fromRGB(215, 215, 210), M.SmoothPlastic)
	Kit.ghost(Kit.box(parent, cf * CFrame.new(1, 4.5, -1.52), Vector3.new(0.15, 2.4, 0.15), C.Metal, M.Metal))
	Kit.ghost(Kit.box(parent, cf * CFrame.new(0, 5, -1.46), Vector3.new(2.9, 0.06, 0.08), Color3.fromRGB(150, 150, 150)))
end

local function diningTable(parent: Instance, cf: CFrame): { Vector3 }
	Kit.box(parent, cf * CFrame.new(0, 3, 0), Vector3.new(6, 0.35, 3.6), C.Wood, M.Wood)
	for _, leg in { Vector3.new(-2.6, 1.4, -1.4), Vector3.new(2.6, 1.4, -1.4), Vector3.new(-2.6, 1.4, 1.4), Vector3.new(2.6, 1.4, 1.4) } do
		Kit.box(parent, cf * CFrame.new(leg), Vector3.new(0.35, 2.8, 0.35), C.DarkWood, M.Wood)
	end
	for _, side in { -1, 1 } do
		for _, x in { -1.5, 1.5 } do
			local chair = cf * CFrame.new(x, 0, side * 2.9) * CFrame.Angles(0, if side > 0 then math.pi else 0, 0)
			Kit.box(parent, chair * CFrame.new(0, 1.8, 0), Vector3.new(1.6, 0.25, 1.6), C.Wood, M.Wood)
			Kit.box(parent, chair * CFrame.new(0, 3.1, 0.7), Vector3.new(1.6, 2.4, 0.2), C.Wood, M.Wood)
			Kit.ghost(Kit.box(parent, chair * CFrame.new(0, 0.85, 0), Vector3.new(1.2, 1.7, 1.2), C.DarkWood, M.Wood)).Transparency = 0.7
		end
	end
	return { (cf * CFrame.new(-1.2, 4.2, 0)).Position, (cf * CFrame.new(1.4, 4.2, 0)).Position }
end

local function bed(parent: Instance, cf: CFrame): { Vector3 }
	local sheet = Kit.pick(FABRICS)
	Kit.box(parent, cf * CFrame.new(0, 0.6, -0.2), Vector3.new(4.6, 1.2, 7.4), C.DarkWood, M.Wood)
	Kit.box(parent, cf * CFrame.new(0, 1.6, -0.2), Vector3.new(4.4, 0.9, 7.2), Color3.fromRGB(225, 222, 215), M.Fabric)
	Kit.box(parent, cf * CFrame.new(0, 2.1, -1.2), Vector3.new(4.5, 0.25, 5), sheet, M.Fabric)
	Kit.box(parent, cf * CFrame.new(0, 2.3, 2.6), Vector3.new(3.2, 0.6, 1.3), Color3.fromRGB(235, 232, 225), M.Fabric)
	Kit.box(parent, cf * CFrame.new(0, 2.4, 3.5), Vector3.new(4.8, 4.8, 0.4), C.DarkWood, M.Wood)
	-- Bedside table.
	Kit.box(parent, cf * CFrame.new(3.4, 1.2, 2.8), Vector3.new(1.8, 2.4, 1.8), C.Wood, M.Wood)
	return { (cf * CFrame.new(0, 3.3, -1)).Position, (cf * CFrame.new(3.4, 3.4, 2.8)).Position }
end

local function bookshelf(parent: Instance, cf: CFrame): { Vector3 }
	local wood = Kit.pick({ C.Wood, C.DarkWood, Color3.fromRGB(150, 120, 90) })
	Kit.box(parent, cf * CFrame.new(0, 3.75, 0.7), Vector3.new(5.6, 7.4, 0.2), wood, M.Wood)
	for _, x in { -2.9, 2.9 } do
		Kit.box(parent, cf * CFrame.new(x, 3.75, 0), Vector3.new(0.2, 7.5, 1.6), wood, M.Wood)
	end
	local spots = {}
	for i, y in { 0.15, 2.6, 5.1, 7.4 } do
		Kit.box(parent, cf * CFrame.new(0, y, -0.05), Vector3.new(5.7, 0.2, 1.45), wood, M.Wood)
		if i < 4 then
			-- Some books.
			local x = -2.5
			while x < 2.3 do
				local bw = rng:NextNumber(0.6, 1.3)
				local bh = rng:NextNumber(1.2, 1.9)
				if rng:NextNumber() < 0.75 then
					Kit.ghost(Kit.box(parent, cf * CFrame.new(x + bw / 2, y + 0.1 + bh / 2, 0.2), Vector3.new(bw, bh, 1), Kit.pick(FABRICS), M.Fabric))
				end
				x += bw + 0.05
			end
		end
	end
	table.insert(spots, (cf * CFrame.new(0, 8.6, 0)).Position)
	return spots
end

local function sofaAndTv(parent: Instance, cf: CFrame): { Vector3 }
	local fabric = Kit.pick(FABRICS)
	-- Sofa against the wall, facing -Z.
	Kit.box(parent, cf * CFrame.new(0, 1, 0), Vector3.new(7, 2, 3), fabric, M.Fabric)
	Kit.box(parent, cf * CFrame.new(0, 2.6, 1.2), Vector3.new(6.8, 2.4, 0.8), fabric, M.Fabric)
	for _, x in { -3.3, 3.3 } do
		Kit.box(parent, cf * CFrame.new(x, 1.8, -0.05), Vector3.new(0.6, 1.6, 3.2), fabric, M.Fabric)
	end
	-- Coffee table and a TV stand opposite.
	Kit.box(parent, cf * CFrame.new(0, 1.3, -4), Vector3.new(4, 0.3, 2.2), C.Wood, M.Wood)
	Kit.box(parent, cf * CFrame.new(0, 0.6, -4), Vector3.new(3.6, 1.2, 1.8), C.DarkWood, M.Wood)
	Kit.box(parent, cf * CFrame.new(0, 1.2, -8), Vector3.new(5, 2.4, 1.6), C.DarkWood, M.Wood)
	Kit.box(parent, cf * CFrame.new(0, 4, -8.2), Vector3.new(4, 2.4, 0.3), Color3.fromRGB(25, 25, 28), M.SmoothPlastic)
	Kit.ghost(Kit.box(parent, cf * CFrame.new(0, 0.05, -4), Vector3.new(7, 0.1, 5), Kit.pick(FABRICS), M.Fabric)) -- rug
	return { (cf * CFrame.new(0, 2.5, -4)).Position, (cf * CFrame.new(1.6, 3.6, -8)).Position }
end

local function desk(parent: Instance, cf: CFrame): { Vector3 }
	Kit.box(parent, cf * CFrame.new(0, 2.9, 0), Vector3.new(5, 0.3, 2.4), C.Wood, M.Wood)
	Kit.box(parent, cf * CFrame.new(-1.6, 1.4, 0), Vector3.new(1.6, 2.8, 2.2), C.DarkWood, M.Wood)
	Kit.box(parent, cf * CFrame.new(2.3, 1.4, 0), Vector3.new(0.3, 2.8, 2.2), C.DarkWood, M.Wood)
	Kit.ghost(Kit.box(parent, cf * CFrame.new(0.8, 3.9, 0.6), Vector3.new(2, 1.4, 0.2), Color3.fromRGB(30, 30, 32)))
	Kit.box(parent, cf * CFrame.new(0.5, 1.6, -2), Vector3.new(1.6, 0.25, 1.6), Color3.fromRGB(60, 60, 64), M.Fabric)
	return { (cf * CFrame.new(-1.2, 4.1, -0.3)).Position }
end

local function rack(parent: Instance, cf: CFrame, length: number): { Vector3 }
	-- Metal shelving for shops and warehouses, open both sides.
	local steel = Color3.fromRGB(110, 115, 120)
	for x = -length / 2, length / 2, length / 2 do
		Kit.box(parent, cf * CFrame.new(x, 3.5, 0), Vector3.new(0.3, 7, 2.6), steel, M.Metal)
	end
	local spots = {}
	for _, y in { 0.4, 3.3, 6.4 } do
		Kit.box(parent, cf * CFrame.new(0, y, 0), Vector3.new(length - 0.1, 0.25, 2.45), steel, M.Metal)
		-- Boxes on the shelves.
		for _ = 1, math.floor(length / 3) do
			if rng:NextNumber() < 0.55 then
				local s = rng:NextNumber(1, 1.8)
				Kit.ghost(Kit.box(parent, cf * CFrame.new(rng:NextNumber(-length / 2 + 1, length / 2 - 1), y + 0.15 + s / 2, rng:NextNumber(-0.5, 0.5)), Vector3.new(s, s, s), Color3.fromRGB(165, 135, 95), M.Cardboard))
			end
		end
	end
	table.insert(spots, (cf * CFrame.new(rng:NextNumber(-length / 4, length / 4), 4.6, 0)).Position)
	table.insert(spots, (cf * CFrame.new(rng:NextNumber(-length / 4, length / 4), 1.7, 0)).Position)
	return spots
end

local function shuffle<T>(list: { T })
	for i = #list, 2, -1 do
		local j = rng:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
end

-- Fills one floor of a building. base is at floor level, the front door at -Z.
-- stairsStrip: width kept clear along the +X wall for stairs. Returns loot surface points.
local function furnish(parent: Instance, base: CFrame, w: number, d: number, kind: string, stairsStrip: number, ground: boolean): { Vector3 }
	local spots: { Vector3 } = {}
	local function add(list: { Vector3 })
		for _, p in list do
			table.insert(spots, p)
		end
	end
	local x0, x1 = -w / 2 + WALL, w / 2 - WALL - stairsStrip
	local z0, z1 = -d / 2 + WALL, d / 2 - WALL
	local innerW, innerD = x1 - x0, z1 - z0

	if kind == "Warehouse" or kind == "Shop" then
		-- Rows of shelving with aisles, leaving the front door area open.
		local rowLength = math.min(innerW - 8, 24)
		local z = z0 + 10
		while z < z1 - 3 do
			for x = x0 + 4 + rowLength / 2, x1 - 4 - rowLength / 2, rowLength + 6 do
				add(rack(parent, base * CFrame.new(x, 0, z), rowLength))
			end
			z += 8
		end
		if kind == "Shop" then
			add(counter(parent, base * CFrame.new(x0 + 6, 0, z0 + 4) * CFrame.Angles(0, math.rad(90), 0), 8))
		end
		return spots
	end

	if innerW < 10 or innerD < 10 then
		-- Tiny huts: a crate-table and a shelf.
		add(desk(parent, base * CFrame.new(0, 0, z1 - 1.4)))
		return spots
	end

	-- Back wall: kitchen on the ground floor, bedroom upstairs.
	local backLen = math.min(innerW - 4, 14)
	local backX = x0 + backLen / 2 + 0.5
	if ground then
		add(counter(parent, base * CFrame.new(backX, 0, z1 - 1.4), backLen))
		if backX + backLen / 2 + 3.5 < x1 then
			fridge(parent, base * CFrame.new(backX + backLen / 2 + 2, 0, z1 - 1.5))
		end
		if innerW > 14 and innerD > 14 then
			add(diningTable(parent, base * CFrame.new((x0 + x1) / 2 + 2, 0, (z0 + z1) / 2 + 1)))
		end
		-- Living area against the left wall.
		if innerD > 18 then
			add(sofaAndTv(parent, base * CFrame.new(x0 + 1.6, 0, z0 + innerD * 0.35) * CFrame.Angles(0, math.rad(-90), 0)))
		else
			add(bookshelf(parent, base * CFrame.new(x0 + 0.9, 0, (z0 + z1) / 2) * CFrame.Angles(0, math.rad(-90), 0)))
		end
	else
		add(bed(parent, base * CFrame.new(x0 + 3, 0, z1 - 4.2)))
		if innerW > 16 then
			add(bed(parent, base * CFrame.new(x0 + 11, 0, z1 - 4.2)))
		end
		add(bookshelf(parent, base * CFrame.new(x0 + 0.9, 0, z0 + 6) * CFrame.Angles(0, math.rad(-90), 0)))
		add(desk(parent, base * CFrame.new((x0 + x1) / 2, 0, z0 + 2.4) * CFrame.Angles(0, math.pi, 0)))
	end
	return spots
end

-- A building you can walk into: door on the front (-Z) side, windows, optional upstairs.
-- cframe is the center of the ground floor.
function Kit.building(parent: Instance, cframe: CFrame, opts: BuildingOptions): Model
	local m = Kit.model("Building", parent)
	local w, h, d = opts.Size.X, opts.Size.Y, opts.Size.Z
	local floors = opts.Floors or 1
	local wallColor = opts.Color or Kit.pick(C.Walls)
	local roofColor = opts.RoofColor or Kit.pick(C.Roofs)
	local windows = opts.Windows ~= false
	local doorWidth = opts.DoorWidth or 6
	local lootPerFloor = opts.Loot or 2
	local foundation = opts.Foundation or 0
	local wallMaterial = opts.Material or Kit.pick(Kit.WallMaterials)
	local interior = opts.Interior or (if w > 36 or d > 36 then "Warehouse" else "Home")
	if opts.Furniture == false then
		interior = "None"
	end
	Kit.addFootprint(cframe, opts.Size)

	-- Floor slab (and foundation for slopes).
	Kit.box(m, cframe * CFrame.new(0, 0.5 - foundation / 2, 0), Vector3.new(w + 1, 1 + foundation, d + 1), C.Concrete, M.Concrete)

	for f = 0, floors - 1 do
		local base = cframe * CFrame.new(0, 1 + f * h, 0)
		local winBottom, winTop = 4, math.min(h - 2, 8.5)
		local front: { Opening } = if windows then windowRow(w, winBottom, winTop, f == 0) else {}
		if f == 0 then
			table.insert(front, { X = 0, Width = doorWidth, Bottom = 0, Top = math.min(h - 1.5, 9) })
		end
		local back = if windows then windowRow(w, winBottom, winTop, false) else {}
		local sideL = if windows then windowRow(d, winBottom, winTop, false) else {}
		local sideR = if windows then windowRow(d, winBottom, winTop, false) else {}
		if f == 0 and floors == 1 and w > 30 then
			-- Big single-floor buildings get a back door too.
			back = { { X = w / 4, Width = 5, Bottom = 0, Top = 8.5 } }
		end
		Kit.wall(m, base * CFrame.new(0, 0, -d / 2 + WALL / 2), w, h, WALL, wallColor, front, wallMaterial)
		Kit.wall(m, base * CFrame.new(0, 0, d / 2 - WALL / 2), w, h, WALL, wallColor, back, wallMaterial)
		Kit.wall(m, base * CFrame.new(-w / 2 + WALL / 2, 0, 0) * CFrame.Angles(0, math.rad(90), 0), d - 2 * WALL, h, WALL, wallColor, sideL, wallMaterial)
		Kit.wall(m, base * CFrame.new(w / 2 - WALL / 2, 0, 0) * CFrame.Angles(0, math.rad(90), 0), d - 2 * WALL, h, WALL, wallColor, sideR, wallMaterial)

		-- Upper floor slab, with a hole over the stairs along the right wall.
		if f < floors - 1 then
			local holeW = 6
			local slabY = h - 0.5
			local inner = d - 2 * WALL
			local stepDepth = math.min(1.6, (inner - 3) / h)
			local run = stepDepth * h
			local z0 = -d / 2 + WALL + 0.5
			local stairX = w / 2 - WALL - holeW / 2
			Kit.box(m, base * CFrame.new(-holeW / 2, slabY, 0), Vector3.new(w - 2 * WALL - holeW, 1, inner), C.Floor)
			local backLen = d / 2 - WALL - (z0 + run)
			if backLen > 0.2 then
				Kit.box(m, base * CFrame.new(stairX, slabY, d / 2 - WALL - backLen / 2), Vector3.new(holeW, 1, backLen), C.Floor)
			end
			for i = 1, math.ceil(h) do
				Kit.box(m, base * CFrame.new(stairX, i - 0.5, z0 + (i - 0.5) * stepDepth), Vector3.new(holeW - 0.5, 1, stepDepth), C.Wood, M.WoodPlanks)
			end
		end

		-- Furniture, with the loot sitting on counters, tables, beds and shelves.
		local surfaces: { Vector3 } = {}
		if interior ~= "None" then
			surfaces = furnish(m, base, w, d, interior, if floors > 1 then 6.5 else 0, f == 0)
		end
		shuffle(surfaces)
		for i = 1, lootPerFloor do
			if i <= #surfaces then
				Kit.addSpot(surfaces[i], opts.Tier)
			else
				local x = rng:NextNumber(-w / 2 + 3, w / 2 - 9)
				local z = rng:NextNumber(-d / 2 + 3, d / 2 - 3)
				Kit.addSpot((base * CFrame.new(x, 1.5, z)).Position, opts.Tier)
			end
		end
	end

	local top = 1 + floors * h
	local roof = opts.Roof or (if w > 34 or d > 34 then "Flat" else "Gable")
	if roof == "Gable" then
		Kit.box(m, cframe * CFrame.new(0, top + 0.25, 0), Vector3.new(w - 2 * WALL, 0.5, d - 2 * WALL), C.Floor)
		Kit.gableRoof(m, cframe, w, d, top, math.min(d * 0.4, 10), roofColor, wallColor)
	elseif roof == "Flat" then
		Kit.box(m, cframe * CFrame.new(0, top + 0.5, 0), Vector3.new(w + 1, 1, d + 1), roofColor)
		-- A low wall around the edge.
		for _, s in { -1, 1 } do
			Kit.box(m, cframe * CFrame.new(0, top + 1.75, s * (d / 2)), Vector3.new(w + 1, 1.5, 1), C.Trim)
			Kit.box(m, cframe * CFrame.new(s * (w / 2), top + 1.75, 0), Vector3.new(1, 1.5, d - 1), C.Trim)
		end
		-- An air-con box on top.
		Kit.box(m, cframe * CFrame.new(rng:NextNumber(-w / 4, w / 4), top + 2.5, rng:NextNumber(-d / 4, d / 4)), Vector3.new(4, 3, 3), C.Metal, M.Metal)
	end

	-- Door step and a little awning over the door.
	Kit.box(m, cframe * CFrame.new(0, 0.3, -d / 2 - 1.5), Vector3.new(doorWidth + 2, 0.6, 3), C.Concrete, M.Concrete)
	Kit.box(m, cframe * CFrame.new(0, math.min(h - 1.5, 9) + 1.5, -d / 2 - 1.5), Vector3.new(doorWidth + 3, 0.5, 3), roofColor)
	return m
end

-- A small hut or shed: one room, one door, a sloped plank roof.
function Kit.shed(parent: Instance, cframe: CFrame, tier: string, foundation: number?): Model
	return Kit.building(parent, cframe, {
		Size = Vector3.new(rng:NextInteger(12, 16), 10, rng:NextInteger(11, 14)),
		Loot = 1,
		Tier = tier,
		Color = Kit.pick({ C.Wood, Color3.fromRGB(160, 120, 80), Color3.fromRGB(120, 90, 70) }),
		Windows = true,
		Foundation = foundation,
	})
end

---------------------------------------------------------------------------
-- Nature
---------------------------------------------------------------------------

local function leafColor(): Color3
	local base = Kit.pick(C.Leaves)
	local v = rng:NextNumber(-0.05, 0.05)
	return Color3.new(math.clamp(base.R + v, 0, 1), math.clamp(base.G + v, 0, 1), math.clamp(base.B + v, 0, 1))
end

-- A round leafy tree: tapered trunk, a couple of branches and a puffy cloud of leaves.
function Kit.oak(parent: Instance, position: Vector3, scale: number)
	local m = Kit.model("Oak", parent)
	local trunkH = 13 * scale
	local trunkD = 2.6 * scale
	local barkColor = Color3.fromRGB(110 + rng:NextInteger(-10, 10), 78, 52)
	local yaw = Kit.anyYaw()
	local base = CFrame.new(position) * yaw
	Kit.cylinder(m, base * CFrame.new(0, trunkH * 0.3, 0), trunkH * 0.6, trunkD * 1.25, barkColor, M.Wood)
	Kit.cylinder(m, base * CFrame.new(0, trunkH * 0.75, 0), trunkH * 0.6, trunkD, barkColor, M.Wood)
	-- Roots.
	for i = 0, 2 do
		local root = base * CFrame.Angles(0, i * math.pi * 2 / 3, 0) * CFrame.new(trunkD * 0.55, 0.6 * scale, 0) * CFrame.Angles(0, 0, math.rad(-25))
		Kit.box(m, root, Vector3.new(2.4 * scale, 1 * scale, 1 * scale), barkColor, M.Wood)
	end
	-- Branches.
	for i = 0, 1 do
		local branch = base
			* CFrame.new(0, trunkH * (0.7 + i * 0.12), 0)
			* CFrame.Angles(0, i * math.pi + rng:NextNumber(-0.4, 0.4), 0)
			* CFrame.Angles(0, 0, math.rad(40))
			* CFrame.new(0, 3 * scale, 0)
		Kit.box(m, branch, Vector3.new(0.9 * scale, 6 * scale, 0.9 * scale), barkColor, M.Wood)
	end
	-- Leaves: one big puff and several smaller ones around it.
	local top = position + Vector3.new(0, trunkH + 3 * scale, 0)
	Kit.ghost(Kit.ball(m, top, 15 * scale, leafColor(), M.Grass))
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local offset = Vector3.new(math.cos(a) * 6 * scale, rng:NextNumber(-2.5, 2.5) * scale, math.sin(a) * 6 * scale)
		Kit.ghost(Kit.ball(m, top + offset, rng:NextNumber(8, 11) * scale, leafColor(), M.Grass))
	end
	Kit.ghost(Kit.ball(m, top + Vector3.new(0, 5 * scale, 0), 9 * scale, leafColor(), M.Grass))
end

-- A pine tree: tall trunk and stacked, shrinking layers of needles.
function Kit.pine(parent: Instance, position: Vector3, scale: number)
	local m = Kit.model("Pine", parent)
	local trunkH = 22 * scale
	Kit.cylinder(m, CFrame.new(position + Vector3.new(0, trunkH / 2, 0)), trunkH, 2 * scale, Color3.fromRGB(105, 72, 50), M.Wood)
	local green = Color3.fromRGB(40 + rng:NextInteger(0, 20), 105 + rng:NextInteger(0, 25), 60 + rng:NextInteger(0, 15))
	local layers = 5
	local yaw = Kit.anyYaw()
	for i = 0, layers - 1 do
		local f = i / (layers - 1)
		local size = (13 - f * 9) * scale
		local y = position.Y + (5 + i * 4) * scale
		local layer = CFrame.new(position.X, y, position.Z) * yaw * CFrame.Angles(0, math.rad(i * 25), 0)
		-- Each layer is a wide, flat cylinder with a smaller one on top, so it looks like a cone.
		Kit.ghost(Kit.cylinder(m, layer, 2.2 * scale, size, green, M.Grass))
		Kit.ghost(Kit.cylinder(m, layer * CFrame.new(0, 1.6 * scale, 0), 1.4 * scale, size * 0.7, green, M.Grass))
	end
	Kit.ghost(Kit.ball(m, position + Vector3.new(0, (5 + layers * 4) * scale, 0), 2.5 * scale, green, M.Grass))
	-- The trunk near the ground still blocks bullets and players.
end

-- A thin white birch with small, light leaves.
function Kit.birch(parent: Instance, position: Vector3, scale: number)
	local m = Kit.model("Birch", parent)
	local trunkH = 18 * scale
	local lean = CFrame.Angles(rng:NextNumber(-0.06, 0.06), 0, rng:NextNumber(-0.06, 0.06))
	local base = CFrame.new(position) * lean
	Kit.cylinder(m, base * CFrame.new(0, trunkH / 2, 0), trunkH, 1.5 * scale, Color3.fromRGB(235, 232, 220), M.SmoothPlastic)
	for i = 1, 4 do
		-- Dark bark marks.
		Kit.ghost(Kit.cylinder(m, base * CFrame.new(0, trunkH * i / 5, 0), 0.4, 1.55 * scale, Color3.fromRGB(50, 50, 50)))
	end
	local leaf = Color3.fromRGB(135 + rng:NextInteger(-15, 15), 160, 80)
	local top = (base * CFrame.new(0, trunkH, 0)).Position
	for i = 1, 4 do
		local offset = Vector3.new(rng:NextNumber(-3, 3), rng:NextNumber(-4, 2), rng:NextNumber(-3, 3)) * scale
		Kit.ghost(Kit.ball(m, top + offset, rng:NextNumber(6, 9) * scale, leaf, M.Grass))
	end
end

-- Trees keep their distance from each other and from buildings.
local TREE_CELL = 8
local TREE_GAP = 11
local treeCells: { [number]: { Vector3 } } = {}

function Kit.canPlant(x: number, z: number): boolean
	if Kit.isBlocked(x, z) then
		return false
	end
	local cx, cz = math.floor(x / TREE_CELL), math.floor(z / TREE_CELL)
	for dx = -2, 2 do
		for dz = -2, 2 do
			local list = treeCells[cellKey(cx + dx, cz + dz)]
			if list then
				for _, p in list do
					local ox, oz = p.X - x, p.Z - z
					if ox * ox + oz * oz < TREE_GAP * TREE_GAP then
						return false
					end
				end
			end
		end
	end
	return true
end

-- A random tree. Returns false (and plants nothing) if the spot is too crowded.
function Kit.tree(parent: Instance, position: Vector3, kind: string?): boolean
	if not Kit.canPlant(position.X, position.Z) then
		return false
	end
	local key = cellKey(math.floor(position.X / TREE_CELL), math.floor(position.Z / TREE_CELL))
	local list = treeCells[key]
	if not list then
		list = {}
		treeCells[key] = list
	end
	table.insert(list, position)
	local k = kind or Kit.pick({ "Oak", "Oak", "Pine", "Birch" })
	if k == "Pine" then
		Kit.pine(parent, position, rng:NextNumber(0.9, 1.5))
	elseif k == "Birch" then
		Kit.birch(parent, position, rng:NextNumber(0.9, 1.3))
	else
		Kit.oak(parent, position, rng:NextNumber(0.85, 1.3))
	end
	return true
end

-- A bush: two or three puffs. Players can hide in it (it doesn't block).
function Kit.bush(parent: Instance, position: Vector3, scale: number?)
	local s = scale or rng:NextNumber(0.8, 1.4)
	local color = leafColor()
	for _ = 1, rng:NextInteger(2, 3) do
		local offset = Vector3.new(rng:NextNumber(-1.8, 1.8), rng:NextNumber(0.8, 1.8), rng:NextNumber(-1.8, 1.8)) * s
		local b = Kit.ball(parent, position + offset, rng:NextNumber(4.5, 6) * s, color, M.Grass)
		b.CanCollide = false
		b.CanTouch = false
	end
	-- Some bushes have berries or flowers.
	if rng:NextNumber() < 0.3 then
		local flower = Kit.pick({ Color3.fromRGB(180, 70, 70), Color3.fromRGB(210, 190, 90), Color3.fromRGB(225, 225, 230) })
		for _ = 1, 4 do
			Kit.ghost(Kit.ball(parent, position + Vector3.new(rng:NextNumber(-2.5, 2.5), rng:NextNumber(2.2, 3.4), rng:NextNumber(-2.5, 2.5)) * s, 0.8, flower))
		end
	end
end

-- A boulder made of a few overlapping tilted blocks.
function Kit.rock(parent: Instance, position: Vector3, size: number)
	local m = Kit.model("Rock", parent)
	local shade = rng:NextInteger(-12, 12)
	local color = Color3.fromRGB(C.Rock.R * 255 + shade, C.Rock.G * 255 + shade, C.Rock.B * 255 + shade)
	for i = 1, rng:NextInteger(2, 3) do
		local s = size * (if i == 1 then 1 else rng:NextNumber(0.45, 0.7))
		local offset = if i == 1 then Vector3.zero else Vector3.new(rng:NextNumber(-0.6, 0.6) * size, 0, rng:NextNumber(-0.6, 0.6) * size)
		local cf = CFrame.new(position + offset + Vector3.new(0, s * 0.3, 0))
			* CFrame.Angles(rng:NextNumber(-0.35, 0.35), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.35, 0.35))
		Kit.box(m, cf, Vector3.new(s * rng:NextNumber(0.9, 1.4), s * rng:NextNumber(0.7, 1), s * rng:NextNumber(0.9, 1.4)), color, M.Slate)
	end
	-- Moss on top of some rocks.
	if rng:NextNumber() < 0.35 then
		Kit.ghost(Kit.box(m, CFrame.new(position + Vector3.new(0, size * 0.75, 0)) * Kit.anyYaw(), Vector3.new(size * 0.7, 0.4, size * 0.6), Kit.pick(C.Leaves), M.Grass))
	end
end

-- A fallen log, good low cover.
function Kit.fallenLog(parent: Instance, cframe: CFrame, length: number)
	local bark = Color3.fromRGB(105, 75, 52)
	Kit.log(parent, cframe * CFrame.new(0, 1.4, 0), length, 2.8, bark, M.Wood)
	Kit.ghost(Kit.ball(parent, (cframe * CFrame.new(length * 0.3, 2.8, 0)).Position, 2.2, Kit.pick(C.Leaves), M.Grass))
end

---------------------------------------------------------------------------
-- Props
---------------------------------------------------------------------------

function Kit.crate(parent: Instance, cframe: CFrame, size: number?)
	local s = size or 5
	Kit.box(parent, cframe * CFrame.new(0, s / 2, 0), Vector3.new(s, s, s), Color3.fromRGB(150, 115, 78), M.WoodPlanks)
	-- Darker edges.
	for _, y in { 0.25, s - 0.25 } do
		Kit.ghost(Kit.box(parent, cframe * CFrame.new(0, y, 0), Vector3.new(s + 0.2, 0.5, s + 0.2), C.DarkWood, M.Wood))
	end
end

function Kit.barrel(parent: Instance, cframe: CFrame, color: Color3?)
	local c = color or Kit.pick({ Color3.fromRGB(150, 60, 50), Color3.fromRGB(60, 90, 130), Color3.fromRGB(170, 140, 60) })
	Kit.cylinder(parent, cframe * CFrame.new(0, 2, 0), 4, 3, c, M.Metal)
	Kit.ghost(Kit.cylinder(parent, cframe * CFrame.new(0, 1.2, 0), 0.3, 3.15, Color3.fromRGB(70, 70, 70), M.Metal))
	Kit.ghost(Kit.cylinder(parent, cframe * CFrame.new(0, 2.8, 0), 0.3, 3.15, Color3.fromRGB(70, 70, 70), M.Metal))
end

function Kit.hayBale(parent: Instance, cframe: CFrame)
	Kit.log(parent, cframe * CFrame.new(0, 2.5, 0), 5, 5, Color3.fromRGB(196, 172, 104), M.Fabric)
end

-- A detailed car, good cover. Front faces -Z. cframe is on the ground under its middle.
-- rusty = true for abandoned cars out in the wilds.
function Kit.car(parent: Instance, cframe: CFrame, color: Color3?, rusty: boolean?)
	local m = Kit.model("Car", parent)
	local paint = color or Kit.pick({
		Color3.fromRGB(150, 40, 38),
		Color3.fromRGB(40, 62, 96),
		Color3.fromRGB(200, 200, 196),
		Color3.fromRGB(34, 36, 40),
		Color3.fromRGB(90, 100, 84),
		Color3.fromRGB(170, 150, 110),
		Color3.fromRGB(110, 116, 124),
	})
	local bodyMat = if rusty then M.CorrodedMetal else M.Metal
	local chrome = Color3.fromRGB(175, 178, 182)
	local dark = Color3.fromRGB(28, 28, 30)
	local glassColor = Color3.fromRGB(120, 150, 165)
	local WHEEL_R = 1.35

	-- Lower body, hood and boot, cabin.
	Kit.box(m, cframe * CFrame.new(0, 2.15, 0), Vector3.new(7, 1.9, 15), paint, bodyMat)
	Kit.wedge(m, cframe * CFrame.new(0, 3.45, -5.2) * CFrame.Angles(0, math.pi, 0), Vector3.new(6.9, 0.7, 4.6), paint, bodyMat)
	Kit.box(m, cframe * CFrame.new(0, 3.35, 5.6), Vector3.new(6.9, 0.5, 3.6), paint, bodyMat)
	Kit.box(m, cframe * CFrame.new(0, 4.7, 0.9), Vector3.new(6.3, 2.2, 6.6), paint, bodyMat)
	Kit.box(m, cframe * CFrame.new(0, 5.85, 0.9), Vector3.new(6.1, 0.2, 6.2), paint:Lerp(Color3.new(0, 0, 0), 0.15), bodyMat) -- roof
	-- Windows: windscreen, rear and sides (glass sits just proud of the cabin).
	local ws = Kit.box(m, cframe * CFrame.new(0, 4.75, -2.5) * CFrame.Angles(math.rad(-30), 0, 0), Vector3.new(5.9, 2.3, 0.2), glassColor, M.Glass)
	ws.Transparency = 0.35
	local rear = Kit.box(m, cframe * CFrame.new(0, 4.75, 4.3) * CFrame.Angles(math.rad(25), 0, 0), Vector3.new(5.9, 2.1, 0.2), glassColor, M.Glass)
	rear.Transparency = 0.35
	for _, x in { -3.18, 3.18 } do
		for _, z in { -0.6, 2.6 } do
			Kit.ghost(Kit.box(m, cframe * CFrame.new(x, 4.85, z), Vector3.new(0.1, 1.5, 2.6), glassColor, M.Glass)).Transparency = 0.3
		end
		-- Door lines and handles.
		Kit.ghost(Kit.box(m, cframe * CFrame.new(x * 1.104, 2.6, 1), Vector3.new(0.06, 1.6, 0.08), dark))
		Kit.ghost(Kit.box(m, cframe * CFrame.new(x * 1.104, 2.6, -2.2), Vector3.new(0.06, 1.6, 0.08), dark))
		Kit.ghost(Kit.box(m, cframe * CFrame.new(x * 1.11, 2.9, -1.3), Vector3.new(0.12, 0.16, 0.6), chrome, M.Metal))
		-- Mirror.
		Kit.ghost(Kit.box(m, cframe * CFrame.new(x * 1.16, 4.1, -2.2), Vector3.new(0.5, 0.45, 0.3), paint, bodyMat))
	end
	-- Bumpers, grille, plates and lights.
	Kit.box(m, cframe * CFrame.new(0, 1.45, -7.65), Vector3.new(7.2, 0.8, 0.5), chrome, M.Metal)
	Kit.box(m, cframe * CFrame.new(0, 1.45, 7.65), Vector3.new(7.2, 0.8, 0.5), chrome, M.Metal)
	Kit.ghost(Kit.box(m, cframe * CFrame.new(0, 2.5, -7.56), Vector3.new(3.2, 0.9, 0.1), dark, M.DiamondPlate))
	Kit.ghost(Kit.box(m, cframe * CFrame.new(0, 1.45, 7.95), Vector3.new(1.8, 0.5, 0.06), Color3.fromRGB(225, 220, 200)))
	for _, x in { -2.6, 2.6 } do
		Kit.ghost(Kit.box(m, cframe * CFrame.new(x, 2.6, -7.56), Vector3.new(1.3, 0.6, 0.1), Color3.fromRGB(235, 232, 210), M.Glass))
		Kit.ghost(Kit.box(m, cframe * CFrame.new(x, 2.6, 7.56), Vector3.new(1.3, 0.5, 0.1), Color3.fromRGB(150, 30, 30), M.Glass))
	end
	-- Wheels: tyre, rim and hub, sitting on the ground, with dark arches behind them.
	for _, x in { -3.3, 3.3 } do
		for _, z in { -4.8, 4.8 } do
			local wheel = cframe * CFrame.new(x, WHEEL_R, z)
			Kit.log(m, wheel, 1.2, WHEEL_R * 2, dark, M.Rubber)
			Kit.ghost(Kit.log(m, wheel * CFrame.new(math.sign(x) * 0.08, 0, 0), 1.1, WHEEL_R * 1.15, chrome, M.Metal))
			Kit.ghost(Kit.log(m, wheel * CFrame.new(math.sign(x) * 0.14, 0, 0), 1.1, 0.5, Color3.fromRGB(90, 90, 95), M.Metal))
		end
	end
	return m
end

-- Ground height under a car's four wheels, so it never sinks into a slope.
function Kit.carHeight(heightAt: (number, number) -> number, cframe: CFrame): number
	local best = -math.huge
	for _, corner in { Vector3.new(-3.3, 0, -4.8), Vector3.new(3.3, 0, -4.8), Vector3.new(-3.3, 0, 4.8), Vector3.new(3.3, 0, 4.8) } do
		local p = cframe:PointToWorldSpace(corner)
		best = math.max(best, heightAt(p.X, p.Z))
	end
	return best
end

-- A tall street lamp.
function Kit.lamp(parent: Instance, cframe: CFrame)
	Kit.cylinder(parent, cframe * CFrame.new(0, 7, 0), 14, 0.6, Color3.fromRGB(50, 55, 60), M.Metal)
	Kit.ghost(Kit.box(parent, cframe * CFrame.new(0, 14, -1.2), Vector3.new(0.5, 0.5, 2.8), Color3.fromRGB(50, 55, 60), M.Metal))
	Kit.ghost(Kit.box(parent, cframe * CFrame.new(0, 13.6, -2.4), Vector3.new(1.4, 0.5, 1.4), Color3.fromRGB(255, 240, 190), M.Neon))
end

-- A wooden fence from a to b (on the ground at those points).
function Kit.fence(parent: Instance, a: Vector3, b: Vector3, color: Color3?)
	local c = color or Color3.fromRGB(190, 160, 120)
	local dir = b - a
	local len = dir.Magnitude
	if len < 1 then
		return
	end
	local cf = CFrame.lookAt(a, b)
	for i = 0, math.floor(len / 6) do
		Kit.box(parent, cf * CFrame.new(0, 2, -i * 6), Vector3.new(0.6, 4, 0.6), c, M.Wood)
	end
	for _, y in { 1.4, 3.1 } do
		Kit.box(parent, cf * CFrame.new(0, y, -len / 2), Vector3.new(0.3, 0.6, len), c, M.Wood)
	end
end

function Kit.bench(parent: Instance, cframe: CFrame)
	Kit.box(parent, cframe * CFrame.new(0, 1.6, 0), Vector3.new(6, 0.4, 2), C.Wood, M.WoodPlanks)
	Kit.box(parent, cframe * CFrame.new(0, 2.8, 0.9), Vector3.new(6, 1.6, 0.3), C.Wood, M.WoodPlanks)
	for _, x in { -2.5, 2.5 } do
		Kit.box(parent, cframe * CFrame.new(x, 0.7, 0), Vector3.new(0.4, 1.4, 1.8), Color3.fromRGB(50, 50, 55), M.Metal)
	end
end

-- An open-ended shipping container (lootable inside). Opening faces -Z.
function Kit.container(parent: Instance, cframe: CFrame, tier: string, color: Color3?)
	local c = Kit.model("Container", parent)
	local col = color or Color3.fromHSV(rng:NextNumber(), 0.4, 0.55)
	Kit.box(c, cframe * CFrame.new(0, 0.25, 0), Vector3.new(10, 0.5, 24), col, M.Metal)
	Kit.box(c, cframe * CFrame.new(0, 10.25, 0), Vector3.new(10, 0.5, 24), col, M.Metal)
	Kit.box(c, cframe * CFrame.new(-4.75, 5.25, 0), Vector3.new(0.5, 9.5, 23.9), col, M.CorrodedMetal)
	Kit.box(c, cframe * CFrame.new(4.75, 5.25, 0), Vector3.new(0.5, 9.5, 23.9), col, M.CorrodedMetal)
	Kit.box(c, cframe * CFrame.new(0, 5.25, 11.75), Vector3.new(9, 9.5, 0.5), col, M.Metal)
	-- Open door swung to one side.
	Kit.box(c, cframe * CFrame.new(-7.5, 5.25, -12) * CFrame.Angles(0, math.rad(-80), 0) * CFrame.new(0, 0, -2.5), Vector3.new(0.4, 9.8, 5), col, M.Metal)
	Kit.addSpot((cframe * CFrame.new(0, 1.5, 4)).Position, tier)
	return c
end

-- A small tower you can climb (ladder on the -Z side), with a lookout platform.
function Kit.watchtower(parent: Instance, cframe: CFrame, height: number, tier: string)
	local m = Kit.model("Watchtower", parent)
	for _, x in { -4, 4 } do
		for _, z in { -4, 4 } do
			Kit.box(m, cframe * CFrame.new(x, height / 2, z), Vector3.new(1, height, 1), C.DarkWood, M.Wood)
		end
	end
	Kit.box(m, cframe * CFrame.new(0, height + 0.5, 0), Vector3.new(11, 1, 11), C.Wood, M.WoodPlanks)
	-- Railings on three sides; the ladder side stays open so you can step on.
	Kit.box(m, cframe * CFrame.new(0, height + 2.5, 5.25), Vector3.new(11, 3, 0.5), C.Wood, M.WoodPlanks)
	for _, s in { -1, 1 } do
		Kit.box(m, cframe * CFrame.new(s * 5.25, height + 2.5, 0), Vector3.new(0.5, 3, 11), C.Wood, M.WoodPlanks)
	end
	Kit.box(m, cframe * CFrame.new(0, height + 8, 0), Vector3.new(12, 0.6, 12), Color3.fromRGB(120, 60, 50), M.WoodPlanks)
	for _, x in { -5, 5 } do
		for _, z in { -5, 5 } do
			Kit.box(m, cframe * CFrame.new(x, height + 5, z), Vector3.new(0.5, 6, 0.5), C.DarkWood, M.Wood)
		end
	end
	local ladder = Instance.new("TrussPart")
	ladder.Anchored = true
	ladder.Size = Vector3.new(2, height + 4, 2)
	ladder.CFrame = cframe * CFrame.new(0, (height + 4) / 2, -6.5)
	ladder.Color = C.DarkWood
	ladder.Parent = m
	Kit.addSpot((cframe * CFrame.new(2, height + 1.5, 2)).Position, tier)
	return m
end

return Kit
