--!strict
-- The island map on screen:
--   * a minimap in the bottom-right corner (no place names, so it stays clean),
--   * a full-screen map with every place name, opened and closed with M (or the MAP button).
-- Both show the storm circles and where you are. They only appear once you're in the match
-- (on the flyover or on the island), not while you wait on the warm-up island.
--
-- The map picture comes from ReplicatedStorage.MapData, which the server fills in when it
-- builds the island (see MapBuilder.luau).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")

local MapLayout = require(ReplicatedStorage.Shared.MapLayout)
local Settings = require(script.Parent.Settings)
local StormMath = require(ReplicatedStorage.Shared.StormMath)

local player = Players.LocalPlayer
local matchState = ReplicatedStorage:WaitForChild("MatchState")
local mapData = ReplicatedStorage:WaitForChild("MapData") :: StringValue

local N = MapLayout.MapGridSize
local HALF = MapLayout.MapHalfWidth
local MINIMAP_SIZE = 230 -- the storm panel and leaderboard under it use the same width
local MINIMAP_VIEW = 430 -- studs from the middle of the minimap to its edge

local WHITE = Color3.new(1, 1, 1)
local NEXT_CIRCLE = Color3.fromRGB(120, 200, 230)
local FONT = Enum.Font.GothamBold

-- Map colours: muted, like a printed map.
local CELL_COLORS: { [string]: Color3 } = {
	a = Color3.fromRGB(38, 70, 92), -- deep sea
	b = Color3.fromRGB(58, 100, 120), -- shallow sea
	c = Color3.fromRGB(196, 182, 140), -- sand
	d = Color3.fromRGB(108, 138, 82), -- grass
	e = Color3.fromRGB(128, 148, 96), -- high grass
	f = Color3.fromRGB(128, 126, 122), -- rock
	g = Color3.fromRGB(70, 70, 74), -- road
	h = Color3.fromRGB(150, 146, 138), -- town ground
	i = Color3.fromRGB(70, 118, 138), -- lake
	j = Color3.fromRGB(165, 142, 108), -- quarry
	k = Color3.fromRGB(78, 112, 64), -- woods
}

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function make(className: string, props: { [string]: any }, children: { Instance }?): any
	local inst = Instance.new(className)
	for key, value in props do
		if key ~= "Parent" then
			(inst :: any)[key] = value
		end
	end
	for _, child in (children or {}) :: { Instance } do
		child.Parent = inst
	end
	inst.Parent = props.Parent
	return inst
end

-- World position -> 0..1 across the map picture.
local function toMap(position: Vector3): Vector2
	return Vector2.new(
		(position.X - MapLayout.Center.X + HALF) / (2 * HALF),
		(position.Z - MapLayout.Center.Z + HALF) / (2 * HALF)
	)
end

-- Draws the island picture into a frame (sized however the parent likes).
-- Neighbouring cells of the same colour are merged, so it's a few hundred frames, not thousands.
local function cellColor(cell: string): Color3
	local base = CELL_COLORS[string.lower(cell)] or CELL_COLORS.d
	if cell ~= string.lower(cell) then
		return base:Lerp(Color3.new(0.05, 0.07, 0.05), 0.22) -- shaded hillside
	end
	return base
end

local ROAD_COLOR = Color3.fromRGB(64, 64, 68)
local ROAD_EDGE = Color3.fromRGB(176, 170, 150)
local BUILDING_COLOR = Color3.fromRGB(86, 80, 76)
local BUILDING_EDGE = Color3.fromRGB(46, 42, 40)

-- Roads and buildings as crisp shapes on top of the picture (from ReplicatedStorage.MapDetail).
local function buildDetail(parent: GuiObject)
	local value = ReplicatedStorage:FindFirstChild("MapDetail") :: StringValue?
	if not value or value.Value == "" then
		return
	end
	local ok, detail = pcall(function()
		return HttpService:JSONDecode(value.Value)
	end)
	if not ok or type(detail) ~= "table" then
		return
	end
	local span = 2 * HALF
	local width = (detail.w or 18) / span
	-- Each road twice: a pale verge underneath, then the dark asphalt.
	for pass = 1, 2 do
		for _, r in detail.r or {} do
			local a, b = Vector3.new(r[1], 0, r[2]), Vector3.new(r[3], 0, r[4])
			local mid = toMap((a + b) / 2)
			local len = (b - a).Magnitude / span
			make("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				BorderSizePixel = 0,
				BackgroundColor3 = if pass == 1 then ROAD_EDGE else ROAD_COLOR,
				Position = UDim2.fromScale(mid.X, mid.Y),
				-- A little longer than the piece, so joins at bends have no gaps.
				Size = if pass == 1 then UDim2.new(len + width * 0.6, 2, width * 1.3, 2) else UDim2.new(len + width * 0.5, 1, width, 1),
				Rotation = math.deg(math.atan2(r[4] - r[2], r[3] - r[1])),
				ZIndex = pass + 1,
				Parent = parent,
			})
		end
	end
	for _, f in detail.b or {} do
		local p = toMap(Vector3.new(f[1], 0, f[2]))
		make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = BUILDING_COLOR,
			BorderSizePixel = 0,
			Position = UDim2.fromScale(p.X, p.Y),
			Size = UDim2.new(f[3] / span, 1, f[4] / span, 1),
			Rotation = -f[5],
			ZIndex = 4,
			Parent = parent,
		}, { make("UIStroke", { Color = BUILDING_EDGE, Thickness = 1, Transparency = 0.3 }) })
	end
end

local function buildPicture(parent: GuiObject)
	local data = mapData.Value
	for row = 1, N do
		local line = string.sub(data, (row - 1) * N + 1, row * N)
		local col = 1
		while col <= N do
			local cell = string.sub(line, col, col)
			local run = 1
			while col + run <= N and string.sub(line, col + run, col + run) == cell do
				run += 1
			end
			if cell ~= "a" then -- deep sea is the background colour
				make("Frame", {
					BorderSizePixel = 0,
					BackgroundColor3 = cellColor(cell),
					Position = UDim2.fromScale((col - 1) / N, (row - 1) / N),
					Size = UDim2.new(run / N, 1, 1 / N, 1), -- +1 pixel hides seams
					Parent = parent,
				})
			end
			col += run
		end
	end
end

local function circleFrame(parent: GuiObject, color: Color3, thickness: number): Frame
	return make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 4,
		Parent = parent,
	}, {
		make("UICorner", { CornerRadius = UDim.new(1, 0) }),
		make("UIStroke", { Color = color, Thickness = thickness }),
	})
end

local function setCircle(frame: Frame, center: Vector3, radius: number)
	local p = toMap(center)
	frame.Position = UDim2.fromScale(p.X, p.Y)
	frame.Size = UDim2.fromScale(radius / HALF, radius / HALF)
	frame.Visible = radius > 0.5
end

-- You: a dot with a pointer showing which way the camera faces.
local function youMarker(parent: GuiObject, size: number): Frame
	local holder = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size * 3, size * 3),
		BackgroundTransparency = 1,
		ZIndex = 6,
		Parent = parent,
	})
	make("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(math.max(2, size // 4), size * 1.3),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		ZIndex = 6,
		Parent = holder,
	})
	make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = Color3.fromRGB(235, 80, 70),
		ZIndex = 7,
		Parent = holder,
	}, {
		make("UICorner", { CornerRadius = UDim.new(1, 0) }),
		make("UIStroke", { Color = WHITE, Thickness = 1.5 }),
	})
	return holder
end

---------------------------------------------------------------------------
-- Build the screens
---------------------------------------------------------------------------

local gui = make("ScreenGui", {
	Name = "RushMap",
	ResetOnSpawn = false,
	IgnoreGuiInset = true, -- lets the minimap sit right up in the corner
	-- Children always draw over their parents (the full map's names and picture were hidden
	-- behind its blue background before).
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 4,
	Parent = player:WaitForChild("PlayerGui"),
})

-- Minimap: in the very top-right corner (the match leaderboard sits top left instead
-- of Roblox's player list; see Leaderboard.client.luau).
local minimap = make("Frame", {
	Name = "Minimap",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -6, 0, 6),
	Size = UDim2.fromOffset(MINIMAP_SIZE, MINIMAP_SIZE),
	BackgroundColor3 = CELL_COLORS.a,
	ClipsDescendants = true,
	Visible = false,
	Parent = gui,
}, {
	make("UIStroke", { Color = WHITE, Thickness = 2, Transparency = 0.35 }),
})
-- Smaller on phones (HudScale), keeping the top-right corner in place.
require(script.Parent.HudScale).apply(minimap)
local miniCanvas = make("Frame", {
	BackgroundTransparency = 1,
	Size = UDim2.fromOffset(MINIMAP_SIZE * HALF / MINIMAP_VIEW, MINIMAP_SIZE * HALF / MINIMAP_VIEW),
	Parent = minimap,
})
local miniCurrent = circleFrame(miniCanvas, WHITE, 2)
local miniNext = circleFrame(miniCanvas, NEXT_CIRCLE, 1.5)
local miniYou = youMarker(minimap, 9)
miniYou.Position = UDim2.fromScale(0.5, 0.5)
make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 2),
	Size = UDim2.fromOffset(20, 16),
	BackgroundTransparency = 1,
	Text = "N",
	Font = FONT,
	TextSize = 14,
	TextColor3 = WHITE,
	TextStrokeTransparency = 0.3,
	ZIndex = 8,
	Parent = minimap,
})
local mapButton = make("TextButton", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 4, 1, -4),
	Size = UDim2.fromOffset(62, 22),
	BackgroundColor3 = Color3.fromRGB(25, 28, 32),
	BackgroundTransparency = 0.25,
	Text = "MAP (M)",
	Font = FONT,
	TextSize = 12,
	TextColor3 = WHITE,
	ZIndex = 8,
	Parent = minimap,
}, { make("UICorner", { CornerRadius = UDim.new(0, 6) }) })

-- Full map: big square in the middle of the screen, with place names.
local fullBack = make("Frame", {
	Name = "FullMap",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 0.45,
	Visible = false,
	ZIndex = 10,
	Parent = gui,
})
local fullMap = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.52),
	Size = UDim2.fromScale(0.82, 0.82),
	BackgroundColor3 = CELL_COLORS.a,
	ClipsDescendants = true,
	ZIndex = 10,
	Parent = fullBack,
}, {
	make("UIAspectRatioConstraint", { AspectRatio = 1 }),
	make("UIStroke", { Color = WHITE, Thickness = 3, Transparency = 0.3 }),
})
local fullCanvas = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = fullMap })
local fullCurrent = circleFrame(fullCanvas, WHITE, 3)
local fullNext = circleFrame(fullCanvas, NEXT_CIRCLE, 2)
local fullYou = youMarker(fullCanvas, 12)
make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 0.09, -4),
	Size = UDim2.fromOffset(400, 26),
	BackgroundTransparency = 1,
	Text = "MAP  ·  press M to close",
	Font = FONT,
	TextSize = 20,
	TextColor3 = WHITE,
	TextStrokeTransparency = 0.4,
	ZIndex = 12,
	Parent = fullBack,
})

for _, place in MapLayout.Places do
	local p = toMap(place.Position)
	local marker = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(p.X, p.Y),
		Size = UDim2.fromOffset(150, 40),
		BackgroundTransparency = 1,
		ZIndex = 8,
		Parent = fullCanvas,
	})
	make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(7, 7),
		BackgroundColor3 = Color3.fromRGB(240, 235, 220),
		ZIndex = 8,
		Parent = marker,
	}, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) })
	make("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.5, 6),
		Size = UDim2.new(1, 0, 0, 16),
		BackgroundTransparency = 1,
		Text = string.upper(place.Name),
		Font = FONT,
		TextSize = 13,
		TextColor3 = Color3.fromRGB(245, 240, 225),
		TextStrokeColor3 = Color3.fromRGB(20, 20, 20),
		TextStrokeTransparency = 0.2,
		ZIndex = 9,
		Parent = marker,
	})
end

local function drawPictures()
	for _, canvas in { miniCanvas, fullCanvas } do
		for _, child in canvas:GetChildren() do
			if child:GetAttribute("Picture") then
				child:Destroy()
			end
		end
		local holder = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = canvas })
		holder:SetAttribute("Picture", true)
		buildPicture(holder)
		buildDetail(holder)
	end
end

if mapData.Value ~= "" then
	drawPictures()
end
mapData.Changed:Connect(drawPictures)

---------------------------------------------------------------------------
-- Showing, hiding and updating
---------------------------------------------------------------------------

local fullOpen = false

-- Opened gun lockers: a small grey locker mark on both maps once someone has opened one,
-- so you know it's already been taken.
local lockerMarks: { [Instance]: { Frame } } = {}
local function lockerMark(canvas: Frame, position: Vector3, size: number): Frame
	local p = toMap(position)
	local mark = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(p.X, p.Y),
		Size = UDim2.fromOffset(size, size + 3),
		BackgroundColor3 = Color3.fromRGB(150, 150, 146),
		BorderSizePixel = 0,
		ZIndex = 7,
		Parent = canvas,
	}, {
		make("UIStroke", { Color = Color3.fromRGB(25, 25, 25), Thickness = 1 }),
		make("UICorner", { CornerRadius = UDim.new(0, 2) }),
	})
	make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "x",
		Font = FONT,
		TextScaled = true,
		TextColor3 = Color3.fromRGB(40, 40, 40),
		ZIndex = 7,
		Parent = mark,
	})
	return mark
end
local function updateLocker(locker: Instance)
	local opened = locker:GetAttribute("Opened") == true and locker.Parent ~= nil
	local marks = lockerMarks[locker]
	if opened and not marks and locker:IsA("Model") then
		local position = locker:GetPivot().Position
		lockerMarks[locker] = { lockerMark(miniCanvas, position, 7), lockerMark(fullCanvas, position, 10) }
	elseif not opened and marks then
		for _, f in marks do
			f:Destroy()
		end
		lockerMarks[locker] = nil
	end
end
local function watchLocker(d: Instance)
	if d:IsA("Model") and d:GetAttribute("GunLocker") ~= nil then
		updateLocker(d)
		d:GetAttributeChangedSignal("Opened"):Connect(function()
			updateLocker(d)
		end)
		d.AncestryChanged:Connect(function()
			updateLocker(d)
		end)
	end
end
task.spawn(function()
	for _, d in workspace:GetDescendants() do
		watchLocker(d)
	end
	workspace.DescendantAdded:Connect(watchLocker)
end)

-- The MAP button shows your map key.
local function updateMapButton()
	mapButton.Text = `MAP ({Settings.key("Map").Name})`
end
updateMapButton()
Settings.Changed:Connect(updateMapButton)

local function mapAllowed(): boolean
	local state = matchState:GetAttribute("State")
	return player:GetAttribute("InMatch") == true and (state == "Drop" or state == "Live")
end

local function toggleFull()
	fullOpen = not fullOpen and mapAllowed()
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return -- typing in chat, for example
	end
	if input.KeyCode == Settings.key("Map") then
		toggleFull()
	end
end)
mapButton.Activated:Connect(toggleFull)

RunService.RenderStepped:Connect(function()
	local allowed = mapAllowed()
	if not allowed then
		fullOpen = false
	end
	minimap.Visible = allowed and not fullOpen
	fullBack.Visible = fullOpen
	if not allowed then
		return
	end

	local now = workspace:GetServerTimeNow()
	local storm = StormMath.read(matchState)
	if storm.Active then
		local center, radius = StormMath.current(storm, now)
		setCircle(miniCurrent, center, radius)
		setCircle(fullCurrent, center, radius)
		-- Where the storm is heading is always shown (FREDO), until it has fully closed there.
		local showNext = storm.Phase ~= "Closed"
		setCircle(miniNext, storm.ToCenter, storm.ToRadius)
		setCircle(fullNext, storm.ToCenter, storm.ToRadius)
		miniNext.Visible = showNext and miniNext.Visible
		fullNext.Visible = showNext and fullNext.Visible
	else
		miniCurrent.Visible, fullCurrent.Visible = false, false
		miniNext.Visible, fullNext.Visible = false, false
	end

	-- Follow whatever the camera is following (you, or who you're spectating).
	local camera = workspace.CurrentCamera
	local subject = camera.CameraSubject
	local focus: Vector3 = camera.Focus.Position
	if subject and subject:IsA("Humanoid") and subject.RootPart then
		focus = subject.RootPart.Position
	end
	local look = camera.CFrame.LookVector
	local heading = math.deg(math.atan2(look.X, -look.Z))

	local p = toMap(focus)
	local size = miniCanvas.Size.X.Offset -- unscaled (the minimap may have a UIScale)
	miniCanvas.Position = UDim2.fromOffset(MINIMAP_SIZE / 2 - p.X * size, MINIMAP_SIZE / 2 - p.Y * size)
	miniYou.Rotation = heading
	fullYou.Position = UDim2.fromScale(p.X, p.Y)
	fullYou.Rotation = heading
end)
