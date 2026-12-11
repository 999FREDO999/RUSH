--!strict
-- Country roads between places: real asphalt strips (not painted terrain) that follow the
-- levelled ground, with white edge lines, a dashed centre line, reflector posts and signs.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapLayout = require(ReplicatedStorage.Shared.MapLayout)
local Kit = require(script.Parent.Kit)
local IslandTerrain = require(script.Parent.IslandTerrain)

local Roads = {}

local M = Enum.Material
local STEP = 12 -- length of each road piece
local WIDTH = IslandTerrain.RoadHalfWidth * 2
local ASPHALT = Color3.fromRGB(62, 62, 66)
local WHITE_LINE = Color3.fromRGB(225, 225, 220)
local YELLOW_LINE = Color3.fromRGB(215, 185, 90)

-- Roads stop at the edge of a place; the place has its own streets or yard.
local function insidePlace(x: number, z: number): boolean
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

function Roads.build(parent: Instance)
	local folder = Kit.model("Roads", parent)
	for index, seg in IslandTerrain.roadSegments() do
		local m = Kit.model("Road", folder)
		-- Each road sits a hair higher than the last, so where two meet they don't flicker.
		local lift = (seg.Road % 5) * 0.03
		local pieces = math.max(1, math.ceil(seg.Length / STEP))
		local dir = Vector3.new(seg.BX - seg.AX, 0, seg.BZ - seg.AZ).Unit
		local side = Vector3.new(-dir.Z, 0, dir.X)
		for k = 0, pieces - 1 do
			local t0, t1 = k / pieces, (k + 1) / pieces
			local x0, z0 = seg.AX + (seg.BX - seg.AX) * t0, seg.AZ + (seg.BZ - seg.AZ) * t0
			local x1, z1 = seg.AX + (seg.BX - seg.AX) * t1, seg.AZ + (seg.BZ - seg.AZ) * t1
			if insidePlace((x0 + x1) / 2, (z0 + z1) / 2) then
				continue
			end
			local a = Vector3.new(x0, IslandTerrain.roadHeight(seg, t0) + 0.2 + lift, z0)
			local b = Vector3.new(x1, IslandTerrain.roadHeight(seg, t1) + 0.2 + lift, z1)
			local len = (b - a).Magnitude
			local cf = CFrame.lookAt((a + b) / 2, b)
			-- Asphalt (a little longer than the step so the joins on slopes are hidden).
			Kit.box(m, cf, Vector3.new(WIDTH, 0.8, len + 0.8), ASPHALT, M.Asphalt)
			-- Edge lines and the dashed centre line.
			for _, s in { -1, 1 } do
				Kit.ghost(Kit.box(m, cf * CFrame.new(s * (WIDTH / 2 - 1), 0.41, 0), Vector3.new(0.4, 0.04, len + 0.8), WHITE_LINE))
			end
			if k % 2 == 0 then
				Kit.ghost(Kit.box(m, cf * CFrame.new(0, 0.41, 0), Vector3.new(0.4, 0.04, len * 0.6), YELLOW_LINE))
			end
			-- Reflector posts every few pieces, alternating sides.
			if k % 4 == 1 then
				local s = if k % 8 == 1 then 1 else -1
				local p = (a + b) / 2 + side * s * (WIDTH / 2 + 2.5)
				local ground = IslandTerrain.height(p.X, p.Z)
				Kit.box(m, CFrame.new(p.X, ground + 1.6, p.Z), Vector3.new(0.4, 3.2, 0.4), Color3.fromRGB(230, 230, 225), M.SmoothPlastic)
				Kit.ghost(Kit.box(m, CFrame.new(p.X, ground + 2.8, p.Z), Vector3.new(0.45, 0.4, 0.45), Color3.fromRGB(200, 80, 40), M.Neon))
			end
		end
		-- A direction sign near the start of each road.
		local startT = math.clamp(70 / seg.Length, 0, 0.5)
		local sx, sz = seg.AX + (seg.BX - seg.AX) * startT, seg.AZ + (seg.BZ - seg.AZ) * startT
		local sp = Vector3.new(sx, 0, sz) + side * (WIDTH / 2 + 3)
		if not insidePlace(sp.X, sp.Z) and index % 2 == 0 then
			local ground = IslandTerrain.height(sp.X, sp.Z)
			local post = CFrame.new(sp.X, ground, sp.Z) * CFrame.Angles(0, math.atan2(-dir.X, -dir.Z), 0)
			Kit.box(m, post * CFrame.new(0, 3.5, 0), Vector3.new(0.4, 7, 0.4), Color3.fromRGB(120, 120, 125), M.Metal)
			Kit.box(m, post * CFrame.new(0, 6.5, 0), Vector3.new(5, 1.6, 0.2), Color3.fromRGB(40, 90, 60), M.SmoothPlastic)
		end
	end
end

return Roads
