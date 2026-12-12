--!strict
-- The end-of-match banner (FREDO, 2026-12-12): your placement and every bit of XP you
-- earned, one line per action, counting up to a total.
--   1st = gold, 2nd = silver, 3rd = bronze, everyone else = steel.
--   10+ eliminations = animated shine, glow and sparks on the banner.
-- The same summary is set as the teleport loading screen, so it stays up while you
-- travel back to the lobby.
-- The XP lines come from the server (Shared.Progression.breakdown).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer

local EndBanner = {}

local FONT = Enum.Font.GothamBold
local FONT_BIG = Enum.Font.GothamBlack
local WHITE = Color3.new(1, 1, 1)
local MUTED = Color3.fromRGB(170, 175, 185)

type Tier = { Name: string, Main: Color3, Light: Color3, Dark: Color3 }

local TIERS: { [string]: Tier } = {
	Gold = { Name = "GOLD", Main = Color3.fromRGB(232, 182, 58), Light = Color3.fromRGB(255, 228, 140), Dark = Color3.fromRGB(120, 82, 18) },
	Silver = { Name = "SILVER", Main = Color3.fromRGB(190, 198, 210), Light = Color3.fromRGB(240, 244, 250), Dark = Color3.fromRGB(88, 96, 110) },
	Bronze = { Name = "BRONZE", Main = Color3.fromRGB(196, 124, 72), Light = Color3.fromRGB(240, 182, 136), Dark = Color3.fromRGB(96, 52, 24) },
	Steel = { Name = "", Main = Color3.fromRGB(96, 124, 156), Light = Color3.fromRGB(150, 176, 204), Dark = Color3.fromRGB(34, 44, 58) },
}

local function tierFor(placement: number, won: boolean): Tier
	if won or placement == 1 then
		return TIERS.Gold
	elseif placement == 2 then
		return TIERS.Silver
	elseif placement == 3 then
		return TIERS.Bronze
	end
	return TIERS.Steel
end

local function ordinal(n: number): string
	local last2 = n % 100
	local suffix = if last2 >= 11 and last2 <= 13 then "th"
		elseif n % 10 == 1 then "st"
		elseif n % 10 == 2 then "nd"
		elseif n % 10 == 3 then "rd"
		else "th"
	return `{n}{suffix}`
end

local function create(className: string, props: { [string]: any }, children: { any }?): any
	local instance = Instance.new(className) :: any
	for key, value in props do
		if key ~= "Parent" then
			instance[key] = value
		end
	end
	local kids: { any } = children or {}
	for _, child in kids do
		child.Parent = instance
	end
	if props.Parent then
		instance.Parent = props.Parent
	end
	return instance
end

local function corner(px: number?): any
	return create("UICorner", { CornerRadius = UDim.new(0, px or 8) })
end

local function text(props: { [string]: any }): TextLabel
	local defaults: { [string]: any } = {
		BackgroundTransparency = 1,
		Font = FONT,
		TextColor3 = WHITE,
		TextScaled = false,
		TextSize = 18,
	}
	for k, v in props do
		defaults[k] = v
	end
	return create("TextLabel", defaults)
end

local function gradient(a: Color3, b: Color3, rotation: number): any
	return create("UIGradient", { Color = ColorSequence.new(a, b), Rotation = rotation })
end

export type Result = {
	Placement: number?,
	Kills: number?,
	Won: boolean?,
	Of: number?,
	Coins: number?,
	XP: number?,
	XPLines: { { Label: string, Detail: string?, XP: number } }?,
	KilledBy: string?,
	Reason: string?,
}

-- Builds the banner card (no buttons). Returns the card and a function that plays the
-- intro (lines sliding in, XP counting up); the loading screen copy doesn't animate.
local function buildCard(parent: Instance, result: Result, live: boolean): (Frame, () -> ())
	local placement = result.Placement or 1
	local won = result.Won == true
	local kills = result.Kills or 0
	local tier = tierFor(placement, won)
	local special = kills >= 10
	local lines: { { Label: string, Detail: string?, XP: number } } = result.XPLines or {}
	local rowH = 34

	local card = create("Frame", {
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(560, 196 + #lines * rowH + 92),
		BackgroundColor3 = WHITE,
		ClipsDescendants = true,
		Parent = parent,
	}, {
		corner(14),
		gradient(Color3.fromRGB(30, 33, 40), Color3.fromRGB(14, 15, 19), 90),
	})
	local stroke = create("UIStroke", { Color = tier.Main, Thickness = 2, Transparency = 0.15, Parent = card })

	-- The coloured banner across the top.
	local ribbon = create("Frame", {
		Size = UDim2.new(1, 0, 0, 132),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		Parent = card,
	})
	create("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, tier.Dark),
			ColorSequenceKeypoint.new(0.55, tier.Main),
			ColorSequenceKeypoint.new(1, tier.Light),
		}),
		Rotation = 0,
		Parent = ribbon,
	})
	-- Soft darkening at the bottom of the ribbon so the text pops.
	create("Frame", {
		Position = UDim2.new(0, 0, 1, -40),
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		Parent = ribbon,
	}, {
		create("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new(1, 0.6),
		}),
	})

	-- Medal disc with the placement number.
	local medal = create("Frame", {
		Position = UDim2.fromOffset(24, 18),
		Size = UDim2.fromOffset(96, 96),
		BackgroundColor3 = WHITE,
		Parent = ribbon,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		create("UIGradient", { Color = ColorSequence.new(tier.Light, tier.Dark), Rotation = 60 }),
		create("UIStroke", { Color = Color3.fromRGB(20, 20, 24), Thickness = 3, Transparency = 0.3 }),
	})
	text({
		Size = UDim2.fromScale(1, 1),
		Font = FONT_BIG,
		TextScaled = true,
		Text = `#{placement}`,
		TextColor3 = WHITE,
		Parent = medal,
	})
	create("UIPadding", {
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
		PaddingTop = UDim.new(0, 18),
		PaddingBottom = UDim.new(0, 18),
		Parent = medal,
	})
	local headline = if won then "VICTORY" elseif placement <= 3 then `{ordinal(placement)} PLACE` else `YOU FINISHED {ordinal(placement)}`
	local headlineLabel = text({
		Position = UDim2.fromOffset(138, 22),
		Size = UDim2.new(1, -156, 0, 44),
		Font = FONT_BIG,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = headline,
		Parent = ribbon,
	})
	create("UIStroke", { Thickness = 2, Transparency = 0.55, Parent = headlineLabel })
	local subtitle = if won then "Last one standing"
		elseif result.KilledBy then `Eliminated by {result.KilledBy}`
		elseif result.Reason then result.Reason
		else "Better luck next drop"
	local of = result.Of
	local tierWord = if tier.Name ~= "" then `{tier.Name} BANNER  ·  ` else ""
	text({
		Position = UDim2.fromOffset(138, 70),
		Size = UDim2.new(1, -156, 0, 22),
		Font = FONT,
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(245, 245, 245),
		Text = `{tierWord}{if of and of > 0 then `{placement} of {of}` else ordinal(placement)}`,
		Parent = ribbon,
	})
	text({
		Position = UDim2.fromOffset(138, 94),
		Size = UDim2.new(1, -156, 0, 20),
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(225, 225, 225),
		Text = subtitle,
		Parent = ribbon,
	})

	-- Quick stats under the ribbon.
	local statsRow = create("Frame", {
		Position = UDim2.fromOffset(24, 144),
		Size = UDim2.new(1, -48, 0, 36),
		BackgroundTransparency = 1,
		Parent = card,
	})
	for i, pair in { { "ELIMINATIONS", tostring(kills) }, { "COINS", `+{result.Coins or 0}` }, { "PLACEMENT", ordinal(placement) } } do
		local cell = create("Frame", {
			Position = UDim2.new((i - 1) / 3, if i == 1 then 0 else 6, 0, 0),
			Size = UDim2.new(1 / 3, -6, 1, 0),
			BackgroundColor3 = WHITE,
			BackgroundTransparency = 0.94,
			Parent = statsRow,
		}, { corner(6) })
		text({
			Position = UDim2.fromOffset(10, 0),
			Size = UDim2.new(0.5, -10, 1, 0),
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = MUTED,
			Text = pair[1],
			Parent = cell,
		})
		text({
			Position = UDim2.new(0.5, 0, 0, 0),
			Size = UDim2.new(0.5, -10, 1, 0),
			Font = FONT_BIG,
			TextSize = 18,
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = pair[2],
			Parent = cell,
		})
	end

	-- XP breakdown.
	text({
		Position = UDim2.fromOffset(24, 190),
		Size = UDim2.new(1, -48, 0, 18),
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = MUTED,
		Text = "XP EARNED",
		Parent = card,
	})
	local rows: { Frame } = {}
	for i, line in lines do
		local row = create("Frame", {
			Position = UDim2.fromOffset(24, 210 + (i - 1) * rowH),
			Size = UDim2.new(1, -48, 0, rowH - 4),
			BackgroundColor3 = WHITE,
			BackgroundTransparency = if i % 2 == 1 then 0.95 else 0.975,
			Parent = card,
		}, { corner(6) })
		text({
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(0.45, 0, 1, 0),
			TextSize = 17,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = line.Label,
			Parent = row,
		})
		text({
			Position = UDim2.new(0.45, 0, 0, 0),
			Size = UDim2.new(0.3, 0, 1, 0),
			TextSize = 15,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = MUTED,
			Text = line.Detail or "",
			Parent = row,
		})
		text({
			Position = UDim2.new(0.75, 0, 0, 0),
			Size = UDim2.new(0.25, -12, 1, 0),
			Font = FONT_BIG,
			TextSize = 18,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = tier.Light,
			Text = `+{line.XP}`,
			Parent = row,
		})
		rows[i] = row
	end

	-- Total.
	local totalY = 210 + #lines * rowH + 6
	create("Frame", {
		Position = UDim2.fromOffset(24, totalY),
		Size = UDim2.new(1, -48, 0, 2),
		BackgroundColor3 = tier.Main,
		BackgroundTransparency = 0.4,
		BorderSizePixel = 0,
		Parent = card,
	})
	text({
		Position = UDim2.fromOffset(36, totalY + 8),
		Size = UDim2.new(0.5, 0, 0, 34),
		Font = FONT_BIG,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "TOTAL XP",
		Parent = card,
	})
	local totalXP = result.XP or 0
	local totalLabel = text({
		Position = UDim2.new(0.5, 0, 0, totalY + 6),
		Size = UDim2.new(0.5, -36, 0, 38),
		Font = FONT_BIG,
		TextSize = 30,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = tier.Light,
		Text = `+{if live then 0 else totalXP}`,
		Parent = card,
	})

	-- 10+ eliminations: a shine sweeping across the ribbon, a pulsing glow and sparks.
	if special then
		text({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -14, 0, 8),
			Size = UDim2.fromOffset(130, 20),
			Font = FONT_BIG,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = `RAMPAGE · {kills} ELIMS`,
			Parent = ribbon,
		})
		stroke.Thickness = 4
	end
	if special and live then
		local shine = create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(-0.3, 0.5),
			Size = UDim2.new(0, 70, 2, 0),
			Rotation = 20,
			BackgroundColor3 = WHITE,
			BorderSizePixel = 0,
			Parent = ribbon,
		}, {
			create("UIGradient", {
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.5, 0.35),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
		})
		local started = os.clock()
		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function()
			if not card.Parent then
				conn:Disconnect()
				return
			end
			local t = os.clock() - started
			shine.Position = UDim2.fromScale(-0.3 + ((t * 0.55) % 1.6), 0.5)
			stroke.Thickness = 2 + 2 * (0.5 + 0.5 * math.sin(t * 4))
			stroke.Color = tier.Main:Lerp(WHITE, 0.5 + 0.5 * math.sin(t * 4))
		end)
		-- Sparks drifting up from the ribbon.
		task.spawn(function()
			local rng = Random.new()
			while card.Parent do
				local size = rng:NextInteger(3, 7)
				local spark = create("Frame", {
					Position = UDim2.new(rng:NextNumber(0.02, 0.98), 0, 0, rng:NextInteger(90, 130)),
					Size = UDim2.fromOffset(size, size),
					Rotation = 45,
					BackgroundColor3 = if rng:NextNumber() < 0.5 then tier.Light else WHITE,
					BorderSizePixel = 0,
					ZIndex = 3,
					Parent = card,
				})
				local rise = rng:NextInteger(50, 110)
				local tween = TweenService:Create(spark, TweenInfo.new(rng:NextNumber(0.9, 1.6), Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Position = spark.Position - UDim2.fromOffset(rng:NextInteger(-20, 20), rise),
					BackgroundTransparency = 1,
					Rotation = 45 + rng:NextInteger(-90, 90),
				})
				tween.Completed:Once(function()
					spark:Destroy()
				end)
				tween:Play()
				task.wait(0.07)
			end
		end)
	end

	local function intro()
		local scale = create("UIScale", { Scale = 0.85, Parent = card })
		TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		for _, row in rows do
			row.Visible = false
		end
		task.spawn(function()
			task.wait(0.35)
			local running = 0
			for i, row in rows do
				if not card.Parent then
					return
				end
				local target = row.Position
				row.Position = target + UDim2.fromOffset(40, 0)
				row.Visible = true
				TweenService:Create(row, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = target }):Play()
				running += lines[i].XP
				totalLabel.Text = `+{running}`
				task.wait(0.18)
			end
			totalLabel.Text = `+{totalXP}`
			local pop = create("UIScale", { Scale = 1.25, Parent = totalLabel })
			TweenService:Create(pop, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end)
	end

	return card, intro
end

-- Shrinks the card to fit small screens (phones).
local function fitToScreen(card: Frame)
	local camera = workspace.CurrentCamera
	local function fit()
		local view = camera.ViewportSize
		local s = math.min(1, (view.X - 24) / card.Size.X.Offset, (view.Y - 110) / (card.Size.Y.Offset + 60))
		local existing = card:FindFirstChild("Fit") :: UIScale?
		local scale = existing or create("UIScale", { Name = "Fit", Parent = card })
		scale.Scale = math.max(s, 0.4)
	end
	fit()
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
end

-- The loading screen used for the teleport back to the lobby: the same summary over a
-- dark backdrop with a "heading back" line.
local function setLoadingScreen(result: Result)
	local gui = create("ScreenGui", {
		Name = "RushReturnLoading",
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		DisplayOrder = 100,
	})
	create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		Parent = gui,
	}, { gradient(Color3.fromRGB(26, 28, 32), Color3.fromRGB(10, 11, 13), 90) })
	local holder = create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	local card = buildCard(holder, result, false)
	card.Position = UDim2.new(0.5, 0, 0.5, -20)
	local scale = create("UIScale", { Scale = 0.85, Parent = card })
	text({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -28),
		Size = UDim2.new(1, -40, 0, 30),
		Font = FONT_BIG,
		TextSize = 22,
		TextColor3 = Color3.fromRGB(236, 230, 218),
		Text = "HEADING BACK TO THE LOBBY...",
		Parent = gui,
	})
	text({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 26),
		Size = UDim2.new(1, -40, 0, 40),
		Font = FONT_BIG,
		TextSize = 36,
		TextColor3 = Color3.fromRGB(224, 120, 47),
		Text = "RUSH",
		Parent = gui,
	})
	-- The teleport screen can't run scripts, so size it once for this screen.
	local view = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.clamp(math.min((view.X - 24) / card.Size.X.Offset, (view.Y - 150) / card.Size.Y.Offset), 0.4, 1)
	pcall(function()
		TeleportService:SetTeleportGui(gui)
	end)
end

local currentGui: ScreenGui? = nil

export type Options = {
	CanLeave: boolean,
	OnHub: () -> (),
}

-- Shows the banner. Close it with Continue (spectate) or leave with Back to lobby.
function EndBanner.show(result: Result, options: Options)
	EndBanner.hide()
	local won = result.Won == true

	local gui = create("ScreenGui", {
		Name = "RushEndBanner",
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		DisplayOrder = 40,
		Parent = player:WaitForChild("PlayerGui"),
	})
	-- Frees the mouse while it's open (the shoulder camera checks this), so the buttons
	-- can be clicked.
	gui:SetAttribute("Open", true)
	currentGui = gui
	create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		Parent = gui,
	})
	local card, intro = buildCard(gui, result, true)
	card.Position = UDim2.new(0.5, 0, 0.5, -24)

	local buttons = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 12),
		Size = UDim2.fromOffset(420, 46),
		BackgroundTransparency = 1,
		Parent = card,
	})
	-- The card clips, so buttons sit on a holder under it instead.
	buttons.Parent = gui
	local function placeButtons()
		local fit = card:FindFirstChild("Fit") :: UIScale?
		local s = if fit then fit.Scale else 1
		local bottom = card.AbsolutePosition.Y + card.AbsoluteSize.Y - gui.AbsolutePosition.Y
		buttons.Position = UDim2.new(0.5, 0, 0, bottom + 12 * s)
		local bs = (buttons:FindFirstChild("Fit") :: UIScale?) or create("UIScale", { Name = "Fit", Parent = buttons })
		bs.Scale = s
	end

	local function button(caption: string, color: Color3, textColor: Color3): TextButton
		return create("TextButton", {
			Size = UDim2.fromOffset(200, 46),
			BackgroundColor3 = color,
			Font = FONT,
			Text = caption,
			TextSize = 20,
			TextColor3 = textColor,
			AutoButtonColor = true,
			Modal = true,
			Parent = buttons,
		}, { corner(8) })
	end
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 12),
		Parent = buttons,
	})
	local continueButton = button(if won then "Nice!" else "Spectate", Color3.fromRGB(80, 160, 255), WHITE)
	continueButton.Activated:Connect(function()
		EndBanner.hide()
	end)
	if options.CanLeave then
		local hub = button("Back to lobby", Color3.fromRGB(255, 190, 40), Color3.fromRGB(30, 30, 30))
		hub.Activated:Connect(function()
			hub.Text = "Going..."
			options.OnHub()
		end)
	end

	fitToScreen(card)
	card:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeButtons)
	card:GetPropertyChangedSignal("AbsolutePosition"):Connect(placeButtons)
	task.defer(placeButtons)
	intro()
	setLoadingScreen(result)
end

function EndBanner.hide()
	if currentGui then
		currentGui:Destroy()
		currentGui = nil
	end
end

-- Keeps the loading screen for the trip back, even after the banner is closed.
function EndBanner.isOpen(): boolean
	return currentGui ~= nil and currentGui.Parent ~= nil
end

return EndBanner
