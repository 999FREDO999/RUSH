--!strict
-- The lobby's main scene (HOME, LOCKER and SETTINGS): a snowy town square at night, built on
-- your device only. Brick townhouses with warm lit windows line three sides of the square,
-- a street runs off into the distance under a big RUSH sign, two decorated pine trees and
-- strings of lights frame it, an aurora ripples in the sky and snow keeps falling.
-- You stand on a big glowing podium in the middle; three smaller podiums around it are for
-- your squad (each shows "+ INVITE" until someone joins).
--
-- It sits high above your lobby stage (above the Store, Locker and Gunsmith scenes). The
-- camera looks along +Z, so +X is the left of the screen.

local HomeRoom = {}

local LIFT = Vector3.new(0, 720, 0)
local STAGE_PODIUM_TOP = 1.5 -- the lobby keeps your height above the stage podium's top
local PODIUM_TOP = 1.4 -- top of the big podium here

-- Night: the town's lamps and windows do the lighting. The lobby swaps these into Lighting
-- (on your device) while this scene shows, and puts the old values back after.
HomeRoom.Ambient = Color3.fromRGB(46, 54, 86)
HomeRoom.Lighting = {
	Lighting = {
		ClockTime = 0.3,
		Brightness = 1.2,
		OutdoorAmbient = Color3.fromRGB(78, 92, 140),
		ExposureCompensation = 0.05,
		EnvironmentDiffuseScale = 0.4,
	},
	RushAtmosphere = {
		Density = 0.32,
		Color = Color3.fromRGB(70, 82, 124),
		Decay = Color3.fromRGB(40, 46, 80),
		Haze = 0.6,
		Glare = 0,
	},
	RushGrade = { Saturation = -0.04, Contrast = 0.1, Brightness = 0, TintColor = Color3.fromRGB(226, 234, 255) },
	-- Only a soft glow round the lights (FREDO: the bloom was far too bright).
	RushBloom = { Intensity = 0.25, Size = 18, Threshold = 2.2 },
}

-- Where the squad podiums are, from the big one (screen-left is +X).
HomeRoom.SquadSpots = {
	Vector3.new(8.5, 0, 5),
	Vector3.new(-8.5, 0, 5),
	Vector3.new(-19, 0, 14), -- further out, so its INVITE doesn't overlap the one in front
}

local room: Model? = nil
local origin = Vector3.zero
local clock = 0
local invites: { BasePart } = {}
local auroras: { { At: Attachment, Base: Vector3, Phase: number } } = {}
local twinkles: { { Part: BasePart, Phase: number, Color: Color3 } } = {}
local podiumGlow: BasePart? = nil
local random = Random.new(1207) -- the same town every time

local PLASTIC = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon
local SNOW = Enum.Material.Snow
local BRICK = Enum.Material.Brick
local METAL = Enum.Material.Metal

local WARM = Color3.fromRGB(255, 196, 120)
local SNOW_WHITE = Color3.fromRGB(226, 234, 248)
local GLOW_BLUE = Color3.fromRGB(110, 200, 255)

local function part(parent: Instance, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function wedge(parent: Instance, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): BasePart
	local p = Instance.new("WedgePart")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material
	p.Parent = parent
	return p
end

-- An upright cylinder (Roblox cylinders lie along X, so turn them up).
local function disc(parent: Instance, at: Vector3, height: number, diameter: number, color: Color3, material: Enum.Material): BasePart
	return part(parent, Vector3.new(height, diameter, diameter), CFrame.new(at) * CFrame.Angles(0, 0, math.rad(90)), color, material, Enum.PartType.Cylinder)
end

-- A squashed ball (snow drifts): a sphere mesh lets it be any shape.
local function blob(parent: Instance, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): BasePart
	local p = part(parent, size, cframe, color, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

local function pointLight(parent: BasePart, color: Color3, brightness: number, range: number, shadows: boolean?)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	l.Shadows = shadows == true
	l.Parent = parent
end

local function sign(target: BasePart, face: Enum.NormalId, words: string, color: Color3, canvas: Vector2?, glow: boolean?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.LightInfluence = if glow then 0 else 1
	gui.Brightness = if glow then 2.5 else 1
	gui.CanvasSize = canvas or Vector2.new(600, 120)
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
	label.TextScaled = true
	label.Text = words
	label.TextColor3 = color
	label.Parent = gui
	gui.Parent = target
end

---------------------------------------------------------------------------
-- Townhouses
---------------------------------------------------------------------------

local BRICKS = {
	Color3.fromRGB(150, 74, 58),
	Color3.fromRGB(128, 62, 52),
	Color3.fromRGB(170, 96, 70),
	Color3.fromRGB(196, 170, 140), -- cream render
	Color3.fromRGB(110, 70, 60),
	Color3.fromRGB(92, 98, 120), -- painted blue-grey
}
local SHOPS = {
	{ "COFFEE", Color3.fromRGB(46, 90, 60) },
	{ "ARMS & SUPPLY", Color3.fromRGB(120, 34, 34) },
	{ "BOOKS", Color3.fromRGB(40, 56, 100) },
	{ "DINER", Color3.fromRGB(150, 40, 40) },
	{ "HARDWARE", Color3.fromRGB(60, 64, 70) },
	{ "BAKERY", Color3.fromRGB(110, 70, 40) },
	{ "PHARMACY", Color3.fromRGB(30, 100, 90) },
	{ "OUTFITTERS", Color3.fromRGB(90, 50, 90) },
} :: { { any } }
local shopIndex = 0

-- One townhouse. `at` is the middle of its base; its front faces at's -Z (LookVector).
local function townhouse(model: Model, at: CFrame, width: number, floors: number, shop: boolean)
	local depth = 16
	local floorHeight = 6.4
	local height = floors * floorHeight + 1.2
	local brick = BRICKS[random:NextInteger(1, #BRICKS)]
	local trim = Color3.fromRGB(224, 220, 210)
	local front = -depth / 2

	part(model, Vector3.new(width, height, depth), at * CFrame.new(0, height / 2, 0), brick, BRICK)
	-- Cornice and a snowy parapet on top.
	part(model, Vector3.new(width + 0.6, 0.6, depth + 0.6), at * CFrame.new(0, height + 0.3, 0), trim, PLASTIC)
	part(model, Vector3.new(width + 0.5, 0.45, depth + 0.5), at * CFrame.new(0, height + 0.8, 0), SNOW_WHITE, SNOW)
	if random:NextNumber() < 0.55 then
		-- A pitched roof with snow on both slopes (the ridge runs along the street).
		local roofHeight = 4
		local slope = Color3.fromRGB(54, 56, 66)
		wedge(model, Vector3.new(width, roofHeight, depth / 2), at * CFrame.new(0, height + 1 + roofHeight / 2, -depth / 4), slope, PLASTIC)
		wedge(model, Vector3.new(width, roofHeight, depth / 2), at * CFrame.new(0, height + 1 + roofHeight / 2, depth / 4) * CFrame.Angles(0, math.pi, 0), slope, PLASTIC)
		wedge(model, Vector3.new(width + 0.2, roofHeight * 0.55, depth / 2 * 0.55), at * CFrame.new(0, height + 1 + roofHeight * 0.725 + 0.1, -depth / 4 * 0.45 - 0.1), SNOW_WHITE, SNOW)
		-- Chimney.
		local cx = (random:NextNumber() - 0.5) * (width - 3)
		part(model, Vector3.new(1.4, 3.2, 1.4), at * CFrame.new(cx, height + 1 + roofHeight - 0.4, 1.5), brick:Lerp(Color3.new(0, 0, 0), 0.2), BRICK)
		part(model, Vector3.new(1.6, 0.35, 1.6), at * CFrame.new(cx, height + 1 + roofHeight + 1.35, 1.5), SNOW_WHITE, SNOW)
	end
	-- A string course between the shop floor and the flats above.
	part(model, Vector3.new(width + 0.3, 0.35, 0.3), at * CFrame.new(0, floorHeight, front - 0.15), trim, PLASTIC)

	-- Windows: most are lit warm, a few are dark.
	local columns = math.max(1, math.floor(width / 3.6))
	local spacing = width / columns
	local startFloor = if shop then 2 else 1
	for floor = startFloor, floors do
		for c = 1, columns do
			local x = -width / 2 + spacing * (c - 0.5)
			local y = (floor - 1) * floorHeight + 3.4
			local lit = random:NextNumber() < 0.72
			part(model, Vector3.new(2.3, 3.8, 0.12), at * CFrame.new(x, y, front - 0.06), trim, PLASTIC)
			-- Lit windows glow softly (dim neon, so the bloom stays gentle).
			local pane = part(model, Vector3.new(1.9, 3.4, 0.1), at * CFrame.new(x, y, front - 0.13), if lit then Color3.fromRGB(200, 140, 76):Lerp(Color3.fromRGB(214, 170, 110), random:NextNumber()) else Color3.fromRGB(34, 40, 60), if lit then NEON else Enum.Material.Glass)
			if lit then
				pane.Transparency = 0.35
			end
			-- A cross bar and a snowy sill.
			part(model, Vector3.new(1.9, 0.12, 0.14), at * CFrame.new(x, y, front - 0.17), trim, PLASTIC)
			part(model, Vector3.new(0.12, 3.4, 0.14), at * CFrame.new(x, y, front - 0.17), trim, PLASTIC)
			part(model, Vector3.new(2.5, 0.22, 0.5), at * CFrame.new(x, y - 1.95, front - 0.25), SNOW_WHITE, SNOW)
		end
	end

	if shop then
		shopIndex = shopIndex % #SHOPS + 1
		local info = SHOPS[shopIndex]
		-- Big lit shop window, a door, an awning and the shop's sign.
		local windowWidth = width - 3.4
		part(model, Vector3.new(width - 0.6, 4.4, 0.2), at * CFrame.new(0, 2.3, front - 0.1), info[2], PLASTIC)
		local glass = part(model, Vector3.new(windowWidth, 3, 0.12), at * CFrame.new(-1.2, 2, front - 0.22), Color3.fromRGB(200, 146, 84), NEON)
		glass.Transparency = 0.4
		local door = part(model, Vector3.new(1.8, 3.6, 0.15), at * CFrame.new(width / 2 - 1.5, 1.8, front - 0.22), Color3.fromRGB(40, 30, 26), PLASTIC)
		part(model, Vector3.new(0.12, 0.5, 0.12), door.CFrame * CFrame.new(-0.6, 0, -0.12), Color3.fromRGB(200, 180, 110), METAL)
		local awning = wedge(model, Vector3.new(width - 0.8, 1.1, 2.2), at * CFrame.new(0, 4.8, front - 1.1), info[2]:Lerp(Color3.new(1, 1, 1), 0.15), Enum.Material.Fabric)
		awning.CastShadow = false
		wedge(model, Vector3.new(width - 0.8, 0.5, 1.4), at * CFrame.new(0, 5.25, front - 0.75), SNOW_WHITE, SNOW)
		local board = part(model, Vector3.new(width - 1.4, 1.1, 0.2), at * CFrame.new(0, 6.2 + 0.1, front - 0.12), Color3.fromRGB(24, 22, 26), PLASTIC)
		sign(board, Enum.NormalId.Front, info[1], Color3.fromRGB(255, 226, 170), Vector2.new(700, 110), true)
		local wash = Instance.new("SurfaceLight")
		wash.Face = Enum.NormalId.Front
		wash.Color = WARM
		wash.Brightness = 1.4
		wash.Range = 12
		wash.Angle = 70
		wash.Parent = glass
		-- Snow piled against the shop front.
		blob(model, Vector3.new(width * 0.9, 1.2, 2.4), at * CFrame.new(0, 0.1, front - 1.3), SNOW_WHITE, SNOW)
	else
		local door = part(model, Vector3.new(2, 3.8, 0.2), at * CFrame.new(0, 1.9, front - 0.1), Color3.fromRGB(30, 46, 40), PLASTIC)
		part(model, Vector3.new(2.6, 0.3, 0.6), door.CFrame * CFrame.new(0, 2.05, -0.25), trim, PLASTIC)
		local lamp = part(model, Vector3.new(0.5, 0.7, 0.5), door.CFrame * CFrame.new(1.7, 1.2, -0.4), WARM, NEON)
		pointLight(lamp, WARM, 0.8, 8)
	end
end

-- A row of townhouses from `from` to `to` (both at street level), fronts facing `facing`.
local function terrace(model: Model, from: Vector3, to: Vector3, facing: Vector3, shopChance: number)
	local along = to - from
	local length = along.Magnitude
	local dir = along.Unit
	local done = 0
	while done < length - 4 do
		local width = math.min(random:NextInteger(13, 18), length - done)
		local middle = from + dir * (done + width / 2)
		local at = CFrame.lookAt(middle, middle + facing)
		-- Rows run side to side, so line the house's local X up with the row.
		townhouse(model, at, width, random:NextInteger(5, 8), random:NextNumber() < shopChance)
		done += width
	end
end

---------------------------------------------------------------------------
-- Square dressing
---------------------------------------------------------------------------

local BULB_COLORS = {
	Color3.fromRGB(255, 80, 70),
	Color3.fromRGB(90, 220, 120),
	Color3.fromRGB(255, 200, 70),
	Color3.fromRGB(90, 160, 255),
	Color3.fromRGB(240, 120, 220),
}

local function pine(model: Model, base: Vector3, height: number, decorated: boolean)
	local trunkHeight = height * 0.12
	disc(model, base + Vector3.new(0, trunkHeight / 2, 0), trunkHeight, height * 0.08, Color3.fromRGB(70, 50, 36), Enum.Material.Wood)
	local tiers = 7
	local green = Color3.fromRGB(30, 62, 46)
	for i = 0, tiers - 1 do
		local t = i / tiers
		local diameter = height * 0.55 * (1 - t * 0.85)
		local y = trunkHeight + t * height * 0.8
		disc(model, base + Vector3.new(0, y + 0.8, 0), 1.8, diameter, green:Lerp(Color3.fromRGB(44, 84, 60), t), Enum.Material.Grass)
		disc(model, base + Vector3.new(0, y + 1.75, 0), 0.25, diameter * 0.8, SNOW_WHITE, SNOW)
		if decorated then
			local count = math.max(4, math.floor(diameter * 1.6))
			for k = 1, count do
				local angle = (k / count) * math.pi * 2 + i * 0.7
				local color = BULB_COLORS[(k + i) % #BULB_COLORS + 1]
				local bulb = part(model, Vector3.new(0.38, 0.38, 0.38), CFrame.new(base + Vector3.new(math.cos(angle) * diameter / 2, y + 0.2, math.sin(angle) * diameter / 2)), color, NEON, Enum.PartType.Ball)
				table.insert(twinkles, { Part = bulb, Phase = random:NextNumber() * 6, Color = color })
			end
		end
	end
	if decorated then
		local star = part(model, Vector3.new(1.2, 1.2, 0.3), CFrame.new(base + Vector3.new(0, trunkHeight + height * 0.8 + 2.4, 0)) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(255, 220, 110), NEON)
		pointLight(star, Color3.fromRGB(255, 210, 140), 1.5, 14)
		-- Presents underneath.
		for k = 1, 5 do
			local angle = k * 1.3
			local size = Vector3.new(1.4, 1.1, 1.4) * random:NextNumber(0.7, 1.2)
			local at = CFrame.new(base + Vector3.new(math.cos(angle) * height * 0.22, size.Y / 2, math.sin(angle) * height * 0.22)) * CFrame.Angles(0, angle, 0)
			local color = BULB_COLORS[k]:Lerp(Color3.fromRGB(60, 60, 70), 0.35)
			part(model, size, at, color, PLASTIC)
			part(model, Vector3.new(size.X + 0.02, size.Y + 0.02, 0.22), at, Color3.fromRGB(236, 226, 200), Enum.Material.Fabric)
			part(model, Vector3.new(0.22, size.Y + 0.02, size.Z + 0.02), at, Color3.fromRGB(236, 226, 200), Enum.Material.Fabric)
		end
	end
end

local function lampPost(model: Model, base: Vector3)
	local black = Color3.fromRGB(24, 26, 30)
	disc(model, base + Vector3.new(0, 0.3, 0), 0.6, 1.1, black, METAL)
	disc(model, base + Vector3.new(0, 5, 0), 9.4, 0.32, black, METAL)
	part(model, Vector3.new(1.2, 0.2, 1.2), CFrame.new(base + Vector3.new(0, 9.6, 0)), black, METAL)
	local lantern = part(model, Vector3.new(0.9, 1.3, 0.9), CFrame.new(base + Vector3.new(0, 10.4, 0)), WARM, NEON)
	lantern.Transparency = 0.1
	part(model, Vector3.new(1.3, 0.3, 1.3), CFrame.new(base + Vector3.new(0, 11.2, 0)), black, METAL)
	part(model, Vector3.new(1.4, 0.25, 1.4), CFrame.new(base + Vector3.new(0, 11.45, 0)), SNOW_WHITE, SNOW)
	pointLight(lantern, WARM, 1.6, 20)
end

-- A string of coloured bulbs sagging between two points.
local function lightString(model: Model, from: Vector3, to: Vector3, sag: number)
	local count = math.floor((to - from).Magnitude / 1.6)
	local last: Vector3? = nil
	for i = 0, count do
		local t = i / count
		local at = from:Lerp(to, t) - Vector3.new(0, sag * 4 * t * (1 - t), 0)
		if last then
			local mid = (last + at) / 2
			local wire = part(model, Vector3.new(0.05, 0.05, (at - last).Magnitude), CFrame.lookAt(mid, at), Color3.fromRGB(20, 20, 22), PLASTIC)
			wire.CastShadow = false
		end
		local color = BULB_COLORS[i % #BULB_COLORS + 1]
		local bulb = part(model, Vector3.new(0.34, 0.45, 0.34), CFrame.new(at - Vector3.new(0, 0.3, 0)), color, NEON, Enum.PartType.Ball)
		table.insert(twinkles, { Part = bulb, Phase = random:NextNumber() * 6, Color = color })
		last = at
	end
end

local function snowman(model: Model, base: Vector3, turn: number)
	local at = CFrame.new(base) * CFrame.Angles(0, turn, 0)
	part(model, Vector3.new(3.2, 3.2, 3.2), at * CFrame.new(0, 1.5, 0), SNOW_WHITE, SNOW, Enum.PartType.Ball)
	part(model, Vector3.new(2.4, 2.4, 2.4), at * CFrame.new(0, 3.9, 0), SNOW_WHITE, SNOW, Enum.PartType.Ball)
	part(model, Vector3.new(1.7, 1.7, 1.7), at * CFrame.new(0, 5.7, 0), SNOW_WHITE, SNOW, Enum.PartType.Ball)
	local coal = Color3.fromRGB(20, 20, 22)
	for _, x in { -0.3, 0.3 } do
		part(model, Vector3.new(0.18, 0.18, 0.18), at * CFrame.new(x, 5.95, -0.78), coal, PLASTIC, Enum.PartType.Ball)
	end
	part(model, Vector3.new(0.18, 0.18, 0.7), at * CFrame.new(0, 5.7, -1.05), Color3.fromRGB(230, 120, 40), PLASTIC)
	for i = 0, 2 do
		part(model, Vector3.new(0.2, 0.2, 0.2), at * CFrame.new(0, 4.4 - i * 0.45, -1.17), coal, PLASTIC, Enum.PartType.Ball)
	end
	-- Scarf and a hat.
	disc(model, (at * CFrame.new(0, 5, 0)).Position, 0.35, 1.9, Color3.fromRGB(170, 40, 40), Enum.Material.Fabric)
	disc(model, (at * CFrame.new(0, 6.5, 0)).Position, 0.12, 1.8, coal, PLASTIC)
	disc(model, (at * CFrame.new(0, 7.1, 0)).Position, 1.1, 1.15, coal, PLASTIC)
	-- Stick arms.
	for _, side in { -1, 1 } do
		part(model, Vector3.new(2, 0.14, 0.14), at * CFrame.new(side * 1.9, 4.3, 0) * CFrame.Angles(0, 0, side * math.rad(25)), Color3.fromRGB(80, 56, 36), Enum.Material.Wood)
	end
end

-- A podium: a dark stone drum with a glowing blue top and the RUSH mark.
local function podium(model: Model, at: Vector3, diameter: number, height: number, main: boolean): BasePart
	local stone = Color3.fromRGB(40, 44, 58)
	disc(model, at + Vector3.new(0, height / 2 - 0.1, 0), height - 0.2, diameter, stone, Enum.Material.Slate)
	local rim = disc(model, at + Vector3.new(0, height - 0.05, 0), 0.2, diameter - 0.2, Color3.fromRGB(150, 216, 255), NEON)
	rim.Transparency = 0.15
	local top = disc(model, at + Vector3.new(0, height + 0.02, 0), 0.12, diameter - 1, Color3.fromRGB(60, 150, 230), NEON)
	top.Transparency = 0.25
	local inner = disc(model, at + Vector3.new(0, height + 0.05, 0), 0.1, diameter - 2.6, Color3.fromRGB(26, 56, 104), PLASTIC)
	inner.Transparency = 0.15
	-- Something solid to stand on (otherwise Roblox plays the falling animation).
	local floor = part(model, Vector3.new(diameter * 0.7, 0.4, diameter * 0.7), CFrame.new(at + Vector3.new(0, height - 0.2, 0)), stone, PLASTIC)
	floor.Transparency = 1
	floor.CanCollide = true
	floor.CanQuery = true
	-- The mark on top.
	local mark = part(model, Vector3.new(diameter - 3, 0.05, diameter - 3), CFrame.new(at + Vector3.new(0, height + 0.12, 0)) * CFrame.Angles(0, math.pi, 0), Color3.new(1, 1, 1), PLASTIC)
	mark.Transparency = 1
	sign(mark, Enum.NormalId.Top, "R", Color3.fromRGB(150, 220, 255), Vector2.new(200, 200), true)
	-- A soft glow on the snow around it.
	local halo = disc(model, at + Vector3.new(0, 0.04, 0), 0.06, diameter + 3, Color3.fromRGB(70, 150, 230), NEON)
	halo.Transparency = 0.82
	if main then
		pointLight(top, GLOW_BLUE, 1.6, 12)
	end
	return top
end

local function aurora(model: Model)
	local anchor = part(model, Vector3.new(1, 1, 1), CFrame.new(origin + Vector3.new(0, 0, 190)), Color3.new(1, 1, 1), PLASTIC)
	anchor.Transparency = 1
	local colors = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(80, 255, 170)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(70, 220, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(170, 90, 255)),
	})
	local fadeOut = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.55),
		NumberSequenceKeypoint.new(0.55, 0.78),
		NumberSequenceKeypoint.new(1, 1),
	})
	for i = -16, 16 do
		local x = i * 9
		local wave = math.sin(i * 0.45) * 26 + math.sin(i * 0.17) * 18
		local low = Vector3.new(x, 55 + math.sin(i * 0.6) * 8, wave)
		local high = low + Vector3.new(math.sin(i * 0.3) * 6, 70 + math.cos(i * 0.4) * 18, 0)
		local a0 = Instance.new("Attachment")
		a0.Position = low
		a0.Parent = anchor
		local a1 = Instance.new("Attachment")
		a1.Position = high
		a1.Parent = anchor
		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.FaceCamera = true
		beam.Width0 = 16
		beam.Width1 = 22
		beam.Color = colors
		beam.Transparency = fadeOut
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Brightness = 1.6
		beam.Segments = 4
		beam.Parent = anchor
		table.insert(auroras, { At = a0, Base = low, Phase = i * 0.5 })
		table.insert(auroras, { At = a1, Base = high, Phase = i * 0.5 + 1.3 })
	end
end

local function snowfall(model: Model)
	local cloud = part(model, Vector3.new(90, 1, 70), CFrame.new(origin + Vector3.new(0, 34, 18)), Color3.new(1, 1, 1), PLASTIC)
	cloud.Transparency = 1
	local snow = Instance.new("ParticleEmitter")
	snow.EmissionDirection = Enum.NormalId.Bottom
	snow.Rate = 260
	snow.Lifetime = NumberRange.new(9, 12)
	snow.Speed = NumberRange.new(3, 5)
	snow.SpreadAngle = Vector2.new(20, 20)
	snow.Size = NumberSequence.new(0.14)
	snow.Color = ColorSequence.new(Color3.fromRGB(240, 246, 255))
	snow.LightEmission = 0.4
	snow.LightInfluence = 0.3
	snow.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.1), NumberSequenceKeypoint.new(0.9, 0.2), NumberSequenceKeypoint.new(1, 1) })
	snow.Acceleration = Vector3.new(0.6, 0, 0)
	snow.RotSpeed = NumberRange.new(-60, 60)
	snow.Rotation = NumberRange.new(0, 360)
	snow.Parent = cloud
end

local function build(stage: Vector3)
	origin = stage + LIFT
	table.clear(invites)
	table.clear(auroras)
	table.clear(twinkles)
	shopIndex = 0
	random = Random.new(1207)
	local model = Instance.new("Model")
	model.Name = "HomeRoom"
	local o = CFrame.new(origin)

	-- The square: old cobbles with snow lying round the edges.
	local ground = part(model, Vector3.new(260, 1, 260), o * CFrame.new(0, -0.5, 60), Color3.fromRGB(64, 68, 86), Enum.Material.Cobblestone)
	ground.CanCollide = true
	part(model, Vector3.new(260, 0.3, 260), o * CFrame.new(0, -0.05, 160), SNOW_WHITE, SNOW)
	-- Pavements along the house fronts.
	part(model, Vector3.new(60, 0.4, 4), o * CFrame.new(0, 0.2, 42), Color3.fromRGB(86, 90, 104), Enum.Material.Concrete)
	part(model, Vector3.new(4, 0.4, 60), o * CFrame.new(28, 0.2, 14), Color3.fromRGB(86, 90, 104), Enum.Material.Concrete)
	part(model, Vector3.new(4, 0.4, 60), o * CFrame.new(-28, 0.2, 14), Color3.fromRGB(86, 90, 104), Enum.Material.Concrete)

	-- Houses: the back row (with a gap for the street), then both sides.
	terrace(model, origin + Vector3.new(64, 0, 49), origin + Vector3.new(6.5, 0, 49), Vector3.new(0, 0, -1), 0.6)
	terrace(model, origin + Vector3.new(-6.5, 0, 49), origin + Vector3.new(-64, 0, 49), Vector3.new(0, 0, -1), 0.6)
	terrace(model, origin + Vector3.new(35, 0, -16), origin + Vector3.new(35, 0, 44), Vector3.new(-1, 0, 0), 0.5)
	terrace(model, origin + Vector3.new(-35, 0, 44), origin + Vector3.new(-35, 0, -16), Vector3.new(1, 0, 0), 0.5)
	-- The street running away under the sign, houses either side, getting lost in the snow.
	terrace(model, origin + Vector3.new(11.5, 0, 54), origin + Vector3.new(11.5, 0, 130), Vector3.new(-1, 0, 0), 0.4)
	terrace(model, origin + Vector3.new(-11.5, 0, 130), origin + Vector3.new(-11.5, 0, 54), Vector3.new(1, 0, 0), 0.4)
	townhouse(model, CFrame.lookAt(origin + Vector3.new(0, 0, 140), origin + Vector3.new(0, 0, 130)), 18, 6, false)
	-- Lamps down the street.
	for z = 62, 122, 20 do
		lampPost(model, origin + Vector3.new(4.5, 0, z))
		lampPost(model, origin + Vector3.new(-4.5, 0, z + 10))
	end

	-- The big RUSH sign over the street, held up between the corner houses.
	local beam = part(model, Vector3.new(16, 0.5, 0.5), o * CFrame.new(0, 20, 50), Color3.fromRGB(24, 26, 30), METAL)
	beam.CastShadow = false
	local board = part(model, Vector3.new(11, 4.4, 0.6), o * CFrame.new(0, 17.4, 50), Color3.fromRGB(20, 20, 26), PLASTIC)
	part(model, Vector3.new(11.6, 5, 0.4), o * CFrame.new(0, 17.4, 50.2), Color3.fromRGB(220, 120, 50), NEON)
	sign(board, Enum.NormalId.Front, "RUSH", Color3.fromRGB(255, 170, 70), Vector2.new(500, 200), true)
	for _, x in { -4, 4 } do
		part(model, Vector3.new(0.12, 2.5, 0.12), o * CFrame.new(x, 20.9 - 1.25, 50), Color3.fromRGB(24, 26, 30), METAL)
	end
	pointLight(board, Color3.fromRGB(255, 150, 70), 2, 18)

	-- Podiums: yours in the middle, your squad's around it.
	podiumGlow = podium(model, origin, 10, PODIUM_TOP, true)
	for _, offset in HomeRoom.SquadSpots do
		local top = podium(model, origin + offset, 7, 1, false)
		local marker = part(model, Vector3.new(0.5, 0.5, 0.5), CFrame.new(top.Position + Vector3.new(0, 4.2, 0)), Color3.new(1, 1, 1), PLASTIC)
		marker.Transparency = 1
		table.insert(invites, marker)
	end

	-- Two decorated trees either side of the street, lamps round the square.
	pine(model, origin + Vector3.new(17, 0, 34), 22, true)
	pine(model, origin + Vector3.new(-18, 0, 36), 20, true)
	for _, at in { Vector3.new(22, 0, 8), Vector3.new(-22, 0, 8), Vector3.new(24, 0, 28), Vector3.new(-24, 0, 28), Vector3.new(30, 0, -8), Vector3.new(-30, 0, -8) } do
		lampPost(model, origin + at)
	end
	-- Plain snowy pines behind the roofs.
	for i = 1, 14 do
		local x = (i - 7.5) * 18 + random:NextNumber(-4, 4)
		pine(model, origin + Vector3.new(x, 0, 150 + random:NextNumber(0, 40)), random:NextNumber(26, 40), false)
	end
	-- Strings of lights across the square.
	lightString(model, origin + Vector3.new(30, 15, 44), origin + Vector3.new(-30, 15, 44), 3)
	lightString(model, origin + Vector3.new(30, 13, 20), origin + Vector3.new(-30, 13, 20), 3.5)
	lightString(model, origin + Vector3.new(30, 12, -2), origin + Vector3.new(-30, 12, -2), 3)

	snowman(model, origin + Vector3.new(24, 0, 30), math.rad(-30)) -- off to the side, clear of the INVITE podiums
	-- Snow drifts round the edge of the square and a few benches.
	for i = 1, 26 do
		local side = if i % 2 == 0 then 1 else -1
		local z = random:NextNumber(-12, 44)
		blob(model, Vector3.new(random:NextNumber(4, 9), random:NextNumber(1, 2.4), random:NextNumber(3, 6)), o * CFrame.new(side * random:NextNumber(24, 31), 0, z), SNOW_WHITE, SNOW)
	end
	for i = 1, 10 do
		blob(model, Vector3.new(random:NextNumber(3, 7), random:NextNumber(0.6, 1.4), random:NextNumber(3, 6)), o * CFrame.new(random:NextNumber(-24, 24), 0, random:NextNumber(18, 44)), SNOW_WHITE, SNOW)
	end
	for _, at in { CFrame.new(20, 0, 16) * CFrame.Angles(0, math.rad(90), 0), CFrame.new(-20, 0, 16) * CFrame.Angles(0, math.rad(-90), 0) } do
		local bench = o * at
		part(model, Vector3.new(5, 0.3, 1.4), bench * CFrame.new(0, 1.4, 0), Color3.fromRGB(96, 70, 50), Enum.Material.WoodPlanks)
		part(model, Vector3.new(5, 1.2, 0.25), bench * CFrame.new(0, 2.2, 0.6), Color3.fromRGB(96, 70, 50), Enum.Material.WoodPlanks)
		part(model, Vector3.new(5.1, 0.25, 1.4), bench * CFrame.new(0, 1.65, 0), SNOW_WHITE, SNOW)
		for _, dx in { -2.2, 2.2 } do
			part(model, Vector3.new(0.2, 1.4, 1.2), bench * CFrame.new(dx, 0.7, 0), Color3.fromRGB(24, 26, 30), METAL)
		end
	end

	aurora(model)
	snowfall(model)

	-- Lighting on you: a cool moonlit key from the front, a warm fill from the shops and a blue
	-- rim from behind so you stand out against the town.
	local chest = origin + Vector3.new(0, 4.5, 0)
	local function spot(position: Vector3, aim: Vector3, color: Color3, brightness: number, range: number, angle: number, shadows: boolean)
		local holder = part(model, Vector3.new(0.5, 0.5, 0.5), CFrame.lookAt(position, aim), Color3.new(1, 1, 1), PLASTIC)
		holder.Transparency = 1
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Front
		light.Color = color
		light.Brightness = brightness
		light.Range = range
		light.Angle = angle
		light.Shadows = shadows
		light.Parent = holder
	end
	spot(origin + Vector3.new(7, 13, -11), chest, Color3.fromRGB(214, 226, 255), 2.2, 30, 40, true)
	spot(origin + Vector3.new(-8, 6, -9), chest, Color3.fromRGB(255, 206, 160), 0.7, 24, 55, false)
	spot(origin + Vector3.new(-2, 11, 7), chest + Vector3.new(0, 1, 0), Color3.fromRGB(120, 180, 255), 3, 20, 55, false)
	spot(origin + Vector3.new(3, 10, 7), chest + Vector3.new(0, 1, 0), Color3.fromRGB(170, 140, 255), 1.8, 20, 55, false)

	model.Parent = workspace
	room = model
end

function HomeRoom.ensure(stage: Vector3)
	if not room or not room.Parent then
		build(stage)
	end
end

-- Where the lobby puts your feet (it keeps your height above the stage podium's top).
function HomeRoom.spot(): Vector3
	return origin + Vector3.new(0, PODIUM_TOP - STAGE_PODIUM_TOP, 0)
end

-- Points above the empty squad podiums, for the "+ INVITE" buttons.
function HomeRoom.invitePoints(): { BasePart }
	return invites
end

function HomeRoom.update(dt: number)
	clock += dt
	-- The aurora ripples slowly.
	for _, entry in auroras do
		entry.At.Position = entry.Base + Vector3.new(math.sin(clock * 0.25 + entry.Phase) * 5, math.sin(clock * 0.18 + entry.Phase) * 3, math.cos(clock * 0.2 + entry.Phase) * 4)
	end
	-- Bulbs twinkle.
	for _, entry in twinkles do
		local k = 0.5 + 0.5 * math.sin(clock * 2.2 + entry.Phase)
		entry.Part.Color = entry.Color:Lerp(Color3.fromRGB(40, 40, 50), 0.55 * (1 - k))
	end
	if podiumGlow then
		podiumGlow.Transparency = 0.22 + 0.08 * math.sin(clock * 1.5)
	end
end

return HomeRoom
