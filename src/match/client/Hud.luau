--!strict
-- Everything drawn on the player's screen during a match:
-- health and shield, ammo, players left, storm timer, minimap, messages,
-- kill feed, hit markers, the Jump button, the results screen and spectating.
-- It is all built from code, so there is nothing to set up in Studio.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Items = require(ReplicatedStorage.Shared.Items)
local MapLayout = require(ReplicatedStorage.Shared.MapLayout)
local MatchConfig = require(ReplicatedStorage.Shared.MatchConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StormMath = require(ReplicatedStorage.Shared.StormMath)

local Hud = {}

local player = Players.LocalPlayer
local matchState: Instance

local FONT = Enum.Font.GothamBold
local FONT_BIG = Enum.Font.GothamBlack
local WHITE = Color3.new(1, 1, 1)
local PANEL = Color3.fromRGB(20, 22, 30)

---------------------------------------------------------------------------
-- Small UI helpers
---------------------------------------------------------------------------

local function create(className: string, props: { [string]: any }, children: { any }?): any
	local instance = Instance.new(className) :: any
	for key, value in props do
		if key ~= "Parent" then
			instance[key] = value
		end
	end
	if children then
		for _, child in children do
			child.Parent = instance
		end
	end
	if props.Parent then
		instance.Parent = props.Parent
	end
	return instance
end

local function corner(radius: UDim?): any
	return create("UICorner", { CornerRadius = radius or UDim.new(0, 8) })
end

local function label(props: { [string]: any }): TextLabel
	local defaults: { [string]: any } = {
		BackgroundTransparency = 1,
		Font = FONT,
		TextColor3 = WHITE,
		TextStrokeTransparency = 0.5,
		TextScaled = true,
	}
	for key, value in props do
		defaults[key] = value
	end
	return create("TextLabel", defaults)
end

local function formatTime(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

---------------------------------------------------------------------------
-- Building the screen
---------------------------------------------------------------------------

local gui: ScreenGui
local topText: TextLabel
local aliveText: TextLabel
local killsText: TextLabel
local healthFill: Frame
local healthText: TextLabel
local shieldFill: Frame
local shieldText: TextLabel
local weaponName: TextLabel
local ammoText: TextLabel
local useFrame: Frame
local useFill: Frame
local useText: TextLabel
local announceText: TextLabel
local toastText: TextLabel
local stormWarning: TextLabel
local feedList: Frame
local jumpButton: TextButton
local resultsPanel: Frame
local resultsTitle: TextLabel
local resultsBody: TextLabel
local resultsButton: TextButton
local hubButton: TextButton
local spectateBar: Frame
local spectateText: TextLabel
local hitGui: ScreenGui
local hitText: TextLabel

-- Minimap pieces
local mapFrame: Frame
local mapView = MapLayout.Radius * 1.2 -- half the width of the area the minimap shows
local currentCircle: Frame
local nextCircle: Frame
local playerDot: Frame

local function toMap(position: Vector3): UDim2
	return UDim2.fromScale(
		0.5 + (position.X - MapLayout.Center.X) / (2 * mapView),
		0.5 + (position.Z - MapLayout.Center.Z) / (2 * mapView)
	)
end

local function mapCircle(color: Color3, thickness: number): Frame
	return create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Parent = mapFrame,
	}, {
		corner(UDim.new(1, 0)),
		create("UIStroke", { Color = color, Thickness = thickness }),
	})
end

local function setMapCircle(frame: Frame, center: Vector3, radius: number)
	frame.Position = toMap(center)
	frame.Size = UDim2.fromScale(radius / mapView, radius / mapView)
	frame.Visible = radius > 0.5
end

local function buildMinimap()
	mapFrame = create("Frame", {
		Name = "Minimap",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 12),
		Size = UDim2.fromOffset(190, 190),
		BackgroundColor3 = Color3.fromRGB(40, 90, 150),
		ClipsDescendants = true,
		Parent = gui,
	}, {
		corner(UDim.new(0, 10)),
		create("UIStroke", { Color = WHITE, Thickness = 2, Transparency = 0.4 }),
	})

	local island = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = toMap(MapLayout.Center),
		Size = UDim2.fromScale(MapLayout.Radius / mapView, MapLayout.Radius / mapView),
		BackgroundColor3 = Color3.fromRGB(110, 170, 90),
		Parent = mapFrame,
	}, { corner(UDim.new(1, 0)) })
	island.ZIndex = 1

	for _, place in MapLayout.Places do
		local placeLabel = label({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = toMap(place.Position),
			Size = UDim2.fromOffset(70, 12),
			Text = place.Name,
			TextStrokeTransparency = 0.2,
			Parent = mapFrame,
		})
		placeLabel.ZIndex = 2
	end

	currentCircle = mapCircle(WHITE, 2)
	nextCircle = mapCircle(Color3.fromRGB(80, 220, 255), 1.5)
	currentCircle.ZIndex = 3
	nextCircle.ZIndex = 3

	playerDot = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(8, 8),
		BackgroundColor3 = Color3.fromRGB(255, 70, 70),
		Parent = mapFrame,
	}, {
		corner(UDim.new(1, 0)),
		create("UIStroke", { Color = WHITE, Thickness = 1.5 }),
	})
	playerDot.ZIndex = 5
end

local function bar(position: UDim2, color: Color3): (Frame, TextLabel)
	local back = create("Frame", {
		Position = position,
		Size = UDim2.fromOffset(260, 22),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.3,
		Parent = gui,
	}, { corner(UDim.new(0, 6)) })
	local fill = create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = color,
		Parent = back,
	}, { corner(UDim.new(0, 6)) })
	local text = label({
		Size = UDim2.new(1, -10, 1, -4),
		Position = UDim2.fromOffset(5, 2),
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = back,
	})
	text.ZIndex = 2
	return fill, text
end

local function buildScreen()
	gui = create("ScreenGui", {
		Name = "RushHud",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	})

	-- Bottom-right corner: state / storm timer, players alive, eliminations
	-- (weapon and ammo sit just above it).
	local top = create("Frame", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -8, 1, -8),
		Size = UDim2.fromOffset(340, 62),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.35,
		Parent = gui,
	}, { corner() })
	topText = label({ Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -20, 0, 26), Text = "", Parent = top })
	aliveText = label({
		Position = UDim2.new(0, 10, 0, 34),
		Size = UDim2.new(0.5, -15, 0, 22),
		Text = "",
		TextColor3 = Color3.fromRGB(255, 220, 120),
		Parent = top,
	})
	killsText = label({
		Position = UDim2.new(0.5, 5, 0, 34),
		Size = UDim2.new(0.5, -15, 0, 22),
		Text = "",
		TextColor3 = Color3.fromRGB(255, 140, 140),
		Parent = top,
	})

	-- Bottom-left corner: shield and health.
	shieldFill, shieldText = bar(UDim2.new(0, 8, 1, -60), Color3.fromRGB(70, 160, 255))
	healthFill, healthText = bar(UDim2.new(0, 8, 1, -32), Color3.fromRGB(80, 200, 90))

	-- Bottom right: weapon and ammo.
	weaponName = label({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -16, 1, -112),
		Size = UDim2.fromOffset(260, 24),
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
		Parent = gui,
	})
	ammoText = label({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -16, 1, -76),
		Size = UDim2.fromOffset(260, 34),
		TextXAlignment = Enum.TextXAlignment.Right,
		Font = FONT_BIG,
		Text = "",
		Parent = gui,
	})

	-- Middle: using a heal.
	useFrame = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -150),
		Size = UDim2.fromOffset(240, 34),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.3,
		Visible = false,
		Parent = gui,
	}, { corner() })
	useFill = create("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.fromRGB(120, 220, 140),
		BackgroundTransparency = 0.3,
		Parent = useFrame,
	}, { corner() })
	useText = label({ Size = UDim2.fromScale(1, 1), Text = "", Parent = useFrame })
	useText.ZIndex = 2

	announceText = label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.24),
		Size = UDim2.new(0.8, 0, 0, 44),
		Font = FONT_BIG,
		Text = "",
		TextStrokeTransparency = 0.2,
		Parent = gui,
	})
	toastText = label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.66),
		Size = UDim2.new(0.7, 0, 0, 26),
		Text = "",
		TextColor3 = Color3.fromRGB(255, 230, 150),
		Parent = gui,
	})
	stormWarning = label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.32),
		Size = UDim2.new(0.6, 0, 0, 30),
		Text = "You are in the storm! Get inside the white circle.",
		TextColor3 = Color3.fromRGB(230, 160, 255),
		TextStrokeTransparency = 0.1,
		Visible = false,
		Parent = gui,
	})

	-- Kill feed, bottom right, stacked above the weapon, ammo and storm panel.
	feedList = create("Frame", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -12, 1, -142),
		Size = UDim2.fromOffset(320, 140),
		BackgroundTransparency = 1,
		Parent = gui,
	}, {
		create("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
			Padding = UDim.new(0, 2),
		}),
	})

	jumpButton = create("TextButton", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -110),
		Size = UDim2.fromOffset(220, 64),
		BackgroundColor3 = Color3.fromRGB(255, 190, 40),
		Font = FONT_BIG,
		Text = "JUMP!",
		TextScaled = true,
		TextColor3 = Color3.fromRGB(30, 30, 30),
		Visible = false,
		Parent = gui,
	}, { corner(UDim.new(0, 12)) })

	-- Results panel (eliminated or won).
	resultsPanel = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(440, 250),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.1,
		Visible = false,
		Parent = gui,
	}, { corner(UDim.new(0, 14)), create("UIStroke", { Color = WHITE, Transparency = 0.6, Thickness = 2 }) })
	resultsTitle = label({
		Position = UDim2.fromOffset(16, 14),
		Size = UDim2.new(1, -32, 0, 52),
		Font = FONT_BIG,
		Text = "",
		Parent = resultsPanel,
	})
	resultsBody = label({
		Position = UDim2.fromOffset(24, 76),
		Size = UDim2.new(1, -48, 0, 100),
		TextScaled = false,
		TextSize = 20,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = "",
		Parent = resultsPanel,
	})
	resultsButton = create("TextButton", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -16),
		Size = UDim2.fromOffset(200, 44),
		BackgroundColor3 = Color3.fromRGB(80, 160, 255),
		Font = FONT,
		Text = "Spectate",
		TextScaled = true,
		TextColor3 = WHITE,
		Parent = resultsPanel,
	}, { corner() })
	hubButton = create("TextButton", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 105, 1, -16),
		Size = UDim2.fromOffset(200, 44),
		BackgroundColor3 = Color3.fromRGB(255, 190, 40),
		Font = FONT,
		Text = "Back to hub",
		TextScaled = true,
		TextColor3 = Color3.fromRGB(30, 30, 30),
		Visible = false,
		Parent = resultsPanel,
	}, { corner() })

	-- Spectate controls.
	spectateBar = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -100),
		Size = UDim2.fromOffset(380, 44),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.3,
		Visible = false,
		Parent = gui,
	}, { corner() })
	spectateText = label({ Position = UDim2.fromOffset(52, 6), Size = UDim2.new(1, -104, 1, -12), Text = "", Parent = spectateBar })

	buildMinimap()

	-- Hit markers follow the mouse, so they live in their own full-screen layer.
	hitGui = create("ScreenGui", {
		Name = "RushHitMarkers",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		Parent = player:WaitForChild("PlayerGui"),
	})
	hitText = label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(120, 28),
		Text = "",
		Font = FONT_BIG,
		TextTransparency = 1,
		TextStrokeTransparency = 1,
		Parent = hitGui,
	})
end

---------------------------------------------------------------------------
-- Messages
---------------------------------------------------------------------------

local announceToken = 0
local function showAnnouncement(text: string, seconds: number?)
	announceToken += 1
	local token = announceToken
	announceText.Text = text
	announceText.TextTransparency = 0
	announceText.TextStrokeTransparency = 0.2
	task.delay(seconds or 3, function()
		if token == announceToken then
			TweenService:Create(announceText, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

local toastToken = 0
local function showToast(text: string)
	toastToken += 1
	local token = toastToken
	toastText.Text = text
	toastText.Visible = true
	task.delay(2.5, function()
		if token == toastToken then
			toastText.Visible = false
		end
	end)
end

local feedOrder = 0
local function addFeedLine(text: string)
	feedOrder += 1
	local line = label({
		Size = UDim2.fromOffset(320, 22),
		Text = text,
		TextXAlignment = Enum.TextXAlignment.Right,
		LayoutOrder = feedOrder,
		Parent = feedList,
	})
	local lines = {}
	for _, child in feedList:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(lines, child)
		end
	end
	if #lines > 5 then
		table.sort(lines, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		lines[1]:Destroy()
	end
	task.delay(7, function()
		if line.Parent then
			line:Destroy()
		end
	end)
end

local hitToken = 0
local function showHitMarker(damage: number, headshot: boolean, eliminated: boolean)
	hitToken += 1
	local token = hitToken
	local mousePos = UserInputService:GetMouseLocation()
	hitText.Position = UDim2.fromOffset(mousePos.X + 30, mousePos.Y - 20)
	hitText.Text = if eliminated then `X  {damage}  ELIMINATED` else `X  {damage}`
	hitText.TextColor3 = if eliminated
		then Color3.fromRGB(255, 80, 80)
		elseif headshot then Color3.fromRGB(255, 220, 60)
		else WHITE
	hitText.TextTransparency = 0
	hitText.TextStrokeTransparency = 0.3
	task.delay(0.4, function()
		if token == hitToken then
			TweenService:Create(hitText, TweenInfo.new(0.3), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

---------------------------------------------------------------------------
-- Spectating (after you are eliminated)
---------------------------------------------------------------------------

local spectateIndex = 1
local spectateTarget: Player? = nil
local spectating = false

local function aliveOthers(): { Player }
	local list = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and other:GetAttribute("Alive") == true then
			table.insert(list, other)
		end
	end
	table.sort(list, function(a, b)
		return a.UserId < b.UserId
	end)
	return list
end

local function watch(target: Player?)
	local camera = workspace.CurrentCamera
	local humanoid = target and target.Character and target.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		spectateTarget = target
		camera.CameraSubject = humanoid
		spectateText.Text = `Spectating {(target :: Player).DisplayName}`
	else
		spectateTarget = nil
		spectateText.Text = "Nobody left to watch"
	end
end

local function stepSpectate(delta: number)
	local list = aliveOthers()
	if #list == 0 then
		watch(nil)
		return
	end
	spectateIndex = ((spectateIndex - 1 + delta) % #list) + 1
	watch(list[spectateIndex])
end

local function stopSpectating()
	if not spectating then
		return
	end
	spectating = false
	spectateBar.Visible = false
	spectateTarget = nil
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		workspace.CurrentCamera.CameraSubject = humanoid
	end
end

local function startSpectating()
	spectating = true
	spectateBar.Visible = true
	stepSpectate(0)
end

local function buildSpectateButtons()
	local function arrow(text: string, xScale: number, xOffset: number, delta: number)
		local button = create("TextButton", {
			Position = UDim2.new(xScale, xOffset, 0, 4),
			Size = UDim2.fromOffset(40, 36),
			BackgroundColor3 = Color3.fromRGB(80, 160, 255),
			Font = FONT_BIG,
			Text = text,
			TextScaled = true,
			TextColor3 = WHITE,
			Parent = spectateBar,
		}, { corner() })
		button.Activated:Connect(function()
			stepSpectate(delta)
		end)
	end
	arrow("<", 0, 6, -1)
	arrow(">", 1, -46, 1)
end

---------------------------------------------------------------------------
-- Results
---------------------------------------------------------------------------

local function showResults(result: { [string]: any })
	resultsPanel.Visible = true
	local lines = {}
	if result.Won then
		resultsTitle.Text = "#1  LAST ONE STANDING!"
		resultsTitle.TextColor3 = Color3.fromRGB(255, 210, 60)
		resultsButton.Text = "Nice!"
	else
		resultsTitle.Text = `You placed #{result.Placement}`
		resultsTitle.TextColor3 = WHITE
		resultsButton.Text = "Spectate"
		if result.KilledBy then
			table.insert(lines, `Eliminated by {result.KilledBy}`)
		end
	end
	table.insert(lines, `Eliminations: {result.Kills}`)
	table.insert(lines, `Coins earned: {result.Coins}`)
	table.insert(lines, `XP earned: {result.XP or 0}`)
	resultsBody.Text = table.concat(lines, "\n")

	-- In a real (queued) match you can leave early for the hub; the winner goes back with everyone.
	local canLeave = matchState:GetAttribute("HubAvailable") == true and not result.Won
	hubButton.Visible = canLeave
	resultsButton.Position = UDim2.new(0.5, if canLeave then -105 else 0, 1, -16)
end

---------------------------------------------------------------------------
-- Updating every frame
---------------------------------------------------------------------------

local function updateTop(state: string, storm: StormMath.StormState, now: number)
	local endsAt = (matchState:GetAttribute("StateEndsAt") :: number?) or 0
	if state == "Waiting" then
		topText.Text = `Waiting for players ({#Players:GetPlayers()}/{MatchConfig.MinPlayers})`
	elseif state == "Warmup" then
		topText.Text = `Warm-up. Drop in {formatTime(endsAt - now)}`
	elseif state == "Drop" then
		topText.Text = "Drop! Jump and glide to the island"
	elseif state == "Live" then
		if storm.Phase == "Waiting" then
			topText.Text = `Storm {storm.Stage}/7 moves in {formatTime(storm.PhaseEnd - now)}`
		elseif storm.Phase == "Shrinking" then
			topText.Text = `Storm {storm.Stage}/7 closing: {formatTime(storm.PhaseEnd - now)}`
		else
			topText.Text = "The storm has fully closed!"
		end
		if storm.SpedUp and storm.Phase ~= "Closed" then
			topText.Text ..= " (sped up)"
		end
	elseif state == "Ended" then
		local winner = (matchState:GetAttribute("WinnerName") :: string?) or "Nobody"
		local next = if matchState:GetAttribute("HubAvailable") then "Back to the hub" else "Next round"
		topText.Text = `{winner} wins! {next} in {formatTime(endsAt - now)}`
	elseif state == "Returning" then
		topText.Text = "Heading back to the hub..."
	end

	local alive = (matchState:GetAttribute("AliveCount") :: number?) or 0
	aliveText.Text = if state == "Live" or state == "Drop" or state == "Ended" then `{alive} alive` else `{#Players:GetPlayers()} in server`
	killsText.Text = `{(player:GetAttribute("Kills") :: number?) or 0} eliminations`
end

local function updateBars()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local health = if humanoid then math.max(humanoid.Health, 0) else 0
	local maxHealth = if humanoid then humanoid.MaxHealth else 100
	healthFill.Size = UDim2.fromScale(math.clamp(health / maxHealth, 0, 1), 1)
	healthText.Text = `Health {math.ceil(health)}`

	local shield = (player:GetAttribute("Shield") :: number?) or 0
	shieldFill.Size = UDim2.fromScale(math.clamp(shield / MatchConfig.MaxShield, 0, 1), 1)
	shieldText.Text = `Shield {math.ceil(shield)}`
end

local function updateWeapon(now: number)
	local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
	local def = tool and Items.Defs[tool:GetAttribute("ItemId") :: string]
	if not (tool and def) then
		weaponName.Text = ""
		ammoText.Text = ""
		return
	end
	if def.Kind == "Gun" then
		local rarity = Items.getRarity(tool:GetAttribute("Rarity") :: number?)
		weaponName.Text = `{rarity.Name} {def.DisplayName}`
		weaponName.TextColor3 = rarity.Color
		local reserve = (player:GetAttribute(`Ammo_{def.AmmoType}`) :: number?) or 0
		if tool:GetAttribute("Reloading") then
			local left = ((tool:GetAttribute("ReloadEndsAt") :: number?) or now) - now
			ammoText.Text = string.format("Reloading %.1f", math.max(left, 0))
		else
			ammoText.Text = `{(tool:GetAttribute("Mag") :: number?) or 0} / {reserve}`
		end
	elseif def.Kind == "Heal" or def.Kind == "Shield" then
		weaponName.Text = def.DisplayName
		weaponName.TextColor3 = WHITE
		ammoText.Text = `x{(tool:GetAttribute("Count") :: number?) or 0}  (click to use)`
	else
		weaponName.Text = def.DisplayName
		weaponName.TextColor3 = WHITE
		ammoText.Text = "Melee"
	end
end

local function updateUse(now: number)
	local item = player:GetAttribute("UsingItem") :: string?
	local endsAt = player:GetAttribute("UseEndsAt") :: number?
	if item and endsAt then
		useFrame.Visible = true
		local def = nil
		for _, candidate in Items.Defs do
			if candidate.DisplayName == item then
				def = candidate
			end
		end
		local total = if def then def.UseTime else 3
		useFill.Size = UDim2.fromScale(math.clamp(1 - (endsAt - now) / total, 0, 1), 1)
		useText.Text = `Using {item}...`
	else
		useFrame.Visible = false
	end
end

local function updateMinimap(storm: StormMath.StormState, now: number)
	if storm.Active then
		local center, radius = StormMath.current(storm, now)
		setMapCircle(currentCircle, center, radius)
		if storm.Phase == "Waiting" then
			setMapCircle(nextCircle, storm.ToCenter, storm.ToRadius)
			nextCircle.Visible = true
		else
			nextCircle.Visible = false
		end
		stormWarning.Visible = player:GetAttribute("Alive") == true
			and (function()
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				return root ~= nil and StormMath.isOutside(root.Position, center, radius)
			end)()
	else
		currentCircle.Visible = false
		nextCircle.Visible = false
		stormWarning.Visible = false
	end

	local camera = workspace.CurrentCamera
	local subject = camera.CameraSubject
	local focus: Vector3? = nil
	if subject and subject:IsA("Humanoid") and subject.RootPart then
		focus = subject.RootPart.Position
	end
	if focus then
		playerDot.Visible = true
		playerDot.Position = toMap(focus)
	else
		playerDot.Visible = false
	end
end

---------------------------------------------------------------------------

function Hud.start()
	matchState = ReplicatedStorage:WaitForChild("MatchState")
	buildScreen()
	buildSpectateButtons()

	-- Roblox's own health bar is replaced by ours. Keep the hotbar (backpack).
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	end)

	Remotes.get("Announce").OnClientEvent:Connect(showAnnouncement)
	Remotes.get("Toast").OnClientEvent:Connect(showToast)
	Remotes.get("KillFeed").OnClientEvent:Connect(addFeedLine)
	Remotes.get("HitMarker").OnClientEvent:Connect(showHitMarker)
	Remotes.get("MatchResult").OnClientEvent:Connect(showResults)

	local dropJump = Remotes.get("DropJump")
	jumpButton.Activated:Connect(function()
		dropJump:FireServer()
	end)
	UserInputService.JumpRequest:Connect(function()
		if player:GetAttribute("OnCarrier") then
			dropJump:FireServer()
		end
	end)

	resultsButton.Activated:Connect(function()
		resultsPanel.Visible = false
	end)
	hubButton.Activated:Connect(function()
		hubButton.Text = "Going..."
		Remotes.get("ReturnToHub"):FireServer()
	end)

	player.CharacterAdded:Connect(function()
		stopSpectating()
	end)

	matchState:GetAttributeChangedSignal("State"):Connect(function()
		local state = matchState:GetAttribute("State")
		if state == "Waiting" or state == "Warmup" then
			resultsPanel.Visible = false
			stopSpectating()
		end
	end)

	local lastSpectateCheck = 0
	RunService.RenderStepped:Connect(function()
		local now = workspace:GetServerTimeNow()
		local state = (matchState:GetAttribute("State") :: string?) or "Waiting"
		local storm = StormMath.read(matchState)

		updateTop(state, storm, now)
		updateBars()
		updateWeapon(now)
		updateUse(now)
		updateMinimap(storm, now)
		jumpButton.Visible = player:GetAttribute("OnCarrier") == true

		-- Start spectating once you're out of the match; follow someone else if they go down.
		if os.clock() - lastSpectateCheck > 0.5 then
			lastSpectateCheck = os.clock()
			local out = player:GetAttribute("InMatch") == true
				and player:GetAttribute("Alive") ~= true
				and (state == "Drop" or state == "Live")
			if out and not spectating then
				task.delay(2, function()
					if not spectating and player:GetAttribute("Alive") ~= true and player:GetAttribute("InMatch") == true then
						startSpectating()
					end
				end)
			elseif spectating and spectateTarget and spectateTarget:GetAttribute("Alive") ~= true then
				stepSpectate(1)
			end
		end
	end)
end

return Hud
