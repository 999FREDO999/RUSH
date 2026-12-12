--!strict
-- The Store scene: a late-night showroom only you can see (built on your device). Polished
-- black marble, a rain-streaked window wall looking out over a city skyline, a lit-up RUSH
-- STORE sign, sweeping ceiling spotlights, and displays that show what's actually on sale:
-- today's gun camos on the wall, today's helmet camos turning on glass plinths, today's
-- glider hanging from the ceiling, and the Feature of the Week in its own lit case.
-- It sits high above your lobby stage (above the Locker room and the Gunsmith workshop).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local GunLooks = require(ReplicatedStorage.Shared.GunLooks)

local StoreRoom = {}

local LIFT = Vector3.new(0, 540, 0)
local STAGE_PODIUM_TOP = 1.5 -- you stand on the floor here (see LockerRoom)
StoreRoom.Ambient = Color3.fromRGB(46, 46, 58) -- cool and moody (FREDO found it too bright)
StoreRoom.Lighting = {
	Lighting = { ExposureCompensation = -0.35, EnvironmentDiffuseScale = 0.35 },
	RushBloom = { Intensity = 0.6, Threshold = 1.4 },
}

local YELLOW = Color3.fromRGB(226, 180, 78)
local METAL = Enum.Material.Metal
local PLASTIC = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon
local GLASS = Enum.Material.Glass

local room: Model? = nil
local displays: Model? = nil
local origin = Vector3.zero
local shownRotation = -1
local clock = 0
-- Things that move every frame.
local sweepers: { { Part: BasePart, Base: CFrame, Speed: number, Phase: number, Offset: CFrame } } = {}
local blinkers: { { Part: BasePart, Phase: number } } = {}
local spinners: { { Parts: { [BasePart]: CFrame }, Center: CFrame, Speed: number } } = {}
local ringDashes: { { Part: BasePart, Angle: number } } = {}
local swingers: { { Parts: { [BasePart]: CFrame }, Pivot: CFrame } } = {}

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

local function sign(target: BasePart, face: Enum.NormalId, words: string, color: Color3, font: Enum.Font?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.CanvasSize = Vector2.new(800, 200)
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = font or Enum.Font.BuilderSansExtraBold
	label.TextScaled = true
	label.Text = words
	label.TextColor3 = color
	label.Parent = gui
	gui.Parent = target
end

local function light(kind: string, parent: BasePart, color: Color3, brightness: number, range: number, angle: number?, face: Enum.NormalId?, shadows: boolean?)
	local l: Light
	if kind == "Spot" then
		local spot = Instance.new("SpotLight")
		spot.Angle = angle or 45
		spot.Face = face or Enum.NormalId.Front
		l = spot
	elseif kind == "Surface" then
		local surface = Instance.new("SurfaceLight")
		surface.Angle = angle or 90
		surface.Face = face or Enum.NormalId.Bottom
		l = surface
	else
		l = Instance.new("PointLight")
	end
	l.Color = color
	l.Brightness = brightness
	local anyLight: any = l
	anyLight.Range = range
	l.Shadows = shadows == true
	l.Parent = parent
end

---------------------------------------------------------------------------
-- The room: floor, window wall, skyline, rain, ceiling, sign, lights
---------------------------------------------------------------------------

local function buildSkyline(model: Model, o: CFrame)
	local random = Random.new(1717)
	-- A black box all round the city so no daytime sky shows through the window.
	part(model, Vector3.new(260, 140, 2), o * CFrame.new(0, 30, 130), Color3.fromRGB(8, 9, 14), PLASTIC)
	part(model, Vector3.new(260, 2, 130), o * CFrame.new(0, 100, 66), Color3.fromRGB(8, 9, 14), PLASTIC)
	part(model, Vector3.new(2, 140, 130), o * CFrame.new(130, 30, 66), Color3.fromRGB(8, 9, 14), PLASTIC)
	part(model, Vector3.new(2, 140, 130), o * CFrame.new(-130, 30, 66), Color3.fromRGB(8, 9, 14), PLASTIC)
	part(model, Vector3.new(260, 2, 130), o * CFrame.new(0, -40, 66), Color3.fromRGB(10, 10, 14), PLASTIC)
	-- A pale moon and a soft glow on the horizon.
	local moon = part(model, Vector3.new(0.5, 12, 12), o * CFrame.new(-38, 62, 125) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(220, 222, 230), NEON, Enum.PartType.Cylinder)
	moon.Transparency = 0.1
	local haze = part(model, Vector3.new(250, 30, 1), o * CFrame.new(0, -6, 124), Color3.fromRGB(60, 50, 80), NEON)
	haze.Transparency = 0.7
	-- Towers, nearer ones shorter, each with lit windows and some with a blinking red light.
	for i = 1, 34 do
		local depth = random:NextNumber(45, 115)
		local x = random:NextNumber(-110, 110)
		local width = random:NextNumber(8, 18)
		local height = random:NextNumber(18, 40) + depth * 0.35
		local base = o * CFrame.new(x, -30, depth)
		local shade = random:NextNumber(14, 26)
		part(model, Vector3.new(width, height, width * 0.8), base * CFrame.new(0, height / 2, 0), Color3.fromRGB(shade, shade, shade + 6), Enum.Material.Concrete)
		local warm = random:NextNumber() < 0.6
		local rows = math.floor(height / 3)
		local cols = math.max(2, math.floor(width / 2.6))
		for r = 1, rows do
			for c = 1, cols do
				if random:NextNumber() < 0.3 then
					local wx = (c - (cols + 1) / 2) * (width / (cols + 0.5))
					local window = part(model, Vector3.new(1.1, 1.3, 0.2), base * CFrame.new(wx, r * 3, -width * 0.4 - 0.1),
						if warm then Color3.fromRGB(255, 210, 140) else Color3.fromRGB(170, 200, 255), NEON)
					window.Transparency = random:NextNumber(0.1, 0.5)
				end
			end
		end
		if random:NextNumber() < 0.45 then
			local beacon = part(model, Vector3.new(0.8, 0.8, 0.8), base * CFrame.new(0, height + 0.6, 0), Color3.fromRGB(255, 50, 40), NEON, Enum.PartType.Ball)
			table.insert(blinkers, { Part = beacon, Phase = random:NextNumber(0, 6) })
		end
	end
	-- Rain falling past the window.
	local emitterPart = part(model, Vector3.new(80, 1, 20), o * CFrame.new(0, 34, 26), Color3.new(0, 0, 0), PLASTIC)
	emitterPart.Transparency = 1
	local rain = Instance.new("ParticleEmitter")
	rain.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	rain.Color = ColorSequence.new(Color3.fromRGB(170, 190, 220))
	rain.LightEmission = 0.3
	rain.Transparency = NumberSequence.new(0.55)
	rain.Size = NumberSequence.new(0.12)
	rain.Squash = NumberSequence.new(5) -- long thin streaks
	rain.Orientation = Enum.ParticleOrientation.VelocityParallel
	rain.EmissionDirection = Enum.NormalId.Bottom
	rain.Speed = NumberRange.new(70, 90)
	rain.Lifetime = NumberRange.new(0.8, 1)
	rain.Rate = 260
	rain.Acceleration = Vector3.new(-6, 0, 0)
	rain.Parent = emitterPart
end

local function build(stage: Vector3)
	origin = stage + LIFT
	table.clear(sweepers)
	table.clear(blinkers)
	table.clear(ringDashes)
	local model = Instance.new("Model")
	model.Name = "StoreRoom"
	local o = CFrame.new(origin)

	-- Polished black marble floor with gold inlay lines, solid so you stand on it.
	local floor = part(model, Vector3.new(44, 1, 44), o * CFrame.new(0, -0.5, -6), Color3.fromRGB(20, 20, 24), Enum.Material.Marble)
	floor.Reflectance = 0.12
	floor.CanCollide = true
	floor.CanQuery = true
	for _, x in { -12, 12 } do
		part(model, Vector3.new(0.15, 0.02, 44), o * CFrame.new(x, 0.01, -6), YELLOW, METAL)
	end
	part(model, Vector3.new(44, 0.02, 0.15), o * CFrame.new(0, 0.01, -8), YELLOW, METAL)

	-- The ring you stand in: a dark disc, a gold edge and glowing dashes that circle slowly.
	part(model, Vector3.new(0.04, 7, 7), o * CFrame.new(0, 0.02, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(14, 14, 18), Enum.Material.Glass, Enum.PartType.Cylinder)
	part(model, Vector3.new(0.03, 7.4, 7.4), o * CFrame.new(0, 0.015, 0) * CFrame.Angles(0, 0, math.rad(90)), YELLOW, METAL, Enum.PartType.Cylinder)
	for i = 0, 15 do
		local angle = i / 16 * math.pi * 2
		local dash = part(model, Vector3.new(0.9, 0.05, 0.18), CFrame.new(), Color3.fromRGB(255, 220, 140), NEON)
		table.insert(ringDashes, { Part = dash, Angle = angle })
	end

	-- Side walls: dark panels with vertical light strips.
	for _, side in { -1, 1 } do
		part(model, Vector3.new(1, 22, 44), o * CFrame.new(side * 21, 10, -6), Color3.fromRGB(24, 25, 30), Enum.Material.SmoothPlastic)
		for z = -22, 10, 8 do
			local strip = part(model, Vector3.new(0.1, 16, 0.25), o * CFrame.new(side * 20.45, 9, z), Color3.fromRGB(150, 160, 190), NEON)
			strip.Transparency = 0.5
		end
	end
	part(model, Vector3.new(44, 22, 1), o * CFrame.new(0, 10, -28), Color3.fromRGB(24, 25, 30), PLASTIC)

	-- The window wall: tall glass panes in black frames, from floor to ceiling.
	part(model, Vector3.new(44, 0.8, 1.2), o * CFrame.new(0, 0.4, 14), Color3.fromRGB(14, 14, 16), METAL)
	part(model, Vector3.new(44, 1.2, 1.2), o * CFrame.new(0, 19.4, 14), Color3.fromRGB(14, 14, 16), METAL)
	for x = -20, 20, 5 do
		part(model, Vector3.new(0.4, 20, 0.8), o * CFrame.new(x, 10, 14), Color3.fromRGB(14, 14, 16), METAL)
	end
	part(model, Vector3.new(44, 0.3, 0.6), o * CFrame.new(0, 7, 14), Color3.fromRGB(14, 14, 16), METAL)
	local glass = part(model, Vector3.new(42, 19, 0.2), o * CFrame.new(0, 10, 14.1), Color3.fromRGB(120, 140, 170), GLASS)
	glass.Transparency = 0.78
	glass.Reflectance = 0.08
	buildSkyline(model, o)

	-- Ceiling with a big light ring over you, and track spotlights that sweep the room.
	part(model, Vector3.new(44, 1, 44), o * CFrame.new(0, 20.5, -6), Color3.fromRGB(12, 12, 14), PLASTIC)
	local halo = part(model, Vector3.new(0.3, 12, 12), o * CFrame.new(0, 19.8, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(240, 236, 228), NEON, Enum.PartType.Cylinder)
	part(model, Vector3.new(0.32, 11, 11), o * CFrame.new(0, 19.78, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(12, 12, 14), PLASTIC, Enum.PartType.Cylinder)
	light("Surface", halo, Color3.fromRGB(240, 232, 220), 1.4, 22, 70, Enum.NormalId.Left)
	part(model, Vector3.new(0.3, 0.3, 36), o * CFrame.new(-9, 19.6, -6), Color3.fromRGB(30, 30, 34), METAL)
	part(model, Vector3.new(0.3, 0.3, 36), o * CFrame.new(9, 19.6, -6), Color3.fromRGB(30, 30, 34), METAL)
	for i, at in { Vector3.new(-9, 19, -14), Vector3.new(9, 19, -14), Vector3.new(-9, 19, 4), Vector3.new(9, 19, 4) } do
		local head = part(model, Vector3.new(0.6, 0.6, 0.9), o * CFrame.new(at), Color3.fromRGB(26, 26, 30), METAL)
		local beamColor = if i % 2 == 0 then Color3.fromRGB(255, 214, 140) else Color3.fromRGB(170, 190, 255)
		light("Spot", head, beamColor, 2.2, 30, 22, Enum.NormalId.Front)
		-- A faint shaft of light so the beam shows in the air.
		local shaft = part(model, Vector3.new(1.6, 1.6, 16), CFrame.new(), beamColor, NEON)
		shaft.Transparency = 0.95
		local base = CFrame.new(o.Position + at)
		table.insert(sweepers, { Part = head, Base = base, Speed = 0.35 + i * 0.07, Phase = i * 1.3, Offset = CFrame.identity })
		table.insert(sweepers, { Part = shaft, Base = base, Speed = 0.35 + i * 0.07, Phase = i * 1.3, Offset = CFrame.new(0, 0, -8) })
	end

	-- RUSH STORE sign hanging in front of the window, with a gold frame and glow.
	local signBack = part(model, Vector3.new(12, 2.6, 0.3), o * CFrame.new(0, 15.5, 12.6), Color3.fromRGB(10, 10, 12), PLASTIC)
	sign(signBack, Enum.NormalId.Front, "RUSH STORE", YELLOW)
	for _, dy in { -1.35, 1.35 } do
		part(model, Vector3.new(12.2, 0.1, 0.35), o * CFrame.new(0, 15.5 + dy, 12.6), YELLOW, NEON)
	end
	for _, dx in { -6.05, 6.05 } do
		part(model, Vector3.new(0.1, 2.8, 0.35), o * CFrame.new(dx, 15.5, 12.6), YELLOW, NEON)
		part(model, Vector3.new(0.05, 3.6, 0.05), o * CFrame.new(dx * 0.8, 18.4, 12.6), Color3.fromRGB(40, 40, 44), METAL)
	end
	light("Point", signBack, Color3.fromRGB(255, 200, 110), 1.2, 16)

	-- Three-point lighting on you, a little cooler than the Locker.
	local chest = origin + Vector3.new(0, 3, 0)
	local function spot(position: Vector3, aim: Vector3, color: Color3, brightness: number, range: number, angle: number, shadows: boolean)
		local holder = part(model, Vector3.new(0.4, 0.4, 0.4), CFrame.lookAt(position, aim), Color3.new(1, 1, 1), PLASTIC)
		holder.Transparency = 1
		light("Spot", holder, color, brightness, range, angle, Enum.NormalId.Front, shadows)
	end
	spot(origin + Vector3.new(7, 11, -9), chest, Color3.fromRGB(255, 236, 214), 3, 28, 40, true) -- key
	spot(origin + Vector3.new(-8, 5, -8), chest, Color3.fromRGB(150, 170, 230), 1, 22, 60, false) -- fill
	spot(origin + Vector3.new(0, 11, 7), chest + Vector3.new(0, 1, 0), Color3.fromRGB(255, 190, 110), 3.5, 20, 55, false) -- warm rim from the sign side

	model.Parent = workspace
	room = model
end

---------------------------------------------------------------------------
-- Displays: what's on sale today
---------------------------------------------------------------------------

-- A plain rifle (used when there's no gun model of FREDO's), front toward -Z, about 3 long.
local function plainRifle(parent: Model, at: CFrame, main: Color3, second: Color3, material: Enum.Material)
	local dark = Color3.fromRGB(28, 28, 30)
	part(parent, Vector3.new(0.34, 0.42, 1.5), at * CFrame.new(0, 0.1, -0.2), main, material)
	part(parent, Vector3.new(0.28, 0.4, 0.95), at * CFrame.new(0, 0.04, 1), second, material)
	part(parent, Vector3.new(0.22, 0.5, 0.26), at * CFrame.new(0, -0.25, 0.25), second, material)
	part(parent, Vector3.new(0.24, 0.62, 0.32), at * CFrame.new(0, -0.28, -0.5), second, material)
	part(parent, Vector3.new(0.3, 0.3, 0.6), at * CFrame.new(0, 0.08, -1.2), main, material)
	part(parent, Vector3.new(0.8, 0.14, 0.14), at * CFrame.new(0, 0.12, -1.85) * CFrame.Angles(0, math.rad(90), 0), dark, METAL, Enum.PartType.Cylinder)
	part(parent, Vector3.new(0.16, 0.16, 0.6), at * CFrame.new(0, 0.4, -0.2), dark, METAL)
end

-- A gun for a display, painted with a camo. Uses FREDO's model if there is one.
local function displayGun(parent: Model, gunId: string, at: CFrame, skinId: string?)
	local skin = (Cosmetics.find("GunSkin", skinId) or Cosmetics.GunSkins[1]) :: any
	local main = skin.Primary or Color3.fromRGB(46, 48, 52)
	local second = skin.Secondary or main
	local material = Cosmetics.stableFinish(skin.Material or PLASTIC)
	local custom = GunLooks.place(gunId, 3, at)
	if custom then
		if skin.Primary then
			Cosmetics.paintWeapon(custom, main, second, material)
		end
		custom.Parent = parent
		return
	end
	plainRifle(parent, at, main, second, material)
end

-- A helmet on a stand, painted with a helmet camo. Returns its parts (to turn them).
local function displayHelmet(parent: Model, at: CFrame, camoId: string?): { BasePart }
	local camo = (Cosmetics.find("Helmet", camoId) or Cosmetics.HelmetCamos[1]) :: any
	local main = camo.Primary or Color3.fromRGB(84, 88, 70)
	local second = camo.Secondary or main
	local material = camo.Material or PLASTIC
	local pieces = {}
	local shell = part(parent, Vector3.new(1.5, 1.05, 1.55), at * CFrame.new(0, 0.35, 0), main, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = shell
	table.insert(pieces, shell)
	for _, side in { -1, 1 } do
		table.insert(pieces, part(parent, Vector3.new(0.08, 0.16, 0.8), at * CFrame.new(side * 0.74, 0.28, 0), second, material))
	end
	table.insert(pieces, part(parent, Vector3.new(0.42, 0.24, 0.1), at * CFrame.new(0, 0.5, -0.76) * CFrame.Angles(math.rad(-18), 0, 0), second, material))
	table.insert(pieces, part(parent, Vector3.new(0.46, 0.26, 0.18), at * CFrame.new(0, 0.45, 0.8) * CFrame.Angles(math.rad(14), 0, 0), second, material))
	return pieces
end

-- A glass plinth with a light inside and a small name plate.
local function plinth(parent: Model, at: CFrame, label: string, color: Color3)
	part(parent, Vector3.new(2.2, 3, 2.2), at * CFrame.new(0, 1.5, 0), Color3.fromRGB(16, 16, 20), PLASTIC)
	local top = part(parent, Vector3.new(2.3, 0.12, 2.3), at * CFrame.new(0, 3.06, 0), color, NEON)
	top.Transparency = 0.4
	light("Point", top, color, 0.8, 7)
	local cover = part(parent, Vector3.new(2.1, 2.2, 2.1), at * CFrame.new(0, 4.2, 0), Color3.fromRGB(200, 220, 240), GLASS)
	cover.Transparency = 0.85
	local plate = part(parent, Vector3.new(1.8, 0.4, 0.05), at * CFrame.new(0, 2.4, -1.13), Color3.fromRGB(10, 10, 12), PLASTIC)
	sign(plate, Enum.NormalId.Front, label, color, Enum.Font.BuilderSansBold)
end

local buildShowcase: (Model, CFrame, number) -> ()

local function rarityColor(item: any): Color3
	return Cosmetics.RarityColors[item and item.Rarity] or Color3.fromRGB(200, 200, 210)
end

-- The showcase behind you: every item in today's Store in its own lit glass case, two rows
-- of them along the window, always on show. Each item turns slowly on its stand.
local SHOWCASE_ORDER = { "Outfit", "Backpack", "Helmet", "Chest", "GunSkin", "Breaker", "Glider", "GliderCamo", "Emote" }
local function showcaseItem(parent: Model, category: string, id: string, center: CFrame): { BasePart }
	local before: { [Instance]: boolean } = {}
	for _, d in parent:GetDescendants() do
		before[d] = true
	end
	local item = Cosmetics.find(category, id) :: any
	if category == "GunSkin" then
		displayGun(parent, "Ranger", center * CFrame.Angles(0, math.rad(90), 0), id)
	elseif category == "Helmet" then
		displayHelmet(parent, center * CFrame.new(0, -0.35, 0), id)
	elseif category == "Chest" and item then
		local main = item.Primary or Color3.fromRGB(80, 84, 68)
		local second = item.Secondary or main
		part(parent, Vector3.new(1.5, 1.8, 0.22), center, main, item.Material or PLASTIC)
		for _, side in { -1, 1 } do
			part(parent, Vector3.new(0.22, 0.7, 0.26), center * CFrame.new(side * 0.5, 1.15, 0), second, PLASTIC)
		end
		part(parent, Vector3.new(1.55, 0.2, 0.26), center * CFrame.new(0, -0.5, 0), second, PLASTIC)
	elseif category == "Breaker" and item then
		local custom = GunLooks.place("Breaker", 2.2, center * CFrame.Angles(math.rad(90), 0, 0))
		if custom then
			if item ~= Cosmetics.BreakerSkins[1] then
				Cosmetics.paintWeapon(custom, item.Color, item.Color:Lerp(Color3.new(0, 0, 0), 0.35), item.Material)
			end
			custom.Parent = parent
		else
			part(parent, Vector3.new(0.18, 2.2, 0.18), center, Color3.fromRGB(60, 60, 64), METAL)
			part(parent, Vector3.new(0.9, 0.35, 0.3), center * CFrame.new(0, 0.95, 0), item.Color, item.Material or METAL)
		end
	elseif (category == "Glider" or category == "GliderCamo") and item then
		local glider = Cosmetics.buildGlider(if category == "Glider" then id else nil, if category == "GliderCamo" then id else nil)
		pcall(function()
			glider:ScaleTo(0.28)
		end)
		glider:PivotTo(center * CFrame.Angles(math.rad(-20), 0, 0))
		glider.Parent = parent
	elseif category == "Backpack" and item and item.Gear then
		part(parent, Vector3.new(1.2, 1.5, 0.7), center, item.Gear.Color, item.Gear.Material or Enum.Material.Fabric)
		part(parent, Vector3.new(1, 0.5, 0.35), center * CFrame.new(0, -0.3, -0.5), item.Gear.Color:Lerp(Color3.new(0, 0, 0), 0.2), Enum.Material.Fabric)
	else
		-- Characters and emotes: a lit card with the name and colours.
		local card = part(parent, Vector3.new(1.6, 2, 0.08), center, Color3.fromRGB(18, 18, 22), PLASTIC)
		sign(card, Enum.NormalId.Front, if item then string.upper(item.Name) else "", rarityColor(item))
		sign(card, Enum.NormalId.Back, if item then string.upper(item.Name) else "", rarityColor(item))
	end
	local parts: { BasePart } = {}
	for _, d in parent:GetDescendants() do
		if not before[d] and d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			table.insert(parts, d)
		end
	end
	return parts
end

buildShowcase = function(model: Model, o: CFrame, rotation: number)
	local entries: { { Category: string, Id: string } } = {}
	local all = Cosmetics.shopItems(rotation)
	for _, category in SHOWCASE_ORDER do
		for _, entry in all do
			if entry.Category == category then
				table.insert(entries, entry)
			end
		end
	end
	local perRow = math.max(1, math.ceil(#entries / 2))
	local spacing = 2.9
	for index, entry in entries do
		local row = (index - 1) // perRow
		local column = (index - 1) % perRow
		local x = (column - (perRow - 1) / 2) * spacing
		local base = o * CFrame.new(x, row * 3.3, 10.6)
		local item = Cosmetics.find(entry.Category, entry.Id)
		local color = rarityColor(item)
		-- Dark plinth, a glowing rarity strip, the glass, and a name plate.
		part(model, Vector3.new(2.6, 0.9, 2), base * CFrame.new(0, 0.45, 0), Color3.fromRGB(16, 16, 20), PLASTIC)
		local strip = part(model, Vector3.new(2.62, 0.08, 2.02), base * CFrame.new(0, 0.92, 0), color, NEON)
		strip.Transparency = 0.25
		local glass = part(model, Vector3.new(2.5, 2.3, 1.9), base * CFrame.new(0, 2.1, 0), Color3.fromRGB(200, 220, 240), GLASS)
		glass.Transparency = 0.88
		local cap = part(model, Vector3.new(2.6, 0.12, 2), base * CFrame.new(0, 3.3, 0), Color3.fromRGB(20, 20, 24), METAL)
		light("Spot", cap, color:Lerp(Color3.new(1, 1, 1), 0.5), 1.1, 5, 70, Enum.NormalId.Bottom)
		local plate = part(model, Vector3.new(2.2, 0.32, 0.05), base * CFrame.new(0, 0.5, -1.03), Color3.fromRGB(10, 10, 12), PLASTIC)
		sign(plate, Enum.NormalId.Front, if item then string.upper(item.Name) else "", color, Enum.Font.BuilderSansBold)
		local center = base * CFrame.new(0, 2.05, 0) * CFrame.Angles(0, math.pi, 0)
		local rest: { [BasePart]: CFrame } = {}
		for _, p in showcaseItem(model, entry.Category, entry.Id, center) do
			rest[p] = center:ToObjectSpace(p.CFrame)
		end
		table.insert(spinners, { Parts = rest, Center = center, Speed = 0.35 + (index % 5) * 0.05 })
	end
end

local function buildDisplays(rotation: number)
	if displays then
		displays:Destroy()
	end
	table.clear(spinners)
	table.clear(swingers)
	local model = Instance.new("Model")
	model.Name = "StoreDisplays"
	local o = CFrame.new(origin)
	local today: { [string]: { string } } = {}
	for _, entry in Cosmetics.shopItems(rotation) do
		today[entry.Category] = today[entry.Category] or {}
		table.insert(today[entry.Category], entry.Id)
	end

	-- Gun wall on the screen-left wall (+X): today's gun camos on lit pegs.
	local gunWall = o * CFrame.new(20.3, 0, -2) * CFrame.Angles(0, math.rad(-90), 0)
	part(model, Vector3.new(14, 8, 0.3), gunWall * CFrame.new(0, 6.5, 0), Color3.fromRGB(34, 30, 28), Enum.Material.WoodPlanks)
	local wallTitle = part(model, Vector3.new(6, 0.9, 0.1), gunWall * CFrame.new(0, 11.1, -0.2), Color3.fromRGB(10, 10, 12), PLASTIC)
	sign(wallTitle, Enum.NormalId.Front, "TODAY'S GUN CAMOS", Color3.fromRGB(230, 230, 236))
	for i, id in today.GunSkin or ({} :: { string }) do
		local y = 4 + (i - 1) * 2.4
		local at = gunWall * CFrame.new(0, y, -0.6) * CFrame.Angles(0, math.rad(90), 0)
		displayGun(model, "Ranger", at, id)
		for _, dz in { -0.7, 0.7 } do
			part(model, Vector3.new(0.12, 0.12, 0.5), gunWall * CFrame.new(dz, y - 0.35, -0.3), Color3.fromRGB(160, 162, 166), METAL)
		end
		local item = Cosmetics.find("GunSkin", id)
		local lamp = part(model, Vector3.new(0.4, 0.2, 0.4), gunWall * CFrame.new(0, y + 1, -1.2), Color3.fromRGB(20, 20, 22), METAL)
		light("Spot", lamp, rarityColor(item), 1.6, 6, 70, Enum.NormalId.Bottom)
	end

	-- Helmet camos turning on glass plinths along the screen-right side (-X).
	for i, id in today.Helmet or ({} :: { string }) do
		local at = o * CFrame.new(-15, 0, -4 + (i - 1) * 5)
		local item = Cosmetics.find("Helmet", id)
		plinth(model, at, if item then string.upper(item.Name) else "", rarityColor(item))
		local center = at * CFrame.new(0, 3.9, 0)
		local rest: { [BasePart]: CFrame } = {}
		for _, p in displayHelmet(model, center, id) do
			rest[p] = center:ToObjectSpace(p.CFrame)
		end
		table.insert(spinners, { Parts = rest, Center = center, Speed = 0.5 + i * 0.1 })
	end

	-- Today's glider hanging from the ceiling behind you, swaying a little.
	local gliderId = (today.Glider or {})[1]
	local camoId = (today.GliderCamo or {})[1]
	local glider = Cosmetics.buildGlider(gliderId, camoId)
	local pivot = o * CFrame.new(9, 19.5, 8)
	glider:PivotTo(pivot * CFrame.new(0, -9, 0) * CFrame.Angles(math.rad(-12), math.rad(-30), math.rad(8)))
	local hanging: { [BasePart]: CFrame } = {}
	for _, d in glider:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			hanging[d] = pivot:ToObjectSpace(d.CFrame)
		end
	end
	glider.Parent = model
	for _, dx in { -2.5, 2.5 } do
		local cable = part(model, Vector3.new(0.05, 4, 0.05), pivot * CFrame.new(dx, -2, 0), Color3.fromRGB(60, 60, 64), METAL)
		hanging[cable] = pivot:ToObjectSpace(cable.CFrame)
	end
	table.insert(swingers, { Parts = hanging, Pivot = pivot })

	-- Feature of the Week: a gold-lit glass case, front left, with the set's helmet and gun.
	local set = Cosmetics.weeklySet(workspace:GetServerTimeNow())
	if set then
		local case = o * CFrame.new(10, 0, -7)
		part(model, Vector3.new(4.4, 2.6, 2.4), case * CFrame.new(0, 1.3, 0), Color3.fromRGB(14, 14, 16), PLASTIC)
		local base = part(model, Vector3.new(4.5, 0.1, 2.5), case * CFrame.new(0, 2.65, 0), YELLOW, NEON)
		base.Transparency = 0.3
		light("Point", base, YELLOW, 1.2, 9)
		local cover = part(model, Vector3.new(4.3, 2.4, 2.3), case * CFrame.new(0, 3.9, 0), Color3.fromRGB(230, 220, 190), GLASS)
		cover.Transparency = 0.86
		local plate = part(model, Vector3.new(4, 0.6, 0.05), case * CFrame.new(0, 1.9, -1.23), Color3.fromRGB(10, 10, 12), PLASTIC)
		sign(plate, Enum.NormalId.Front, `FEATURE OF THE WEEK · {string.upper(set.Name)}`, YELLOW)
		local center = case * CFrame.new(-1, 3.5, 0)
		local rest: { [BasePart]: CFrame } = {}
		for _, p in displayHelmet(model, center, set.Items.Helmet) do
			rest[p] = center:ToObjectSpace(p.CFrame)
		end
		table.insert(spinners, { Parts = rest, Center = center, Speed = 0.6 })
		displayGun(model, "Ranger", case * CFrame.new(1, 3.4, 0) * CFrame.Angles(0, math.rad(90), math.rad(12)), set.Items.GunSkin)
	end

	buildShowcase(model, o, rotation)

	model.Parent = room
	displays = model
end

---------------------------------------------------------------------------

function StoreRoom.ensure(stage: Vector3)
	if not room or not room.Parent then
		build(stage)
		shownRotation = -1
	end
	local rotation = Cosmetics.shopRotation(workspace:GetServerTimeNow())
	if rotation ~= shownRotation or not displays or not displays.Parent then
		shownRotation = rotation
		buildDisplays(rotation)
	end
end

function StoreRoom.spot(): Vector3
	return origin - Vector3.new(0, STAGE_PODIUM_TOP, 0)
end

-- Every frame while the Store shows: spotlights sweep, beacons blink, helmets turn, the
-- glider sways and the dashes round your feet circle.
function StoreRoom.update(dt: number)
	clock += dt
	for _, s in sweepers do
		local t = clock * s.Speed + s.Phase
		local aim = s.Base * CFrame.Angles(math.rad(-58 + 10 * math.sin(t * 1.3)), math.rad(35 * math.sin(t)), 0)
		s.Part.CFrame = aim * s.Offset
	end
	for _, b in blinkers do
		b.Part.Transparency = if math.sin(clock * 2.2 + b.Phase) > 0.6 then 0 else 0.85
	end
	for _, s in spinners do
		local turn = s.Center * CFrame.Angles(0, clock * s.Speed, 0) * CFrame.new(0, 0.08 * math.sin(clock * 1.4), 0)
		for p, at in s.Parts do
			p.CFrame = turn * at
		end
	end
	for _, s in swingers do
		local sway = s.Pivot * CFrame.Angles(math.rad(2 * math.sin(clock * 0.7)), 0, math.rad(1.5 * math.sin(clock * 0.5)))
		for p, at in s.Parts do
			p.CFrame = sway * at
		end
	end
	local center = origin + Vector3.new(0, 0.05, 0)
	for _, d in ringDashes do
		local angle = d.Angle + clock * 0.4
		local at = center + Vector3.new(math.cos(angle) * 3.3, 0, math.sin(angle) * 3.3)
		d.Part.CFrame = CFrame.lookAt(at, center) * CFrame.Angles(0, math.rad(90), 0)
	end
end

return StoreRoom
