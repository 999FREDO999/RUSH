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
-- Unseeded: for things that should change every game (locked houses, gun lockers).
Kit.freshRng = Random.new()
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
-- Inside spaces of buildings, cleared of terrain after the map is built.
Kit.interiors = {} :: { Footprint }
local CELL = 32
local blockedCells: { [number]: boolean } = {}

local function cellKey(cx: number, cz: number): number
	return (cx + 1000) * 4000 + (cz + 1000)
end

function Kit.addFootprint(cframe: CFrame, size: Vector3)
	table.insert(Kit.footprints, { CFrame = cframe, Size = size })
	-- Mark every grid cell the (rotated) footprint touches, with a margin so tree crowns
	-- don't poke into walls. Long thin things (car parks) only block what they cover.
	local margin = 14
	local hx, hz = size.X / 2 + margin, size.Z / 2 + margin
	local reach = CELL * 0.71 -- half a cell's diagonal
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, corner in { Vector3.new(-hx, 0, -hz), Vector3.new(hx, 0, -hz), Vector3.new(-hx, 0, hz), Vector3.new(hx, 0, hz) } do
		local p = cframe:PointToWorldSpace(corner)
		minX, maxX = math.min(minX, p.X), math.max(maxX, p.X)
		minZ, maxZ = math.min(minZ, p.Z), math.max(maxZ, p.Z)
	end
	for cx = math.floor(minX / CELL), math.floor(maxX / CELL) do
		for cz = math.floor(minZ / CELL), math.floor(maxZ / CELL) do
			local centre = Vector3.new((cx + 0.5) * CELL, cframe.Position.Y, (cz + 0.5) * CELL)
			local l = cframe:PointToObjectSpace(centre)
			if math.abs(l.X) <= hx + reach and math.abs(l.Z) <= hz + reach then
				blockedCells[cellKey(cx, cz)] = true
			end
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
function Kit.wall(parent: Instance, cframe: CFrame, length: number, height: number, thickness: number, color: Color3, openings: { Opening }, material: Enum.Material?, barred: boolean?)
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
			-- Slightly smaller than the hole and nudged off the centre line, so no face of the
			-- pane lines up exactly with the frame or wall (that made it flicker).
			Kit.glass(parent, cframe * CFrame.new(o.X, mid, -0.07), Vector3.new(o.Width - 0.5, tall - 0.12, 0.14))
			if barred then
				-- Iron bars on the outside: you can shoot through, but not climb in.
				for bx = -o.Width / 2 + 0.7, o.Width / 2 - 0.6, 0.9 do
					local bar = Kit.box(parent, cframe * CFrame.new(o.X + bx, mid, -thickness / 2 - 0.25), Vector3.new(0.18, tall, 0.18), C.Metal, M.Metal)
					bar.CanQuery = false
				end
			end
		end
		cursor = right
	end
	piece(cursor, length / 2, 0, height)
end

-- A hinged front door that opens with E (see server/Doors.luau). hinge is the bottom of
-- the hinge edge, in the middle of the wall; the door runs along hinge +X and swings to +Z.
function Kit.door(parent: Instance, hinge: CFrame, width: number, height: number): Part
	local closed = hinge * CFrame.new(width / 2, height / 2, 0)
	-- Swing about the inside corner of the doorway (not the middle of the wall), and stop at
	-- 90 degrees, so the open door lies flat beside the wall instead of cutting into it.
	local pivot = hinge * CFrame.new(0, 0, 0.5)
	local open = pivot * CFrame.Angles(0, math.rad(-90), 0) * pivot:Inverse() * closed * CFrame.new(0, 0, 0.05)
	local door = Kit.box(parent, closed, Vector3.new(width - 0.15, height - 0.1, 0.4), C.DarkWood, M.Wood)
	door.Name = "Door"
	door:SetAttribute("ClosedCFrame", closed)
	door:SetAttribute("OpenCFrame", open)
	door:SetAttribute("Open", false)
	-- Panels and a handle on both sides (welded, so they swing with the door).
	local function stuck(offset: CFrame, size: Vector3, color: Color3, material: Enum.Material)
		local p = Kit.ghost(Kit.box(parent, closed * offset, size, color, material))
		p.Anchored = false
		p.Massless = true
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = door
		weld.Part1 = p
		weld.Parent = p
		p.Parent = door
	end
	for _, side in { -1, 1 } do
		for _, y in { -height * 0.22, height * 0.22 } do
			stuck(CFrame.new(0, y, side * 0.22), Vector3.new(width * 0.62, height * 0.32, 0.08), C.DarkWood:Lerp(Color3.new(0, 0, 0), 0.15), M.Wood)
		end
		stuck(CFrame.new(width / 2 - 0.7, -height / 2 + 4, side * 0.3), Vector3.new(0.5, 0.25, 0.25), Color3.fromRGB(150, 130, 80), M.Metal)
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DoorPrompt"
	prompt.ActionText = "Open"
	prompt.ObjectText = "Door"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = door
	return door
end

-- Makes a door locked: a padlock on the outside, and the prompt becomes "Pick lock".
function Kit.lockDoor(door: Part)
	door:SetAttribute("Locked", true)
	local width, height = door.Size.X, door.Size.Y
	local lock = Kit.box(door, door.CFrame * CFrame.new(width / 2 - 0.7, -height / 2 + 4, -0.55), Vector3.new(0.7, 0.8, 0.3), Color3.fromRGB(150, 150, 155), M.Metal)
	Kit.ghost(lock)
	lock.Name = "Padlock"
	lock.Anchored = false
	lock.Massless = true
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = door
	weld.Part1 = lock
	weld.Parent = lock
	local prompt = door:FindFirstChild("DoorPrompt") :: ProximityPrompt?
	if prompt then
		prompt.ActionText = "Pick lock"
		prompt.ObjectText = "Locked door"
		prompt.HoldDuration = 3
	end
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
	Locked: boolean?, -- locked front door (needs a lockpick), barred windows, better loot. Default: 1 in 8 homes.
}

-- Share of ordinary homes that are locked (need a lockpick, have much better loot).
Kit.LockedChance = 0.125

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

	-- Every piece takes a rectangle of floor (x0, z0, x1, z1 in this floor's space). A piece
	-- is only placed if its rectangle is free, so nothing overlaps, blocks the door's swing
	-- or the stairs, and bigger rooms simply get more furniture.
	type Rect = { number }
	local taken: { Rect } = {}
	local function free(r: Rect): boolean
		if r[1] < x0 - 0.01 or r[3] > x1 + 0.01 or r[2] < z0 - 0.01 or r[4] > z1 + 0.01 then
			return false
		end
		for _, t in taken do
			if r[1] < t[3] and r[3] > t[1] and r[2] < t[4] and r[4] > t[2] then
				return false
			end
		end
		return true
	end
	local function take(r: Rect): boolean
		if free(r) then
			table.insert(taken, r)
			return true
		end
		return false
	end
	if ground then
		-- The front door swings in here, and you need room to walk in.
		table.insert(taken, { -4.5, z0 - 1, 4.5, z0 + 7.5 })
	end

	if ground then
		-- Kitchen along the back wall: counter, then the fridge.
		local backLen = math.min(innerW - 4, 14)
		local backX = x0 + backLen / 2 + 0.5
		if take({ backX - backLen / 2, z1 - 3, backX + backLen / 2, z1 }) then
			add(counter(parent, base * CFrame.new(backX, 0, z1 - 1.4), backLen))
			if take({ backX + backLen / 2 + 0.3, z1 - 3, backX + backLen / 2 + 3.7, z1 }) then
				fridge(parent, base * CFrame.new(backX + backLen / 2 + 2, 0, z1 - 1.5))
			end
		end
		-- Living area against the left wall (sofa facing a TV); a bookshelf if it won't fit.
		local placedSofa = false
		for _, f in { 0.55, 0.4, 0.7, 0.3 } do
			local zc = z0 + innerD * f
			if take({ x0, zc - 3.7, x0 + 10.6, zc + 3.7 }) then
				add(sofaAndTv(parent, base * CFrame.new(x0 + 1.6, 0, zc) * CFrame.Angles(0, math.rad(-90), 0)))
				placedSofa = true
				break
			end
		end
		if not placedSofa then
			for _, f in { 0.5, 0.3, 0.7 } do
				local zc = z0 + innerD * f
				if take({ x0, zc - 3.1, x0 + 1.8, zc + 3.1 }) then
					add(bookshelf(parent, base * CFrame.new(x0 + 0.9, 0, zc) * CFrame.Angles(0, math.rad(-90), 0)))
					break
				end
			end
		end
		-- A dining table wherever there's a clear 8 x 9 space.
		local cx = (x0 + x1) / 2
		local cz = (z0 + z1) / 2
		for _, offset in { Vector2.new(2, 1), Vector2.new(4, 2), Vector2.new(0, 3), Vector2.new(5, -2), Vector2.new(-2, 4) } do
			local x, z = cx + offset.X, cz + offset.Y
			if take({ x - 3.6, z - 4.4, x + 3.6, z + 4.4 }) then
				add(diningTable(parent, base * CFrame.new(x, 0, z)))
				break
			end
		end
	else
		-- Upstairs: beds along the back wall, a bookshelf and a desk.
		local bx = x0 + 3
		while bx + 2.4 <= x1 do
			if take({ bx - 2.5, z1 - 8.2, bx + 2.5, z1 }) then
				add(bed(parent, base * CFrame.new(bx, 0, z1 - 4.2)))
			end
			bx += 8
			if #taken >= 3 then
				break
			end
		end
		if take({ x0, z0 + 2.9, x0 + 1.8, z0 + 9.1 }) then
			add(bookshelf(parent, base * CFrame.new(x0 + 0.9, 0, z0 + 6) * CFrame.Angles(0, math.rad(-90), 0)))
		end
		local dx = (x0 + x1) / 2
		if take({ dx - 2.6, z0, dx + 2.6, z0 + 3.8 }) then
			add(desk(parent, base * CFrame.new(dx, 0, z0 + 2.4) * CFrame.Angles(0, math.pi, 0)))
		end
	end
	return spots
end

-- A building you can walk into: door on the front (-Z) side, windows, optional upstairs.
-- cframe is the center of the ground floor.
-- Ground rectangles of every building so far, and the space in front of every doorway.
-- Used so no front door ends up facing straight into another building's wall.
export type Rect = { CFrame: CFrame, Size: Vector2 }
Kit.buildingRects = {} :: { Rect }
Kit.doorZones = {} :: { Rect }

-- Do two rotated rectangles on the ground overlap? (Separating-axis test in X/Z.)
local function rectsOverlap(a: Rect, b: Rect): boolean
	local function axes(r: Rect): { Vector3 }
		local right = Vector3.new(r.CFrame.RightVector.X, 0, r.CFrame.RightVector.Z).Unit
		local look = Vector3.new(r.CFrame.LookVector.X, 0, r.CFrame.LookVector.Z).Unit
		return { right, look }
	end
	local function project(r: Rect, axis: Vector3): (number, number)
		local c = Vector3.new(r.CFrame.Position.X, 0, r.CFrame.Position.Z):Dot(axis)
		local ax = axes(r)
		local extent = math.abs(ax[1]:Dot(axis)) * r.Size.X / 2 + math.abs(ax[2]:Dot(axis)) * r.Size.Y / 2
		return c - extent, c + extent
	end
	for _, r in { a, b } do
		for _, axis in axes(r) do
			local a0, a1 = project(a, axis)
			local b0, b1 = project(b, axis)
			if a1 <= b0 or b1 <= a0 then
				return false
			end
		end
	end
	return true
end

Kit.rectsOverlap = rectsOverlap

local function doorZone(cframe: CFrame, d: number, doorWidth: number): Rect
	return { CFrame = cframe * CFrame.new(0, 0, -d / 2 - 3), Size = Vector2.new(doorWidth + 2, 6) }
end

-- Does this ground rectangle overlap any building already placed (built-in, house model,
-- shop, or FREDO's own MyBuilds)? Flat footprints (car parks, yards) don't count.
function Kit.clashesBuilding(rect: Rect, ignore: number?): boolean
	for i, r in Kit.buildingRects do
		if i ~= ignore and rectsOverlap(rect, r) then
			return true
		end
	end
	for _, f in Kit.footprints do
		if f.Size.Y > 1 and rectsOverlap(rect, { CFrame = f.CFrame, Size = Vector2.new(f.Size.X, f.Size.Z) }) then
			return true
		end
	end
	return false
end

-- After the map is built: any car (or other parked thing) that ended up inside a building is
-- taken away (FREDO: cars inside buildings). Uses each building's real box.
function Kit.clearClashes(root: Instance): number
	local boxes: { Rect } = {}
	for _, d in root:GetDescendants() do
		if d:IsA("Model") and (d.Name == "Building" or d.Name == "CustomHouse") then
			local cf, size = d:GetBoundingBox()
			if size.Y > 4 then
				table.insert(boxes, { CFrame = cf, Size = Vector2.new(size.X - 1, size.Z - 1) })
			end
		end
	end
	for _, f in Kit.footprints do
		if f.Size.Y > 1 then
			table.insert(boxes, { CFrame = f.CFrame, Size = Vector2.new(f.Size.X - 1, f.Size.Z - 1) })
		end
	end
	local removed = 0
	for _, d in root:GetDescendants() do
		if d:IsA("Model") and d.Parent and (d.Name == "Car" or d.Name == "Wreck" or d.Name == "Lorry" or d.Name == "Van") then
			local cf, size = d:GetBoundingBox()
			local rect: Rect = { CFrame = cf, Size = Vector2.new(size.X * 0.9, size.Z * 0.9) }
			for _, b in boxes do
				if rectsOverlap(rect, b) then
					d:Destroy()
					removed += 1
					break
				end
			end
		end
	end
	return removed
end

local function zoneBlocked(zone: Rect): boolean
	for _, r in Kit.buildingRects do
		if rectsOverlap(zone, r) then
			return true
		end
	end
	return false
end

-- Streets, squares and yards of the newer towns (Streets.luau): homes never grow onto them.
Kit.clearZones = {} :: { Rect }
local function onClearZone(rect: Rect): boolean
	for _, r in Kit.clearZones do
		if rectsOverlap(rect, r) then
			return true
		end
	end
	return false
end

-- Your own houses (FREDO): free house models in ServerStorage > HouseModels replace the
-- built-in homes (a random one on each home plot). Each is turned so its long side matches
-- the plot, sized to fill it, and set on the ground. Loot appears on its floors, glass
-- windows break like ours, door parts can be walked through, and scripts are removed.
type BuildingTemplate = { Model: Model, Offset: CFrame, Size: Vector3, DoorDir: Vector3?, Natural: number }
local houseTemplates: { BuildingTemplate } = {}
-- Shop / high-street buildings (ServerStorage > ShopModels): used for the shop plots.
local shopTemplates: { BuildingTemplate } = {}

-- How tall a front door should end up (studs), the same as the built-in homes' doors. Each
-- house model is scaled so its doors are this tall, so houses come out at a size that fits
-- the players, however big or small the model was built.
Kit.HouseDoorHeight = 9
-- With no door part to measure, the ground-floor walls are made this tall (one storey,
-- like the built-in homes), or failing that the house is made at least HouseMinHeight tall.
Kit.HouseStorey = 13
Kit.HouseMinHeight = 26

local function isDoorName(name: string): boolean
	local n = string.lower(name)
	if not string.find(n, "door", 1, true) then
		return false
	end
	for _, skip in { "frame", "knob", "handle", "bell", "mat", "hinge", "stop", "garage", "trim", "lock" } do
		if string.find(n, skip, 1, true) then
			return false
		end
	end
	return true
end

-- Height of a part from bottom to top in the world.
local function worldHeight(p: BasePart): number
	local cf, sz = p.CFrame, p.Size
	return math.abs(cf.RightVector.Y) * sz.X + math.abs(cf.UpVector.Y) * sz.Y + math.abs(cf.LookVector.Y) * sz.Z
end

local function loadBuildingTemplates(list: { BuildingTemplate }, folder: Instance?): number
	table.clear(list)
	local houseTemplates = list
	for _, child in Kit.collectModels(folder) do
		do
			local copy = child:Clone()
			Kit.cleanTemplate(copy)
			local doors: { BasePart } = {}
			for _, d in copy:GetDescendants() do
				if d:IsA("LuaSourceContainer") then
					d:Destroy()
				elseif d:IsA("BasePart") then
					d.Anchored = true
					local name = string.lower(d.Name)
					if d.Material == Enum.Material.Glass or string.find(name, "window", 1, true) or string.find(name, "glass", 1, true) then
						if d.Transparency > 0.05 or d.Material == Enum.Material.Glass then
							d:SetAttribute("Breakable", "Glass")
							d.CastShadow = false
						end
					elseif string.find(name, "door", 1, true) and not string.find(name, "frame", 1, true) then
						d.CanCollide = false -- never locked out of a house
					end
				end
			end
			local box, size = copy:GetBoundingBox()
			-- Doors: a part (or a model's parts) named like a door, not its frame or handle.
			for _, d in copy:GetDescendants() do
				if d:IsA("BasePart") and (isDoorName(d.Name) or (d.Parent and d.Parent:IsA("Model") and d.Parent ~= copy and isDoorName(d.Parent.Name))) then
					table.insert(doors, d)
				end
			end
			local doorHeight = 0
			local doorSum, doorCount = Vector3.zero, 0
			local floorY = box.Position.Y - size.Y / 2
			for _, d in doors do
				local h = worldHeight(d)
				local bottom = d.Position.Y - h / 2
				-- Only doors on the ground floor and of a sensible size count.
				if h > size.Y * 0.04 and h < size.Y * 0.7 and bottom < floorY + size.Y * 0.25 then
					doorHeight = math.max(doorHeight, h)
					doorSum += d.Position
					doorCount += 1
				end
			end
			-- A door "part" made of several pieces stacks up: measure the door model instead.
			for _, d in copy:GetDescendants() do
				if d:IsA("Model") and isDoorName(d.Name) then
					local _, ds = d:GetBoundingBox()
					if ds.Y > size.Y * 0.04 and ds.Y < size.Y * 0.7 then
						doorHeight = math.max(doorHeight, ds.Y)
					end
				end
			end
			-- No door to measure (most free houses just call every part "Part"): measure the
			-- walls standing on the ground instead. Their usual height is one storey, which
			-- should come out as tall as ours (Kit.HouseStorey).
			local wallHeight = 0
			if doorHeight <= 0 then
				local heights: { number } = {}
				for _, d in copy:GetDescendants() do
					if d:IsA("BasePart") and math.abs(d.CFrame.UpVector.Y) > 0.95 then
						local h = worldHeight(d)
						local thin = math.min(d.Size.X, d.Size.Y, d.Size.Z)
						if thin < 2 and h > 4 and h < size.Y * 0.95 and d.Position.Y - h / 2 < floorY + 3 then
							table.insert(heights, h)
						end
					end
				end
				if #heights >= 4 then
					table.sort(heights)
					wallHeight = heights[math.max(1, math.ceil(#heights * 0.75))]
				end
			end
			local natural = if doorHeight > 0 then Kit.HouseDoorHeight / doorHeight
				elseif wallHeight > 0 then Kit.HouseStorey / wallHeight
				else math.max(Kit.HouseMinHeight / math.max(size.Y, 1), 1)
			local doorDir: Vector3? = nil
			if doorCount > 0 then
				local v = doorSum / doorCount - box.Position
				v = Vector3.new(v.X, 0, v.Z)
				if v.Magnitude > 0.5 then
					doorDir = v.Unit
				end
			end
			local bottom = CFrame.new(box.Position - Vector3.new(0, size.Y / 2, 0))
			table.insert(houseTemplates, {
				Model = copy,
				Offset = bottom:ToObjectSpace(copy:GetPivot()),
				Size = size,
				DoorDir = doorDir,
				Natural = math.clamp(natural, 0.3, 8),
			})
			print(string.format("[RUSH] House model '%s': %s, made %.1fx bigger (%.0f studs tall)", child.Name,
				if doorHeight > 0 then string.format("door %.1f studs", doorHeight) elseif wallHeight > 0 then string.format("walls %.1f studs", wallHeight) else "no door or walls found", math.clamp(natural, 0.3, 8), size.Y * math.clamp(natural, 0.3, 8)))
		end
	end
	return #houseTemplates
end

function Kit.loadHouseTemplates(folder: Instance?): number
	return loadBuildingTemplates(houseTemplates, folder)
end

function Kit.loadShopTemplates(folder: Instance?): number
	return loadBuildingTemplates(shopTemplates, folder)
end

-- Loot spots on a custom house's floors: flat, walkable parts inside it (not the roof).
local function customHouseLoot(m: Model, count: number, tier: string?)
	local box, size = m:GetBoundingBox()
	local top = box.Position.Y + size.Y / 2
	local floors: { BasePart } = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.CanCollide and d.Transparency < 0.5 then
			local up = math.abs(d.CFrame.UpVector.Y)
			if up > 0.98 and d.Size.Y <= 2.5 and d.Size.X >= 5 and d.Size.Z >= 5 and (d.Position.Y + d.Size.Y / 2) < top - 4 then
				table.insert(floors, d)
			end
		end
	end
	if #floors == 0 then
		return
	end
	for i = 1, count do
		local floor = floors[(i - 1) % #floors + 1]
		local local0 = Vector3.new(rng:NextNumber(-0.35, 0.35) * floor.Size.X, floor.Size.Y / 2 + 0.6, rng:NextNumber(-0.35, 0.35) * floor.Size.Z)
		Kit.addSpot(floor.CFrame:PointToWorldSpace(local0), tier or "medium")
	end
end

-- Loot on the floors of one of FREDO's own builds (MyBuilds), same rule as his house models.
Kit.lootOnFloors = customHouseLoot

local function placeCustomHouse(m: Model, cframe: CFrame, w: number, d: number, opts: BuildingOptions, templates: { BuildingTemplate }?): Model
	local list = templates or houseTemplates
	local template = list[rng:NextInteger(1, #list)]
	local house = template.Model:Clone()
	local size = template.Size
	-- Turn it so its front door faces the street (-Z). Without a door: long side along the plot.
	local turn = CFrame.new()
	if template.DoorDir then
		local best = -math.huge
		for q = 0, 3 do
			local t = CFrame.Angles(0, q * math.pi / 2, 0)
			local facing = -(t:VectorToWorldSpace(template.DoorDir :: Vector3)).Z
			if facing > best + 0.01 then
				best, turn = facing, t
			end
		end
		if math.abs(turn.LookVector.X) > 0.5 then
			size = Vector3.new(size.Z, size.Y, size.X)
		end
	elseif (size.X > size.Z) ~= (w > d) then
		turn = CFrame.Angles(0, math.rad(90), 0)
		size = Vector3.new(size.Z, size.Y, size.X)
	end
	-- Scale it to real size (doors as tall as ours). It may then be bigger than the plot: it
	-- grows back and to the sides, front kept on the street line, as far as the neighbours
	-- allow. If there's no room at all it's fitted to the plot as before.
	local fit = math.min(w / size.X, d / size.Z)
	local ownRect, ownDoor = #Kit.buildingRects, #Kit.doorZones
	local function blocked(rect: Rect): boolean
		for i, r in Kit.buildingRects do
			if i ~= ownRect and rectsOverlap(rect, r) then
				return true
			end
		end
		for i, z in Kit.doorZones do
			if i ~= ownDoor and rectsOverlap(rect, z) then
				return true
			end
		end
		return onClearZone(rect)
	end
	local scale = math.clamp(fit, 0.3, 3)
	local place = cframe
	local want = template.Natural
	if want > fit then
		local try = want
		while try > fit * 1.02 do
			local nw, nd = size.X * try, size.Z * try
			local shifted = cframe * CFrame.new(0, 0, (nd - d) / 2)
			local rect: Rect = { CFrame = shifted, Size = Vector2.new(nw - 0.5, nd - 0.5) }
			if not blocked(rect) then
				scale, place = try, shifted
				Kit.buildingRects[ownRect] = rect
				Kit.doorZones[ownDoor] = doorZone(shifted, nd, opts.DoorWidth or 6)
				break
			end
			try *= 0.92
		end
	else
		scale = math.max(want, 0.3)
	end
	house:ScaleTo(house:GetScale() * scale)
	local offset = CFrame.new(template.Offset.Position * scale) * template.Offset.Rotation
	house:PivotTo(place * turn * offset)
	house.Name = "CustomHouse"
	house.Parent = m
	m.Name = "Building"
	local height = size.Y * scale
	Kit.addFootprint(place, Vector3.new(size.X * scale, height, size.Z * scale))
	table.insert(Kit.interiors, { CFrame = place * CFrame.new(0, height / 2, 0), Size = Vector3.new(size.X * scale - 0.4, height, size.Z * scale - 0.4) })
	customHouseLoot(house, math.ceil((opts.Loot or 2) * 1.4) * math.max(1, opts.Floors or 1), opts.Tier)
	return m
end

-- How much bigger homes are than the sizes in the map code.
Kit.HomeScale = 1.3

function Kit.building(parent: Instance, cframe: CFrame, opts: BuildingOptions): Model
	local m = Kit.model("Building", parent)
	local w, h, d = opts.Size.X, opts.Size.Y, opts.Size.Z
	-- Homes are built a bit bigger than asked (FREDO: roomier insides), keeping the front
	-- wall on the same line. Skipped if the bigger home would bump into a building already there.
	local isHomeSize = opts.Interior == nil and opts.Furniture ~= false and not (w > 36 or d > 36)
	if isHomeSize then
		-- Try the full size first, then a smaller step, if neighbours are in the way.
		for _, scale in { Kit.HomeScale, 1 + (Kit.HomeScale - 1) / 2 } do
			local nw, nd = w * scale, d * scale
			local shifted = cframe * CFrame.new(0, 0, (nd - d) / 2)
			local bigger: Rect = { CFrame = shifted, Size = Vector2.new(nw - 0.5, nd - 0.5) }
			if not zoneBlocked(bigger) and not onClearZone(bigger) then
				w, d, cframe = nw, nd, shifted
				break
			end
		end
	end
	do
		local dw = opts.DoorWidth or 6
		-- Front door would open straight into another building: turn this one round so the
		-- door is on the other side.
		if zoneBlocked(doorZone(cframe, d, dw)) then
			local flipped = cframe * CFrame.Angles(0, math.pi, 0)
			if not zoneBlocked(doorZone(flipped, d, dw)) then
				cframe = flipped
			end
		end
		-- This building would stand right in front of another one's door. Ordinary homes are
		-- simply left out (an empty plot beats a house nobody can get into).
		local rect: Rect = { CFrame = cframe, Size = Vector2.new(w - 0.5, d - 0.5) }
		local isHome = opts.Interior == nil and opts.Furniture ~= false and not (w > 36 or d > 36)
		-- Never stand inside another building (FREDO: buildings clashing). Homes are left out;
		-- bigger buildings are kept but reported, so the layout can be fixed.
		if Kit.clashesBuilding(rect) then
			if isHome or opts.Interior == "Shop" then
				m.Name = "SkippedBuilding"
				return m
			end
			warn("[RUSH] A building overlaps another building.")
		end
		for _, zone in Kit.doorZones do
			if rectsOverlap(rect, zone) then
				if isHome then
					m.Name = "SkippedBuilding"
					return m
				end
				warn("[RUSH] A building stands in front of another building's door.")
				break
			end
		end
		table.insert(Kit.buildingRects, rect)
		table.insert(Kit.doorZones, doorZone(cframe, d, dw))
	end
	local set = Kit.activeSet
	local houses = if set and #set.Houses > 0 then set.Houses else houseTemplates
	local shops = if set and #set.Shops > 0 then set.Shops else shopTemplates
	if isHomeSize and #houses > 0 then
		return placeCustomHouse(m, cframe, w, d, opts, houses)
	end
	if opts.Interior == "Shop" and #shops > 0 and not (w > 40 or d > 40) then
		return placeCustomHouse(m, cframe, w, d, opts, shops)
	end
	local floors = opts.Floors or 1
	local wallColor = opts.Color or Kit.pick(C.Walls)
	local roofColor = opts.RoofColor or Kit.pick(C.Roofs)
	local windows = opts.Windows ~= false
	local doorWidth = opts.DoorWidth or 6
	-- More loot than the number asked for: houses felt empty.
	local lootPerFloor = math.ceil((opts.Loot or 2) * 1.4)
	local foundation = opts.Foundation or 0
	local wallMaterial = opts.Material or Kit.pick(Kit.WallMaterials)
	local interior = opts.Interior or (if w > 36 or d > 36 then "Warehouse" else "Home")
	if opts.Furniture == false then
		interior = "None"
	end
	Kit.addFootprint(cframe, Vector3.new(w, h, d))
	-- Clear any terrain out of the inside (from just under the floor slab to the roof), so
	-- hills never poke up through floors. Done after the whole map is built (MapBuilder).
	local insideHeight = floors * h + 2
	table.insert(Kit.interiors, { CFrame = cframe * CFrame.new(0, insideHeight / 2, 0), Size = Vector3.new(w - 0.4, insideHeight, d - 0.4) })
	-- Locked houses: only homes with a normal front door and no back door.
	local hasBackDoor = floors == 1 and w > 30
	-- The map layout uses a fixed seed (same island every game), but which homes are locked
	-- is rolled fresh each game. rng:NextNumber() still runs exactly as before so the rest
	-- of the layout doesn't shift.
	local function rollLocked(): boolean
		rng:NextNumber()
		return Kit.freshRng:NextNumber() < Kit.LockedChance
	end
	local locked = if opts.Locked ~= nil then opts.Locked else (interior == "Home" and doorWidth <= 8 and not hasBackDoor and rollLocked())
	if doorWidth > 8 or hasBackDoor then
		locked = false
	end
	local lootTier = if locked then "vault" else opts.Tier
	if locked then
		lootPerFloor += 1
		m.Name = "LockedHouse"
	end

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
		if f == 0 and hasBackDoor then
			-- Big single-floor buildings get a back door too.
			back = { { X = w / 4, Width = 5, Bottom = 0, Top = 8.5 } }
		end
		-- Walls face outward on -Z of their cframe (so barred windows get bars on the outside).
		Kit.wall(m, base * CFrame.new(0, 0, -d / 2 + WALL / 2), w, h, WALL, wallColor, front, wallMaterial, locked)
		Kit.wall(m, base * CFrame.new(0, 0, d / 2 - WALL / 2) * CFrame.Angles(0, math.pi, 0), w, h, WALL, wallColor, back, wallMaterial, locked)
		Kit.wall(m, base * CFrame.new(-w / 2 + WALL / 2, 0, 0) * CFrame.Angles(0, math.rad(90), 0), d - 2 * WALL, h, WALL, wallColor, sideL, wallMaterial, locked)
		Kit.wall(m, base * CFrame.new(w / 2 - WALL / 2, 0, 0) * CFrame.Angles(0, math.rad(-90), 0), d - 2 * WALL, h, WALL, wallColor, sideR, wallMaterial, locked)

		-- Upper floor slab, with a hole over the stairs along the right wall.
		if f < floors - 1 then
			local holeW = 6
			local slabY = h - 0.5
			local inner = d - 2 * WALL
			-- Steep-ish stairs (1 up, 1.1 along), so they don't eat half the house.
			local stepDepth = math.min(1.1, (inner - 3) / h)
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
				Kit.addSpot(surfaces[i], lootTier)
			else
				local x = rng:NextNumber(-w / 2 + 3, w / 2 - 9)
				local z = rng:NextNumber(-d / 2 + 3, d / 2 - 3)
				Kit.addSpot((base * CFrame.new(x, 1.5, z)).Position, lootTier)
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

	-- A real front door on normal-sized doorways (wide warehouse/garage doors stay open).
	if doorWidth <= 8 then
		local door = Kit.door(m, cframe * CFrame.new(-doorWidth / 2, 1, -d / 2 + WALL / 2), doorWidth, math.min(h - 1.5, 9))
		if locked then
			Kit.lockDoor(door)
		end
	end

	-- Door step and a little awning over the door.
	Kit.box(m, cframe * CFrame.new(0, 0.3, -d / 2 - 1.5), Vector3.new(doorWidth + 2, 0.6, 3), C.Concrete, M.Concrete)
	Kit.box(m, cframe * CFrame.new(0, math.min(h - 1.5, 9) + 1.5, -d / 2 - 1.5), Vector3.new(doorWidth + 3, 0.5, 3), roofColor)

	-- Extra detail on homes (FREDO: "slightly more detailed"). Its own random numbers, so
	-- the rest of the island stays the same.
	if interior == "Home" then
		local deco = Random.new(math.floor(cframe.X * 7.3 + cframe.Z * 13.1))
		local trim = C.Trim
		local wallTop = 1 + floors * h
		-- Darker plinth round the bottom, and corner trims.
		for _, s in { -1, 1 } do
			Kit.ghost(Kit.box(m, cframe * CFrame.new(0, 1.6, s * (d / 2 + 0.05)), Vector3.new(w + 0.2, 1.2, WALL + 0.1), wallColor:Lerp(Color3.new(0, 0, 0), 0.35), M.Concrete))
			Kit.ghost(Kit.box(m, cframe * CFrame.new(s * (w / 2 + 0.05), 1.6, 0), Vector3.new(WALL + 0.1, 1.2, d + 0.2), wallColor:Lerp(Color3.new(0, 0, 0), 0.35), M.Concrete))
			for _, t in { -1, 1 } do
				Kit.ghost(Kit.box(m, cframe * CFrame.new(s * (w / 2 - 0.2), (1 + wallTop) / 2, t * (d / 2 - 0.2)), Vector3.new(1.1, wallTop - 1, 1.1), trim))
			end
		end
		-- A band between floors.
		for f = 1, floors - 1 do
			for _, s in { -1, 1 } do
				Kit.ghost(Kit.box(m, cframe * CFrame.new(0, 1 + f * h, s * (d / 2 + 0.1)), Vector3.new(w + 0.3, 0.5, WALL + 0.2), trim))
			end
		end
		-- Shutters beside the front windows (most homes).
		if deco:NextNumber() < 0.7 then
			local shutterColor = Kit.pick({ Color3.fromRGB(60, 76, 62), Color3.fromRGB(58, 70, 92), Color3.fromRGB(110, 52, 46), Color3.fromRGB(70, 66, 62) })
			for f = 0, floors - 1 do
				for _, o in windowRow(w, 4, math.min(h - 2, 8.5), f == 0) do
					for _, sx in { -1, 1 } do
						Kit.ghost(Kit.box(m, cframe * CFrame.new(o.X + sx * (o.Width / 2 + 0.75), 1 + f * h + (o.Bottom + o.Top) / 2, -d / 2 - 0.12), Vector3.new(1.3, o.Top - o.Bottom, 0.2), shutterColor, M.WoodPlanks))
					end
				end
			end
		end
		-- Porch posts holding up the door awning, a wall lamp and a house number.
		local doorTop = math.min(h - 1.5, 9)
		for _, sx in { -1, 1 } do
			Kit.box(m, cframe * CFrame.new(sx * (doorWidth / 2 + 1.2), (doorTop + 1.5) / 2, -d / 2 - 2.7), Vector3.new(0.5, doorTop + 1.5, 0.5), trim)
		end
		Kit.ghost(Kit.box(m, cframe * CFrame.new(doorWidth / 2 + 0.8, doorTop - 1, -d / 2 - 0.25), Vector3.new(0.5, 0.8, 0.4), Color3.fromRGB(240, 220, 170), M.Neon))
		Kit.ghost(Kit.box(m, cframe * CFrame.new(-doorWidth / 2 - 1, doorTop - 1.2, -d / 2 - 0.12), Vector3.new(0.9, 0.6, 0.1), Color3.fromRGB(40, 40, 42), M.Metal))
		-- Gutters along the eaves and a downpipe at a front corner.
		if roof == "Gable" then
			for _, s in { -1, 1 } do
				Kit.ghost(Kit.box(m, cframe * CFrame.new(0, wallTop + 0.1, s * (d / 2 + 1.5)), Vector3.new(w + 2, 0.4, 0.4), Color3.fromRGB(60, 60, 64), M.Metal))
			end
			Kit.ghost(Kit.box(m, cframe * CFrame.new(w / 2 + 0.3, wallTop / 2, -d / 2 - 1.2), Vector3.new(0.3, wallTop, 0.3), Color3.fromRGB(60, 60, 64), M.Metal))
			-- Brick chimney through the roof.
			local rise = math.min(d * 0.4, 10)
			local cx = (w / 2 - 3) * (if deco:NextNumber() < 0.5 then 1 else -1)
			Kit.box(m, cframe * CFrame.new(cx, wallTop + rise * 0.6, d * 0.12), Vector3.new(2.4, rise * 1.1 + 2, 2.4), Color3.fromRGB(120, 72, 58), M.Brick)
			Kit.ghost(Kit.box(m, cframe * CFrame.new(cx, wallTop + rise * 1.15 + 1.2, d * 0.12), Vector3.new(2.8, 0.4, 2.8), C.Concrete, M.Concrete))
		end
		-- Window boxes with flowers under some ground-floor front windows.
		if deco:NextNumber() < 0.5 then
			for _, o in windowRow(w, 4, math.min(h - 2, 8.5), true) do
				Kit.ghost(Kit.box(m, cframe * CFrame.new(o.X, 1 + o.Bottom - 0.6, -d / 2 - 0.45), Vector3.new(o.Width + 0.4, 0.7, 0.7), Color3.fromRGB(110, 80, 58), M.WoodPlanks))
				Kit.ghost(Kit.box(m, cframe * CFrame.new(o.X, 1 + o.Bottom - 0.1, -d / 2 - 0.45), Vector3.new(o.Width, 0.5, 0.5), Kit.pick({ Color3.fromRGB(170, 70, 80), Color3.fromRGB(200, 170, 70), Color3.fromRGB(150, 110, 170) }), M.LeafyGrass))
			end
		end
		-- Now and then a satellite dish.
		if deco:NextNumber() < 0.3 then
			local dish = cframe * CFrame.new(-w / 2 - 0.4, wallTop - 2, -d / 4) * CFrame.Angles(0, math.rad(-90), 0)
			Kit.ghost(Kit.cylinder(m, dish * CFrame.Angles(math.rad(90), 0, 0), 0.2, 2.2, Color3.fromRGB(210, 210, 206), M.SmoothPlastic))
		end
	end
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

-- Leaf clumps are tilted blocks of leafy material, not smooth balls, so a crown has a
-- ragged, natural outline. Lower clumps are a little darker, like shade under a real tree.
local function leafClump(parent: Instance, position: Vector3, size: number, color: Color3, shade: number)
	local c = color:Lerp(Color3.new(0.1, 0.14, 0.08), shade)
	local cf = CFrame.new(position) * CFrame.Angles(rng:NextNumber(0, math.pi), rng:NextNumber(0, math.pi), rng:NextNumber(0, math.pi))
	Kit.ghost(Kit.box(parent, cf, Vector3.new(size, size * rng:NextNumber(0.7, 0.95), size * rng:NextNumber(0.8, 1)), c, M.LeafyGrass)).CastShadow = true
end

-- Extra detail uses its own Random (from the tree's position), so the shared map rng and
-- everything built after the trees stays exactly where it was.
local function treeRng(position: Vector3): Random
	return Random.new(math.floor(position.X * 7.3 + position.Z * 13.1))
end

-- A softer, rounder clump for the outer crown: a small leafy ball with low detail.
local function softClump(parent: Instance, r: Random, position: Vector3, size: number, color: Color3)
	local cf = CFrame.new(position) * CFrame.Angles(r:NextNumber(0, math.pi), r:NextNumber(0, math.pi), 0)
	local p = Kit.box(parent, cf, Vector3.new(size, size * 0.8, size), color, M.LeafyGrass)
	Kit.ghost(p)
	p.Shape = Enum.PartType.Ball
	p.CastShadow = size > 5
end

local function barkColor(): Color3
	local v = rng:NextInteger(-10, 10)
	return Color3.fromRGB(92 + v, 70 + v, 52 + v)
end

-- A broadleaf tree: a trunk that bends a little as it tapers, branches reaching out, and a
-- crown of overlapping leaf clumps at the ends of the branches.
function Kit.oak(parent: Instance, position: Vector3, scale: number)
	local m = Kit.model("Oak", parent)
	local trunkH = 13 * scale
	local bark = barkColor()
	local cf = CFrame.new(position) * Kit.anyYaw()
	-- Trunk in three tapering pieces, each leaning slightly.
	local pieces = { { 0.45, 2.7 }, { 0.32, 2.1 }, { 0.28, 1.5 } }
	for _, piece in pieces do
		cf = cf * CFrame.Angles(rng:NextNumber(-0.1, 0.1), 0, rng:NextNumber(-0.1, 0.1))
		local h = trunkH * piece[1]
		Kit.cylinder(m, cf * CFrame.new(0, h / 2, 0), h + 0.6, piece[2] * scale, bark, M.Wood)
		cf = cf * CFrame.new(0, h, 0)
	end
	-- Root flares.
	for i = 0, 1 do
		local root = CFrame.new(position) * CFrame.Angles(0, i * math.pi + rng:NextNumber(-0.5, 0.5), 0) * CFrame.new(1.4 * scale, 0.5 * scale, 0) * CFrame.Angles(0, 0, math.rad(-30))
		Kit.box(m, root, Vector3.new(2.6 * scale, 0.9 * scale, 1 * scale), bark, M.Wood)
	end
	-- Branches and the crown.
	local color = leafColor()
	local top = cf.Position
	local branches = rng:NextInteger(3, 4)
	for i = 1, branches do
		local yaw = (i / branches) * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
		local height = trunkH * rng:NextNumber(0.62, 0.9)
		local length = rng:NextNumber(6, 9) * scale
		local pitch = math.rad(rng:NextNumber(45, 65))
		local start = CFrame.new(position + Vector3.new(0, height, 0)) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(0, 0, -pitch)
		Kit.ghost(Kit.box(m, start * CFrame.new(0, length / 2, 0), Vector3.new(0.8 * scale, length, 0.8 * scale), bark, M.Wood))
		local tip = (start * CFrame.new(0, length, 0)).Position
		leafClump(m, tip + Vector3.new(0, 1.5 * scale, 0), rng:NextNumber(7.5, 10) * scale, color, 0.15)
		leafClump(m, tip + Vector3.new(rng:NextNumber(-2, 2), -1, rng:NextNumber(-2, 2)) * scale, rng:NextNumber(5, 7) * scale, color, 0.35)
	end
	leafClump(m, top + Vector3.new(0, 3 * scale, 0), 10 * scale, color, 0)
	leafClump(m, top + Vector3.new(rng:NextNumber(-2, 2), 6.5 * scale, rng:NextNumber(-2, 2)), 7 * scale, color, -0.1)
	-- Fill out the crown: a dark inner core so you can't see sky through the middle, and
	-- softer lighter clumps round the edge so the outline is rounder and less boxy.
	local r = treeRng(position)
	local mid = position + Vector3.new(0, trunkH * 0.95, 0)
	softClump(m, r, mid, 11 * scale, color:Lerp(Color3.new(0.08, 0.1, 0.06), 0.35))
	for i = 1, 4 do
		local a = i / 4 * math.pi * 2 + r:NextNumber(-0.5, 0.5)
		local reach = r:NextNumber(6, 8) * scale
		local lift = r:NextNumber(1, 5) * scale
		softClump(m, r, mid + Vector3.new(math.cos(a) * reach, lift, math.sin(a) * reach), r:NextNumber(4, 6) * scale, color:Lerp(Color3.fromRGB(150, 160, 90), 0.12))
	end
	-- A knot and a fork stub on the trunk.
	local knot = CFrame.new(position) * CFrame.Angles(0, r:NextNumber(0, math.pi * 2), 0) * CFrame.new(0, trunkH * r:NextNumber(0.25, 0.45), -1.15 * scale)
	Kit.ghost(Kit.box(m, knot, Vector3.new(0.7, 0.9, 0.5) * scale, bark:Lerp(Color3.new(0, 0, 0), 0.3), M.Wood)).CastShadow = false
end

-- A conifer: a straight trunk and tiers of drooping branches that get smaller toward the tip.
function Kit.pine(parent: Instance, position: Vector3, scale: number)
	local m = Kit.model("Pine", parent)
	local trunkH = 24 * scale
	local bark = barkColor():Lerp(Color3.fromRGB(70, 50, 40), 0.3)
	Kit.cylinder(m, CFrame.new(position + Vector3.new(0, trunkH * 0.3, 0)), trunkH * 0.6, 2 * scale, bark, M.Wood)
	Kit.cylinder(m, CFrame.new(position + Vector3.new(0, trunkH * 0.75, 0)), trunkH * 0.5, 1.2 * scale, bark, M.Wood)
	local green = Color3.fromRGB(38 + rng:NextInteger(0, 14), 72 + rng:NextInteger(0, 18), 48 + rng:NextInteger(0, 10))
	local tiers = 5
	for i = 0, tiers - 1 do
		local f = i / (tiers - 1)
		local reach = (7.5 - f * 5.2) * scale -- how far the branches stick out
		local tierH = (5 - f * 1.6) * scale
		local y = position.Y + (5 + i * 3.9) * scale
		local arms = if i < 2 then 4 else 3
		local tier = CFrame.new(position.X, y, position.Z) * Kit.anyYaw()
		local shade = Color3.new(0, 0, 0)
		local c = green:Lerp(shade, 0.12 * (1 - f))
		for k = 0, arms - 1 do
			local arm = tier * CFrame.Angles(0, k * math.pi * 2 / arms, 0) * CFrame.new(0, tierH / 2, -reach / 2)
			-- Wedge: tall end at the trunk, sloping down and out.
			Kit.ghost(Kit.wedge(m, arm, Vector3.new(reach * 1.25, tierH, reach), c, M.LeafyGrass))
		end
	end
	Kit.ghost(Kit.wedge(m, CFrame.new(position + Vector3.new(0, (5 + tiers * 3.9 + 1) * scale, 0)) * Kit.anyYaw() * CFrame.new(0, 0, -0.6 * scale), Vector3.new(1.6 * scale, 4 * scale, 1.2 * scale), green, M.LeafyGrass))
	-- Dark filler inside each tier so the gaps between arms read as dense needles, and a
	-- flared base so the trunk sits in the ground.
	local r = treeRng(position)
	for i = 0, tiers - 2 do
		local f = i / (tiers - 1)
		local reach = (7.5 - f * 5.2) * scale
		local y = position.Y + (5 + i * 3.9 + 1.6) * scale
		local core = CFrame.new(position.X, y, position.Z) * CFrame.Angles(0, r:NextNumber(0, math.pi), 0)
		Kit.ghost(Kit.box(m, core, Vector3.new(reach * 1.1, 2.4 * scale, reach * 1.1), green:Lerp(Color3.new(0.04, 0.07, 0.05), 0.4), M.LeafyGrass)).CastShadow = false
	end
	Kit.cylinder(m, CFrame.new(position + Vector3.new(0, 0.6 * scale, 0)), 1.4 * scale, 2.8 * scale, bark:Lerp(Color3.new(0, 0, 0), 0.15), M.Wood).CastShadow = false
end

-- A thin white birch with a light, airy crown.
function Kit.birch(parent: Instance, position: Vector3, scale: number)
	local m = Kit.model("Birch", parent)
	local trunkH = 18 * scale
	local lean = CFrame.Angles(rng:NextNumber(-0.07, 0.07), 0, rng:NextNumber(-0.07, 0.07))
	local base = CFrame.new(position) * lean
	Kit.cylinder(m, base * CFrame.new(0, trunkH / 2, 0), trunkH, 1.4 * scale, Color3.fromRGB(222, 218, 205), M.SmoothPlastic)
	for i = 1, 4 do
		-- Dark bark marks.
		Kit.ghost(Kit.cylinder(m, base * CFrame.new(0, trunkH * (i / 5 + rng:NextNumber(-0.05, 0.05)), 0), 0.35, 1.45 * scale, Color3.fromRGB(45, 45, 45)))
	end
	local leaf = Color3.fromRGB(120 + rng:NextInteger(-12, 12), 140 + rng:NextInteger(-8, 8), 70)
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
		local h = trunkH * rng:NextNumber(0.6, 1)
		local r = rng:NextNumber(1.5, 3.5) * scale
		local p = (base * CFrame.new(math.cos(a) * r, h, math.sin(a) * r)).Position
		leafClump(m, p, rng:NextNumber(4.5, 6.5) * scale, leaf, if h < trunkH * 0.75 then 0.25 else 0)
	end
	-- Thin side branches and a couple of soft clumps to fill the airy crown.
	local r = treeRng(position)
	for i = 1, 3 do
		local a = r:NextNumber(0, math.pi * 2)
		local h = trunkH * r:NextNumber(0.5, 0.8)
		local len = r:NextNumber(3, 5) * scale
		local branch = base * CFrame.new(0, h, 0) * CFrame.Angles(0, a, 0) * CFrame.Angles(0, 0, -math.rad(50))
		Kit.ghost(Kit.box(m, branch * CFrame.new(0, len / 2, 0), Vector3.new(0.35, len, 0.35) * Vector3.new(scale, 1, scale), Color3.fromRGB(205, 200, 188), M.SmoothPlastic)).CastShadow = false
		softClump(m, r, (branch * CFrame.new(0, len, 0)).Position, r:NextNumber(3.5, 5) * scale, leaf:Lerp(Color3.new(0.1, 0.12, 0.06), 0.15))
	end
end

-- Free models often hide invisible parts (hitboxes, roots, placeholders) that still block
-- you: FREDO hit an "invisible wall" in the woods. Invisible parts never collide, and
-- leaves/foliage never block either (like the built-in trees).
function Kit.cleanTemplate(model: Instance)
	for _, d in model:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			local name = string.lower(d.Name)
			if d.Transparency >= 0.9 then
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			elseif string.find(name, "leaf", 1, true) or string.find(name, "leaves", 1, true) or string.find(name, "foliage", 1, true) or string.find(name, "bush", 1, true) or string.find(name, "grass", 1, true) or string.find(name, "needle", 1, true) or string.find(name, "branch", 1, true) then
				d.CanCollide = false
			end
		end
	end
end

-- Everything usable in one of your model folders: Models, plus single parts/MeshParts
-- (wrapped in a Model), also inside sub-folders. Accessories, tools etc. are skipped.
function Kit.collectModels(folder: Instance?): { Model }
	local found: { Model } = {}
	local function visit(container: Instance)
		for _, child in container:GetChildren() do
			if child:IsA("Model") then
				table.insert(found, child)
			elseif child:IsA("BasePart") then
				local wrap = Instance.new("Model")
				wrap.Name = child.Name
				child:Clone().Parent = wrap
				table.insert(found, wrap)
			elseif child:IsA("Folder") or child:IsA("Configuration") then
				visit(child)
			end
		end
	end
	if folder then
		visit(folder)
	end
	return found
end

-- Real tree models, if you add some: put free tree models from the Creator Store in a
-- folder called "TreeModels" in ServerStorage (in Studio, in the RUSH-Match place).
-- Names containing "pine", "oak" or "birch" replace that kind; others are used for any tree.
type TreeTemplate = { Model: Model, Offset: CFrame, Name: string }
local treeTemplates: { TreeTemplate } = {}

function Kit.loadTreeTemplates(folder: Instance?): number
	table.clear(treeTemplates)
	if not folder then
		return 0
	end
	for _, child in Kit.collectModels(folder) do
		do
			local copy = child:Clone()
			Kit.cleanTemplate(copy)
			for _, d in copy:GetDescendants() do
				if d:IsA("LuaSourceContainer") then
					d:Destroy() -- never run scripts that came with a model
				elseif d:IsA("BasePart") then
					d.Anchored = true
				end
			end
			local box, size = copy:GetBoundingBox()
			local bottom = CFrame.new(box.Position - Vector3.new(0, size.Y / 2, 0))
			-- Many free trees are ONE mesh (trunk and leaves together) that collides as a big
			-- box round the whole crown: an invisible wall ~20 studs out (FREDO). So the model
			-- itself never blocks you or bullets, and a thin invisible trunk does instead.
			for _, d in copy:GetDescendants() do
				if d:IsA("BasePart") then
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
				end
			end
			local trunk = Instance.new("Part")
			trunk.Name = "TrunkCollider"
			trunk.Shape = Enum.PartType.Cylinder
			trunk.Anchored = true
			trunk.Transparency = 1
			trunk.CanTouch = false
			trunk.CastShadow = false
			local width = math.clamp(math.min(size.X, size.Z) * 0.07, 1.4, 4)
			local height = math.clamp(size.Y * 0.45, 6, 30)
			trunk.Size = Vector3.new(height, width, width)
			trunk.CFrame = bottom * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, 0, math.rad(90))
			trunk.Parent = copy
			table.insert(treeTemplates, { Model = copy, Offset = bottom:ToObjectSpace(copy:GetPivot()), Name = string.lower(child.Name) })
		end
	end
	return #treeTemplates
end

local function templateFor(kind: string): TreeTemplate?
	if #treeTemplates == 0 then
		return nil
	end
	local matching = {}
	local generic = {}
	for _, t in treeTemplates do
		if string.find(t.Name, string.lower(kind), 1, true) then
			table.insert(matching, t)
		elseif not (string.find(t.Name, "pine", 1, true) or string.find(t.Name, "oak", 1, true) or string.find(t.Name, "birch", 1, true)) then
			table.insert(generic, t)
		end
	end
	if #matching > 0 then
		return Kit.pick(matching)
	elseif #generic > 0 then
		return Kit.pick(generic)
	end
	return nil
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
-- force = plant even next to buildings and roads (avenue trees in a town).
function Kit.tree(parent: Instance, position: Vector3, kind: string?, force: boolean?): boolean
	if not force and not Kit.canPlant(position.X, position.Z) then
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
	local template = templateFor(k)
	if template then
		local tree = template.Model:Clone()
		local s = rng:NextNumber(0.85, 1.25)
		tree:ScaleTo(tree:GetScale() * s)
		local offset = CFrame.new(template.Offset.Position * s) * template.Offset.Rotation
		tree:PivotTo(CFrame.new(position + Vector3.new(0, 0.4, 0)) * Kit.anyYaw() * offset)
		tree.Parent = parent
	elseif k == "Pine" then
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
-- Your own rocks (FREDO): free rock models (frozen rocks, boulders, cliffs...) in
-- ServerStorage > RockModels replace the built-in rocks everywhere on the map. Each is
-- sized to the rock it replaces, turned randomly and sunk a little into the ground.
local rockTemplates: { { Model: Model, Offset: CFrame, Size: number } } = {}

function Kit.loadRockTemplates(folder: Instance?): number
	table.clear(rockTemplates)
	for _, child in Kit.collectModels(folder) do
		local copy = child:Clone()
		Kit.cleanTemplate(copy)
		local box, size = copy:GetBoundingBox()
		local bottom = CFrame.new(box.Position - Vector3.new(0, size.Y / 2, 0))
		table.insert(rockTemplates, { Model = copy, Offset = bottom:ToObjectSpace(copy:GetPivot()), Size = math.max(size.X, size.Z, 0.5) })
	end
	return #rockTemplates
end

function Kit.rock(parent: Instance, position: Vector3, size: number)
	if #rockTemplates > 0 then
		local template = rockTemplates[rng:NextInteger(1, #rockTemplates)]
		local rock = template.Model:Clone()
		local scale = math.clamp(size * 1.3 / template.Size, 0.05, 20)
		rock:ScaleTo(rock:GetScale() * scale)
		local offset = CFrame.new(template.Offset.Position * scale) * template.Offset.Rotation
		rock:PivotTo(CFrame.new(position - Vector3.new(0, size * 0.12, 0)) * Kit.anyYaw() * offset)
		rock.Name = "Rock"
		rock.Parent = parent
		return
	end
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

-- A steel gun locker standing on cframe (bottom-centre), front facing -Z.
-- kind "Field" (out in the open around the map) or "Armory" (inside The Armory).
-- Hold E for 3 seconds to open it once; server/GunLockers.luau handles the rest.
function Kit.gunLocker(parent: Instance, cframe: CFrame, kind: string): Model
	local m = Kit.model("GunLocker", parent)
	m:SetAttribute("GunLocker", kind)
	local steel = Color3.fromRGB(74, 82, 72)
	local dark = Color3.fromRGB(40, 42, 40)
	local w, h, d = 4.4, 7.4, 2.4
	if kind == "Field" then
		-- A small concrete pad that reaches into the ground, so it never floats on a slope.
		Kit.box(m, cframe * CFrame.new(0, -1.2, 0), Vector3.new(w + 1.6, 3, d + 2.2), C.Concrete, M.Concrete)
	end
	-- Body: back, sides, top, bottom (open front, so you see the rack once the door swings).
	Kit.box(m, cframe * CFrame.new(0, h / 2 + 0.3, d / 2 - 0.15), Vector3.new(w, h, 0.3), steel, M.DiamondPlate)
	for _, sx in { -1, 1 } do
		Kit.box(m, cframe * CFrame.new(sx * (w / 2 - 0.15), h / 2 + 0.3, 0), Vector3.new(0.3, h, d), steel, M.DiamondPlate)
	end
	Kit.box(m, cframe * CFrame.new(0, h + 0.15, 0), Vector3.new(w, 0.3, d), steel, M.Metal)
	Kit.box(m, cframe * CFrame.new(0, 0.3, 0), Vector3.new(w, 0.6, d), dark, M.Metal)
	-- Hazard stripe along the top.
	Kit.ghost(Kit.box(m, cframe * CFrame.new(0, h - 0.4, -d / 2 - 0.2), Vector3.new(w - 0.2, 0.35, 0.1), Color3.fromRGB(196, 160, 60), M.SmoothPlastic))
	-- Empty gun rack inside.
	for _, x in { -1, 0, 1 } do
		Kit.ghost(Kit.box(m, cframe * CFrame.new(x * 1.2, 3.6, d / 2 - 0.45), Vector3.new(0.25, 4.5, 0.25), dark, M.Metal))
	end
	-- Status light: amber = still locked, dark = already opened.
	local light = Kit.ghost(Kit.box(m, cframe * CFrame.new(w / 2 - 0.6, h + 0.45, -d / 2 + 0.4), Vector3.new(0.5, 0.3, 0.5), Color3.fromRGB(255, 170, 60), M.Neon))
	light.Name = "LockerLight"
	-- The door, hinged on its left edge.
	local closed = cframe * CFrame.new(0, h / 2 + 0.3, -d / 2 - 0.1)
	local hinge = cframe * CFrame.new(-w / 2, 0, -d / 2 - 0.1)
	local open = hinge * CFrame.Angles(0, math.rad(105), 0) * hinge:Inverse() * closed
	local door = Kit.box(m, closed, Vector3.new(w - 0.1, h - 0.1, 0.22), steel, M.Metal)
	door.Name = "LockerDoor"
	door:SetAttribute("ClosedCFrame", closed)
	door:SetAttribute("OpenCFrame", open)
	-- Handle and vents on the door.
	local pieces: { { Offset: CFrame, Size: Vector3 } } = {
		{ Offset = CFrame.new(w / 2 - 0.6, 0, -0.18), Size = Vector3.new(0.2, 1.4, 0.15) },
		{ Offset = CFrame.new(0, 2.4, -0.13), Size = Vector3.new(2.6, 0.12, 0.06) },
		{ Offset = CFrame.new(0, 2.1, -0.13), Size = Vector3.new(2.6, 0.12, 0.06) },
		{ Offset = CFrame.new(0, 1.8, -0.13), Size = Vector3.new(2.6, 0.12, 0.06) },
	}
	for _, piece in pieces do
		-- Parented to the door; GunLockers swings them with it.
		Kit.ghost(Kit.box(door, closed * piece.Offset, piece.Size, dark, M.Metal))
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "LockerPrompt"
	prompt.ActionText = "Open"
	prompt.ObjectText = if kind == "Armory" then "Armory locker" else "Gun locker"
	prompt.HoldDuration = 3
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = door
	Kit.addFootprint(cframe, Vector3.new(w, h, d))
	return m
end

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
-- The wheels sit in open arches so you can see them, and every car is snapped onto the real
-- ground after the map is built (see Kit.settleAll), so none of them sink.
local WHEEL_R = 1.3
local WHEEL_X = 3.05
local WHEEL_Z = 4.9
Kit.CarWheels = {
	Vector3.new(-WHEEL_X, 0, -WHEEL_Z),
	Vector3.new(WHEEL_X, 0, -WHEEL_Z),
	Vector3.new(-WHEEL_X, 0, WHEEL_Z),
	Vector3.new(WHEEL_X, 0, WHEEL_Z),
}

-- Models to snap onto the ground once everything exists: { Model, feet points (local) }.
Kit.toSettle = {} :: { { Model: Model, Ground: CFrame, Feet: { Vector3 } } }

-- Your own car models (FREDO): put free car models in ServerStorage > CarModels and they
-- replace the built-in parked cars (a random one each time). They are turned to face the
-- road, sized to a normal car and set down on the ground. Scripts inside are removed.
-- They're scenery only (no boot loot, can't be driven).
local carTemplates: { { Model: Model, Offset: CFrame } } = {} :: any
local CAR_LENGTH = 15.5

local function prepareModel(child: Model): (Model, CFrame)
	local copy = child:Clone()
	Kit.cleanTemplate(copy)
	for _, d in copy:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy() -- never run scripts that came with a model
		elseif d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	local box, size = copy:GetBoundingBox()
	local bottom = CFrame.new(box.Position - Vector3.new(0, size.Y / 2, 0))
	return copy, bottom:ToObjectSpace(copy:GetPivot())
end

type CarTemplate = { Model: Model, Offset: CFrame }

local function loadCarsInto(list: { CarTemplate }, folder: Instance?): number
	table.clear(list)
	local carTemplates = list
	for _, child in Kit.collectModels(folder) do
		do
			local copy = prepareModel(child)
			-- Make it car-sized, with its long side along Z (the way built-in cars face).
			local size = copy:GetExtentsSize()
			if size.X > size.Z then
				copy:PivotTo(copy:GetPivot() * CFrame.Angles(0, math.rad(90), 0))
				size = Vector3.new(size.Z, size.Y, size.X)
			end
			copy:ScaleTo(copy:GetScale() * CAR_LENGTH / math.max(size.Z, 1))
			local _, offset = prepareModel(copy)
			table.insert(carTemplates, { Model = copy, Offset = offset })
		end
	end
	return #carTemplates
end

function Kit.loadCarTemplates(folder: Instance?): number
	return loadCarsInto(carTemplates, folder)
end

---------------------------------------------------------------------------
-- Each place its own models (FREDO): ServerStorage > PlaceModels > <place name> with
-- sub-folders Houses, Shops and Cars. While that place is built, its own models are used
-- instead of the shared HouseModels / ShopModels / CarModels (e.g. run-down houses in
-- Old Town, posh ones in Maple Grove). A place without its own folder uses the shared ones.
---------------------------------------------------------------------------

type PlaceSet = { Houses: { BuildingTemplate }, Shops: { BuildingTemplate }, Cars: { CarTemplate } }
Kit.placeSets = {} :: { [string]: PlaceSet }
Kit.activeSet = nil :: PlaceSet?

local function squashName(name: string): string
	return (string.gsub(string.lower(name), "[^%a%d]", ""))
end

function Kit.loadPlaceModels(folder: Instance?): number
	table.clear(Kit.placeSets)
	if not folder then
		return 0
	end
	local total = 0
	for _, placeFolder in folder:GetChildren() do
		if placeFolder:IsA("Folder") then
			local set: PlaceSet = { Houses = {}, Shops = {}, Cars = {} }
			loadBuildingTemplates(set.Houses, placeFolder:FindFirstChild("Houses"))
			loadBuildingTemplates(set.Shops, placeFolder:FindFirstChild("Shops"))
			loadCarsInto(set.Cars, placeFolder:FindFirstChild("Cars"))
			Kit.placeSets[squashName(placeFolder.Name)] = set
			local n = #set.Houses + #set.Shops + #set.Cars
			total += n
			print(`[RUSH] {placeFolder.Name}: {#set.Houses} houses, {#set.Shops} shops, {#set.Cars} cars of its own.`)
		end
	end
	return total
end

-- Called by Places while each place is built (nil when done).
function Kit.setActivePlace(name: string?)
	Kit.activeSet = if name then Kit.placeSets[squashName(name)] else nil
end

-- FREDO's own car models have no boot lid, so they get an invisible one at the back (+Z,
-- the way templates are turned) holding the same "Search boot" prompt as built-in cars.
-- CarTrunks then gives them boot loot too (the lid just doesn't swing).
function Kit.addBoot(m: Model, cframe: CFrame)
	if m:FindFirstChild("TrunkPrompt", true) then
		return
	end
	local _, size = m:GetBoundingBox()
	local lid = Instance.new("Part")
	lid.Name = "BootLid"
	lid.Size = Vector3.new(math.max(size.X * 0.7, 2), 0.2, 2)
	lid.CFrame = cframe * CFrame.new(0, math.max(size.Y * 0.55, 2.5), math.max(size.Z / 2 - 1, 1))
	lid.Transparency = 1
	lid.Anchored = true
	lid.CanCollide = false
	lid.CanQuery = false
	lid.CanTouch = false
	lid.Parent = m
	local bootPrompt = Instance.new("ProximityPrompt")
	bootPrompt.Name = "TrunkPrompt"
	bootPrompt.ActionText = "Search boot"
	bootPrompt.ObjectText = "Car"
	bootPrompt.HoldDuration = 1.5
	bootPrompt.MaxActivationDistance = 8
	bootPrompt.RequiresLineOfSight = false
	bootPrompt.Enabled = false
	bootPrompt.Parent = lid
end

function Kit.car(parent: Instance, cframe: CFrame, color: Color3?, rusty: boolean?)
	local cars = if Kit.activeSet and #Kit.activeSet.Cars > 0 then Kit.activeSet.Cars else carTemplates
	if #cars > 0 then
		local template: CarTemplate = Kit.pick(cars)
		local m = template.Model:Clone()
		m.Name = "Car"
		m:PivotTo(cframe * template.Offset)
		Kit.addBoot(m, cframe)
		m.Parent = parent
		table.insert(Kit.toSettle, { Model = m, Ground = cframe, Feet = Kit.CarWheels })
		return m
	end
	local m = Kit.model("Car", parent)
	local paint = color or Kit.pick({
		Color3.fromRGB(128, 38, 36),
		Color3.fromRGB(40, 58, 88),
		Color3.fromRGB(196, 196, 192),
		Color3.fromRGB(34, 36, 40),
		Color3.fromRGB(86, 96, 80),
		Color3.fromRGB(160, 142, 108),
		Color3.fromRGB(104, 110, 118),
		Color3.fromRGB(70, 82, 74),
	})
	local bodyMat = if rusty then M.CorrodedMetal else M.Metal
	local chrome = Color3.fromRGB(175, 178, 182)
	local dark = Color3.fromRGB(26, 26, 28)
	local trim = Color3.fromRGB(44, 44, 48)
	local glassColor = Color3.fromRGB(70, 88, 98)

	-- Lower body in pieces, so the wheel arches are open and the tyres show.
	-- Middle (between the arches), front and back ends.
	Kit.box(m, cframe * CFrame.new(0, 2.0, 0), Vector3.new(7, 1.6, 6.6), paint, bodyMat)
	Kit.box(m, cframe * CFrame.new(0, 2.05, -7), Vector3.new(7, 1.5, 1.2), paint, bodyMat)
	Kit.box(m, cframe * CFrame.new(0, 2.05, 7), Vector3.new(7, 1.5, 1.2), paint, bodyMat)
	-- Dark wheel wells behind the tyres.
	for _, z in { -WHEEL_Z, WHEEL_Z } do
		Kit.box(m, cframe * CFrame.new(0, 2.0, z), Vector3.new(4.6, 1.6, 3.4), dark)
	end
	-- Shoulder line over the arches, full length.
	Kit.box(m, cframe * CFrame.new(0, 3.1, 0), Vector3.new(7, 0.6, 15.2), paint, bodyMat)
	-- Black sills under the doors.
	for _, x in { -1, 1 } do
		Kit.ghost(Kit.box(m, cframe * CFrame.new(x * 3.45, 1.35, 0), Vector3.new(0.2, 0.3, 6.4), trim))
	end
	-- Bonnet and boot.
	Kit.box(m, cframe * CFrame.new(0, 3.55, -5.25) * CFrame.Angles(math.rad(-3), 0, 0), Vector3.new(6.8, 0.35, 4.7), paint, bodyMat)
	local lid = Kit.box(m, cframe * CFrame.new(0, 3.55, 5.7), Vector3.new(6.8, 0.35, 3.6), paint, bodyMat)
	-- The boot can hold loot (about 2 cars in 10 each game; server/CarTrunks.luau).
	lid.Name = "BootLid"
	-- Opens upward on a hinge at its front edge (next to the rear window). Stored relative to
	-- the closed lid, because cars are moved onto the ground after the map is built.
	local openLid = cframe * CFrame.new(0, 3.55, 3.9) * CFrame.Angles(math.rad(70), 0, 0) * CFrame.new(0, 0, 1.8)
	lid:SetAttribute("OpenOffset", lid.CFrame:ToObjectSpace(openLid))
	local bootPrompt = Instance.new("ProximityPrompt")
	bootPrompt.Name = "TrunkPrompt"
	bootPrompt.ActionText = "Search boot"
	bootPrompt.ObjectText = "Car"
	bootPrompt.HoldDuration = 1.5
	bootPrompt.MaxActivationDistance = 8
	bootPrompt.RequiresLineOfSight = false
	bootPrompt.Enabled = false
	bootPrompt.Parent = lid
	-- Cabin and roof.
	Kit.box(m, cframe * CFrame.new(0, 4.45, 0.7), Vector3.new(6.2, 1.9, 5.6), paint, bodyMat)
	Kit.box(m, cframe * CFrame.new(0, 5.5, 0.7), Vector3.new(6.0, 0.25, 5.2), paint:Lerp(Color3.new(0, 0, 0), 0.15), bodyMat)
	-- Windows: windscreen, rear and sides (glass sits just proud of the cabin).
	-- Both lean in over the cabin (they used to lean outwards and stick out past it).
	-- From the back of the bonnet (y 3.7, z -3.0) up to the front of the roof (y 5.45, z -2.15).
	local ws = Kit.box(m, cframe * CFrame.new(0, 4.575, -2.575) * CFrame.Angles(math.rad(26), 0, 0), Vector3.new(5.8, 1.95, 0.15), glassColor, M.Glass)
	ws.Transparency = 0.3
	ws.Reflectance = 0
	-- From the boot (y 3.7, z 4.6) up to the back of the roof (y 5.45, z 3.4).
	local rear = Kit.box(m, cframe * CFrame.new(0, 4.575, 4.0) * CFrame.Angles(math.rad(-34), 0, 0), Vector3.new(5.8, 2.1, 0.15), glassColor, M.Glass)
	rear.Transparency = 0.3
	rear.Reflectance = 0
	for _, x in { -3.12, 3.12 } do
		for _, z in { -0.7, 2.1 } do
			Kit.ghost(Kit.box(m, cframe * CFrame.new(x, 4.6, z), Vector3.new(0.1, 1.3, 2.4), glassColor, M.Glass)).Transparency = 0.25
		end
		-- Pillar between the side windows.
		Kit.ghost(Kit.box(m, cframe * CFrame.new(x * 1.01, 4.6, 0.7), Vector3.new(0.1, 1.3, 0.35), trim))
		-- Door lines and handles.
		Kit.ghost(Kit.box(m, cframe * CFrame.new(x * 1.125, 2.6, 0.7), Vector3.new(0.06, 1.8, 0.08), dark))
		Kit.ghost(Kit.box(m, cframe * CFrame.new(x * 1.125, 2.6, -3.1), Vector3.new(0.06, 1.8, 0.08), dark))
		Kit.ghost(Kit.box(m, cframe * CFrame.new(x * 1.13, 3.0, -2.1), Vector3.new(0.12, 0.16, 0.6), chrome, M.Metal))
		Kit.ghost(Kit.box(m, cframe * CFrame.new(x * 1.13, 3.0, 1.6), Vector3.new(0.12, 0.16, 0.6), chrome, M.Metal))
		-- Mirror.
		Kit.ghost(Kit.box(m, cframe * CFrame.new(x * 1.17, 3.9, -2.3), Vector3.new(0.5, 0.45, 0.3), paint, bodyMat))
	end
	-- Bumpers, grille, number plates and lights.
	Kit.box(m, cframe * CFrame.new(0, 1.6, -7.75), Vector3.new(7.2, 0.7, 0.5), if rusty then trim else chrome, M.Metal)
	Kit.box(m, cframe * CFrame.new(0, 1.6, 7.75), Vector3.new(7.2, 0.7, 0.5), if rusty then trim else chrome, M.Metal)
	Kit.ghost(Kit.box(m, cframe * CFrame.new(0, 2.55, -7.62), Vector3.new(3.2, 0.8, 0.1), dark, M.DiamondPlate))
	Kit.ghost(Kit.box(m, cframe * CFrame.new(0, 1.6, -8.02), Vector3.new(1.8, 0.45, 0.06), Color3.fromRGB(225, 220, 200)))
	Kit.ghost(Kit.box(m, cframe * CFrame.new(0, 1.6, 8.02), Vector3.new(1.8, 0.45, 0.06), Color3.fromRGB(225, 200, 60)))
	for _, x in { -2.6, 2.6 } do
		Kit.ghost(Kit.box(m, cframe * CFrame.new(x, 2.55, -7.62), Vector3.new(1.3, 0.6, 0.1), Color3.fromRGB(225, 222, 205), M.Glass))
		Kit.ghost(Kit.box(m, cframe * CFrame.new(x, 2.55, 7.62), Vector3.new(1.3, 0.5, 0.1), Color3.fromRGB(140, 30, 30), M.Glass))
	end
	-- Wheels: tyre, rim and hub, sitting on the ground in the open arches.
	for _, w in Kit.CarWheels do
		local wheel = cframe * CFrame.new(w.X, WHEEL_R, w.Z)
		local s = math.sign(w.X)
		Kit.log(m, wheel, 1.1, WHEEL_R * 2, dark, M.Rubber)
		Kit.ghost(Kit.log(m, wheel * CFrame.new(s * 0.08, 0, 0), 1.05, WHEEL_R * 1.2, if rusty then Color3.fromRGB(110, 80, 60) else chrome, M.Metal))
		Kit.ghost(Kit.log(m, wheel * CFrame.new(s * 0.14, 0, 0), 1.0, 0.5, Color3.fromRGB(80, 80, 84), M.Metal))
	end
	-- Finer detail (FREDO: "more polished"): own random numbers so the island stays the same.
	local deco = Random.new(math.floor(cframe.X * 5.7 + cframe.Z * 11.3))
	local rubber = Color3.fromRGB(22, 22, 24)
	-- Wipers on the windscreen.
	for _, x in { -1.4, 1.2 } do
		Kit.ghost(Kit.box(m, cframe * CFrame.new(x, 3.95, -3.05) * CFrame.Angles(math.rad(26), 0, math.rad(12)), Vector3.new(2.4, 0.1, 0.12), rubber))
	end
	-- Rubber seal round the side windows and a black strip along the roof edge.
	for _, x in { -3.1, 3.1 } do
		Kit.ghost(Kit.box(m, cframe * CFrame.new(x, 5.32, 0.7), Vector3.new(0.12, 0.14, 5.4), rubber))
		Kit.ghost(Kit.box(m, cframe * CFrame.new(x, 3.88, 0.7), Vector3.new(0.12, 0.12, 5.4), rubber))
		-- Side indicator by the front wheel.
		Kit.ghost(Kit.box(m, cframe * CFrame.new(x * 1.13, 3.0, -5.6), Vector3.new(0.08, 0.2, 0.5), Color3.fromRGB(220, 140, 40), M.Glass))
	end
	-- Exhaust pipe under the back bumper.
	Kit.ghost(Kit.log(m, cframe * CFrame.new(2.2, 1.05, 7.9) * CFrame.Angles(0, math.rad(90), 0), 0.9, 0.35, Color3.fromRGB(70, 70, 72), M.Metal))
	-- Rounded bumper corners.
	for _, z in { -7.75, 7.75 } do
		for _, x in { -3.6, 3.6 } do
			Kit.ghost(Kit.cylinder(m, cframe * CFrame.new(x, 1.6, z), 0.7, 0.5, if rusty then trim else chrome, M.Metal))
		end
	end
	-- Fuel flap on one side.
	Kit.ghost(Kit.box(m, cframe * CFrame.new(-3.53, 3.05, 4.6), Vector3.new(0.06, 0.55, 0.55), paint:Lerp(Color3.new(0, 0, 0), 0.2), bodyMat))
	-- Some have an aerial, some roof bars.
	if deco:NextNumber() < 0.5 then
		Kit.ghost(Kit.box(m, cframe * CFrame.new(1.8, 6.4, 3.0) * CFrame.Angles(math.rad(-12), 0, 0), Vector3.new(0.08, 1.8, 0.08), rubber))
	end
	if deco:NextNumber() < 0.25 then
		for _, x in { -2.4, 2.4 } do
			Kit.ghost(Kit.box(m, cframe * CFrame.new(x, 5.8, 0.7), Vector3.new(0.25, 0.25, 4.8), Color3.fromRGB(40, 40, 44), M.Metal))
		end
	end
	-- Rust patches on rusty cars; a flat tyre now and then.
	if rusty then
		for _ = 1, 3 do
			Kit.ghost(Kit.box(m, cframe * CFrame.new(deco:NextNumber(-3, 3), 3.42, deco:NextNumber(-6, 6)), Vector3.new(deco:NextNumber(1, 2.2), 0.06, deco:NextNumber(1, 2.2)), Color3.fromRGB(120, 70, 45), M.CorrodedMetal))
		end
	end
	table.insert(Kit.toSettle, { Model = m, Ground = cframe, Feet = Kit.CarWheels })
	return m
end

-- Ground height under a car's four wheels, so it never sinks into a slope.
function Kit.carHeight(heightAt: (number, number) -> number, cframe: CFrame): number
	local best = -math.huge
	for _, corner in Kit.CarWheels do
		local p = cframe:PointToWorldSpace(corner)
		best = math.max(best, heightAt(p.X, p.Z))
	end
	return best
end

-- A tall street lamp. double = true gives it a second head facing the other way.
function Kit.lamp(parent: Instance, cframe: CFrame, double: boolean?)
	local pole = Color3.fromRGB(50, 55, 60)
	Kit.cylinder(parent, cframe * CFrame.new(0, 7, 0), 14, 0.6, pole, M.Metal)
	for _, side in (if double then { 1, -1 } else { 1 }) :: { number } do
		Kit.ghost(Kit.box(parent, cframe * CFrame.new(0, 14, -1.2 * side), Vector3.new(0.5, 0.5, 2.8), pole, M.Metal))
		Kit.ghost(Kit.box(parent, cframe * CFrame.new(0, 13.6, -2.4 * side), Vector3.new(1.4, 0.5, 1.4), Color3.fromRGB(255, 240, 190), M.Neon))
	end
end

-- A wooden fence from a to b (on the ground at those points).
Kit.Fences = false -- FREDO: no small fences anywhere on the map.

function Kit.fence(parent: Instance, a: Vector3, b: Vector3, color: Color3?)
	if not Kit.Fences then
		return
	end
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

---------------------------------------------------------------------------
-- More props: signs, trucks, farm and shop bits, greenhouses, water towers
---------------------------------------------------------------------------

-- A flat board with big painted letters on its front (-Z) face.
function Kit.sign(parent: Instance, cframe: CFrame, size: Vector3, text: string, background: Color3, textColor: Color3?): Part
	local board = Kit.box(parent, cframe, size, background, M.SmoothPlastic)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.LightInfluence = 1
	gui.MaxDistance = 400
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = textColor or Color3.fromRGB(240, 236, 225)
	label.Parent = gui
	return board
end

-- A box lorry: cab at the front (-Z), an open cargo box at the back you can walk into.
local TRUCK_WHEELS = {
	Vector3.new(-3.5, 0, -8),
	Vector3.new(3.5, 0, -8),
	Vector3.new(-3.5, 0, 5),
	Vector3.new(3.5, 0, 5),
	Vector3.new(-3.5, 0, 8.6),
	Vector3.new(3.5, 0, 8.6),
}
function Kit.truck(parent: Instance, cframe: CFrame, tier: string?, color: Color3?)
	local m = Kit.model("Truck", parent)
	local cab = color or Kit.pick({ Color3.fromRGB(150, 50, 44), Color3.fromRGB(50, 70, 100), Color3.fromRGB(200, 200, 196), Color3.fromRGB(80, 95, 75) })
	local dark = Color3.fromRGB(28, 28, 30)
	local glassColor = Color3.fromRGB(70, 88, 98)
	local boxColor = Color3.fromRGB(210, 208, 200)
	-- Chassis and cab.
	Kit.box(m, cframe * CFrame.new(0, 1.9, 0.5), Vector3.new(6, 0.8, 22), dark, M.Metal)
	Kit.box(m, cframe * CFrame.new(0, 4.8, -8.2), Vector3.new(8, 5, 6), cab, M.Metal)
	Kit.box(m, cframe * CFrame.new(0, 7.45, -8.2), Vector3.new(7.6, 0.3, 5.6), cab:Lerp(Color3.new(), 0.2), M.Metal)
	Kit.ghost(Kit.box(m, cframe * CFrame.new(0, 5.9, -11.22), Vector3.new(7, 2.2, 0.1), glassColor, M.Glass)).Transparency = 0.25
	for _, x in { -4.02, 4.02 } do
		Kit.ghost(Kit.box(m, cframe * CFrame.new(x, 5.9, -8.6), Vector3.new(0.1, 1.8, 2.8), glassColor, M.Glass)).Transparency = 0.25
		Kit.ghost(Kit.box(m, cframe * CFrame.new(x * 1.08, 5.6, -10.6), Vector3.new(0.3, 1.2, 0.3), dark, M.Metal)) -- mirror
	end
	Kit.box(m, cframe * CFrame.new(0, 2.6, -11.45), Vector3.new(8.2, 1, 0.6), Color3.fromRGB(60, 60, 64), M.Metal)
	Kit.ghost(Kit.box(m, cframe * CFrame.new(0, 3.8, -11.25), Vector3.new(4, 1.2, 0.1), dark, M.DiamondPlate))
	for _, x in { -3.1, 3.1 } do
		Kit.ghost(Kit.box(m, cframe * CFrame.new(x, 3.6, -11.25), Vector3.new(1.2, 0.6, 0.1), Color3.fromRGB(225, 222, 205), M.Glass))
	end
	-- Cargo box, open at the back.
	Kit.box(m, cframe * CFrame.new(0, 2.6, 3.5), Vector3.new(8.4, 0.5, 16), boxColor, M.Metal)
	Kit.box(m, cframe * CFrame.new(0, 11.6, 3.5), Vector3.new(8.4, 0.4, 16), boxColor, M.Metal)
	Kit.box(m, cframe * CFrame.new(-4, 7.1, 3.5), Vector3.new(0.4, 8.6, 16), boxColor, M.Metal)
	Kit.box(m, cframe * CFrame.new(4, 7.1, 3.5), Vector3.new(0.4, 8.6, 16), boxColor, M.Metal)
	Kit.box(m, cframe * CFrame.new(0, 7.1, -4.3), Vector3.new(8.4, 8.6, 0.4), boxColor, M.Metal)
	Kit.ghost(Kit.box(m, cframe * CFrame.new(0, 2.2, 11.6), Vector3.new(8.4, 0.5, 0.4), Color3.fromRGB(180, 150, 40), M.Metal)) -- rear step
	-- Wheels.
	for _, w in TRUCK_WHEELS do
		local wheel = cframe * CFrame.new(w.X, 1.6, w.Z)
		Kit.log(m, wheel, 1.3, 3.2, dark, M.Rubber)
		Kit.ghost(Kit.log(m, wheel * CFrame.new(math.sign(w.X) * 0.1, 0, 0), 1.2, 1.8, Color3.fromRGB(150, 150, 155), M.Metal))
	end
	if tier then
		Kit.addSpot((cframe * CFrame.new(0, 4, 6)).Position, tier)
	end
	table.insert(Kit.toSettle, { Model = m, Ground = cframe, Feet = TRUCK_WHEELS })
	return m
end

-- A big wheelie bin for shops and yards.
function Kit.dumpster(parent: Instance, cframe: CFrame)
	local color = Kit.pick({ Color3.fromRGB(50, 80, 60), Color3.fromRGB(60, 70, 90), Color3.fromRGB(90, 60, 50) })
	Kit.box(parent, cframe * CFrame.new(0, 2.1, 0), Vector3.new(6, 3.4, 3.6), color, M.Metal)
	Kit.box(parent, cframe * CFrame.new(0, 3.95, 0.1) * CFrame.Angles(math.rad(-6), 0, 0), Vector3.new(6.2, 0.3, 3.9), Color3.fromRGB(35, 35, 38), M.Plastic)
	for _, x in { -2.4, 2.4 } do
		Kit.ghost(Kit.log(parent, cframe * CFrame.new(x, 0.25, 1.2), 0.4, 0.5, Color3.fromRGB(20, 20, 20), M.Rubber))
	end
end

-- A wooden pallet stacked with cardboard boxes.
function Kit.pallet(parent: Instance, cframe: CFrame)
	Kit.box(parent, cframe * CFrame.new(0, 0.3, 0), Vector3.new(4.4, 0.6, 4.4), Color3.fromRGB(150, 120, 85), M.WoodPlanks)
	local layers = rng:NextInteger(1, 3)
	for y = 0, layers - 1 do
		for _, x in { -1.05, 1.05 } do
			for _, z in { -1.05, 1.05 } do
				if rng:NextNumber() < 0.85 then
					Kit.box(parent, cframe * CFrame.new(x, 1.6 + y * 2, z), Vector3.new(2, 2, 2), Color3.fromRGB(170 + rng:NextInteger(-12, 12), 140, 98), M.Cardboard)
				end
			end
		end
	end
end

-- A shopping trolley (decoration: you walk through it).
function Kit.trolley(parent: Instance, cframe: CFrame)
	local metal = Color3.fromRGB(165, 168, 172)
	local basket = Kit.ghost(Kit.box(parent, cframe * CFrame.new(0, 2.4, 0), Vector3.new(2, 1.6, 3), metal, M.Metal))
	basket.Transparency = 0.35
	Kit.ghost(Kit.box(parent, cframe * CFrame.new(0, 1, 0), Vector3.new(1.8, 0.15, 2.8), metal, M.Metal))
	Kit.ghost(Kit.box(parent, cframe * CFrame.new(0, 3.4, 1.7), Vector3.new(2.2, 0.25, 0.25), Color3.fromRGB(170, 50, 45), M.Plastic))
end

-- A trolley bay in a car park, with a few trolleys in it.
function Kit.trolleyBay(parent: Instance, cframe: CFrame)
	local m = Kit.model("TrolleyBay", parent)
	local metal = Color3.fromRGB(150, 155, 160)
	for _, x in { -1.8, 1.8 } do
		Kit.box(m, cframe * CFrame.new(x, 1.8, 0), Vector3.new(0.3, 0.3, 12), metal, M.Metal)
		for _, z in { -6, 6 } do
			Kit.box(m, cframe * CFrame.new(x, 0.9, z), Vector3.new(0.3, 1.8, 0.3), metal, M.Metal)
		end
	end
	Kit.box(m, cframe * CFrame.new(0, 2.6, -6), Vector3.new(4, 1.2, 0.2), Color3.fromRGB(60, 100, 150), M.Plastic)
	for i = 0, rng:NextInteger(1, 3) do
		Kit.trolley(m, cframe * CFrame.new(0, 0, 4 - i * 2.4))
	end
end

-- A raised planter with bushes, and sometimes a small tree.
function Kit.planter(parent: Instance, cframe: CFrame, length: number, width: number, withTree: boolean?)
	Kit.box(parent, cframe * CFrame.new(0, 0.8, 0), Vector3.new(width, 1.6, length), C.Concrete, M.Concrete)
	Kit.box(parent, cframe * CFrame.new(0, 1.62, 0), Vector3.new(width - 0.8, 0.1, length - 0.8), Color3.fromRGB(80, 62, 46), M.Ground)
	for z = -length / 2 + 3, length / 2 - 3, 5 do
		Kit.bush(parent, (cframe * CFrame.new(rng:NextNumber(-0.5, 0.5), 1, z)).Position, rng:NextNumber(0.5, 0.75))
	end
	if withTree then
		Kit.oak(parent, (cframe * CFrame.new(0, 1.2, 0)).Position, rng:NextNumber(0.6, 0.75))
	end
end

-- A glass greenhouse. Every pane smashes when shot. Door on the -Z side.
function Kit.greenhouse(parent: Instance, cframe: CFrame, w: number, d: number, tier: string)
	local m = Kit.model("Greenhouse", parent)
	Kit.addFootprint(cframe, Vector3.new(w, 0, d))
	local frame = Color3.fromRGB(215, 218, 214)
	local wallH = 8
	local base = 0.8
	local rise = math.min(d * 0.32, 6)
	Kit.box(m, cframe * CFrame.new(0, base / 2, 0), Vector3.new(w + 0.6, base, d + 0.6), C.Concrete, M.Concrete)

	local function side(cf: CFrame, length: number, door: boolean)
		local n = math.max(1, math.round(length / 6))
		local pw = length / n
		for i = 0, n do
			Kit.box(m, cf * CFrame.new(-length / 2 + i * pw, base + wallH / 2, 0), Vector3.new(0.4, wallH, 0.4), frame, M.Metal)
		end
		for i = 0, n - 1 do
			if not (door and i == math.floor(n / 2)) then
				Kit.glass(m, cf * CFrame.new(-length / 2 + (i + 0.5) * pw, base + wallH / 2, 0), Vector3.new(pw - 0.4, wallH - 0.2, 0.2))
			end
		end
		Kit.box(m, cf * CFrame.new(0, base + wallH, 0), Vector3.new(length + 0.4, 0.4, 0.4), frame, M.Metal)
	end
	side(cframe * CFrame.new(0, 0, -d / 2), w, true)
	side(cframe * CFrame.new(0, 0, d / 2), w, false)
	side(cframe * CFrame.new(-w / 2, 0, 0) * CFrame.Angles(0, math.rad(90), 0), d, false)
	side(cframe * CFrame.new(w / 2, 0, 0) * CFrame.Angles(0, math.rad(90), 0), d, false)

	-- Glass roof: two slopes meeting at a ridge along X.
	local top = base + wallH
	local half = d / 2
	local angle = math.atan2(rise, half)
	local slope = math.sqrt(rise * rise + half * half)
	local n = math.max(1, math.round(w / 6))
	local pw = w / n
	for _, s in { -1, 1 } do
		local cf = cframe * CFrame.new(0, top + rise / 2, s * half / 2) * CFrame.Angles(s * angle, 0, 0)
		for i = 0, n - 1 do
			Kit.glass(m, cf * CFrame.new(-w / 2 + (i + 0.5) * pw, 0, 0), Vector3.new(pw - 0.3, 0.2, slope))
		end
		for i = 0, n do
			Kit.ghost(Kit.box(m, cf * CFrame.new(-w / 2 + i * pw, 0.15, 0), Vector3.new(0.3, 0.3, slope), frame, M.Metal))
		end
	end
	Kit.box(m, cframe * CFrame.new(0, top + rise, 0), Vector3.new(w + 0.4, 0.5, 0.5), frame, M.Metal)
	for _, x in { -w / 2, w / 2 } do
		for _, s in { -1, 1 } do
			local g = Kit.wedge(m, cframe * CFrame.new(x, top + rise / 2, s * half / 2) * CFrame.Angles(0, if s < 0 then 0 else math.pi, 0), Vector3.new(0.2, rise, half), Color3.fromRGB(170, 195, 205), M.Glass)
			g.Transparency = 0.55
		end
	end

	-- Potting tables with plants; loot sits between the pots.
	for _, x in { -w / 4, w / 4 } do
		local t = cframe * CFrame.new(x, base, 0)
		Kit.box(m, t * CFrame.new(0, 2.6, 0), Vector3.new(4, 0.4, d - 6), C.Wood, M.WoodPlanks)
		for _, z in { -(d - 7) / 2, (d - 7) / 2 } do
			Kit.box(m, t * CFrame.new(0, 1.2, z), Vector3.new(3.6, 2.4, 0.4), C.DarkWood, M.Wood)
		end
		for z = -(d - 8) / 2, (d - 8) / 2, 3 do
			if rng:NextNumber() < 0.7 then
				local pot = t * CFrame.new(rng:NextNumber(-1, 1), 3.3, z)
				Kit.ghost(Kit.cylinder(m, pot, 1, 1.2, Color3.fromRGB(160, 90, 60), M.Slate))
				Kit.ghost(Kit.ball(m, (pot * CFrame.new(0, 1, 0)).Position, rng:NextNumber(1.2, 2), leafColor(), M.LeafyGrass))
			end
		end
		Kit.addSpot((t * CFrame.new(0, 3.4, 0)).Position, tier)
	end
	return m
end

-- A tall water tower with a ladder and a walkway around the tank. Great lookout.
function Kit.waterTower(parent: Instance, cframe: CFrame, tier: string)
	local m = Kit.model("WaterTower", parent)
	Kit.addFootprint(cframe, Vector3.new(20, 0, 20))
	local metal = Color3.fromRGB(120, 124, 128)
	local tankColor = Kit.pick({ Color3.fromRGB(150, 160, 165), Color3.fromRGB(170, 150, 120), Color3.fromRGB(120, 140, 130) })
	local legH = 28
	for _, x in { -6, 6 } do
		for _, z in { -6, 6 } do
			Kit.box(m, cframe * CFrame.new(x, legH / 2, z), Vector3.new(1.2, legH, 1.2), metal, M.Metal)
		end
	end
	-- Cross bracing on each side.
	local brace = math.sqrt(12 * 12 + 14 * 14)
	local tilt = math.atan2(14, 12)
	for _, yaw in { 0, 90, 180, 270 } do
		local side = cframe * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.new(0, 0, -6)
		for _, y in { 7, 21 } do
			Kit.ghost(Kit.box(m, side * CFrame.new(0, y, 0) * CFrame.Angles(0, 0, tilt), Vector3.new(brace, 0.4, 0.4), metal, M.Metal))
			Kit.ghost(Kit.box(m, side * CFrame.new(0, y, 0) * CFrame.Angles(0, 0, -tilt), Vector3.new(brace, 0.4, 0.4), metal, M.Metal))
		end
	end
	-- Walkway with a railing, open where the ladder arrives.
	Kit.box(m, cframe * CFrame.new(0, legH + 0.4, 0), Vector3.new(20, 0.8, 20), metal, M.DiamondPlate)
	Kit.box(m, cframe * CFrame.new(0, legH + 2.3, 9.8), Vector3.new(20, 3, 0.4), metal, M.Metal)
	for _, x in { -9.8, 9.8 } do
		Kit.box(m, cframe * CFrame.new(x, legH + 2.3, 0), Vector3.new(0.4, 3, 20), metal, M.Metal)
	end
	for _, x in { -6.5, 6.5 } do
		Kit.box(m, cframe * CFrame.new(x, legH + 2.3, -9.8), Vector3.new(7, 3, 0.4), metal, M.Metal)
	end
	-- The tank and its roof.
	Kit.cylinder(m, cframe * CFrame.new(0, legH + 7.8, 0), 14, 13, tankColor, M.Metal)
	Kit.cylinder(m, cframe * CFrame.new(0, legH + 15.3, 0), 1, 13.6, metal, M.Metal)
	Kit.cylinder(m, cframe * CFrame.new(0, legH + 16.4, 0), 1.2, 9, metal, M.Metal)
	Kit.cylinder(m, cframe * CFrame.new(0, legH + 17.5, 0), 1, 4, metal, M.Metal)
	local ladder = Instance.new("TrussPart")
	ladder.Anchored = true
	ladder.Size = Vector3.new(2, legH + 2, 2)
	ladder.CFrame = cframe * CFrame.new(0, (legH + 2) / 2, -11)
	ladder.Color = metal
	ladder.Parent = m
	Kit.addSpot((cframe * CFrame.new(-8, legH + 1.8, 0)).Position, tier)
	Kit.addSpot((cframe * CFrame.new(8, legH + 1.8, 0)).Position, tier)
	return m
end

-- A grain silo.
function Kit.silo(parent: Instance, cframe: CFrame, height: number?)
	local h = height or 26
	local color = Kit.pick({ Color3.fromRGB(170, 172, 168), Color3.fromRGB(150, 70, 55), Color3.fromRGB(190, 180, 160) })
	Kit.cylinder(parent, cframe * CFrame.new(0, h / 2, 0), h, 12, color, M.Metal)
	Kit.ball(parent, (cframe * CFrame.new(0, h, 0)).Position, 12, Color3.fromRGB(150, 152, 150), M.Metal)
	for y = 4, h - 2, 5 do
		Kit.ghost(Kit.cylinder(parent, cframe * CFrame.new(0, y, 0), 0.3, 12.2, Color3.fromRGB(100, 100, 104), M.Metal))
	end
end

-- An old tractor. Front faces -Z.
local TRACTOR_WHEELS = { Vector3.new(-3.2, 0, 2.4), Vector3.new(3.2, 0, 2.4), Vector3.new(-2.6, 0, -3.6), Vector3.new(2.6, 0, -3.6) }
-- Quarry machines, built to real proportions (FREDO: the old yellow boxes looked like toys).
local MACHINE_YELLOW = Color3.fromRGB(196, 158, 52)
local MACHINE_DARK = Color3.fromRGB(32, 32, 34)
local MACHINE_STEEL = Color3.fromRGB(92, 94, 98)

local function machineGlass(parent: Instance, cf: CFrame, size: Vector3)
	local g = Kit.box(parent, cf, size, Color3.fromRGB(60, 78, 88), M.Glass)
	g.Transparency = 0.35
	g.CastShadow = false
	return g
end

-- A tyre with a hub, lying along the cframe's X axis.
local function machineWheel(parent: Instance, cf: CFrame, width: number, diameter: number)
	Kit.log(parent, cf, width, diameter, MACHINE_DARK, M.Rubber)
	Kit.ghost(Kit.log(parent, cf, width + 0.1, diameter * 0.5, MACHINE_YELLOW, M.Metal))
	Kit.ghost(Kit.log(parent, cf, width + 0.2, diameter * 0.18, MACHINE_STEEL, M.Metal))
end

-- A tracked excavator: tracks with rollers, turntable, cab with glass, engine deck,
-- counterweight, two-part boom and a toothed bucket resting on the ground.
function Kit.excavator(parent: Instance, cframe: CFrame)
	local m = Kit.model("Excavator", parent)
	-- Undercarriage: two tracks joined by a centre frame.
	for _, x in { -4.2, 4.2 } do
		Kit.box(m, cframe * CFrame.new(x, 1.5, 0), Vector3.new(2.6, 2.6, 15), MACHINE_DARK, M.Metal)
		for z = -6, 6, 2 do
			Kit.ghost(Kit.box(m, cframe * CFrame.new(x, 2.85, z), Vector3.new(2.7, 0.15, 1.2), Color3.fromRGB(45, 45, 46), M.DiamondPlate))
		end
		for _, z in { -7.4, 7.4 } do
			Kit.log(m, cframe * CFrame.new(x, 1.5, z), 2.7, 2.6, MACHINE_DARK, M.Metal)
		end
		for z = -4.5, 4.5, 3 do
			Kit.ghost(Kit.log(m, cframe * CFrame.new(x + (if x > 0 then 1.35 else -1.35), 0.9, z), 0.2, 1.1, MACHINE_STEEL, M.Metal))
		end
	end
	Kit.box(m, cframe * CFrame.new(0, 2.1, 0), Vector3.new(6, 1.6, 8), MACHINE_DARK, M.Metal)
	Kit.cylinder(m, cframe * CFrame.new(0, 3.2, 0), 0.8, 6.5, MACHINE_STEEL, M.Metal)
	-- Upper body (turned a little, like it stopped mid-swing).
	local top = cframe * CFrame.new(0, 3.6, 0) * CFrame.Angles(0, math.rad(Kit.freshRng:NextNumber(-25, 25)), 0)
	Kit.box(m, top * CFrame.new(0, 1.6, 1), Vector3.new(8.4, 3.2, 10), MACHINE_YELLOW, M.Metal)
	Kit.box(m, top * CFrame.new(0, 1.9, 6.4), Vector3.new(8.4, 3.8, 1.6), MACHINE_DARK, M.Metal) -- counterweight
	Kit.ghost(Kit.box(m, top * CFrame.new(1.4, 3.3, 3), Vector3.new(4.5, 0.3, 4.6), MACHINE_DARK, M.DiamondPlate)) -- engine deck
	Kit.ghost(Kit.cylinder(m, top * CFrame.new(2.6, 4.4, 4.2), 2, 0.45, MACHINE_DARK, M.Metal)) -- exhaust
	for _, z in { 1.8, 3.2, 4.6 } do
		Kit.ghost(Kit.box(m, top * CFrame.new(4.22, 1.8, z), Vector3.new(0.1, 1.6, 0.25), MACHINE_DARK, M.Metal)) -- vents
	end
	-- Cab on the left front, with glass all round.
	local cab = top * CFrame.new(-2.3, 3.2, -2.2)
	Kit.box(m, cab * CFrame.new(0, 2.1, 0), Vector3.new(3.4, 4.2, 4.4), MACHINE_YELLOW, M.Metal)
	machineGlass(m, cab * CFrame.new(0, 2.5, -2.22), Vector3.new(2.9, 3, 0.1))
	machineGlass(m, cab * CFrame.new(-1.72, 2.5, -0.2), Vector3.new(0.1, 2.6, 3.4))
	machineGlass(m, cab * CFrame.new(1.72, 2.5, -0.2), Vector3.new(0.1, 2.6, 3.4))
	Kit.box(m, cab * CFrame.new(0, 4.3, 0), Vector3.new(3.6, 0.25, 4.6), MACHINE_DARK, M.Metal)
	Kit.ghost(Kit.box(m, cab * CFrame.new(-1.8, 1.4, 1.6), Vector3.new(0.12, 0.12, 2.6), MACHINE_DARK, M.Metal)) -- handrail
	-- Boom up and out, the arm down to the bucket.
	local root = top * CFrame.new(0.9, 2.6, -3.6)
	local boomLength = 12
	local boom = root * CFrame.Angles(math.rad(38), 0, 0)
	Kit.box(m, boom * CFrame.new(0, 0, -boomLength / 2), Vector3.new(1.6, 1.8, boomLength), MACHINE_YELLOW, M.Metal)
	local elbow = boom * CFrame.new(0, 0, -boomLength)
	Kit.ghost(Kit.log(m, elbow, 2, 1.4, MACHINE_STEEL, M.Metal))
	-- Hydraulic ram under the boom.
	Kit.ghost(Kit.box(m, root * CFrame.new(0, -1.2, -1) * CFrame.Angles(math.rad(48), 0, 0) * CFrame.new(0, 0, -3.5), Vector3.new(0.6, 0.6, 7), MACHINE_STEEL, M.Metal))
	local armLength = 8.5
	local arm = CFrame.new(elbow.Position) * (top - top.Position) * CFrame.Angles(math.rad(-70), 0, 0)
	Kit.box(m, arm * CFrame.new(0, 0, -armLength / 2), Vector3.new(1.3, 1.4, armLength), MACHINE_YELLOW, M.Metal)
	local wrist = arm * CFrame.new(0, 0, -armLength)
	-- Bucket: back plate, sides and teeth.
	local bucket = CFrame.new(wrist.Position) * (top - top.Position) * CFrame.Angles(math.rad(20), 0, 0)
	Kit.box(m, bucket * CFrame.new(0, -0.8, 0.6), Vector3.new(3.4, 2.4, 0.3), MACHINE_DARK, M.Metal)
	Kit.box(m, bucket * CFrame.new(0, -1.95, -0.4), Vector3.new(3.4, 0.3, 2.2), MACHINE_DARK, M.Metal)
	for _, x in { -1.6, 1.6 } do
		Kit.box(m, bucket * CFrame.new(x, -1, -0.3), Vector3.new(0.2, 2.2, 2), MACHINE_DARK, M.Metal)
	end
	for x = -1.2, 1.2, 0.8 do
		Kit.ghost(Kit.wedge(m, bucket * CFrame.new(x, -1.95, -1.8) * CFrame.Angles(0, math.pi, 0), Vector3.new(0.35, 0.3, 0.6), MACHINE_STEEL, M.Metal))
	end
	return m
end

-- A rigid dump truck: big tyres, cab on the left, a tipper body with a canopy over the cab.
function Kit.haulTruck(parent: Instance, cframe: CFrame)
	local m = Kit.model("HaulTruck", parent)
	-- Chassis.
	Kit.box(m, cframe * CFrame.new(0, 3.2, 0), Vector3.new(5, 1.4, 20), MACHINE_DARK, M.Metal)
	for _, z in { -6.5, 6 } do
		for _, x in { -4.6, 4.6 } do
			machineWheel(m, cframe * CFrame.new(x, 3, z), 2.4, 6)
		end
	end
	-- Front: engine and radiator grille, bumper, ladder.
	Kit.box(m, cframe * CFrame.new(0, 5.6, -8.4), Vector3.new(6, 4, 4), MACHINE_YELLOW, M.Metal)
	Kit.ghost(Kit.box(m, cframe * CFrame.new(0, 5.6, -10.45), Vector3.new(4.6, 3, 0.15), MACHINE_DARK, M.DiamondPlate))
	Kit.box(m, cframe * CFrame.new(0, 3.4, -10.6), Vector3.new(9, 0.8, 0.8), MACHINE_DARK, M.Metal)
	Kit.box(m, cframe * CFrame.new(0, 7.8, -9), Vector3.new(11, 0.35, 4.4), MACHINE_YELLOW, M.DiamondPlate) -- deck
	for y = 4, 7.5, 0.9 do
		Kit.ghost(Kit.box(m, cframe * CFrame.new(-3.4, y, -10.9) * CFrame.Angles(0, 0, 0.35), Vector3.new(1.4, 0.12, 0.3), MACHINE_STEEL, M.Metal))
	end
	-- Cab on the left of the deck.
	local cab = cframe * CFrame.new(-3.2, 8, -9)
	Kit.box(m, cab * CFrame.new(0, 1.8, 0.4), Vector3.new(3.6, 3.6, 3.4), MACHINE_YELLOW, M.Metal)
	machineGlass(m, cab * CFrame.new(0, 2.2, -1.32), Vector3.new(3.1, 2.2, 0.1))
	machineGlass(m, cab * CFrame.new(-1.82, 2.2, 0.4), Vector3.new(0.1, 2, 2.8))
	-- Rails round the deck.
	for _, x in { -5.4, 5.4 } do
		Kit.ghost(Kit.box(m, cframe * CFrame.new(x, 9.2, -9), Vector3.new(0.12, 0.12, 4.2), MACHINE_DARK, M.Metal))
	end
	-- Tipper body: floor, sloped sides, raised front with canopy over the cab.
	local body = cframe * CFrame.new(0, 6.6, 3)
	Kit.box(m, body * CFrame.new(0, 0, 0), Vector3.new(10.4, 0.6, 15), MACHINE_YELLOW, M.Metal)
	for _, x in { -5, 5 } do
		Kit.box(m, body * CFrame.new(x, 2.1, 0) * CFrame.Angles(0, 0, math.rad(x > 0 and -8 or 8)), Vector3.new(0.5, 4.4, 15), MACHINE_YELLOW, M.Metal)
		for z = -6, 6, 3 do
			Kit.ghost(Kit.box(m, body * CFrame.new(x * 1.06, 2.2, z), Vector3.new(0.3, 4.2, 0.4), MACHINE_YELLOW:Lerp(Color3.new(0, 0, 0), 0.2), M.Metal))
		end
	end
	Kit.box(m, body * CFrame.new(0, 2.6, -7.3), Vector3.new(10.4, 5.4, 0.5), MACHINE_YELLOW, M.Metal)
	Kit.box(m, body * CFrame.new(0, 5.4, -9.6), Vector3.new(11, 0.4, 5), MACHINE_YELLOW, M.Metal) -- canopy
	-- A load of gravel in the back.
	Kit.ghost(Kit.box(m, body * CFrame.new(0, 1.2, 0.5) * CFrame.Angles(0, 0, 0), Vector3.new(9.2, 1.8, 12), Color3.fromRGB(150, 136, 112), M.Pebble))
	return m
end

function Kit.tractor(parent: Instance, cframe: CFrame)
	local m = Kit.model("Tractor", parent)
	local paint = Kit.pick({ Color3.fromRGB(140, 45, 40), Color3.fromRGB(60, 95, 55), Color3.fromRGB(170, 140, 50) })
	local dark = Color3.fromRGB(28, 28, 30)
	Kit.box(m, cframe * CFrame.new(0, 3.4, -1.5), Vector3.new(3.4, 2.6, 8), paint, M.Metal)
	Kit.box(m, cframe * CFrame.new(0, 4.4, 2.6), Vector3.new(4.4, 0.4, 3.4), dark, M.Metal)
	Kit.ghost(Kit.box(m, cframe * CFrame.new(0, 5.4, 3.2), Vector3.new(1.6, 1.6, 0.4), dark, M.Leather)) -- seat
	for _, x in { -2, 2 } do
		for _, z in { 1.2, 4 } do
			Kit.box(m, cframe * CFrame.new(x, 6.5, z), Vector3.new(0.3, 4, 0.3), dark, M.Metal)
		end
	end
	Kit.box(m, cframe * CFrame.new(0, 8.6, 2.6), Vector3.new(4.6, 0.3, 3.6), paint, M.Metal)
	Kit.ghost(Kit.cylinder(m, cframe * CFrame.new(0.9, 5.8, -3.6), 2.4, 0.5, dark, M.Metal)) -- exhaust
	for _, w in TRACTOR_WHEELS do
		local big = w.Z > 0
		local r = if big then 2.6 else 1.4
		Kit.log(m, cframe * CFrame.new(w.X, r, w.Z), if big then 1.6 else 1, r * 2, dark, M.Rubber)
		Kit.ghost(Kit.log(m, cframe * CFrame.new(w.X + math.sign(w.X) * 0.1, r, w.Z), if big then 1.5 else 0.9, r * 1.1, Color3.fromRGB(190, 160, 50), M.Metal))
	end
	table.insert(Kit.toSettle, { Model = m, Ground = cframe, Feet = TRACTOR_WHEELS })
	return m
end

-- A pile of old tyres.
function Kit.tyrePile(parent: Instance, cframe: CFrame)
	for i = 0, rng:NextInteger(2, 5) do
		local cf = cframe * CFrame.new(rng:NextNumber(-0.4, 0.4), 0.5 + i * 1, rng:NextNumber(-0.4, 0.4))
		Kit.cylinder(parent, cf, 1, 3.4, Color3.fromRGB(30, 30, 32), M.Rubber)
	end
end

-- A bus shelter with a breakable glass back, a bench and a sign.
function Kit.busStop(parent: Instance, cframe: CFrame)
	local m = Kit.model("BusStop", parent)
	local metal = Color3.fromRGB(70, 74, 80)
	for _, x in { -4.5, 4.5 } do
		Kit.box(m, cframe * CFrame.new(x, 4, 1.4), Vector3.new(0.4, 8, 0.4), metal, M.Metal)
	end
	Kit.box(m, cframe * CFrame.new(0, 8.1, 0.4), Vector3.new(10, 0.3, 3.6), metal, M.Metal)
	Kit.glass(m, cframe * CFrame.new(0, 4.4, 1.4), Vector3.new(8.6, 6.8, 0.2))
	Kit.box(m, cframe * CFrame.new(0, 1.6, 0.8), Vector3.new(7, 0.3, 1.2), C.Wood, M.WoodPlanks)
	Kit.box(m, cframe * CFrame.new(5.6, 4.5, -0.6), Vector3.new(0.3, 9, 0.3), metal, M.Metal)
	Kit.ghost(Kit.cylinder(m, cframe * CFrame.new(5.6, 8.6, -0.6) * CFrame.Angles(math.rad(90), 0, 0), 0.2, 2, Color3.fromRGB(200, 60, 50)))
	return m
end

-- A small playground: swings, a slide and a climbing frame. Good low cover.
function Kit.playground(parent: Instance, cframe: CFrame)
	local m = Kit.model("Playground", parent)
	Kit.addFootprint(cframe, Vector3.new(40, 0, 30))
	Kit.box(m, cframe * CFrame.new(0, 0.1, 0), Vector3.new(40, 0.2, 30), Color3.fromRGB(150, 110, 80), M.Rubber)
	local blue, red, yellow = Color3.fromRGB(60, 90, 130), Color3.fromRGB(150, 60, 50), Color3.fromRGB(190, 160, 70)
	-- Swings.
	local swing = cframe * CFrame.new(-10, 0, -6)
	for _, x in { -6, 6 } do
		for _, s in { -1, 1 } do
			Kit.box(m, swing * CFrame.new(x, 4.5, s * 1.4) * CFrame.Angles(s * math.rad(18), 0, 0), Vector3.new(0.4, 9.4, 0.4), blue, M.Metal)
		end
	end
	Kit.box(m, swing * CFrame.new(0, 9, 0), Vector3.new(13, 0.4, 0.4), blue, M.Metal)
	for _, x in { -3, 3 } do
		for _, rx in { -0.8, 0.8 } do
			Kit.ghost(Kit.box(m, swing * CFrame.new(x + rx, 5.9, 0), Vector3.new(0.08, 6.2, 0.08), Color3.fromRGB(60, 60, 60), M.Metal))
		end
		Kit.ghost(Kit.box(m, swing * CFrame.new(x, 2.8, 0), Vector3.new(2, 0.3, 0.9), red, M.Rubber))
	end
	-- Slide with a platform and ladder.
	local slide = cframe * CFrame.new(9, 0, -4)
	for _, x in { -2, 2 } do
		for _, z in { -2, 2 } do
			Kit.box(m, slide * CFrame.new(x, 3, z), Vector3.new(0.4, 6, 0.4), yellow, M.Metal)
		end
	end
	Kit.box(m, slide * CFrame.new(0, 6, 0), Vector3.new(4.4, 0.4, 4.4), C.Wood, M.WoodPlanks)
	Kit.stairs(m, slide * CFrame.new(0, 0, -11.2), 2.2, 6, yellow)
	local slideLen = math.sqrt(36 + 100)
	Kit.box(m, slide * CFrame.new(0, 3, 7.2) * CFrame.Angles(math.atan2(6, 10), 0, 0), Vector3.new(2.4, 0.3, slideLen), red, M.Plastic)
	-- Climbing frame.
	local climb = cframe * CFrame.new(0, 0, 8)
	for x = -4, 4, 4 do
		for _, z in { -2, 2 } do
			Kit.box(m, climb * CFrame.new(x, 2.5, z), Vector3.new(0.3, 5, 0.3), blue, M.Metal)
		end
	end
	for _, y in { 2.5, 5 } do
		Kit.box(m, climb * CFrame.new(0, y, 0), Vector3.new(8.6, 0.3, 4.3), yellow, M.Metal)
	end
	-- Benches around the edge.
	Kit.bench(m, cframe * CFrame.new(-14, 0, 13) * CFrame.Angles(0, math.pi, 0))
	Kit.bench(m, cframe * CFrame.new(14, 0, 13) * CFrame.Angles(0, math.pi, 0))
	return m
end

-- Snaps cars (and anything else in Kit.toSettle) onto the real ground, once the whole map is
-- in the workspace. Casts a ray down at each foot and lifts the model so no foot sinks.
-- Uses the ground you can actually stand on, so it works on terrain, car parks and roads alike.
function Kit.settleAll()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local moved = 0
	for i, entry in Kit.toSettle do
		local m = entry.Model
		if m.Parent == nil then
			continue
		end
		params.FilterDescendantsInstances = { m }
		local lift = -math.huge
		local samples: { Vector3 } = {} -- (foot x, ground height, foot z) in the model's ground frame
		for _, foot in entry.Feet do
			-- Feet are measured from where the model was placed on the ground.
			local world = entry.Ground:PointToWorldSpace(foot)
			local result = workspace:Raycast(world + Vector3.new(0, 6, 0), Vector3.new(0, -16, 0), params)
			if result then
				local h = result.Position.Y - world.Y
				lift = math.max(lift, h)
				table.insert(samples, Vector3.new(foot.X, h, foot.Z))
			end
		end
		if #samples >= 3 and #samples == #entry.Feet then
			-- Tilt to sit on the slope with every wheel down (a flat car on a slope floats
			-- on its downhill wheels). Fit a plane h = c + sx*x + sz*z through the wheels.
			local n = #samples
			local mx, mz, mh = 0, 0, 0
			for _, v in samples do
				mx += v.X / n
				mz += v.Z / n
				mh += v.Y / n
			end
			local sxx, szz, sxh, szh = 0, 0, 0, 0
			for _, v in samples do
				sxx += (v.X - mx) ^ 2
				szz += (v.Z - mz) ^ 2
				sxh += (v.X - mx) * (v.Y - mh)
				szh += (v.Z - mz) * (v.Y - mh)
			end
			local sx = if sxx > 0 then sxh / sxx else 0
			local sz = if szz > 0 then szh / szz else 0
			local maxTilt = math.rad(14)
			local roll = math.clamp(math.atan(sx), -maxTilt, maxTilt)
			local pitch = math.clamp(-math.atan(sz), -maxTilt, maxTilt)
			local centreHeight = mh - sx * mx - sz * mz
			local relative = entry.Ground:ToObjectSpace(m:GetPivot())
			local ground = entry.Ground * CFrame.new(0, centreHeight, 0) * CFrame.Angles(pitch, 0, roll)
			m:PivotTo(ground * relative)
			moved += 1
		elseif lift > 0.05 or (lift < -0.3 and lift > -math.huge) then
			m:PivotTo(m:GetPivot() + Vector3.new(0, math.clamp(lift, -3, 6), 0))
			moved += 1
		end
		if i % 200 == 0 then
			task.wait()
		end
	end
	table.clear(Kit.toSettle)
	return moved
end

return Kit
