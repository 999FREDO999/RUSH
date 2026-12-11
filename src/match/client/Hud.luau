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
local Gunsmith = require(ReplicatedStorage.Shared.Gunsmith)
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
local helmetFill: Frame
local helmetText: TextLabel
local chestFill: Frame
local chestText: TextLabel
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
-- Results screen extras (bigger placement, stat tiles).
local resultsAccent: Frame
local resultsPlace: TextLabel
local resultsOf: TextLabel
local resultsScale: UIScale
local statValues: { TextLabel } = {}
local spectateBar: Frame
local spectateText: TextLabel
local hitGui: ScreenGui
local hitText: TextLabel

-- The minimap and full map live in MapView.client.luau.

local function bar(position: UDim2, color: Color3, width: number?): (Frame, TextLabel)
	local back = create("Frame", {
		Position = position,
		Size = UDim2.fromOffset(width or 260, 22),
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

	-- Top right, straight under the minimap and the same width: storm timer, players alive,
	-- eliminations. The leaderboard sits under this (MapView.client.luau / Leaderboard.client.luau
	-- use the same sizes: minimap 230 wide, 6 from the corner, panels 6 apart).
	local topGui = create("ScreenGui", {
		Name = "RushStormPanel",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 3,
		Parent = player:WaitForChild("PlayerGui"),
	})
	local top = create("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -6, 0, 6 + 230 + 6),
		Size = UDim2.fromOffset(230, 62),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.35,
		Parent = topGui,
	}, { corner() })
	-- Smaller on phones, sitting right under the (also smaller) minimap.
	local HudScale = require(script.Parent.HudScale)
	HudScale.apply(top, function()
		top.Position = UDim2.new(1, -6, 0, HudScale.stormTop())
	end)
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

	-- Bottom-left corner: armour (helmet and chest plate side by side) and health.
	helmetFill, helmetText = bar(UDim2.new(0, 8, 1, -60), Color3.fromRGB(70, 160, 255), 127)
	chestFill, chestText = bar(UDim2.new(0, 141, 1, -60), Color3.fromRGB(70, 160, 255), 127)
	healthFill, healthText = bar(UDim2.new(0, 8, 1, -32), Color3.fromRGB(80, 200, 90))

	-- Bottom right: weapon and ammo.
	weaponName = label({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -16, 1, -48),
		Size = UDim2.fromOffset(260, 24),
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
		Parent = gui,
	})
	ammoText = label({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -16, 1, -12),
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

	-- Kill feed, bottom right, stacked above the weapon and ammo.
	feedList = create("Frame", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -12, 1, -78),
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
	-- Results: a big placement number, a headline, who got you, and three stat tiles.
	resultsPanel = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(500, 300),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.04,
		ClipsDescendants = true,
		Visible = false,
		Parent = gui,
	}, {
		corner(UDim.new(0, 14)),
		create("UIStroke", { Color = WHITE, Transparency = 0.75, Thickness = 2 }),
		create("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new(Color3.fromRGB(34, 38, 48), Color3.fromRGB(16, 17, 22)),
		}),
	})
	resultsScale = create("UIScale", { Parent = resultsPanel })
	resultsAccent = create("Frame", {
		Size = UDim2.new(1, 0, 0, 6),
		BackgroundColor3 = Color3.fromRGB(255, 200, 60),
		BorderSizePixel = 0,
		Parent = resultsPanel,
	})
	resultsPlace = label({
		Position = UDim2.fromOffset(22, 20),
		Size = UDim2.fromOffset(150, 86),
		Font = FONT_BIG,
		TextScaled = true,
		Text = "#1",
		Parent = resultsPanel,
	})
	resultsOf = label({
		Position = UDim2.fromOffset(22, 104),
		Size = UDim2.fromOffset(150, 22),
		TextScaled = false,
		TextSize = 16,
		TextColor3 = Color3.fromRGB(170, 175, 185),
		Text = "",
		Parent = resultsPanel,
	})
	resultsTitle = label({
		Position = UDim2.fromOffset(186, 28),
		Size = UDim2.new(1, -206, 0, 44),
		Font = FONT_BIG,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
		Parent = resultsPanel,
	})
	resultsBody = label({
		Position = UDim2.fromOffset(186, 76),
		Size = UDim2.new(1, -206, 0, 46),
		TextScaled = false,
		TextSize = 17,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = Color3.fromRGB(200, 204, 212),
		Text = "",
		Parent = resultsPanel,
	})
	for i, caption in { "ELIMINATIONS", "COINS", "XP" } do
		local tile = create("Frame", {
			Position = UDim2.new((i - 1) / 3, if i == 1 then 22 else 8, 0, 140),
			Size = UDim2.new(1 / 3, -22, 0, 74),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0.93,
			Parent = resultsPanel,
		}, { corner() })
		statValues[i] = label({
			Position = UDim2.fromOffset(0, 8),
			Size = UDim2.new(1, 0, 0, 36),
			Font = FONT_BIG,
			Text = "0",
			Parent = tile,
		})
		label({
			Position = UDim2.new(0, 0, 1, -26),
			Size = UDim2.new(1, 0, 0, 18),
			TextScaled = false,
			TextSize = 13,
			TextColor3 = Color3.fromRGB(160, 165, 175),
			Text = caption,
			Parent = tile,
		})
	end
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
		TextColor3 = Color3.fromRGB(235, 92, 84), -- eliminations in red (FREDO)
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
-- Hit colours (FREDO): blue while your hits land on armour (and when it breaks), white
-- once they're on plain health, red for the shot that eliminates. The crosshair flashes too.
local HIT_ARMOR = Color3.fromRGB(80, 170, 255)
local HIT_KILL = Color3.fromRGB(255, 70, 70)
local function flashCrosshair(color: Color3, token: number)
	local crosshair = player.PlayerGui:FindFirstChild("RushCrosshair")
	if not crosshair then
		return
	end
	local lines = {}
	for _, d in crosshair:GetDescendants() do
		if d:IsA("Frame") and d.BackgroundTransparency < 1 then
			table.insert(lines, d)
			d.BackgroundColor3 = color
		end
	end
	task.delay(0.3, function()
		if token == hitToken then
			for _, d in lines do
				d.BackgroundColor3 = WHITE
			end
		end
	end)
end

local function showHitMarker(damage: number, headshot: boolean, eliminated: boolean, armor: boolean?, armorBroke: boolean?)
	hitToken += 1
	local token = hitToken
	local mousePos = UserInputService:GetMouseLocation()
	hitText.Position = UDim2.fromOffset(mousePos.X + 30, mousePos.Y - 20)
	hitText.Text = if eliminated then `X  {damage}  ELIMINATED` else `X  {damage}`
	local color = if eliminated then HIT_KILL elseif armor or armorBroke then HIT_ARMOR else WHITE
	hitText.TextColor3 = color
	if armorBroke and not eliminated then
		hitText.Text ..= "  ARMOUR BROKEN"
	end
	flashCrosshair(color, token)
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
	local placement = (result.Placement :: number?) or 1
	local function ordinal(n: number): string
		local last2 = n % 100
		local suffix = if last2 >= 11 and last2 <= 13 then "th"
			elseif n % 10 == 1 then "st"
			elseif n % 10 == 2 then "nd"
			elseif n % 10 == 3 then "rd"
			else "th"
		return `{n}{suffix}`
	end
	-- Gold for a win, silver and bronze for 2nd and 3rd, cool grey otherwise.
	local accent = if result.Won then Color3.fromRGB(255, 200, 60)
		elseif placement == 2 then Color3.fromRGB(200, 208, 220)
		elseif placement == 3 then Color3.fromRGB(205, 140, 90)
		else Color3.fromRGB(110, 150, 200)
	resultsAccent.BackgroundColor3 = accent
	resultsPlace.Text = `#{placement}`
	resultsPlace.TextColor3 = accent
	local total = result.Of :: number?
	resultsOf.Text = if total and total > 0 then `of {total} players` else ""
	if result.Won then
		resultsTitle.Text = "LAST ONE STANDING!"
		resultsTitle.TextColor3 = accent
		resultsBody.Text = "You outlasted everyone on the island."
		resultsButton.Text = "Nice!"
	else
		resultsTitle.Text = `You finished {ordinal(placement)}`
		resultsTitle.TextColor3 = WHITE
		resultsBody.Text = if result.KilledBy then `Eliminated by {result.KilledBy}` elseif result.Reason then result.Reason else "Better luck next drop."
		resultsButton.Text = "Spectate"
	end
	statValues[1].Text = tostring(result.Kills or 0)
	statValues[2].Text = `+{result.Coins or 0}`
	statValues[3].Text = `+{result.XP or 0}`
	-- Pop in.
	resultsScale.Scale = 0.85
	TweenService:Create(resultsScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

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
	-- No eliminations count on the warm-up island (you can't get any there).
	local inMatch = state == "Drop" or state == "Live" or state == "Ended"
	killsText.Text = if inMatch then `{(player:GetAttribute("Kills") :: number?) or 0} eliminations` else ""
end

local function updateBars()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local health = if humanoid then math.max(humanoid.Health, 0) else 0
	local maxHealth = if humanoid then humanoid.MaxHealth else 100
	healthFill.Size = UDim2.fromScale(math.clamp(health / maxHealth, 0, 1), 1)
	healthText.Text = `Health {math.ceil(health)}`

	type ArmorRow = { Slot: string, Fill: Frame, Text: TextLabel }
	local rows: { ArmorRow } = { { Slot = "Helmet", Fill = helmetFill, Text = helmetText }, { Slot = "Chest", Fill = chestFill, Text = chestText } }
	for _, row in rows do
		local slot, fill, text = row.Slot, row.Fill, row.Text
		local level = (player:GetAttribute(slot .. "Level") :: number?) or 0
		local hp = (player:GetAttribute(slot .. "HP") :: number?) or 0
		local name = if slot == "Helmet" then "Helmet" else "Plate"
		if level > 0 then
			local full = Items.ArmorStats[slot][level].Durability
			fill.Size = UDim2.fromScale(math.clamp(hp / full, 0, 1), 1)
			fill.BackgroundColor3 = Items.Defs[Items.armorId(slot, level)].Color or Color3.fromRGB(70, 160, 255)
			text.Text = `{name} Lv{level}  {math.ceil(hp)}`
		else
			fill.Size = UDim2.fromScale(0, 1)
			text.Text = `No {string.lower(name)}`
		end
	end
end

local function updateWeapon(now: number)
	local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
	local def = tool and Gunsmith.defFor(tool)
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

local function updateStormWarning(storm: StormMath.StormState, now: number)
	if storm.Active then
		local center, radius = StormMath.current(storm, now)
		stormWarning.Visible = player:GetAttribute("Alive") == true
			and (function()
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				return root ~= nil and StormMath.isOutside(root.Position, center, radius)
			end)()
	else
		stormWarning.Visible = false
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
		updateStormWarning(storm, now)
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
