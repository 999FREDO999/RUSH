--!strict
-- The loading screen while the server builds the island (takes a few seconds).
-- A calm painted scene in RUSH's look (FREDO: "something more peaceful"): a dusk sky over
-- the island across the water, pines in the foreground, parachutes drifting down, the
-- lighthouse light blinking, plus the RUSH wordmark and a rotating tip.
-- Everything is drawn with plain UI frames, so it needs no uploaded images.
-- To use your own picture instead: upload it to Roblox, then set the attribute
-- "LoadingImage" (e.g. rbxassetid://123) on ReplicatedStorage in RUSH-Match.

if workspace:GetAttribute("RushPlace") == "Hub" then
	return
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer

local INK = Color3.fromRGB(22, 24, 26)
local CREAM = Color3.fromRGB(236, 230, 218)
local ORANGE = Color3.fromRGB(224, 120, 47)

local gui = Instance.new("ScreenGui")
gui.Name = "RushLoading"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 50
gui.Parent = player:WaitForChild("PlayerGui")

local scene = Instance.new("CanvasGroup")
scene.Size = UDim2.fromScale(1, 1)
scene.BackgroundColor3 = INK
scene.BorderSizePixel = 0
scene.Parent = gui

local function frame(parent: Instance, pos: UDim2, size: UDim2, color: Color3, anchor: Vector2?, z: number?): Frame
	local f = Instance.new("Frame")
	f.Position = pos
	f.Size = size
	f.AnchorPoint = anchor or Vector2.zero
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.ZIndex = z or 1
	f.Parent = parent
	return f
end

local function round(f: GuiObject, scale: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale or 0.5, 0)
	c.Parent = f
end

local function gradient(f: GuiObject, keys: { { any } }, rotation: number)
	local seq = {}
	for _, k in keys do
		table.insert(seq, ColorSequenceKeypoint.new(k[1], k[2]))
	end
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(seq)
	g.Rotation = rotation
	g.Parent = f
end

local customImage = ReplicatedStorage:GetAttribute("LoadingImage")
local moving: { (t: number) -> () } = {}

if typeof(customImage) == "string" and customImage ~= "" then
	local img = Instance.new("ImageLabel")
	img.Size = UDim2.fromScale(1, 1)
	img.BackgroundTransparency = 1
	img.Image = customImage
	img.ScaleType = Enum.ScaleType.Crop
	img.Parent = scene
else
	-- Dusk sky: warm glow low down, cool slate up high.
	local sky = frame(scene, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.66), Color3.new(1, 1, 1))
	gradient(sky, {
		{ 0, Color3.fromRGB(46, 52, 70) },
		{ 0.55, Color3.fromRGB(112, 96, 110) },
		{ 0.85, Color3.fromRGB(214, 146, 98) },
		{ 1, Color3.fromRGB(236, 178, 116) },
	}, 90)
	-- The low sun and its glow.
	local glow = frame(scene, UDim2.fromScale(0.68, 0.6), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(255, 196, 130), Vector2.new(0.5, 0.5), 2)
	glow.SizeConstraint = Enum.SizeConstraint.RelativeYY
	glow.BackgroundTransparency = 0.6
	round(glow)
	local sun = frame(scene, UDim2.fromScale(0.68, 0.6), UDim2.fromScale(0.13, 0.13), Color3.fromRGB(255, 226, 170), Vector2.new(0.5, 0.5), 2)
	sun.SizeConstraint = Enum.SizeConstraint.RelativeYY
	round(sun)
	-- A few early stars.
	local starRng = Random.new(7)
	for _ = 1, 40 do
		local s = frame(scene, UDim2.fromScale(starRng:NextNumber(), starRng:NextNumber(0, 0.3)), UDim2.fromOffset(2, 2), Color3.new(1, 1, 1), nil, 2)
		s.BackgroundTransparency = starRng:NextNumber(0.3, 0.8)
		local phase = starRng:NextNumber(0, 6)
		local base = s.BackgroundTransparency
		table.insert(moving, function(t: number)
			s.BackgroundTransparency = math.clamp(base + math.sin(t * 1.3 + phase) * 0.2, 0, 1)
		end)
	end
	-- Soft clouds drifting slowly across.
	local cloudRng = Random.new(11)
	for i = 1, 7 do
		local w = cloudRng:NextNumber(0.18, 0.34)
		local y = cloudRng:NextNumber(0.08, 0.42)
		local c = frame(scene, UDim2.fromScale(0, y), UDim2.fromScale(w, w * 0.18), Color3.fromRGB(150, 120, 130), nil, 3)
		c.BackgroundTransparency = cloudRng:NextNumber(0.55, 0.75)
		round(c)
		local puff = frame(c, UDim2.fromScale(0.25, -0.5), UDim2.fromScale(0.45, 1.2), c.BackgroundColor3, nil, 3)
		puff.BackgroundTransparency = c.BackgroundTransparency
		round(puff)
		local speed = cloudRng:NextNumber(0.004, 0.01)
		local start = cloudRng:NextNumber(-0.3, 1)
		table.insert(moving, function(t: number)
			local x = ((start + t * speed) % 1.6) - 0.35
			c.Position = UDim2.fromScale(x, y + math.sin(t * 0.2 + i) * 0.004)
		end)
	end
	-- Distant hills of the island (overlapping ovals, two layers).
	local function hills(color: Color3, top: number, count: number, seed: number, z: number)
		local r = Random.new(seed)
		for k = 0, count do
			local w = r:NextNumber(0.16, 0.3)
			local h = r:NextNumber(0.07, 0.16)
			local x = 0.12 + k * (0.76 / count) + r:NextNumber(-0.03, 0.03)
			local hill = frame(scene, UDim2.fromScale(x, top + 0.2), UDim2.fromScale(w, h * 2 + 0.2), color, Vector2.new(0.5, 0), z)
			hill.Position = UDim2.fromScale(x, top + (0.16 - h))
			round(hill)
		end
	end
	hills(Color3.fromRGB(104, 100, 112), 0.5, 6, 3, 4)
	hills(Color3.fromRGB(78, 84, 86), 0.54, 7, 5, 5)
	-- Little town and the lighthouse on the island.
	local townRng = Random.new(9)
	for k = 0, 8 do
		local h = townRng:NextNumber(0.025, 0.06)
		frame(scene, UDim2.fromScale(0.4 + k * 0.022, 0.66 - h), UDim2.fromScale(0.018, h), Color3.fromRGB(70, 74, 78), nil, 6)
	end
	frame(scene, UDim2.fromScale(0.71, 0.53), UDim2.fromScale(0.008, 0.13), Color3.fromRGB(60, 64, 66), nil, 6)
	local beacon = frame(scene, UDim2.fromScale(0.714, 0.53), UDim2.fromOffset(10, 10), ORANGE, Vector2.new(0.5, 0.5), 7)
	round(beacon)
	table.insert(moving, function(t: number)
		beacon.BackgroundTransparency = if math.sin(t * 2.2) > 0.4 then 0 else 0.8
	end)
	-- Calm water with the sun's reflection and slow ripples.
	local water = frame(scene, UDim2.fromScale(0, 0.66), UDim2.fromScale(1, 0.34), Color3.new(1, 1, 1), nil, 5)
	gradient(water, {
		{ 0, Color3.fromRGB(120, 112, 120) },
		{ 0.4, Color3.fromRGB(70, 82, 92) },
		{ 1, Color3.fromRGB(34, 40, 46) },
	}, 90)
	local rippleRng = Random.new(13)
	for _ = 1, 26 do
		local y = rippleRng:NextNumber(0.67, 0.9)
		local near = (y - 0.66) / 0.34
		local x0 = rippleRng:NextNumber(0, 1)
		local glint = math.abs(x0 - 0.68) < 0.07
		local line = frame(scene, UDim2.fromScale(x0, y), UDim2.new(rippleRng:NextNumber(0.02, 0.06) * (1 + near), 0, 0, 2), if glint then Color3.fromRGB(255, 210, 150) else Color3.fromRGB(170, 176, 180), Vector2.new(0.5, 0.5), 6)
		line.BackgroundTransparency = if glint then 0.2 else 0.6
		local phase = rippleRng:NextNumber(0, 6)
		table.insert(moving, function(t: number)
			line.Position = UDim2.fromScale(x0 + math.sin(t * 0.5 + phase) * 0.01, y)
		end)
	end
	-- Parachutes drifting down over the island.
	local chuteRng = Random.new(21)
	for i = 1, 6 do
		local size = chuteRng:NextNumber(18, 34)
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.fromOffset(size, size * 1.1)
		holder.AnchorPoint = Vector2.new(0.5, 0)
		holder.ZIndex = 4
		holder.Parent = scene
		local clip = Instance.new("Frame")
		clip.BackgroundTransparency = 1
		clip.ClipsDescendants = true
		clip.Size = UDim2.fromScale(1, 0.35)
		clip.ZIndex = 4
		clip.Parent = holder
		local canopy = frame(clip, UDim2.fromScale(0, 0), UDim2.fromScale(1, 2), if i == 1 then ORANGE else Color3.fromRGB(40, 40, 46), nil, 4)
		round(canopy)
		local body = frame(holder, UDim2.fromScale(0.5, 0.75), UDim2.fromScale(0.16, 0.3), Color3.fromRGB(34, 34, 38), Vector2.new(0.5, 0), 4)
		round(body, 0.3)
		for _, s in { -1, 1 } do
			local line = frame(holder, UDim2.fromScale(0.5 + s * 0.25, 0.34), UDim2.new(0, 1, 0.45, 0), Color3.fromRGB(40, 40, 46), Vector2.new(0.5, 0), 4)
			line.Rotation = -s * 28
		end
		local x = chuteRng:NextNumber(0.3, 0.95)
		local speed = chuteRng:NextNumber(0.012, 0.025)
		local start = chuteRng:NextNumber(0, 1)
		table.insert(moving, function(t: number)
			local p = (start + t * speed) % 1
			holder.Position = UDim2.fromScale(x + math.sin(t * 0.6 + i) * 0.012, -0.1 + p * 0.68)
			holder.Rotation = math.sin(t * 0.9 + i) * 6
			holder.Visible = p < 0.97
		end)
	end
	-- Pine silhouettes in the foreground, swaying a touch.
	local function pine(x: number, height: number, z: number)
		local tree = Instance.new("Frame")
		tree.BackgroundTransparency = 1
		tree.AnchorPoint = Vector2.new(0.5, 1)
		tree.Position = UDim2.fromScale(x, 1.02)
		tree.Size = UDim2.fromScale(height * 0.42, height)
		tree.SizeConstraint = Enum.SizeConstraint.RelativeYY
		tree.ZIndex = z
		tree.Parent = scene
		local col = Color3.fromRGB(20, 24, 24)
		frame(tree, UDim2.fromScale(0.5, 0.82), UDim2.fromScale(0.08, 0.18), col, Vector2.new(0.5, 0), z)
		for k = 0, 5 do
			local w = 1 - k * 0.15
			frame(tree, UDim2.fromScale(0.5, 0.78 - k * 0.14), UDim2.fromScale(w, 0.1), col, Vector2.new(0.5, 0), z)
		end
		frame(tree, UDim2.fromScale(0.5, 0), UDim2.fromScale(0.08, 0.1), col, Vector2.new(0.5, 0), z)
		local phase = x * 9
		table.insert(moving, function(t: number)
			tree.Rotation = math.sin(t * 0.7 + phase) * 0.8
		end)
	end
	pine(0.03, 0.62, 8)
	pine(0.09, 0.5, 8)
	pine(0.15, 0.4, 8)
	pine(0.9, 0.48, 8)
	pine(0.96, 0.6, 8)
	-- Dark shore at the bottom.
	local shore = frame(scene, UDim2.fromScale(0, 0.9), UDim2.fromScale(1, 0.1), Color3.fromRGB(24, 28, 28), nil, 7)
	shore.BackgroundTransparency = 0
end

-- Wordmark: RUSH in heavy italic with the orange bar, the tagline, and tips.
local heavy = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
local bold = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold, Enum.FontStyle.Normal)

local title = Instance.new("TextLabel")
title.AnchorPoint = Vector2.new(0, 0.5)
title.Position = UDim2.fromScale(0.06, 0.22)
title.Size = UDim2.fromScale(0.4, 0.2)
title.BackgroundTransparency = 1
title.FontFace = heavy
title.TextScaled = true
title.TextXAlignment = Enum.TextXAlignment.Left
title.TextColor3 = CREAM
title.Text = "RUSH"
title.ZIndex = 20
title.Parent = scene
local shadow = Instance.new("UIStroke")
shadow.Thickness = 3
shadow.Color = INK
shadow.Transparency = 0.4
shadow.Parent = title

local bar = frame(scene, UDim2.new(0.06, 0, 0.32, 4), UDim2.fromScale(0.26, 0.012), ORANGE, nil, 20)
bar.Rotation = -1

local tagline = Instance.new("TextLabel")
tagline.Position = UDim2.new(0.06, 0, 0.34, 10)
tagline.Size = UDim2.fromScale(0.4, 0.04)
tagline.BackgroundTransparency = 1
tagline.FontFace = bold
tagline.TextScaled = true
tagline.TextXAlignment = Enum.TextXAlignment.Left
tagline.TextColor3 = Color3.fromRGB(240, 170, 110)
tagline.Text = "50  DROP  IN.  ONE  WALKS  OUT."
tagline.ZIndex = 20
tagline.Parent = scene

local TIPS = {
	"Old Town's clock tower and church bell tower see the whole town.",
	"Maple Grove has the best loot outside the Fort, if you can get through the hedge maze.",
	"Search car boots: about 2 in 10 have a gun and some ammo.",
	"Locked houses need a lockpick, but the loot inside is much better.",
	"You can outrun the storm in the early stages. Later on, start moving early.",
	"Hold E to open gun lockers hidden inside buildings.",
	"Peek round corners with Z and X.",
}

local status = Instance.new("TextLabel")
status.AnchorPoint = Vector2.new(0.5, 1)
status.Position = UDim2.new(0.5, 0, 1, -54)
status.Size = UDim2.new(0.6, 0, 0, 22)
status.BackgroundTransparency = 1
status.FontFace = bold
status.TextSize = 18
status.TextColor3 = CREAM
status.Text = "Building the island"
status.ZIndex = 20
status.Parent = scene

local tip = Instance.new("TextLabel")
tip.AnchorPoint = Vector2.new(0.5, 1)
tip.Position = UDim2.new(0.5, 0, 1, -26)
tip.Size = UDim2.new(0.8, 0, 0, 20)
tip.BackgroundTransparency = 1
tip.FontFace = bold
tip.TextSize = 15
tip.TextColor3 = Color3.fromRGB(190, 186, 176)
tip.TextWrapped = true
tip.Text = TIPS[math.random(1, #TIPS)]
tip.ZIndex = 20
tip.Parent = scene

-- Animate everything gently until the island is ready.
local t0 = os.clock()
local lastTip = os.clock()
local conn = RunService.RenderStepped:Connect(function()
	local t = os.clock() - t0
	for _, step in moving do
		step(t)
	end
	status.Text = "Building the island" .. string.rep(".", math.floor(t * 2) % 4)
	if os.clock() - lastTip > 6 then
		lastTip = os.clock()
		tip.Text = TIPS[math.random(1, #TIPS)]
	end
end)

local function ready(): boolean
	return player.Character ~= nil and workspace:FindFirstChild("RushMap") ~= nil
end

local started = os.clock()
while not ready() and os.clock() - started < 90 do
	task.wait(0.2)
end
task.wait(0.5) -- let the camera settle on your character first
local fade = TweenService:Create(scene, TweenInfo.new(0.8), { GroupTransparency = 1 })
fade:Play()
fade.Completed:Wait()
conn:Disconnect()
gui:Destroy()
