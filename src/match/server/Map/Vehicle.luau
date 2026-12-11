--!strict
-- The airship that carries everyone across the island for the drop.
--
-- An invisible, anchored "Base" part (26 x 8 x 60) is the solid deck: players stand on its top
-- at +4 and walk around. Invisible walls round the edge stop anyone walking off; you only leave
-- by pressing Jump. Each player's screen moves the airship (see client/Airship.client.luau).
-- Everything you see is welded to the Base, so it all moves together and is destroyed with it.

local Vehicle = {}

local M = Enum.Material

local CANVAS = Color3.fromRGB(176, 72, 60)
local CANVAS_DARK = Color3.fromRGB(120, 50, 44)
local HULL = Color3.fromRGB(96, 74, 56)
local DECK = Color3.fromRGB(140, 110, 80)
local METAL = Color3.fromRGB(70, 74, 80)
local BRASS = Color3.fromRGB(170, 140, 80)

local function piece(base: BasePart, offset: CFrame, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Size = size
	p.Color = color
	p.Material = material
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CFrame = base.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = base
	weld.Part1 = p
	weld.Parent = p
	p.Parent = base
	return p
end

-- A stretched sphere (no asset needed: the built-in sphere mesh).
local function ellipsoid(base: BasePart, offset: CFrame, size: Vector3, color: Color3, material: Enum.Material): Part
	local p = piece(base, offset, Vector3.new(1, 1, 1), color, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = size
	mesh.Parent = p
	return p
end

-- Builds the airship and returns its Base part (parented to workspace).
function Vehicle.buildCarrier(): Part
	local base = Instance.new("Part")
	base.Name = "Flyover"
	base.Anchored = true
	base.CanCollide = true
	base.CanQuery = true
	base.CanTouch = false
	base.Transparency = 1
	base.Size = Vector3.new(26, 8, 60)
	base.CFrame = CFrame.new(0, 2000, 0)

	-- Invisible walls round the deck (and a lid), so nobody falls off by walking.
	local function wall(offset: CFrame, size: Vector3)
		local w = piece(base, offset, size, DECK, M.SmoothPlastic)
		w.Transparency = 1
		w.CanCollide = true
		w.Name = "DeckWall"
	end
	for _, x in { -13.2, 13.2 } do
		wall(CFrame.new(x, 12, 0), Vector3.new(1, 16, 62))
	end
	for _, z in { -30.5, 30.5 } do
		wall(CFrame.new(0, 12, z), Vector3.new(27, 16, 1))
	end
	wall(CFrame.new(0, 20.5, 0), Vector3.new(27, 1, 62))

	-- Deck where everyone stands (front of the ship is -Z).
	piece(base, CFrame.new(0, 3.5, 0), Vector3.new(26, 1, 60), DECK, M.WoodPlanks)
	-- Hull under the deck, tapering at the bow.
	piece(base, CFrame.new(0, 0.5, 2), Vector3.new(24, 5, 52), HULL, M.Wood)
	piece(base, CFrame.new(0, 0.5, -28), Vector3.new(20, 5, 8), HULL, M.Wood)
	piece(base, CFrame.new(0, -2.4, 2), Vector3.new(16, 1.4, 44), HULL:Lerp(Color3.new(0, 0, 0), 0.2), M.Wood) -- keel
	-- Railings round the deck.
	for _, x in { -12.6, 12.6 } do
		piece(base, CFrame.new(x, 6, 0), Vector3.new(0.4, 0.4, 59), BRASS, M.Metal)
		for z = -28, 28, 7 do
			piece(base, CFrame.new(x, 5, z), Vector3.new(0.4, 2.4, 0.4), BRASS, M.Metal)
		end
	end
	piece(base, CFrame.new(0, 6, 29.6), Vector3.new(25.6, 0.4, 0.4), BRASS, M.Metal)
	-- Wheelhouse at the back.
	piece(base, CFrame.new(0, 8, 25), Vector3.new(12, 8, 8), HULL, M.WoodPlanks)
	piece(base, CFrame.new(0, 12.4, 25), Vector3.new(13, 0.8, 9), CANVAS_DARK, M.Fabric)
	local window = piece(base, CFrame.new(0, 9, 20.95), Vector3.new(9, 2.4, 0.1), Color3.fromRGB(120, 150, 165), M.Glass)
	window.Transparency = 0.3

	-- The balloon high above, so it doesn't block the view down.
	local envelopeY = 34
	ellipsoid(base, CFrame.new(0, envelopeY, 0), Vector3.new(34, 24, 92), CANVAS, M.Fabric)
	-- Stripes around the balloon.
	for _, z in { -24, 0, 24 } do
		ellipsoid(base, CFrame.new(0, envelopeY, z), Vector3.new(34.4, 24.4, 3), CANVAS_DARK, M.Fabric)
	end
	-- Tail fins.
	piece(base, CFrame.new(0, envelopeY + 12, 44), Vector3.new(0.6, 12, 12), CANVAS_DARK, M.Fabric)
	piece(base, CFrame.new(0, envelopeY, 46), Vector3.new(26, 0.6, 10), CANVAS_DARK, M.Fabric)
	-- Ropes from the deck corners to the balloon.
	for _, x in { -11, 11 } do
		for _, z in { -24, 0, 24 } do
			local from = Vector3.new(x, 6, z)
			local to = Vector3.new(x * 0.9, envelopeY - 10, z)
			local mid = (from + to) / 2
			piece(base, CFrame.lookAt(mid, to) * CFrame.new(0, 0, 0), Vector3.new(0.2, 0.2, (to - from).Magnitude), Color3.fromRGB(60, 55, 50), M.Fabric)
		end
	end
	-- Engines with propellers on both sides.
	for _, x in { -17, 17 } do
		piece(base, CFrame.new(x * 0.82, 2, 10) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(1, 6, 1), METAL, M.Metal) -- strut
		local engine = piece(base, CFrame.new(x, 2, 10) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(10, 4, 4), METAL, M.Metal, Enum.PartType.Cylinder)
		engine.Name = "Engine"
		for i = 0, 2 do
			piece(base, CFrame.new(x, 2, 15.2) * CFrame.Angles(0, 0, i * math.pi * 2 / 3) * CFrame.new(0, 2.6, 0), Vector3.new(0.8, 5.2, 0.3), Color3.fromRGB(50, 50, 52), M.Wood)
		end
	end
	-- A lantern at the bow.
	local lamp = piece(base, CFrame.new(0, 6.6, -29), Vector3.new(1.2, 1.2, 1.2), Color3.fromRGB(255, 220, 150), M.Neon)
	local light = Instance.new("PointLight")
	light.Range = 16
	light.Brightness = 1.5
	light.Color = Color3.fromRGB(255, 210, 150)
	light.Parent = lamp

	base.Parent = workspace
	return base
end

return Vehicle
