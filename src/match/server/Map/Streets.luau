--!strict
-- Helpers for towns laid out along winding streets instead of a grid (Old Town, Maple Grove).
-- A street is a list of points (local x/z offsets from the place centre). Buildings are lined
-- up along a street's sides, facing it, and are never placed on a street or in another building.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapLayout = require(ReplicatedStorage.Shared.MapLayout)
local Kit = require(script.Parent.Kit)

local Streets = {}

local C = Kit.Colors
local M = Enum.Material
local box, cylinder = Kit.box, Kit.cylinder

type Place = MapLayout.Place
type Rect = Kit.Rect

export type Segment = { CFrame: CFrame, Length: number, Width: number, A: Vector3, B: Vector3 }

export type Town = {
	Place: Place,
	Model: Model,
	Rng: Random,
	Roads: { Rect }, -- streets, squares and yards: no building may stand on them
	Segments: { Segment },
	Rundown: boolean,
	Tier: string,
}

Streets.ROAD = Color3.fromRGB(62, 62, 66)
Streets.PAVEMENT = Color3.fromRGB(150, 146, 138)
Streets.KERB = Color3.fromRGB(118, 116, 112)
Streets.SOOT = Color3.fromRGB(34, 30, 27)

function Streets.new(place: Place, model: Model, seed: number, rundown: boolean?): Town
	return {
		Place = place,
		Model = model,
		Rng = Random.new(seed),
		Roads = {},
		Segments = {},
		Rundown = rundown == true,
		Tier = place.Tier,
	}
end

-- World CFrame at a local point of the town (ground level), optionally turned.
function Streets.at(town: Town, x: number, z: number, yawDegrees: number?): CFrame
	return CFrame.new(town.Place.Position + Vector3.new(x, 0, z)) * CFrame.Angles(0, math.rad(yawDegrees or 0), 0)
end

-- World CFrame at a local point, front (-Z) facing toward another local point.
function Streets.facing(town: Town, x: number, z: number, tx: number, tz: number): CFrame
	local p = town.Place.Position
	local from = p + Vector3.new(x, 0, z)
	local to = p + Vector3.new(tx, 0, tz)
	if (to - from).Magnitude < 0.01 then
		return CFrame.new(from)
	end
	return CFrame.lookAt(from, to)
end

function Streets.pick<T>(town: Town, list: { T }): T
	return list[town.Rng:NextInteger(1, #list)]
end

-- Mark a ground rectangle as kept clear (a square, yard or car park).
function Streets.keepClear(town: Town, cframe: CFrame, w: number, d: number)
	local rect: Rect = { CFrame = cframe, Size = Vector2.new(w, d) }
	table.insert(town.Roads, rect)
	table.insert(Kit.clearZones, rect)
end

-- Is this ground rectangle free (no street, square, or building on it)?
function Streets.isFree(town: Town, cframe: CFrame, w: number, d: number): boolean
	local rect: Rect = { CFrame = cframe, Size = Vector2.new(w, d) }
	for _, r in town.Roads do
		if Kit.rectsOverlap(rect, r) then
			return false
		end
	end
	return not Kit.clashesBuilding(rect)
end

-- Count something as a building (for clash checks, the map, trees and terrain clearing).
function Streets.claim(cframe: CFrame, w: number, h: number, d: number)
	table.insert(Kit.buildingRects, { CFrame = cframe, Size = Vector2.new(w - 0.5, d - 0.5) })
	Kit.addFootprint(cframe, Vector3.new(w, h, d))
	table.insert(Kit.interiors, { CFrame = cframe * CFrame.new(0, h / 2 + 1, 0), Size = Vector3.new(w - 0.6, h, d - 0.6) })
end

---------------------------------------------------------------------------
-- Streets
---------------------------------------------------------------------------

export type StreetOptions = {
	Pave: number?, -- pavement width each side (0 = none)
	TrimStart: number?, -- leave the pavement off the first part (where it joins another street)
	TrimEnd: number?,
	Cracked: boolean?, -- potholes, patches and weeds (old towns)
	Color: Color3?,
	Material: Enum.Material?,
	EndCircle: number?, -- diameter of a turning circle at the last point
}

-- Lays a street through local points. Returns its segments.
function Streets.street(town: Town, points: { Vector3 }, width: number, opts: StreetOptions?): { Segment }
	local o: StreetOptions = opts or {}
	local pave = o.Pave or 3
	local m = town.Model
	local r = town.Rng
	local color = o.Color or Streets.ROAD
	local material = o.Material or M.Asphalt
	local origin = town.Place.Position
	local segs: { Segment } = {}
	for i = 1, #points - 1 do
		local a, b = origin + points[i], origin + points[i + 1]
		local len = (b - a).Magnitude
		local cf = CFrame.lookAt((a + b) / 2, (a + b) / 2 + (b - a).Unit)
		box(m, cf * CFrame.new(0, 0.17, 0), Vector3.new(width, 0.34, len), color, material)
		if pave > 0 then
			local ts = if i == 1 then o.TrimStart or 0 else 0
			local te = if i == #points - 1 then o.TrimEnd or 0 else 0
			local plen = len - ts - te
			if plen > 1 then
				for _, s in { -1, 1 } do
					local side = cf * CFrame.new(s * (width / 2 + pave / 2), 0, (te - ts) / 2)
					box(m, side * CFrame.new(0, 0.22, 0), Vector3.new(pave, 0.44, plen), Streets.PAVEMENT, M.Concrete)
					Kit.ghost(box(m, side * CFrame.new(-s * (pave / 2 - 0.2), 0.46, 0), Vector3.new(0.4, 0.06, plen), Streets.KERB, M.Concrete))
				end
			end
		end
		Kit.addFootprint(cf, Vector3.new(width + pave * 2, 0.5, len))
		Streets.keepClear(town, cf, width + pave * 2, len + 2)
		local seg: Segment = { CFrame = cf, Length = len, Width = width, A = a, B = b }
		table.insert(segs, seg)
		table.insert(town.Segments, seg)
		-- Old streets: patched tarmac, potholes with puddles, weeds in the cracks.
		if o.Cracked then
			for _ = 1, math.floor(len / 14) do
				local z = r:NextNumber(-len / 2 + 2, len / 2 - 2)
				local x = r:NextNumber(-width / 2 + 2, width / 2 - 2)
				local roll = r:NextNumber()
				if roll < 0.45 then
					Kit.ghost(box(m, cf * CFrame.new(x, 0.35, z) * CFrame.Angles(0, r:NextNumber(0, math.pi), 0), Vector3.new(r:NextNumber(3, 7), 0.04, r:NextNumber(2, 5)), color:Lerp(Color3.new(0, 0, 0), 0.25), M.Asphalt))
				elseif roll < 0.75 then
					local hole = Kit.ghost(cylinder(m, cf * CFrame.new(x, 0.35, z), 0.04, r:NextNumber(2, 4.5), Color3.fromRGB(40, 44, 48), M.SmoothPlastic))
					hole.Reflectance = 0.25
				else
					Kit.ghost(box(m, cf * CFrame.new(x, 0.5, z) * CFrame.Angles(0, r:NextNumber(0, math.pi), 0), Vector3.new(r:NextNumber(0.8, 1.8), 0.5, r:NextNumber(0.6, 1.4)), Color3.fromRGB(84, 98, 58), M.LeafyGrass))
				end
			end
		end
	end
	-- Rounded joins where the street bends.
	for i = 2, #points - 1 do
		local p = CFrame.new(origin + points[i])
		if pave > 0 then
			cylinder(m, p * CFrame.new(0, 0.215, 0), 0.43, width + pave * 2, Streets.PAVEMENT, M.Concrete)
		end
		cylinder(m, p * CFrame.new(0, 0.23, 0), 0.46, width, color, material)
	end
	if o.EndCircle then
		local p = CFrame.new(origin + points[#points])
		if pave > 0 then
			cylinder(m, p * CFrame.new(0, 0.215, 0), 0.43, o.EndCircle + pave * 2, Streets.PAVEMENT, M.Concrete)
		end
		cylinder(m, p * CFrame.new(0, 0.23, 0), 0.46, o.EndCircle, color, material)
		Streets.keepClear(town, p, o.EndCircle + pave * 2, o.EndCircle + pave * 2)
		Kit.addFootprint(p, Vector3.new(o.EndCircle, 0.5, o.EndCircle))
	end
	return segs
end

-- A point along a street (local points), and the outward direction to one side.
-- side = 1 is the right-hand side walking from the first point to the last.
function Streets.alongFrame(town: Town, points: { Vector3 }, segIndex: number, along: number, side: number, offset: number): CFrame
	local origin = town.Place.Position
	local a, b = origin + points[segIndex], origin + points[segIndex + 1]
	local dir = (b - a).Unit
	local n = Vector3.new(-dir.Z, 0, dir.X) * side
	local c = a + dir * along + n * offset
	return CFrame.lookAt(c, c - n)
end

---------------------------------------------------------------------------
-- Decoration
---------------------------------------------------------------------------

local IVY = { Color3.fromRGB(52, 72, 40), Color3.fromRGB(62, 82, 44), Color3.fromRGB(46, 62, 38) }

-- Ivy creeping up a building's front (-Z face of cframe, w wide, height tall).
function Streets.ivy(town: Town, parent: Instance, cframe: CFrame, w: number, d: number, height: number)
	local r = town.Rng
	for _ = 1, r:NextInteger(1, 3) do
		local pw = r:NextNumber(3, math.min(8, w * 0.4))
		local ph = r:NextNumber(height * 0.35, height * 0.95)
		local x = r:NextNumber(-w / 2 + pw / 2, w / 2 - pw / 2)
		local face = cframe * CFrame.new(x, 0, -d / 2 - 0.18)
		Kit.ghost(box(parent, face * CFrame.new(0, ph / 2, 0), Vector3.new(pw, ph, 0.2), Streets.pick(town, IVY), M.LeafyGrass)).CastShadow = false
		-- Ragged edges: a few smaller tufts round the patch.
		for _ = 1, 4 do
			local s = r:NextNumber(1, 2.4)
			Kit.ghost(box(parent, face * CFrame.new(r:NextNumber(-pw / 2, pw / 2), r:NextNumber(0.5, ph + 0.8), -0.1), Vector3.new(s, s, 0.3), Streets.pick(town, IVY), M.LeafyGrass)).CastShadow = false
		end
	end
end

-- Blackens a building as if it burnt out: soot everywhere, glass gone, lights dead.
function Streets.burn(town: Town, m: Instance)
	local r = town.Rng
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Material == M.Glass or d:GetAttribute("Breakable") == "Glass" then
				d:Destroy()
			elseif d.Material == M.Neon then
				d.Material = M.SmoothPlastic
				d.Color = Streets.SOOT
			else
				d.Color = d.Color:Lerp(Streets.SOOT, r:NextNumber(0.5, 0.8))
				if d.Material == M.Plaster or d.Material == M.SmoothPlastic or d.Material == M.Fabric then
					d.Material = M.Slate
				end
			end
		end
	end
end

-- A dead tree: grey trunk and a few bare, crooked branches.
function Streets.deadTree(town: Town, parent: Instance, position: Vector3, scale: number?)
	local r = town.Rng
	local s = scale or r:NextNumber(0.8, 1.3)
	local bark = Color3.fromRGB(78, 72, 66):Lerp(Color3.fromRGB(110, 104, 96), r:NextNumber())
	local h = 16 * s
	local lean = CFrame.Angles(math.rad(r:NextNumber(-6, 6)), r:NextNumber(0, math.pi * 2), math.rad(r:NextNumber(-6, 6)))
	local base = CFrame.new(position) * lean
	box(parent, base * CFrame.new(0, h / 2, 0), Vector3.new(1.6 * s, h, 1.6 * s), bark, M.Wood)
	for i = 1, r:NextInteger(4, 7) do
		local y = h * r:NextNumber(0.45, 0.95)
		local len = r:NextNumber(4, 8) * s * (1.1 - y / h * 0.5)
		local branch = base * CFrame.new(0, y, 0) * CFrame.Angles(0, r:NextNumber(0, math.pi * 2), math.rad(r:NextNumber(30, 70)))
		Kit.ghost(box(parent, branch * CFrame.new(0, len / 2, 0), Vector3.new(0.5 * s, len, 0.5 * s), bark, M.Wood))
		if i % 2 == 0 then
			local twig = branch * CFrame.new(0, len * 0.7, 0) * CFrame.Angles(0, 0, math.rad(r:NextNumber(-50, 50)))
			Kit.ghost(box(parent, twig * CFrame.new(0, len * 0.25, 0), Vector3.new(0.3 * s, len * 0.5, 0.3 * s), bark, M.Wood))
		end
	end
end

-- Tall wild grass and weeds in a clump.
function Streets.weeds(town: Town, parent: Instance, position: Vector3, size: number?)
	local r = town.Rng
	local s = size or r:NextNumber(0.8, 1.6)
	for _ = 1, 3 do
		local h = r:NextNumber(1, 2.6) * s
		Kit.ghost(box(parent, CFrame.new(position + Vector3.new(r:NextNumber(-1, 1) * s, h / 2, r:NextNumber(-1, 1) * s)) * CFrame.Angles(0, r:NextNumber(0, math.pi), math.rad(r:NextNumber(-10, 10))), Vector3.new(s * 1.2, h, s * 0.9), Color3.fromRGB(88, 100, 58):Lerp(Color3.fromRGB(130, 124, 76), r:NextNumber()), M.LeafyGrass)).CastShadow = false
	end
end

-- A heap of rubble (broken bricks and concrete).
local RUBBLE = { Color3.fromRGB(120, 116, 108), Color3.fromRGB(96, 84, 74), Color3.fromRGB(132, 92, 72), Color3.fromRGB(80, 78, 74) }
function Streets.rubble(town: Town, parent: Instance, base: CFrame, spread: number, pieces: number)
	local r = town.Rng
	for _ = 1, pieces do
		local s = Vector3.new(r:NextNumber(0.8, 3.2), r:NextNumber(0.5, 1.6), r:NextNumber(0.8, 2.6))
		local p = box(parent, base * CFrame.new(r:NextNumber(-spread, spread), s.Y / 2 + r:NextNumber(0, 0.6), r:NextNumber(-spread, spread))
			* CFrame.Angles(r:NextNumber(-0.4, 0.4), r:NextNumber(0, math.pi), r:NextNumber(-0.4, 0.4)), s, Streets.pick(town, RUBBLE), if r:NextNumber() < 0.5 then M.Concrete else M.Brick)
		if s.Magnitude < 2.2 then
			Kit.ghost(p)
		end
	end
end

-- A climbable metal ladder (TrussPart). Bottom at the cframe.
function Streets.ladder(parent: Instance, cframe: CFrame, height: number, color: Color3?): TrussPart
	local h = math.max(2, math.ceil(height / 2) * 2)
	local t = Instance.new("TrussPart")
	t.Anchored = true
	t.Size = Vector3.new(2, h, 2)
	t.CFrame = cframe * CFrame.new(0, h / 2, 0)
	t.Color = color or Color3.fromRGB(70, 70, 72)
	t.Material = M.Metal
	t.Parent = parent
	return t
end

-- A wall with plain holes (no glass): for ruins, towers and bell openings.
export type Hole = { X: number, Width: number, Bottom: number, Top: number }
function Streets.holedWall(parent: Instance, cframe: CFrame, length: number, height: number, thickness: number, color: Color3, material: Enum.Material?, holes: { Hole })
	table.sort(holes, function(a, b)
		return a.X < b.X
	end)
	local cursor = -length / 2
	local function piece(x0: number, x1: number, y0: number, y1: number)
		if x1 - x0 > 0.05 and y1 - y0 > 0.05 then
			box(parent, cframe * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, 0), Vector3.new(x1 - x0, y1 - y0, thickness), color, material)
		end
	end
	for _, o in holes do
		local left, right = o.X - o.Width / 2, o.X + o.Width / 2
		piece(cursor, left, 0, height)
		piece(left, right, 0, o.Bottom)
		piece(left, right, o.Top, height)
		cursor = right
	end
	piece(cursor, length / 2, 0, height)
end

-- The shell of a collapsed building: broken walls of uneven height, no roof, rubble heaped
-- inside, a fallen beam. Loot lies in the rubble. Front (-Z) has the doorway.
function Streets.ruin(town: Town, parent: Instance, cframe: CFrame, w: number, d: number, height: number, color: Color3?, tier: string?): Model
	local r = town.Rng
	local m = Kit.model("Ruin", parent)
	local col = color or Color3.fromRGB(150, 110, 90)
	box(m, cframe * CFrame.new(0, 0.5, 0), Vector3.new(w + 1, 1, d + 1), C.Concrete, M.Concrete)
	local function brokenWall(cf: CFrame, length: number, door: boolean)
		-- Each 3-stud chunk is its own height: high at one end, crumbling at the other.
		local chunks = math.max(2, math.floor(length / 3))
		local cw = length / chunks
		local high = r:NextNumber() < 0.5
		for k = 0, chunks - 1 do
			local x = -length / 2 + cw * (k + 0.5)
			if not (door and math.abs(x) < 3.2) then
				local t = k / math.max(chunks - 1, 1)
				local f = if high then 1 - t * 0.8 else 0.2 + t * 0.8
				local h = math.max(1.2, height * math.clamp(f + r:NextNumber(-0.25, 0.2), 0.08, 1))
				-- Window holes in the taller chunks.
				if h > 9 and k % 3 == 1 then
					box(m, cf * CFrame.new(x, 1 + 2, 0), Vector3.new(cw, 4, 1), col, M.Brick)
					box(m, cf * CFrame.new(x, 1 + (8.5 + h) / 2, 0), Vector3.new(cw, h - 8.5, 1), col, M.Brick)
				else
					box(m, cf * CFrame.new(x, 1 + h / 2, 0), Vector3.new(cw, h, 1), col, M.Brick)
				end
			elseif door then
				box(m, cf * CFrame.new(x, 1 + height * 0.55 + 4.5, 0), Vector3.new(cw, 1, 1), col:Lerp(Color3.new(0, 0, 0), 0.2), M.Brick)
			end
		end
	end
	brokenWall(cframe * CFrame.new(0, 0, -d / 2 + 0.5), w, true)
	brokenWall(cframe * CFrame.new(0, 0, d / 2 - 0.5), w, false)
	brokenWall(cframe * CFrame.new(-w / 2 + 0.5, 0, 0) * CFrame.Angles(0, math.rad(90), 0), d - 2, false)
	brokenWall(cframe * CFrame.new(w / 2 - 0.5, 0, 0) * CFrame.Angles(0, math.rad(90), 0), d - 2, false)
	-- What's left of the upper floor: a few joists, one corner of floor still hanging on.
	if height > 14 then
		local floorY = 1 + height * 0.5
		for k = 1, 3 do
			local z = -d / 2 + d * k / 4
			Kit.log(m, cframe * CFrame.new(0, floorY, z) * CFrame.Angles(0, 0, math.rad(r:NextNumber(-3, 3))), w - 2, 0.8, C.DarkWood, M.Wood)
		end
		local cx, cz = (w / 2 - 5) * (if r:NextNumber() < 0.5 then 1 else -1), (d / 2 - 4)
		box(m, cframe * CFrame.new(cx, floorY + 0.5, cz), Vector3.new(8, 1, 6), C.Floor, M.WoodPlanks)
		Kit.addSpot((cframe * CFrame.new(cx, floorY + 1.8, cz)).Position, tier or town.Tier)
	end
	-- Rubble inside and spilling out of the doorway, a beam fallen across.
	Streets.rubble(town, m, cframe * CFrame.new(r:NextNumber(-w / 5, w / 5), 1, r:NextNumber(0, d / 5)), math.min(w, d) / 3, 10)
	Streets.rubble(town, m, cframe * CFrame.new(0, 0.4, -d / 2 - 2), 2.5, 4)
	local beam = cframe * CFrame.new(r:NextNumber(-w / 4, w / 4), 3, r:NextNumber(-d / 4, d / 4)) * CFrame.Angles(0, r:NextNumber(0, math.pi), math.rad(r:NextNumber(15, 30)))
	Kit.log(m, beam, math.min(w, d) * 0.8, 1, C.DarkWood, M.Wood)
	for _ = 1, 2 do
		Streets.weeds(town, m, (cframe * CFrame.new(r:NextNumber(-w / 3, w / 3), 1, r:NextNumber(-d / 3, d / 3))).Position)
	end
	Kit.addSpot((cframe * CFrame.new(r:NextNumber(-w / 3, w / 3), 1.6, r:NextNumber(-d / 3, -1))).Position, tier or town.Tier)
	Kit.addSpot((cframe * CFrame.new(r:NextNumber(-w / 3, w / 3), 1.6, r:NextNumber(1, d / 3))).Position, tier or town.Tier)
	Streets.claim(cframe, w, height, d)
	return m
end

-- A square tower with stairs winding up the inside walls to a lookout at the top. Door on the
-- front (-Z). Returns the model and the height of the lookout floor.
export type TowerOptions = {
	Width: number?,
	Color: Color3?,
	Material: Enum.Material?,
	Tier: string?,
	BackDoor: boolean?, -- a doorway in the back wall too (into a church nave)
}
function Streets.tower(town: Town, parent: Instance, cframe: CFrame, height: number, opts: TowerOptions?): (Model, number)
	local o: TowerOptions = opts or {}
	local m = Kit.model("Tower", parent)
	local w = o.Width or 18
	local col = o.Color or Color3.fromRGB(150, 140, 125)
	local mat = o.Material or M.Cobblestone
	local t = 1.2 -- wall thickness
	local top = height -- lookout floor (top surface), above the slab
	local wallH = top + 9 -- walls go up past the lookout, with big openings
	box(m, cframe * CFrame.new(0, 0.5, 0), Vector3.new(w + 1, 1, w + 1), C.Concrete, M.Concrete)
	local base = cframe * CFrame.new(0, 1, 0)
	local function wallHoles(front: boolean, back: boolean): { Hole }
		local holes: { Hole } = {}
		if front or back then
			table.insert(holes, { X = 0, Width = 5, Bottom = 0, Top = 9 })
		end
		return holes
	end
	-- Each wall: lower part with slit windows, upper part with wide lookout openings.
	local sides = {
		{ cf = base * CFrame.new(0, 0, -w / 2 + t / 2), len = w, door = true },
		{ cf = base * CFrame.new(0, 0, w / 2 - t / 2) * CFrame.Angles(0, math.pi, 0), len = w, door = o.BackDoor == true },
		{ cf = base * CFrame.new(-w / 2 + t / 2, 0, 0) * CFrame.Angles(0, math.rad(90), 0), len = w - 2 * t, door = false },
		{ cf = base * CFrame.new(w / 2 - t / 2, 0, 0) * CFrame.Angles(0, math.rad(-90), 0), len = w - 2 * t, door = false },
	}
	for _, s in sides do
		-- Lower shaft, with narrow slits every 10 studs up.
		local holes = wallHoles(s.door, false)
		Streets.holedWall(m, s.cf, s.len, 10, t, col, mat, holes)
		local y = 10
		while y < top - 1 do
			local h = math.min(10, top - 1 - y)
			Streets.holedWall(m, s.cf * CFrame.new(0, y, 0), s.len, h, t, col, mat, if h >= 7 then { { X = 0, Width = 1.4, Bottom = 2.5, Top = 6 } } else {})
			y += h
		end
		-- Lookout: a waist-high wall, then wide openings, then a band at the top.
		Streets.holedWall(m, s.cf * CFrame.new(0, top - 1, 0), s.len, wallH - (top - 1), t, col, mat, {
			{ X = -s.len / 4, Width = s.len / 2 - 3, Bottom = 4.5, Top = 9 },
			{ X = s.len / 4, Width = s.len / 2 - 3, Bottom = 4.5, Top = 9 },
		})
	end
	-- Stairs winding up round the inside walls (a lap climbs about 30 studs, so there's
	-- plenty of head room), up to the lookout floor in the middle.
	local inner = w - 2 * t
	local s = inner / 2 - 1.6
	local perim = 8 * s
	local step = 1.7
	local corners = { Vector3.new(s, 0, -s), Vector3.new(s, 0, s), Vector3.new(-s, 0, s), Vector3.new(-s, 0, -s) }
	local steps = math.floor(top)
	for i = 1, steps do
		local u = ((i - 1) * step) % perim
		local edge = math.floor(u / (2 * s)) + 1
		local f = (u - (edge - 1) * 2 * s) / (2 * s)
		local a, b = corners[edge], corners[edge % 4 + 1]
		local p = a:Lerp(b, f)
		local cf = base * CFrame.lookAt(p, p + (b - a).Unit) * CFrame.new(0, i - 0.5, 0)
		box(m, cf, Vector3.new(3, 1, step + 0.3), C.Wood, M.WoodPlanks)
	end
	-- Lookout floor fills the middle (the stairs arrive at its edge).
	local mid = 2 * (s - 1.5)
	box(m, base * CFrame.new(0, top - 0.5, 0), Vector3.new(mid, 1, mid), C.Floor, M.WoodPlanks)
	-- Roof over the lookout.
	box(m, base * CFrame.new(0, wallH + 0.5, 0), Vector3.new(w + 1.5, 1, w + 1.5), Color3.fromRGB(70, 70, 76), M.Slate)
	Kit.addSpot((base * CFrame.new(0, top + 1, 0)).Position, o.Tier or "high")
	Kit.addSpot((base * CFrame.new(-2, 1.5, 2)).Position, o.Tier or town.Tier)
	Streets.claim(cframe, w, wallH + 2, w)
	return m, top + 1
end

---------------------------------------------------------------------------
-- Buildings along a street
---------------------------------------------------------------------------

export type Frontage = {
	Kind: string, -- "Shops", "Houses" or "Grand"
	Depth: { number }?, -- min, max
	Widths: { number }?,
	Floors: { number }?,
	Gap: { number }?,
	Setback: number?, -- front garden depth
	RuinChance: number?,
	BurntChance: number?,
	TrimStart: number?,
	TrimEnd: number?,
	Tier: string?,
	Signs: { string }?,
	Scaffold: number?, -- chance of scaffolding with a ladder up a shop's front (roof access)
	Ivy: number?,
	Walls: { Color3 }?,
	Roofs: { Color3 }?,
	OnBuilt: ((m: Model, cf: CFrame, w: number, d: number, h: number, kind: string) -> ())?,
}

local SIGN_COLORS = {
	Color3.fromRGB(110, 46, 42),
	Color3.fromRGB(42, 62, 86),
	Color3.fromRGB(50, 78, 58),
	Color3.fromRGB(96, 78, 44),
	Color3.fromRGB(70, 50, 78),
	Color3.fromRGB(40, 40, 42),
}

-- Some letters of an old sign have fallen off.
local function faded(town: Town, text: string): string
	local out = {}
	for i = 1, #text do
		local ch = string.sub(text, i, i)
		if ch ~= " " and town.Rng:NextNumber() < 0.12 then
			ch = " "
		end
		table.insert(out, ch)
	end
	return table.concat(out)
end

-- Scaffolding up a building's front with a ladder to the roof. top = roof surface height.
function Streets.scaffold(town: Town, parent: Instance, cframe: CFrame, w: number, d: number, top: number)
	local m = Kit.model("Scaffold", parent)
	local metal = Color3.fromRGB(96, 98, 102)
	local z1, z2 = -d / 2 - 0.6, -d / 2 - 3.4
	for x = -w / 2 + 1, w / 2 - 0.9, 6 do
		for _, z in { z1, z2 } do
			box(m, cframe * CFrame.new(x, top / 2 + 1, z), Vector3.new(0.35, top + 2, 0.35), metal, M.Metal)
		end
	end
	local y = 6
	while y < top - 1 do
		box(m, cframe * CFrame.new(0, y, (z1 + z2) / 2), Vector3.new(w, 0.4, 3), C.Wood, M.WoodPlanks)
		Kit.ghost(box(m, cframe * CFrame.new(0, y + 3, z2 + 0.1), Vector3.new(w, 0.25, 0.25), metal, M.Metal))
		y += 12
	end
	-- Top deck level with the roof, and the ladder at one end from the street.
	box(m, cframe * CFrame.new(0, top - 0.2, (z1 + z2) / 2), Vector3.new(w, 0.4, 3), C.Wood, M.WoodPlanks)
	local lx = (w / 2 + 1.2) * (if town.Rng:NextNumber() < 0.5 then 1 else -1)
	Streets.ladder(m, cframe * CFrame.new(lx, 0, (z1 + z2) / 2), top + 2, metal)
	-- Dust sheet hanging off part of it.
	local sheet = Kit.ghost(box(m, cframe * CFrame.new(town.Rng:NextNumber(-w / 4, w / 4), top * 0.55, z2 - 0.2), Vector3.new(w * 0.35, top * 0.6, 0.1), Color3.fromRGB(150, 150, 140), M.Fabric))
	sheet.Transparency = 0.15
	Kit.addSpot((cframe * CFrame.new(-lx * 0.5, top + 0.6, (z1 + z2) / 2)).Position, town.Tier)
end

-- Lines one side of a street with buildings facing it. side = 1 is the right-hand side.
function Streets.frontage(town: Town, points: { Vector3 }, side: number, streetWidth: number, pave: number, f: Frontage)
	local r = town.Rng
	local origin = town.Place.Position
	local depthR = f.Depth or (if f.Kind == "Houses" then { 22, 24 } else { 18, 20 })
	local widthR = f.Widths or (if f.Kind == "Houses" then { 26, 30 } else { 18, 24 })
	local floorR = f.Floors or (if f.Kind == "Houses" then { 1, 2 } elseif f.Kind == "Grand" then { 3, 3 } else { 2, 3 })
	local gapR = f.Gap or (if f.Kind == "Houses" then { 3, 7 } else { 0.6, 1.2 })
	local setback = f.Setback or (if f.Kind == "Houses" then 6 else 0.5)
	local tier = f.Tier or town.Tier
	local walls = f.Walls or C.Walls
	local roofs = f.Roofs or C.Roofs
	for i = 1, #points - 1 do
		local a, b = origin + points[i], origin + points[i + 1]
		local len = (b - a).Magnitude
		local dir = (b - a).Unit
		local n = Vector3.new(-dir.Z, 0, dir.X) * side
		local cursor = if i == 1 then f.TrimStart or 4 else 4
		local stop = len - (if i == #points - 1 then f.TrimEnd or 4 else 4)
		while cursor + widthR[1] <= stop do
			local w = r:NextInteger(widthR[1], widthR[2])
			if cursor + w > stop then
				w = math.floor(stop - cursor)
				if w < widthR[1] then
					break
				end
			end
			local d = r:NextInteger(depthR[1], depthR[2])
			local c = a + dir * (cursor + w / 2) + n * (streetWidth / 2 + pave + setback + d / 2)
			local cf = CFrame.lookAt(c, c - n)
			if not Streets.isFree(town, cf, w + 0.5, d + 0.5) then
				cursor += 3
				continue
			end
			local floors = r:NextInteger(floorR[1], floorR[2])
			local storey = if f.Kind == "Grand" then 13 else 12
			local height = 1 + floors * storey
			local roll = r:NextNumber()
			local kind = "Normal"
			local built: Model
			if roll < (f.RuinChance or 0) then
				kind = "Ruin"
				built = Streets.ruin(town, town.Model, cf, w, d, height, Streets.pick(town, walls), tier)
			else
				local burnt = roll < (f.RuinChance or 0) + (f.BurntChance or 0)
				if burnt then
					kind = "Burnt"
				end
				local isHouse = f.Kind == "Houses"
				local opts: Kit.BuildingOptions = {
					Size = Vector3.new(w, storey, d),
					Floors = floors,
					Loot = if isHouse then 3 else 2,
					Tier = tier,
					Color = Streets.pick(town, walls),
					RoofColor = Streets.pick(town, roofs),
					Roof = if burnt then "None" elseif isHouse then "Gable" else "Flat",
					Material = if isHouse then nil else Streets.pick(town, { M.Brick, M.Brick, M.Plaster }),
					Interior = if isHouse then nil else "Shop",
					DoorWidth = if isHouse then 6 else 7,
				}
				built = Kit.building(town.Model, cf, opts)
				if built.Name == "SkippedBuilding" then
					built:Destroy()
					cursor += 3
					continue
				end
				local custom = built:FindFirstChild("CustomHouse") ~= nil
				if not custom and not isHouse then
					-- Shop front: awning (torn in old towns) and a sign board.
					local signColor = Streets.pick(town, SIGN_COLORS)
					local awning = cf * CFrame.new(0, 10.6, -d / 2 - 1.4)
					if town.Rundown and r:NextNumber() < 0.6 then
						awning *= CFrame.Angles(math.rad(r:NextNumber(-25, -8)), 0, math.rad(r:NextNumber(-8, 8)))
					end
					Kit.ghost(box(built, awning, Vector3.new(w - 2, 0.3, 3), signColor:Lerp(Color3.fromRGB(120, 116, 106), if town.Rundown then 0.4 else 0), M.Fabric))
					if f.Signs then
						local text = Streets.pick(town, f.Signs)
						Kit.ghost(Kit.sign(built, cf * CFrame.new(0, 12.4, -d / 2 - 0.3), Vector3.new(math.min(w - 4, 16), 2.2, 0.3), if town.Rundown then faded(town, text) else text, signColor:Lerp(Color3.new(0, 0, 0), 0.3), Color3.fromRGB(225, 215, 190)))
					end
					if r:NextNumber() < (f.Scaffold or 0) then
						Streets.scaffold(town, built, cf, w, d, height + 0.5)
					end
				end
				if burnt then
					Streets.burn(town, built)
					-- Charred roof beams across the open top.
					for k = 1, 3 do
						Kit.log(built, cf * CFrame.new(0, height + 0.3, -d / 2 + d * k / 4) * CFrame.Angles(0, 0, math.rad(r:NextNumber(-6, 6))), w + 0.6, 0.9, Streets.SOOT, M.Wood)
					end
				end
				if not custom and r:NextNumber() < (f.Ivy or 0) then
					Streets.ivy(town, built, cf, w, d, height)
				end
			end
			-- Homes may have been built bigger than the lot (Kit.HomeScale: wider, and deeper
			-- toward the back). Gardens are laid out round the real size, and the next lot
			-- steps past it.
			local aw, ad, acf = w, d, cf
			local last = Kit.buildingRects[#Kit.buildingRects]
			if kind ~= "Ruin" and last and (last.CFrame.Position - cf.Position).Magnitude < d then
				aw = math.max(w, last.Size.X + 0.5)
				ad = math.max(d, last.Size.Y + 0.5)
				acf = cf * CFrame.new(0, 0, (ad - d) / 2)
			end
			if f.OnBuilt then
				f.OnBuilt(built, acf, aw, ad, height, kind)
			end
			cursor += w + (aw - w) / 2 + r:NextNumber(gapR[1], gapR[2])
		end
	end
end

-- Houses round a turning circle, facing its middle. angles in degrees (0 = +X, 90 = +Z).
function Streets.ringFrontage(town: Town, centre: Vector3, radius: number, angles: { number }, f: Frontage)
	for _, deg in angles do
		local a = math.rad(deg)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local p = centre + dir * radius
		local reach = (if f.Widths then f.Widths[2] else 28) / 2 + 3
		Streets.frontage(town, { p + Vector3.new(-dir.Z, 0, dir.X) * reach, p - Vector3.new(-dir.Z, 0, dir.X) * reach }, 1, 0, 0, {
			Kind = f.Kind,
			Depth = f.Depth,
			Widths = f.Widths or { 26, 28 },
			Floors = f.Floors,
			Gap = { 80, 80 },
			Setback = f.Setback or 5,
			RuinChance = f.RuinChance,
			BurntChance = f.BurntChance,
			TrimStart = 2,
			TrimEnd = 1,
			Tier = f.Tier,
			Ivy = f.Ivy,
			Walls = f.Walls,
			Roofs = f.Roofs,
			OnBuilt = f.OnBuilt,
		})
	end
end

-- Parked cars along the kerbs of the given segments (rusty in old towns).
function Streets.parkedCars(town: Town, segs: { Segment }, chance: number)
	local r = town.Rng
	for _, seg in segs do
		for z = -seg.Length / 2 + 14, seg.Length / 2 - 14, 22 do
			if r:NextNumber() < chance then
				local s = if r:NextNumber() < 0.5 then 1 else -1
				local cf = seg.CFrame * CFrame.new(s * (seg.Width / 2 - 2.6), 0.32, z) * CFrame.Angles(0, if s > 0 then math.pi else 0, 0)
				Kit.car(town.Model, cf, nil, town.Rundown)
			end
		end
	end
end

-- Street lamps along segments, alternating sides. Old towns lose half and the rest lean.
function Streets.lamps(town: Town, segs: { Segment }, spacing: number, pave: number)
	local r = town.Rng
	local side = 1
	for _, seg in segs do
		for z = -seg.Length / 2 + 8, seg.Length / 2 - 8, spacing do
			side = -side
			local cf = seg.CFrame * CFrame.new(side * (seg.Width / 2 + pave - 0.8), 0.4, z) * CFrame.Angles(0, if side > 0 then math.rad(-90) else math.rad(90), 0)
			if not town.Rundown then
				Kit.lamp(town.Model, cf)
			elseif r:NextNumber() < 0.55 then
				local lamp = Kit.model("BrokenLamp", town.Model)
				Kit.lamp(lamp, cf * CFrame.Angles(math.rad(r:NextNumber(-12, 12)), 0, math.rad(r:NextNumber(-12, 12))))
				for _, p in lamp:GetDescendants() do
					if p:IsA("BasePart") and p.Material == M.Neon then
						p.Material = M.Glass
						p.Color = Color3.fromRGB(90, 90, 84)
					end
				end
			end
		end
	end
end

return Streets
