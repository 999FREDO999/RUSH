--!strict
-- Builds the grey-box hub from code: a central plaza with the Play pad,
-- and a ring of base plots around it (bases arrive in Phase 3).

local HubBuilder = {}

export type HubParts = {
	PlayPad: BasePart,
	Plots: { BasePart },
}

local GRASS = Color3.fromRGB(110, 170, 90)
local STONE = Color3.fromRGB(190, 185, 175)
local PLAY_COLOR = Color3.fromRGB(255, 190, 40)

local PLOT_COUNT = 12
local PLOT_RING_RADIUS = 175
local PLOT_SIZE = 50

local function box(parent: Instance, cframe: CFrame, size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = material or Enum.Material.SmoothPlastic
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Parent = parent
	return p
end

local function cylinder(parent: Instance, position: Vector3, height: number, diameter: number, color: Color3, material: Enum.Material?): Part
	local p = box(parent, CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(height, diameter, diameter), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function sign(parent: BasePart, title: string, subtitle: string?, height: number)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(260, if subtitle then 70 else 50)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.MaxDistance = 400
	gui.LightInfluence = 0
	gui.Parent = parent
	local main = Instance.new("TextLabel")
	main.Size = UDim2.new(1, 0, if subtitle then 0.6 else 1, 0)
	main.BackgroundTransparency = 1
	main.Font = Enum.Font.GothamBlack
	main.TextScaled = true
	main.TextColor3 = Color3.new(1, 1, 1)
	main.TextStrokeTransparency = 0.3
	main.Text = title
	main.Parent = gui
	if subtitle then
		local sub = main:Clone()
		sub.Font = Enum.Font.GothamBold
		sub.Position = UDim2.fromScale(0, 0.6)
		sub.Size = UDim2.fromScale(1, 0.4)
		sub.Text = subtitle
		sub.Parent = gui
	end
end

local function tree(parent: Instance, position: Vector3, scale: number)
	local trunk = 14 * scale
	cylinder(parent, position + Vector3.new(0, trunk / 2, 0), trunk, 2.5 * scale, Color3.fromRGB(140, 100, 70), Enum.Material.Wood)
	local leaves = box(parent, CFrame.new(position + Vector3.new(0, trunk + 4 * scale, 0)), Vector3.one * 14 * scale, Color3.fromRGB(60, 120, 60), Enum.Material.Grass)
	leaves.Shape = Enum.PartType.Ball
end

function HubBuilder.build(): HubParts
	for _, name in { "Baseplate", "SpawnLocation" } do
		local thing = workspace:FindFirstChild(name)
		if thing and thing:IsA("BasePart") then
			thing:Destroy()
			print(`[RUSH] Removed the template {name}; the hub builds its own.`)
		end
	end
	local old = workspace:FindFirstChild("RushHub")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "RushHub"
	folder.Parent = workspace

	-- Ground and plaza.
	cylinder(folder, Vector3.new(0, -10, 0), 20, 520, GRASS, Enum.Material.Grass).Name = "Ground"
	cylinder(folder, Vector3.new(0, 0.1, 0), 0.4, 120, STONE, Enum.Material.Concrete).Name = "Plaza"

	-- The Play pad: step on it (or press the Play button) to join the queue.
	local playPad = cylinder(folder, Vector3.new(0, 0.6, -30), 1, 26, PLAY_COLOR, Enum.Material.Neon)
	playPad.Name = "PlayPad"
	sign(playPad, "PLAY", "Step here to queue (Solo)", 8)

	-- Spawn.
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "HubSpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Size = Vector3.new(16, 1, 16)
	spawn.CFrame = CFrame.new(0, 0.5, 35)
	spawn.Color = STONE
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = folder

	-- Paths out to the base plots, and the plots themselves.
	local plots: { BasePart } = {}
	for i = 1, PLOT_COUNT do
		local angle = (i - 1) / PLOT_COUNT * math.pi * 2
		local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local pathStart, pathEnd = 60, PLOT_RING_RADIUS - PLOT_SIZE / 2
		local mid = dir * ((pathStart + pathEnd) / 2) + Vector3.new(0, 0.1, 0)
		box(folder, CFrame.lookAt(mid, mid + dir), Vector3.new(10, 0.2, pathEnd - pathStart), STONE, Enum.Material.Concrete)

		local center = dir * PLOT_RING_RADIUS + Vector3.new(0, 0.25, 0)
		local plot = box(folder, CFrame.lookAt(center, Vector3.new(0, 0.25, 0)), Vector3.new(PLOT_SIZE, 0.5, PLOT_SIZE), Color3.fromRGB(150, 140, 120), Enum.Material.WoodPlanks)
		plot.Name = `Plot{i}`
		sign(plot, "Base plot", "Your own base arrives in a later update", 10)
		table.insert(plots, plot)
	end

	-- Trees around the edge.
	local rng = Random.new(42)
	for _ = 1, 40 do
		local angle = rng:NextNumber(0, math.pi * 2)
		local dist = rng:NextNumber(215, 250)
		tree(folder, Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist), rng:NextNumber(0.9, 1.4))
	end

	print("[RUSH] Hub built.")
	return { PlayPad = playPad, Plots = plots }
end

return HubBuilder
