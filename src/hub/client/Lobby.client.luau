--!strict
-- The lobby menu on each player's screen: your character on a stage, the HOME, LOCKER and
-- STORE tabs, and the queue panel with the player count and countdown.

-- Leftover Hub scripts in the Match place switch themselves off (see the server Main script).
if workspace:GetAttribute("RushPlace") == "Match" then
	return
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Gunsmith = require(ReplicatedStorage.Shared.Gunsmith)
local Items = require(ReplicatedStorage.Shared.Items)
local Workbench = require(script.Parent:WaitForChild("Workbench"))
local HomeRoom = require(script.Parent:WaitForChild("HomeRoom"))
local StoreRoom = require(script.Parent:WaitForChild("StoreRoom"))
-- Each menu page's own scene. Home (the snowy town square) is behind HOME, LOCKER and
-- SETTINGS; the Store has its showroom. Lighting = property overrides used while it shows.
type Room = { ensure: (Vector3) -> (), spot: () -> Vector3, update: ((number) -> ())?, Ambient: Color3?, Lighting: { [string]: { [string]: any } }? }
local ROOMS: { [string]: Room } = { Home = HomeRoom :: any, Store = StoreRoom :: any }
local Emotes = require(ReplicatedStorage.Shared.Emotes)
local Progression = require(ReplicatedStorage.Shared.Progression)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer
local joinRemote = Remotes.get("QueueJoin")
local leaveRemote = Remotes.get("QueueLeave")
local equipRemote = Remotes.get("Equip")

-- A calm palette: dark glass panels, off-white text, one muted gold accent.
local YELLOW = Color3.fromRGB(226, 180, 78) -- accent (PLAY button, selected items)
local PURPLE = Color3.fromRGB(150, 156, 172) -- small headings
local PANEL = Color3.fromRGB(14, 16, 22)
local WHITE = Color3.fromRGB(236, 238, 242)
local DARK_TEXT = Color3.fromRGB(20, 20, 24)
local FONT = Enum.Font.BuilderSansBold
local FONT_HEAVY = Enum.Font.BuilderSansExtraBold
-- The bold slanted lettering of the menus (tabs, Locker, Home), and its blues.
local ITALIC = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
local ITALIC_BOLD = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold, Enum.FontStyle.Italic)
local BLUE = Color3.fromRGB(28, 104, 226)
local BLUE_DARK = Color3.fromRGB(14, 52, 140)
local BLUE_DEEP = Color3.fromRGB(10, 30, 84)
local BLUE_LIGHT = Color3.fromRGB(96, 170, 255)
local TAG_YELLOW = Color3.fromRGB(250, 226, 40)

-- No hotbar, health bar or reset button in the lobby.
task.spawn(function()
	for _ = 1, 10 do
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
			StarterGui:SetCore("ResetButtonCallback", false)
		end)
		if ok then
			break
		end
		task.wait(1)
	end
end)

-- Nobody walks in the lobby, so hide the phone thumbstick and jump button (they sat on top of
-- the PLAY button and the turning area) and the VR movement controls.
task.spawn(function()
	local scripts = player:WaitForChild("PlayerScripts")
	local module = scripts:WaitForChild("PlayerModule", 20)
	if module then
		pcall(function()
			(require(module :: any) :: any):GetControls():Disable()
		end)
	end
end)

-- Phones, tablets and Meta Quest: smaller screens get a bigger menu, fewer effects in VR.
local IS_VR = UserInputService.VREnabled

---------------------------------------------------------------------------
-- UI helpers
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

local function corner(radius: number?): any
	return create("UICorner", { CornerRadius = UDim.new(0, radius or 16) })
end

local function text(props: { [string]: any }): any
	local base: { [string]: any } = {
		BackgroundTransparency = 1,
		Font = FONT,
		TextColor3 = WHITE,
		TextScaled = true,
	}
	for key, value in props do
		base[key] = value
	end
	return create("TextLabel", base)
end

local function formatTime(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

---------------------------------------------------------------------------
-- Screen layout
---------------------------------------------------------------------------

local screenGui = create("ScreenGui", {
	Name = "RushLobby",
	ResetOnSpawn = false,
	IgnoreGuiInset = false, -- keep clear of Roblox's own buttons at the top
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})

-- Everything sits on a canvas that shrinks on small screens (phones, tablets), so the menus
-- keep the same layout as on PC instead of covering the screen. UI_SCALE is the current size.
local uiScale = create("UIScale", { Scale = 1 })
local gui = create("Frame", {
	Name = "Canvas",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Parent = screenGui,
}, { uiScale })
local function fitCanvas()
	local size = screenGui.AbsoluteSize
	if size.X < 1 or size.Y < 1 then
		return
	end
	-- Designed for about 1400 x 800 or bigger; smaller screens shrink everything evenly, but
	-- never below 0.62 so text and buttons stay readable and tappable on phones. (Below 0.62
	-- the layout gets taller than the screen allows; the menus scroll, so that's fine.)
	local scale = math.clamp(math.min(size.Y / 680, size.X / 1250), 0.62, 1)
	uiScale.Scale = scale
	gui.Size = UDim2.fromScale(1 / scale, 1 / scale)
end
screenGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitCanvas)
fitCanvas()

-- Soft dark fade behind the menu column (right for the Store, left for the Locker), so the
-- writing stays readable over the scene. Placed every frame (see the end of this script).
local menuFadeGradient = create("UIGradient", {
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0.55),
	}),
})
local menuFade = create("Frame", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.fromScale(1, 0),
	Size = UDim2.fromScale(0.55, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BorderSizePixel = 0,
	Parent = gui,
}, { menuFadeGradient })

-- Top bar: the tabs sit in Roblox's own top row, right after its buttons, so nothing covers
-- them when the chat opens; your level, coins and Rush Points sit at the right end of that
-- row. TopbarInset is the free part of the row.
local topGui = create("ScreenGui", {
	Name = "RushTopBar",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 5,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})

local TAB_HEIGHT = 40
local tabBar = create("Frame", {
	Size = UDim2.fromOffset(900, TAB_HEIGHT),
	BackgroundTransparency = 1,
	Parent = topGui,
}, {
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Left,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 4),
	}),
})
local tabScale = create("UIScale", { Scale = 1, Parent = tabBar })

local rightBar = create("Frame", {
	AnchorPoint = Vector2.new(1, 0),
	Size = UDim2.fromOffset(480, TAB_HEIGHT),
	BackgroundTransparency = 1,
	Parent = topGui,
}, {
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
	}),
})
local rightScale = create("UIScale", { Scale = 1, Parent = rightBar })

local function rowWidth(frame: Frame, padding: number): number
	local width, count = 0, 0
	for _, child in frame:GetChildren() do
		if child:IsA("GuiObject") and child.Visible then
			width += child.Size.X.Offset
			count += 1
		end
	end
	return width + math.max(count - 1, 0) * padding
end

-- Fits the tabs (left) and the wallet (right) into the free part of Roblox's top row. On
-- phones that row is narrow, so both shrink to fit.
local function placeTopBar()
	local inset = GuiService.TopbarInset
	local rowHeight = math.max(inset.Height, 44)
	local rightEdge = if inset.Width >= 200 then inset.Max.X else topGui.AbsoluteSize.X
	local available = rightEdge - inset.Min.X - 36
	local rightWidth = rowWidth(rightBar, 8)
	local wanted = rowWidth(tabBar, 4) + rightWidth + 24
	local scale = math.clamp(available / math.max(wanted, 1), 0.45, 1)
	tabScale.Scale = scale
	rightScale.Scale = scale
	rightBar.Size = UDim2.fromOffset(rightWidth, TAB_HEIGHT)
	local y = inset.Min.Y + (rowHeight - TAB_HEIGHT * scale) / 2
	tabBar.Position = UDim2.fromOffset(inset.Min.X + 12, y)
	rightBar.Position = UDim2.fromOffset(rightEdge - 12, y)
end
GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(placeTopBar)
topGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeTopBar)

local pages: { [string]: Frame } = {}
local tabButtons: { [string]: TextButton } = {}

local function makePage(name: string): Frame
	local page = create("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -28, 0, 44),
		Size = UDim2.new(0, 380, 1, -68),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = gui,
	})
	pages[name] = page
	return page
end

local currentPage = "HOME"
local onLockerShown: (() -> ())? = nil -- set by the Locker page: opening the tab shows the loadout

local function showPage(name: string)
	if name == "LOCKER" and currentPage ~= "LOCKER" and onLockerShown then
		onLockerShown()
	end
	currentPage = name
	for pageName, page in pages do
		page.Visible = pageName == name
		local button = tabButtons[pageName]
		local on = pageName == name
		button.BackgroundTransparency = if on then 0 else 1
		button.TextColor3 = if on then DARK_TEXT else WHITE
		button.TextStrokeTransparency = if on then 1 else 0.7
	end
end

-- SETTINGS first (where the game's name used to be), then the menus.
for index, name in { "SETTINGS", "HOME", "LOCKER", "STORE" } do
	local button = create("TextButton", {
		Size = UDim2.fromOffset(if name == "SETTINGS" then 138 else 118, TAB_HEIGHT),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		FontFace = ITALIC,
		Text = name,
		TextSize = 21,
		TextColor3 = WHITE,
		TextStrokeColor3 = BLUE_DEEP,
		TextStrokeTransparency = 0.7,
		LayoutOrder = index,
		Parent = tabBar,
	})
	tabButtons[name] = button
	button.MouseEnter:Connect(function()
		if currentPage ~= name then
			button.BackgroundTransparency = 0.8
		end
	end)
	button.MouseLeave:Connect(function()
		if currentPage ~= name then
			button.BackgroundTransparency = 1
		end
	end)
	button.Activated:Connect(function()
		-- Pressing the open tab again takes you back HOME.
		showPage(if currentPage == name and name ~= "HOME" then "HOME" else name)
	end)
end

---------------------------------------------------------------------------
-- HOME page: what's new (top left), the mode (top right), your name over your character,
-- squad podiums with + INVITE, and CHANGE MODE + PLAY! (bottom right).
---------------------------------------------------------------------------

local function italic(props: { [string]: any }): TextLabel
	local base: { [string]: any } = {
		BackgroundTransparency = 1,
		FontFace = ITALIC,
		TextColor3 = WHITE,
		TextScaled = false,
		TextSize = 20,
	}
	for key, value in props do
		base[key] = value
	end
	return create("TextLabel", base)
end

local queuePanel: Frame, queueTitle: TextLabel, queueCount: TextLabel, countFill: Frame, queueTimer: TextLabel
local playButton: TextButton, nameTag: Frame
local inviteGuis: { BillboardGui } = {}
local ensureInvites: () -> ()
do
	local playPage = create("Frame", {
		Name = "HOME",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = gui,
	})
	pages.HOME = playPage


	-- What's new in the game: edit this list when something new comes out.
	local WHATS_NEW = {
		{ Title = "ARMOUR IS HERE", Body = "Loot helmets and chest plates. Paint them in the Locker.", Tag = "NEW", Color = Color3.fromRGB(70, 130, 220) },
		{ Title = "FEATURE OF THE WEEK", Body = "A matching set every Monday, 20% off as a bundle.", Tag = "SET", Color = Color3.fromRGB(220, 160, 50) },
		{ Title = "GUNSMITH", Body = "Build your guns in the Locker. Your build goes on every gun you loot.", Tag = "GUN", Color = Color3.fromRGB(80, 150, 100) },
	}

	local whatsNew = create("Frame", {
		Position = UDim2.fromOffset(20, 16),
		Size = UDim2.fromOffset(390, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = BLUE_DEEP,
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
		Parent = playPage,
	}, {
		create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }),
		create("UIStroke", { Color = BLUE_LIGHT, Transparency = 0.6, Thickness = 1 }),
	})
	local newHeader = create("Frame", {
		Size = UDim2.new(1, 0, 0, 46),
		BackgroundColor3 = BLUE_DARK,
		BorderSizePixel = 0,
		LayoutOrder = 0,
		Parent = whatsNew,
	})
	italic({ Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -120, 1, 0), Text = "WHAT'S NEW", TextSize = 26, TextXAlignment = Enum.TextXAlignment.Left, Parent = newHeader })
	local closeNew = create("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(32, 32),
		BackgroundColor3 = BLUE_DEEP,
		FontFace = ITALIC,
		Text = "X",
		TextSize = 20,
		TextColor3 = WHITE,
		Parent = newHeader,
	})
	closeNew.Activated:Connect(function()
		whatsNew.Visible = false
	end)
	for order, entry in WHATS_NEW do
		local row = create("Frame", {
			Size = UDim2.new(1, 0, 0, 66),
			BackgroundTransparency = 1,
			LayoutOrder = order,
			Parent = whatsNew,
		})
		local icon = create("Frame", {
			Position = UDim2.fromOffset(10, 9),
			Size = UDim2.fromOffset(48, 48),
			BackgroundColor3 = entry.Color,
			BorderSizePixel = 0,
			Parent = row,
		}, {
			create("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 170)), Rotation = 90 }),
		})
		italic({ Size = UDim2.fromScale(1, 1), Text = entry.Tag, TextSize = 15, Parent = icon })
		italic({ Position = UDim2.fromOffset(70, 10), Size = UDim2.new(1, -80, 0, 22), Text = entry.Title, TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
		text({ Position = UDim2.fromOffset(70, 33), Size = UDim2.new(1, -80, 0, 28), TextScaled = false, TextSize = 14, TextWrapped = true, Text = entry.Body, TextColor3 = Color3.fromRGB(196, 210, 236), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Parent = row })
	end

	-- Your name and party tag, over your head.
	nameTag = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 18),
		Size = UDim2.fromOffset(300, 74),
		BackgroundTransparency = 1,
		Parent = playPage,
	})
	italic({ Size = UDim2.new(1, 0, 0, 40), Text = player.DisplayName, TextSize = 34, TextStrokeTransparency = 0.5, TextStrokeColor3 = BLUE_DEEP, Parent = nameTag })
	local leaderTag = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 44),
		Size = UDim2.fromOffset(104, 26),
		BackgroundColor3 = TAG_YELLOW,
		BorderSizePixel = 0,
		Parent = nameTag,
	}, { create("UIStroke", { Color = BLUE_DEEP, Thickness = 2 }) })
	italic({ Size = UDim2.fromScale(1, 1), Text = "LEADER", TextSize = 17, TextColor3 = DARK_TEXT, Parent = leaderTag })

	-- The mode you're queuing for.
	local MODES = {
		{ Id = "Solo", Name = "SOLO", Blurb = "LAST ONE STANDING", Ready = true, Colors = { Color3.fromRGB(255, 120, 60), Color3.fromRGB(230, 60, 80) } },
		{ Id = "Duos", Name = "DUOS", Blurb = "COMING SOON", Ready = false, Colors = { Color3.fromRGB(90, 160, 255), Color3.fromRGB(60, 80, 220) } },
		{ Id = "Squads", Name = "SQUADS", Blurb = "COMING SOON", Ready = false, Colors = { Color3.fromRGB(140, 220, 120), Color3.fromRGB(40, 150, 110) } },
	}
	local modeCard = create("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -20, 0, 16),
		Size = UDim2.fromOffset(340, 176),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Parent = playPage,
	})
	local modeGradient = create("UIGradient", { Rotation = 25, Parent = modeCard })
	local modeName = italic({ Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, -20, 0, 80), Text = "SOLO", TextSize = 64, TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0.75, Parent = modeCard })
	local modeStrip = create("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 52),
		BackgroundColor3 = Color3.fromRGB(40, 36, 46),
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		Parent = modeCard,
	})
	local modeBlurb = italic({ Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, -16, 1, 0), Text = "", TextSize = 21, TextXAlignment = Enum.TextXAlignment.Right, Parent = modeStrip })
	local modePlayers = text({ Position = UDim2.fromOffset(14, 104), Size = UDim2.new(1, -34, 0, 20), TextScaled = false, TextSize = 16, Text = `Up to {Config.Queue.MaxPlayers} players. Last one standing wins.`, TextXAlignment = Enum.TextXAlignment.Right, Parent = modeCard })
	local function showMode(mode: any)
		modeName.Text = mode.Name
		modeBlurb.Text = mode.Blurb
		modeGradient.Color = ColorSequence.new(mode.Colors[1], mode.Colors[2])
		modePlayers.Visible = mode.Ready
	end
	showMode(MODES[1])

	-- Bottom right: the queue panel, CHANGE MODE and PLAY!
	local playColumn = create("Frame", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -20, 1, -20),
		Size = UDim2.fromOffset(380, 400),
		BackgroundTransparency = 1,
		Parent = playPage,
	})

	queuePanel = create("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -170),
		Size = UDim2.new(1, 0, 0, 140),
		BackgroundColor3 = BLUE_DEEP,
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
		Visible = false,
		Parent = playColumn,
	}, { create("UIStroke", { Color = TAG_YELLOW, Transparency = 0.3, Thickness = 2 }) })
	queueTitle = italic({ Position = UDim2.fromOffset(16, 10), Size = UDim2.new(1, -32, 0, 28), Text = "IN QUEUE", TextSize = 26, TextColor3 = TAG_YELLOW, TextXAlignment = Enum.TextXAlignment.Left, Parent = queuePanel })
	queueCount = text({ Position = UDim2.fromOffset(16, 44), Size = UDim2.new(1, -32, 0, 26), Text = "", TextXAlignment = Enum.TextXAlignment.Left, Parent = queuePanel })
	local countBack = create("Frame", {
		Position = UDim2.fromOffset(16, 78),
		Size = UDim2.new(1, -32, 0, 10),
		BackgroundColor3 = Color3.fromRGB(30, 50, 100),
		BorderSizePixel = 0,
		Parent = queuePanel,
	})
	countFill = create("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = TAG_YELLOW, BorderSizePixel = 0, Parent = countBack })
	queueTimer = text({ Position = UDim2.fromOffset(16, 98), Size = UDim2.new(1, -32, 0, 26), Text = "", TextXAlignment = Enum.TextXAlignment.Left, Parent = queuePanel })

	local changeButton = create("TextButton", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -112),
		Size = UDim2.new(1, 0, 0, 48),
		BackgroundColor3 = BLUE,
		AutoButtonColor = true,
		BorderSizePixel = 0,
		FontFace = ITALIC,
		Text = "CHANGE MODE",
		TextSize = 24,
		TextColor3 = Color3.fromRGB(190, 220, 255),
		Parent = playColumn,
	})
	playButton = create("TextButton", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 100),
		BackgroundColor3 = TAG_YELLOW,
		AutoButtonColor = true,
		BorderSizePixel = 0,
		FontFace = ITALIC,
		Text = "PLAY!",
		TextSize = 64,
		TextColor3 = DARK_TEXT,
		Parent = playColumn,
	}, {
		create("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(230, 220, 200)), Rotation = 90 }),
	})

	-- The mode picker (Duos and Squads aren't ready yet).
	local modePicker = create("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -166),
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = BLUE_DEEP,
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 5,
		Parent = playColumn,
	}, {
		create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }),
		create("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }),
	})
	for order, mode in MODES do
		local option = create("TextButton", {
			Size = UDim2.new(1, 0, 0, 52),
			BackgroundColor3 = mode.Colors[1],
			AutoButtonColor = mode.Ready,
			BorderSizePixel = 0,
			FontFace = ITALIC,
			Text = `{mode.Name}   ·   {if mode.Ready then "PLAY NOW" else "COMING SOON"}`,
			TextSize = 22,
			TextColor3 = WHITE,
			TextTransparency = if mode.Ready then 0 else 0.35,
			LayoutOrder = order,
			ZIndex = 6,
			Parent = modePicker,
		}, { create("UIGradient", { Color = ColorSequence.new(mode.Colors[1], mode.Colors[2]), Rotation = 0 }) })
		option.Activated:Connect(function()
			if mode.Ready then
				showMode(mode)
				modePicker.Visible = false
			end
		end)
	end
	changeButton.Activated:Connect(function()
		modePicker.Visible = not modePicker.Visible
	end)

	playButton.Activated:Connect(function()
		modePicker.Visible = false
		local state = player:GetAttribute("QueueState")
		if state == "Queued" then
			leaveRemote:FireServer()
		elseif state ~= "Teleporting" then
			joinRemote:FireServer()
		end
	end)

	-- + INVITE over each empty squad podium (it asks Roblox to invite your friends).
	-- (inviteGuis is declared above)
	ensureInvites = function()
		if #inviteGuis > 0 and inviteGuis[1].Adornee and inviteGuis[1].Adornee.Parent then
			return
		end
		for _, old in inviteGuis do
			old:Destroy()
		end
		table.clear(inviteGuis)
		for _, marker in HomeRoom.invitePoints() do
			local board = create("BillboardGui", {
				Name = "RushInvite",
				Adornee = marker,
				Size = UDim2.fromOffset(120, 130),
				AlwaysOnTop = false,
				LightInfluence = 0,
				ResetOnSpawn = false,
				Active = true,
				Enabled = false,
				Parent = player:WaitForChild("PlayerGui"),
			})
			local plus = create("TextButton", {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(0.5, 0),
				Size = UDim2.fromOffset(84, 84),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = 0.88,
				AutoButtonColor = true,
				FontFace = ITALIC,
				Text = "+",
				TextSize = 64,
				TextColor3 = WHITE,
				Parent = board,
			}, { create("UIStroke", { Color = WHITE, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }) })
			italic({ Position = UDim2.fromOffset(0, 92), Size = UDim2.new(1, 0, 0, 30), Text = "INVITE", TextSize = 22, TextStrokeTransparency = 0.5, TextStrokeColor3 = BLUE_DEEP, Parent = board })
			plus.Activated:Connect(function()
				pcall(function()
					game:GetService("SocialService"):PromptGameInvite(player)
				end)
			end)
			table.insert(inviteGuis, board)
		end
	end

end

---------------------------------------------------------------------------
-- SETTINGS page: the same settings as the match's SETTINGS panel, saved to your account
-- (DataStore "RushSettings_v1"), so a change here is waiting in your next match.
---------------------------------------------------------------------------
local setting: (string) -> any
local setSetting: (string, any) -> ()
do

	-- The match's defaults (src/match/client/Settings.luau). Keep the two in step.
	local SETTING_DEFAULTS: { [string]: any } = {
		Shoulder = "Right",
		CameraDistance = 10,
		FieldOfView = 70,
		Sensitivity = 1,
		AimSensitivity = 0.6,
		AimMode = "Hold",
		GunView = "Auto",
		Wheel = "Zoom",
		ShowArmor = "On",
		Keys = { LeanLeft = "Z", LeanRight = "X", Crouch = "C", Sprint = "LeftShift", SwapShoulder = "V", Reload = "R", Map = "M" },
	}
	local KEY_ACTIONS = {
		{ "LeanLeft", "Peek left" },
		{ "LeanRight", "Peek right" },
		{ "Crouch", "Crouch" },
		{ "Sprint", "Sprint" },
		{ "SwapShoulder", "Swap shoulder" },
		{ "Reload", "Reload" },
		{ "Map", "Map" },
	}

	-- Everything saved, kept whole so fields only the match knows about are never lost.
	local savedSettings: { [string]: any } = {}
	local settingsDirty = false
	local function readSettings()
		if settingsDirty then
			return -- our own change is on its way to the server
		end
		local raw = player:GetAttribute("RushSettings")
		savedSettings = {}
		if type(raw) == "string" and raw ~= "" then
			local ok, decoded = pcall(function()
				return HttpService:JSONDecode(raw)
			end)
			if ok and type(decoded) == "table" then
				savedSettings = decoded
			end
		end
	end
	readSettings()

	setting = function(name: string): any
		local value = savedSettings[name]
		local default = SETTING_DEFAULTS[name]
		if value == nil or type(value) ~= type(default) then
			return default
		end
		return value
	end
	local function settingKey(action: string): string
		local keys = savedSettings.Keys
		local name = if type(keys) == "table" then keys[action] else nil
		if type(name) == "string" and (Enum.KeyCode :: any)[name] then
			return name
		end
		return SETTING_DEFAULTS.Keys[action]
	end

	local settingsChanged = Instance.new("BindableEvent")
	local saveToken = 0
	local function saveSettings()
		settingsDirty = true
		saveToken += 1
		local token = saveToken
		task.delay(1.2, function()
			if token ~= saveToken then
				return
			end
			local remote = ReplicatedStorage:WaitForChild("Remotes"):FindFirstChild("RushSettings")
			if remote and remote:IsA("RemoteEvent") then
				remote:FireServer(HttpService:JSONEncode(savedSettings))
			end
			task.delay(2, function()
				if token == saveToken then
					settingsDirty = false
				end
			end)
		end)
	end
	setSetting = function(name: string, value: any)
		savedSettings[name] = value
		saveSettings()
		settingsChanged:Fire(name)
	end
	local function setKey(action: string, key: string)
		local keys: { [string]: string } = {}
		for _, entry in KEY_ACTIONS do
			keys[entry[1]] = settingKey(entry[1])
		end
		-- A key can only do one thing: swap with whatever used it before.
		for other, name in keys do
			if other ~= action and name == key then
				keys[other] = keys[action]
			end
		end
		keys[action] = key
		setSetting("Keys", keys)
	end

	local settingsPage = create("Frame", {
		Name = "SETTINGS",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 16),
		Size = UDim2.new(0, 760, 1, -36),
		BackgroundColor3 = BLUE_DEEP,
		BackgroundTransparency = 0.08,
		BorderSizePixel = 0,
		Visible = false,
		Parent = gui,
	}, { create("UIStroke", { Color = BLUE_LIGHT, Transparency = 0.5, Thickness = 1 }) })
	pages.SETTINGS = settingsPage
	italic({ Position = UDim2.fromOffset(24, 14), Size = UDim2.new(1, -48, 0, 44), Text = "SETTINGS", TextSize = 40, TextXAlignment = Enum.TextXAlignment.Left, Parent = settingsPage })
	text({ Position = UDim2.fromOffset(26, 58), Size = UDim2.new(1, -52, 0, 20), TextScaled = false, TextSize = 15, Text = "Saved to your account. The match uses these too, and its SETTINGS menu changes the same ones.", TextColor3 = Color3.fromRGB(176, 196, 232), TextXAlignment = Enum.TextXAlignment.Left, Parent = settingsPage })
	local settingsScroll = create("ScrollingFrame", {
		Position = UDim2.fromOffset(0, 90),
		Size = UDim2.new(1, 0, 1, -90),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = settingsPage,
	}, {
		create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }),
		create("UIPadding", { PaddingLeft = UDim.new(0, 24), PaddingRight = UDim.new(0, 24), PaddingBottom = UDim.new(0, 20) }),
	})

	local waitingForKey: string? = nil
	local rebuildSettings: () -> ()

	local function settingsHeading(title: string, order: number)
		italic({ Size = UDim2.new(1, 0, 0, 34), Text = title, TextSize = 22, TextColor3 = BLUE_LIGHT, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Bottom, LayoutOrder = order, Parent = settingsScroll })
	end
	local function settingsRow(label: string, hint: string?, order: number): Frame
		local row = create("Frame", {
			Size = UDim2.new(1, 0, 0, 52),
			BackgroundColor3 = BLUE_DARK,
			BackgroundTransparency = 0.25,
			BorderSizePixel = 0,
			LayoutOrder = order,
			Parent = settingsScroll,
		})
		italic({ Position = UDim2.fromOffset(16, if hint then 6 else 0), Size = UDim2.new(0.55, -16, 0, if hint then 24 else 52), Text = label, TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
		if hint then
			text({ Position = UDim2.fromOffset(16, 29), Size = UDim2.new(0.55, -16, 0, 18), TextScaled = false, TextSize = 13, Text = hint, TextColor3 = Color3.fromRGB(170, 190, 226), TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
		end
		return row
	end
	local function settingsButton(row: Frame, label: string, x: number, width: number, on: boolean, onClick: () -> ())
		local button = create("TextButton", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -x, 0.5, 0),
			Size = UDim2.fromOffset(width, 36),
			BackgroundColor3 = if on then WHITE else BLUE_DEEP,
			AutoButtonColor = true,
			BorderSizePixel = 0,
			FontFace = ITALIC,
			Text = label,
			TextSize = 17,
			TextColor3 = if on then DARK_TEXT else WHITE,
			Parent = row,
		})
		button.Activated:Connect(onClick)
	end
	local function choiceRow(name: string, label: string, hint: string?, options: { { string } }, order: number)
		local row = settingsRow(label, hint, order)
		local current = setting(name)
		local x = 12
		for i = #options, 1, -1 do
			local option = options[i]
			settingsButton(row, option[2], x, 112, current == option[1], function()
				setSetting(name, option[1])
			end)
			x += 118
		end
	end
	local function stepperRow(name: string, label: string, hint: string?, low: number, high: number, step: number, format: string, order: number)
		local row = settingsRow(label, hint, order)
		local value = setting(name)
		local function nudge(direction: number)
			local nextValue = math.clamp(math.floor((value + direction * step) / step + 0.5) * step, low, high)
			setSetting(name, nextValue)
		end
		settingsButton(row, "+", 12, 44, false, function()
			nudge(1)
		end)
		italic({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -62, 0.5, 0), Size = UDim2.fromOffset(110, 36), Text = string.format(format, value), TextSize = 22, Parent = row })
		settingsButton(row, "-", 178, 44, false, function()
			nudge(-1)
		end)
	end

	rebuildSettings = function()
		for _, child in settingsScroll:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		settingsHeading("LOOK", 1)
		choiceRow("ShowArmor", "Show my armour", "Off hides your helmet and chest plate. You keep their protection.", { { "On", "ON" }, { "Off", "OFF" } }, 2)
		settingsHeading("CAMERA", 10)
		stepperRow("FieldOfView", "Field of view", nil, 50, 100, 5, "%d", 11)
		stepperRow("CameraDistance", "Camera distance", "How far behind you the camera sits with a gun out.", 6, 16, 1, "%d", 12)
		choiceRow("Shoulder", "Shoulder", nil, { { "Left", "LEFT" }, { "Right", "RIGHT" } }, 13)
		choiceRow("GunView", "Gun view", "Auto keeps first person if you were in it.", { { "Auto", "AUTO" }, { "Shoulder", "SHOULDER" }, { "First", "1ST" } }, 14)
		settingsHeading("AIM AND MOUSE", 20)
		stepperRow("Sensitivity", "Look speed", nil, 0.2, 3, 0.1, "%.1f", 21)
		stepperRow("AimSensitivity", "Aim look speed", "Times your look speed while aiming down sights.", 0.2, 1.5, 0.05, "%.2f", 22)
		choiceRow("AimMode", "Aim", nil, { { "Hold", "HOLD" }, { "Toggle", "TOGGLE" } }, 23)
		choiceRow("Wheel", "Mouse wheel", nil, { { "Zoom", "ZOOM" }, { "Items", "ITEMS" } }, 24)
		settingsHeading("KEYS", 30)
		for index, entry in KEY_ACTIONS do
			local action = entry[1]
			local row = settingsRow(entry[2], nil, 30 + index)
			local waiting = waitingForKey == action
			settingsButton(row, if waiting then "PRESS A KEY..." else settingKey(action), 12, 200, waiting, function()
				waitingForKey = if waiting then nil else action
				rebuildSettings()
			end)
		end
		local resetRow = create("Frame", { Size = UDim2.new(1, 0, 0, 64), BackgroundTransparency = 1, LayoutOrder = 99, Parent = settingsScroll })
		local reset = create("TextButton", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0, 0.5),
			Size = UDim2.fromOffset(220, 44),
			BackgroundColor3 = Color3.fromRGB(170, 60, 60),
			AutoButtonColor = true,
			BorderSizePixel = 0,
			FontFace = ITALIC,
			Text = "RESET ALL",
			TextSize = 20,
			TextColor3 = WHITE,
			Parent = resetRow,
		})
		reset.Activated:Connect(function()
			for name in SETTING_DEFAULTS do
				savedSettings[name] = nil
			end
			saveSettings()
			settingsChanged:Fire("All")
		end)
	end
	settingsChanged.Event:Connect(function()
		rebuildSettings()
	end)
	player:GetAttributeChangedSignal("RushSettings"):Connect(function()
		readSettings()
		if not settingsDirty then
			rebuildSettings()
			settingsChanged:Fire("All")
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject)
		local action = waitingForKey
		if not action or input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		waitingForKey = nil
		if input.KeyCode ~= Enum.KeyCode.Escape then
			setKey(action, input.KeyCode.Name)
		else
			rebuildSettings()
		end
	end)
	rebuildSettings()

end

---------------------------------------------------------------------------
-- LOCKER page
---------------------------------------------------------------------------

local lockerPage = makePage("LOCKER")
local lockerScroll: ScrollingFrame = create("ScrollingFrame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = PANEL,
	BackgroundTransparency = 0.3,
	ScrollBarThickness = 6,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	Parent = lockerPage,
}, {
	corner(),
	create("UIPadding", { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16), PaddingTop = UDim.new(0, 14), PaddingBottom = UDim.new(0, 14) }),
	create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 10) }),
})

local GREY_TEXT = Color3.fromRGB(170, 170, 185)
local COIN = Color3.fromRGB(226, 180, 78)
local POINTS = Color3.fromRGB(140, 170, 220)

-- The bought items, as the server publishes them ("Category:Id" = true).
local function ownedSet(): { [string]: boolean }
	local raw = player:GetAttribute("OwnedItems")
	if type(raw) == "string" then
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(raw)
		end)
		if ok and type(decoded) == "table" then
			return decoded
		end
	end
	return {}
end

local function swatchRow(parent: Instance, colors: { Color3 }, height: number)
	local row = create("Frame", {
		Position = UDim2.fromOffset(10, 10),
		Size = UDim2.new(1, -20, 0, height),
		BackgroundTransparency = 1,
		Parent = parent,
	}, { create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 3) }) })
	for _, color in colors do
		create("Frame", {
			Size = UDim2.new(1 / #colors, -3, 1, 0),
			BackgroundColor3 = color,
			Parent = row,
		}, { corner(6) })
	end
end

local function grid(parent: Instance, order: number, cell: Vector2): Frame
	return create("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Parent = parent,
	}, {
		create("UIGridLayout", { CellSize = UDim2.fromOffset(cell.X, cell.Y), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
end

local function heading(parent: Instance, title: string, order: number): TextLabel
	return text({
		Size = UDim2.new(1, 0, 0, 24),
		Font = FONT_HEAVY,
		Text = title,
		TextColor3 = PURPLE,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = order,
		Parent = parent,
	})
end

local function scrollPage(page: Frame): ScrollingFrame
	return create("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.3,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = page,
	}, {
		corner(),
		create("UIPadding", { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16), PaddingTop = UDim.new(0, 14), PaddingBottom = UDim.new(0, 14) }),
		create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 10) }),
	})
end

-- Turning your character in the Locker. yaw 0 = facing the camera, pi = showing its back.
local yaw = 0
local targetYaw = 0
-- What your character holds in the Locker and Store: the Breaker, or a gun after you look
-- at gun camos. previewCamo is a camo you tapped in the Store to try it before buying.
local heldSlot = "Breaker"
local previewCamo: { Category: string, Id: string }? = nil
-- Set further down: lights up the section an item belongs to (so tapping a gun camo
-- opens the bench even if the Guns heading hasn't scrolled up yet).
local focusSection: ((string) -> ())? = nil
local function showOff(category: string)
	if focusSection and (category == "Breaker" or category == "GunSkin" or category == "Helmet" or category == "Chest" or category == "Glider") then
		focusSection(category)
	elseif focusSection and category == "GliderCamo" then
		focusSection("Glider")
	end
	if category == "Backpack" then
		targetYaw = math.pi -- turn round to show the back
	elseif category == "Breaker" then
		-- Picking a melee camo keeps your character facing where it is (it's showing the
		-- Breaker off in both hands).
		heldSlot = category
	elseif category == "GunSkin" then
		-- Gun camos are shown on the workbench, so your character doesn't turn.
		heldSlot = category
	elseif category == "Outfit" or category == "Helmet" or category == "Chest" or category == "Glider" or category == "GliderCamo" then
		targetYaw = 0
	end
end

-- Only what you own shows here: free items plus what you bought in the Store.
-- Your picks are saved and go with you into every match.
-- The Locker opens on a grid of tiles, one per slot (what you're wearing shows on each).
-- Tap a tile to see just that slot's items; BACK returns to the tiles. This keeps each list
-- short however many items the game gets.
lockerScroll:Destroy()
lockerScroll = scrollPage(lockerPage)
lockerScroll.BackgroundColor3 = BLUE_DEEP
lockerScroll.BackgroundTransparency = 0.15
lockerScroll.Position = UDim2.fromOffset(0, 86)
lockerScroll.Size = UDim2.new(1, 0, 1, -86)
lockerScroll.Visible = false

-- The loadout cards, in two rows of four (emotes have their own six slots under them).
local LOCKER_TILES = {
	{ "SKIN", "Outfit" },
	{ "BACKPACK", "Backpack" },
	{ "HELMET", "Helmet" },
	{ "CHEST PLATE", "Chest" },
	{ "MELEE", "Breaker" },
	{ "GUN CAMO", "GunSkin" },
	{ "GLIDER", "Glider" },
	{ "GUNSMITH", "Gunsmith" },
	{ "EMOTES", "Emote" },
}
local EMOTE_SLOTS = 6
local emoteSlotTarget: number? = nil -- set while picking an emote for one slot
local LOCKER_WIDTH = 640 -- the Locker's column on the left (the bench tiles keep the right column)
-- The item lists shown inside each tile (gliders show shapes and their camos).
local LOCKER_SECTIONS: { [string]: { string } } = {
	Outfit = { "Outfit" },
	Backpack = { "Backpack" },
	Emote = { "Emote" },
	Helmet = { "Helmet" },
	Chest = { "Chest" },
	Glider = { "Glider", "GliderCamo" },
	Breaker = { "Breaker" },
	GunSkin = { "GunSkin" },
	Gunsmith = {},
}
local lockerLit = "" -- the open tile ("" = the tile grid); drives the scene (bench, glider, melee)
local lockerOpen: string? = nil
local SORTS = { "EQUIPPED FIRST", "FAVOURITES FIRST", "RAREST FIRST", "A TO Z", "STORE ITEMS FIRST" }
local sortIndex = 1
local rebuildLocker: () -> ()

local lockerHome = scrollPage(lockerPage)
lockerHome.BackgroundTransparency = 1
lockerHome.ScrollBarThickness = 4
local homePadding = lockerHome:FindFirstChildOfClass("UIPadding") :: UIPadding
homePadding:Destroy()
local homeList = lockerHome:FindFirstChildOfClass("UIListLayout") :: UIListLayout
homeList.Padding = UDim.new(0, 12)
create("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4), PaddingBottom = UDim.new(0, 10), Parent = lockerHome })
local lockerHeader = create("Frame", {
	Size = UDim2.new(1, 0, 0, 40),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = lockerPage,
})
local backButton = create("TextButton", {
	Size = UDim2.new(0, 120, 1, 0),
	BackgroundColor3 = WHITE,
	AutoButtonColor = true,
	FontFace = ITALIC,
	Text = "‹  BACK",
	TextScaled = true,
	TextColor3 = DARK_TEXT,
	Parent = lockerHeader,
}, {
	create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
	create("UITextSizeConstraint", { MaxTextSize = 20 }),
	create("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }),
})
local lockerTitle = text({
	Position = UDim2.fromOffset(134, 0),
	Size = UDim2.new(1, -134, 1, 0),
	FontFace = ITALIC,
	TextStrokeTransparency = 0.6,
	Text = "",
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = lockerHeader,
})

local function lockerSetLit(current: string)
	lockerLit = current
end

local function openLocker(key: string?)
	lockerOpen = key
	lockerLit = key or ""
	lockerHome.Visible = key == nil
	lockerHeader.Visible = key ~= nil
	lockerScroll.Visible = key ~= nil
	if key then
		for _, tile in LOCKER_TILES do
			if tile[2] == key then
				lockerTitle.Text = tile[1]
			end
		end
		if key == "Emote" and emoteSlotTarget then
			lockerTitle.Text = `EMOTE SLOT {emoteSlotTarget}`
		end
		lockerScroll.CanvasPosition = Vector2.zero
	else
		previewCamo = nil
	end
	rebuildLocker()
	if key and key ~= "Gunsmith" then
		showOff(key)
	end
end
backButton.Activated:Connect(function()
	openLocker(nil)
end)
onLockerShown = function()
	if lockerOpen then
		openLocker(nil)
	end
end

local sortButton = create("TextButton", {
	Position = UDim2.fromOffset(0, 48),
	Size = UDim2.new(1, 0, 0, 32),
	BackgroundColor3 = PANEL,
	BackgroundTransparency = 0.25,
	Font = FONT_HEAVY,
	Text = "",
	TextScaled = true,
	TextColor3 = WHITE,
	Parent = lockerPage,
}, {
	create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
	create("UIStroke", { Color = WHITE, Transparency = 0.85, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	create("UITextSizeConstraint", { MaxTextSize = 18 }),
	create("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }),
})
lockerHeader:GetPropertyChangedSignal("Visible"):Connect(function()
	sortButton.Visible = lockerHeader.Visible
end)
sortButton.Visible = false
local function refreshSortButton()
	sortButton.Text = `SORT: {SORTS[sortIndex]}`
end
refreshSortButton()
sortButton.Activated:Connect(function()
	sortIndex = sortIndex % #SORTS + 1
	refreshSortButton()
	rebuildLocker()
end)

-- Your starred items ("Category:Id" = true), as the server publishes them.
local function favouriteSet(): { [string]: boolean }
	local raw = player:GetAttribute("FavouriteItems")
	if type(raw) == "string" then
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(raw)
		end)
		if ok and type(decoded) == "table" then
			return decoded
		end
	end
	return {}
end

-- Puts a slot's owned items in the chosen order.
local function sortedItems(category: string, items: { any }): { any }
	local favourites = favouriteSet()
	local isFavourite = function(item: any): boolean
		return favourites[`{category}:{item.Id}`] == true
	end
	local equipped = player:GetAttribute(`Equipped{category}`)
	local listOrder: { [string]: number } = {}
	for index, item in Cosmetics.list(category) do
		listOrder[item.Id] = index
	end
	local isStoreItem = function(item: any): boolean
		return item.Price ~= nil or item.PricePoints ~= nil
	end
	local result = table.clone(items)
	table.sort(result, function(a, b)
		local mode = SORTS[sortIndex]
		if mode == "EQUIPPED FIRST" and (a.Id == equipped) ~= (b.Id == equipped) then
			return a.Id == equipped
		end
		if mode == "FAVOURITES FIRST" and isFavourite(a) ~= isFavourite(b) then
			return isFavourite(a)
		end
		if mode == "STORE ITEMS FIRST" and isStoreItem(a) ~= isStoreItem(b) then
			return isStoreItem(a)
		end
		if mode == "RAREST FIRST" and Cosmetics.rarityRank(a) ~= Cosmetics.rarityRank(b) then
			return Cosmetics.rarityRank(a) > Cosmetics.rarityRank(b)
		end
		if mode == "A TO Z" or mode == "RAREST FIRST" or mode == "STORE ITEMS FIRST" or mode == "FAVOURITES FIRST" then
			return a.Name < b.Name
		end
		return listOrder[a.Id] < listOrder[b.Id]
	end)
	return result
end

local lockerSpacer: Frame? = nil
lockerScroll:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(function()
	if lockerSpacer then
		lockerSpacer.Size = UDim2.new(1, 0, 0, math.max(0, lockerScroll.AbsoluteWindowSize.Y - 220))
	end
end)

local function pillButton(parent: Instance, props: { [string]: any }): TextButton
	local base: { [string]: any } = {
		AutoButtonColor = true,
		Font = FONT_HEAVY,
		TextScaled = true,
		Parent = parent,
	}
	for key, value in props do
		base[key] = value
	end
	return create("TextButton", base, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		create("UIPadding", { PaddingTop = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }),
	})
end

---------------------------------------------------------------------------
-- GUNSMITH (bottom of the Locker): attachments for each gun type. Your build goes on
-- every gun of that type you pick up in a match.
---------------------------------------------------------------------------

local GOOD = Color3.fromRGB(130, 190, 110)
local BAD = Color3.fromRGB(206, 110, 96)
local gunsmithGun = "Ranger"
local gunsmithBox: Frame? = nil
local refreshBenchPanel: () -> ()
local rebuildGunsmith: () -> ()
-- Set once the "Are you sure?" box exists (further down).
local askToBuy: ((what: string, price: string, color: Color3, action: () -> ()) -> ())? = nil

local function decodeAttribute(name: string): { [string]: any }
	local raw = player:GetAttribute(name)
	if type(raw) == "string" then
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(raw)
		end)
		if ok and type(decoded) == "table" then
			return decoded
		end
	end
	return {}
end

-- Attachments being tried on in the Gunsmith (previewed, not bought or fitted yet), per gun:
-- slot -> attachment id, or false for stock.
local gunTryOn: { [string]: { [string]: any } } = {}

local function savedBuild(gunId: string): { [string]: string }
	local builds = decodeAttribute("GunBuilds")
	return if type(builds[gunId]) == "table" then builds[gunId] else {}
end

-- The build shown on the bench: the saved build with any try-ons on top. Also says whether
-- anything differs from the saved build.
local function workingBuild(gunId: string): ({ [string]: string }, boolean)
	local saved = savedBuild(gunId)
	local build = table.clone(saved)
	local tried: { [string]: any } = gunTryOn[gunId] or {}
	for slot, id in tried do
		build[slot] = if id == false then nil else id
	end
	local trying = false
	for _, slot in Gunsmith.Slots do
		if build[slot] ~= saved[slot] then
			trying = true
		end
	end
	return build, trying
end

-- Forget try-ons that now match what is saved (after fitting or buying).
local function pruneTryOn()
	for gunId, slots in gunTryOn do
		local saved = savedBuild(gunId)
		for slot, id in slots do
			if (id == false and saved[slot] == nil) or id == saved[slot] then
				slots[slot] = nil
			end
		end
	end
end

local function withCommas(n: number): string
	local digits = tostring(math.floor(n))
	local out = digits:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

local function hex(color: Color3): string
	return string.format("#%02x%02x%02x", math.floor(color.R * 255), math.floor(color.G * 255), math.floor(color.B * 255))
end

-- The stats card over the workbench: the gun's numbers with its whole build, compared
-- with stock, and an overall change.
local benchPanel = create("Frame", {
	Position = UDim2.fromOffset(20, 70),
	Size = UDim2.fromOffset(470, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = PANEL,
	BackgroundTransparency = 0.15,
	Visible = false,
	Parent = gui,
}, {
	corner(14),
	create("UIStroke", { Color = WHITE, Transparency = 0.85, Thickness = 1 }),
	create("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }),
	create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }),
})
local benchScale = create("UIScale", { Scale = 1, Parent = benchPanel })

do
	local function fillStats(parent: Instance, gunId: string, build: { [string]: string })
		-- The gun's numbers with this whole build, next to stock, and an overall change.
		local base = Items.Defs[gunId]
		local built = Gunsmith.stats(gunId, Gunsmith.encode(build))
		local STATS: { { any } } = {
			-- name, value from a def, higher is better?, how to show it, the most any gun can have (for the bar)
			{ "DAMAGE", function(d: any) return d.Damage * (d.Pellets or 1) end, true, function(v: number) return string.format("%d", v) end, 110 },
			{ "FIRE RATE", function(d: any) return 1 / d.FireDelay end, true, function(v: number) return string.format("%.1f/s", v) end, 9 },
			{ "RANGE", function(d: any) return d.Range end, true, function(v: number) return string.format("%d", v) end, 1150 },
			{ "ACCURACY", function(d: any) return 1 / d.Spread end, true, function(v: number) return string.format("%d", math.floor(math.clamp(100 - (1 / v) * 12, 0, 100) + 0.5)) end, 1 },
			{ "MAG SIZE", function(d: any) return d.MagSize end, true, function(v: number) return string.format("%d", v) end, 45 },
			{ "RELOAD", function(d: any) return d.ReloadTime end, false, function(v: number) return string.format("%.1fs", v) end, 4.5 },
		}
		local statsBox = create("Frame", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = 5,
			Parent = parent,
		}, {
			corner(12),
			create("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10) }),
			create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }),
		})
		local overall = 0
		for index, stat in STATS do
			local getValue = stat[2] :: (any) -> number
			local higherBetter = stat[3] :: boolean
			local show = stat[4] :: (number) -> string
			local before, after = getValue(base), getValue(built)
			local change = if before ~= 0 then (after - before) / before else 0
			local better = if higherBetter then change else -change
			overall += better
			local row = create("Frame", { Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1, LayoutOrder = index, Parent = statsBox })
			text({ Size = UDim2.new(0.28, 0, 1, 0), TextScaled = false, TextSize = 19, Font = FONT_HEAVY, Text = stat[1] :: string, TextColor3 = GREY_TEXT, TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
			-- Bar: grey = stock, coloured end = what the build adds or takes away.
			local barFrame = create("Frame", { Position = UDim2.new(0.28, 0, 0.5, -4), Size = UDim2.new(0.44, 0, 0, 8), BackgroundColor3 = Color3.fromRGB(44, 46, 58), Parent = row }, { corner(4) })
			local maxValue = stat[5] :: number
			local function share(v: number): number
				if stat[1] == "ACCURACY" then
					return math.clamp((100 - (1 / v) * 12) / 100, 0.03, 1)
				elseif not higherBetter then
					return math.clamp(1 - v / maxValue, 0.05, 1)
				end
				return math.clamp(v / maxValue, 0, 1)
			end
			local a, b = share(before), share(after)
			create("Frame", { Size = UDim2.fromScale(math.min(a, b), 1), BackgroundColor3 = Color3.fromRGB(150, 152, 164), Parent = barFrame }, { corner(4) })
			if math.abs(b - a) > 0.001 then
				create("Frame", { Position = UDim2.fromScale(math.min(a, b), 0), Size = UDim2.fromScale(math.abs(b - a), 1), BackgroundColor3 = if b > a then GOOD else BAD, Parent = barFrame }, { corner(4) })
			end
			text({ Position = UDim2.fromScale(0.74, 0), Size = UDim2.new(0.12, 0, 1, 0), TextScaled = false, TextSize = 19, Text = show(after), TextXAlignment = Enum.TextXAlignment.Right, Parent = row })
			local percent = math.floor(math.abs(better) * 100 + 0.5)
			text({
				Position = UDim2.fromScale(0.87, 0),
				Size = UDim2.new(0.13, 0, 1, 0),
				TextScaled = false,
				TextSize = 19,
				Font = FONT_HEAVY,
				Text = if percent == 0 then "" elseif better > 0 then `+{percent}%` else `-{percent}%`,
				TextColor3 = if better > 0 then GOOD else BAD,
				TextXAlignment = Enum.TextXAlignment.Right,
				Parent = row,
			})
		end
		local overallPercent = math.floor(math.abs(overall) * 100 + 0.5)
		text({
			Size = UDim2.new(1, 0, 0, 30),
			TextScaled = false,
			TextSize = 22,
			Font = FONT_HEAVY,
			Text = if overallPercent == 0 then "OVERALL: STOCK BALANCE" elseif overall > 0 then `OVERALL: +{overallPercent}%` else `OVERALL: -{overallPercent}%`,
			TextColor3 = if overallPercent == 0 then WHITE elseif overall > 0 then GOOD else BAD,
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = 100,
			Parent = statsBox,
		})

	end

	refreshBenchPanel = function()
		for _, child in benchPanel:GetChildren() do
			if not child:IsA("UIComponent") and not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end
		local build, trying = workingBuild(gunsmithGun)
		local names = {}
		for _, slot in Gunsmith.Slots do
			local attachment = Gunsmith.find(build[slot])
			if attachment then
				table.insert(names, attachment.Name)
			end
		end
		text({
			Size = UDim2.new(1, -16, 0, 32),
			Position = UDim2.fromOffset(8, 0),
			Font = FONT_HEAVY,
			Text = string.upper(Items.Defs[gunsmithGun].DisplayName) .. (if trying then "  ·  PREVIEW" else ""),
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = 1,
			Parent = create("Frame", { Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, LayoutOrder = 1, Parent = benchPanel }, {
				create("UIPadding", { PaddingLeft = UDim.new(0, 12) }),
			}),
		})
		text({
			Size = UDim2.new(1, 0, 0, 18),
			TextScaled = false,
			TextSize = 18,
			TextWrapped = true,
			AutomaticSize = Enum.AutomaticSize.Y,
			Text = if #names > 0 then table.concat(names, "  ·  ") else "Stock build",
			TextColor3 = GREY_TEXT,
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = 2,
			Parent = create("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 2, Parent = benchPanel }, {
				create("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }),
			}),
		})
		-- Switch which gun is on the bench.
		local picker = create("Frame", {
			Size = UDim2.new(1, 0, 0, 40),
			BackgroundTransparency = 1,
			LayoutOrder = 3,
			Parent = benchPanel,
		}, {
			create("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 4) }),
			create("UIGridLayout", { CellSize = UDim2.new(1 / #Gunsmith.Guns, -6, 0, 34), CellPadding = UDim2.fromOffset(6, 0), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		for order, gunId in Gunsmith.Guns do
			local on = gunId == gunsmithGun
			local button = create("TextButton", {
				BackgroundColor3 = if on then WHITE else Color3.fromRGB(34, 36, 48),
				AutoButtonColor = true,
				Font = FONT_HEAVY,
				Text = string.upper(gunId),
				TextScaled = true,
				TextColor3 = if on then DARK_TEXT else WHITE,
				LayoutOrder = order,
				Parent = picker,
			}, {
				create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
				create("UITextSizeConstraint", { MaxTextSize = 18 }),
				create("UIPadding", { PaddingTop = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7) }),
			})
			button.Activated:Connect(function()
				gunsmithGun = gunId
				rebuildGunsmith()
				refreshBenchPanel()
			end)
		end
		fillStats(benchPanel, gunsmithGun, build)

		-- What each fitted or previewed attachment changes: pluses in green, minuses in red.
		local changes = create("Frame", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = 6,
			Parent = benchPanel,
		}, {
			create("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }),
			create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }),
		})
		local mastery = decodeAttribute("GunMastery")
		local unlocks = decodeAttribute("GunUnlocks")
		local total, toBuy, all = 0, {}, {}
		for index, slot in Gunsmith.Slots do
			local attachment = Gunsmith.find(build[slot])
			if attachment then
				table.insert(all, attachment.Id)
				local owned = Gunsmith.unlocked(unlocks, mastery, gunsmithGun, attachment.Id)
				if not owned then
					total += attachment.Coins
					table.insert(toBuy, attachment.Id)
				end
				local line = `<b>{attachment.Name}</b>{if owned then "" else `  <font color="{hex(COIN)}">{withCommas(attachment.Coins)}</font>`}`
					.. `\n<font color="{hex(GOOD)}">+ {attachment.Good}</font>`
					.. (if attachment.Bad ~= "" then `   <font color="{hex(BAD)}">- {attachment.Bad}</font>` else "")
				text({
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					TextScaled = false,
					TextSize = 16,
					TextWrapped = true,
					RichText = true,
					Text = line,
					TextXAlignment = Enum.TextXAlignment.Left,
					LayoutOrder = index,
					Parent = changes,
				})
			end
		end

		-- Footer: the total for everything previewed that isn't owned yet, with Buy all and Reset.
		if trying then
			local footer = create("Frame", {
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				LayoutOrder = 7,
				Parent = benchPanel,
			}, {
				create("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 6) }),
				create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }),
			})
			text({
				Size = UDim2.new(1, 0, 0, 26),
				TextScaled = false,
				TextSize = 20,
				Font = FONT_HEAVY,
				RichText = true,
				Text = if total > 0 then `TOTAL: <font color="{hex(COIN)}">{withCommas(total)} coins</font>` else "TOTAL: already unlocked",
				TextXAlignment = Enum.TextXAlignment.Left,
				LayoutOrder = 1,
				Parent = footer,
			})
			local buttons = create("Frame", { Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1, LayoutOrder = 2, Parent = footer })
			local gunId = gunsmithGun
			local gunName = Items.Defs[gunId].DisplayName
			local confirm = pillButton(buttons, {
				Size = UDim2.new(0.62, -4, 1, 0),
				BackgroundColor3 = if total > 0 then COIN else WHITE,
				Text = if total > 0 then `BUY ALL  ·  {withCommas(total)}` else "FIT ALL",
				TextColor3 = DARK_TEXT,
			})
			local reset = pillButton(buttons, {
				Position = UDim2.new(0.62, 4, 0, 0),
				Size = UDim2.new(0.38, -4, 1, 0),
				BackgroundColor3 = Color3.fromRGB(34, 36, 48),
				Text = "RESET",
				TextColor3 = WHITE,
			})
			local fitted = table.clone(build)
			confirm.Activated:Connect(function()
				local function fitAll()
					for _, slot in Gunsmith.Slots do
						Remotes.get("SetAttachment"):FireServer(gunId, slot, fitted[slot])
					end
				end
				if total > 0 then
					if askToBuy then
						askToBuy(`{#toBuy} attachment{if #toBuy == 1 then "" else "s"} for the {gunName}`, `{withCommas(total)} coins`, COIN, function()
							-- Buys and fits the locked ones, then fits the rest (stock slots included).
							Remotes.get("BuyAttachments"):FireServer(gunId, toBuy)
							task.delay(0.5, fitAll)
						end)
					end
				else
					fitAll()
				end
			end)
			reset.Activated:Connect(function()
				gunTryOn[gunId] = nil
				rebuildGunsmith()
				refreshBenchPanel()
			end)
		end
	end

	rebuildGunsmith = function()
		local box = gunsmithBox
		if not box or not box.Parent then
			return
		end
		for _, child in box:GetChildren() do
			if not child:IsA("UIComponent") and not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end
		pruneTryOn()
		local mastery = decodeAttribute("GunMastery")
		local unlocks = decodeAttribute("GunUnlocks")
		local build = savedBuild(gunsmithGun)
		local shownBuild = workingBuild(gunsmithGun)
		local points = tonumber(mastery[gunsmithGun]) or 0
		local level, progress = Gunsmith.masteryLevel(points)

		-- Gun picker
		local picker = create("Frame", {
			Size = UDim2.new(1, 0, 0, 38),
			BackgroundTransparency = 1,
			LayoutOrder = 1,
			Parent = box,
		}, {
			create("UIGridLayout", { CellSize = UDim2.new(1 / #Gunsmith.Guns, -6, 0, 38), CellPadding = UDim2.fromOffset(6, 0), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		for order, gunId in Gunsmith.Guns do
			local on = gunId == gunsmithGun
			local button = create("TextButton", {
				BackgroundColor3 = if on then WHITE else Color3.fromRGB(34, 36, 48),
				AutoButtonColor = true,
				Font = FONT_HEAVY,
				Text = string.upper(Items.Defs[gunId].DisplayName),
				TextScaled = true,
				TextColor3 = if on then DARK_TEXT else WHITE,
				LayoutOrder = order,
				Parent = picker,
			}, {
				create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
				create("UITextSizeConstraint", { MaxTextSize = 18 }),
				create("UIPadding", { PaddingTop = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }),
			})
			button.Activated:Connect(function()
				gunsmithGun = gunId
				rebuildGunsmith()
			end)
		end

		-- Gun XP bar
		local masteryText = if level >= Gunsmith.MaxMastery
			then `GUN LEVEL {level} (MAX)  ·  {withCommas(points)} GUN XP`
			else `GUN LEVEL {level}  ·  {withCommas(points - Gunsmith.MasteryLevels[level])}/{withCommas(Gunsmith.MasteryLevels[level + 1] - Gunsmith.MasteryLevels[level])} GUN XP to level {level + 1}`
		text({ Size = UDim2.new(1, 0, 0, 20), TextScaled = false, TextSize = 17, Font = FONT_HEAVY, Text = masteryText, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 2, Parent = box })
		local bar = create("Frame", { Size = UDim2.new(1, 0, 0, 8), BackgroundColor3 = Color3.fromRGB(40, 42, 54), LayoutOrder = 3, Parent = box }, { corner(4) })
		create("Frame", { Size = UDim2.fromScale(math.clamp(progress, 0, 1), 1), BackgroundColor3 = YELLOW, Parent = bar }, { corner(4) })
		text({
			Size = UDim2.new(1, 0, 0, 18),
			TextScaled = false,
			TextSize = 15,
			TextWrapped = true,
			AutomaticSize = Enum.AutomaticSize.Y,
			Text = `Tap any attachment to try it on the bench and see its stats, even before you own it. Eliminations with this gun earn Gun XP (+{Gunsmith.MasteryPerElimination} each, +{Gunsmith.MasteryForWin} for a win), and gun levels unlock attachments for free. Every attachment is a trade-off, and none adds damage.`,
			TextColor3 = GREY_TEXT,
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = 4,
			Parent = box,
		})

		refreshBenchPanel()

		-- One row per slot: STOCK plus its attachments.
		local order = 10
		for _, slot in Gunsmith.Slots do
			text({ Size = UDim2.new(1, 0, 0, 20), TextScaled = false, TextSize = 16, Font = FONT_HEAVY, Text = Gunsmith.SlotNames[slot], TextColor3 = PURPLE, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = order, Parent = box })
			local cards = grid(box, order + 1, Vector2.new(165, 190))
			local options: { any } = { { Id = nil, Name = "Stock", Good = "No changes", Bad = "" } }
			for _, attachment in Gunsmith.Attachments do
				if attachment.Slot == slot then
					table.insert(options, attachment)
				end
			end
			for cardOrder, option in options do
				local fitted = build[slot] == option.Id
				local previewing = not fitted and shownBuild[slot] == option.Id
				local isUnlocked = option.Id == nil or Gunsmith.unlocked(unlocks, mastery, gunsmithGun, option.Id)
				local card = create("Frame", {
					BackgroundColor3 = if previewing then Color3.fromRGB(46, 48, 62) else Color3.fromRGB(34, 36, 48),
					LayoutOrder = cardOrder,
					Parent = cards,
				}, {
					corner(12),
					create("UIStroke", {
						Color = if fitted then YELLOW elseif previewing then WHITE else Color3.fromRGB(60, 62, 76),
						Thickness = if fitted then 3 elseif previewing then 2 else 1,
					}),
				})
				-- Tapping the card tries it on the bench gun (made first, so the buttons sit on top).
				local tryButton = create("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", Parent = card })
				local gunForTry = gunsmithGun
				tryButton.Activated:Connect(function()
					local slots = gunTryOn[gunForTry] or {}
					gunTryOn[gunForTry] = slots
					slots[slot] = if option.Id == nil then false else option.Id
					rebuildGunsmith()
				end)
				if previewing then
					text({ Position = UDim2.new(0, 10, 1, -82), Size = UDim2.new(1, -20, 0, 18), TextScaled = false, TextSize = 14, Font = FONT_HEAVY, Text = "PREVIEWING", TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, Parent = card })
				end
				text({ Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 0, 26), Font = FONT_HEAVY, Text = option.Name, TextXAlignment = Enum.TextXAlignment.Left, Parent = card })
				text({ Position = UDim2.fromOffset(10, 38), Size = UDim2.new(1, -20, 0, 34), TextScaled = false, TextSize = 14, TextWrapped = true, Text = `+ {option.Good}`, TextColor3 = GOOD, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Parent = card })
				if option.Bad ~= "" then
					text({ Position = UDim2.fromOffset(10, 72), Size = UDim2.new(1, -20, 0, 34), TextScaled = false, TextSize = 14, TextWrapped = true, Text = `- {option.Bad}`, TextColor3 = BAD, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Parent = card })
				end
				if fitted then
					text({ Position = UDim2.new(0, 10, 1, -36), Size = UDim2.new(1, -20, 0, 26), Font = FONT_HEAVY, Text = "FITTED", TextColor3 = YELLOW, Parent = card })
				elseif isUnlocked then
					local fit = pillButton(card, { Position = UDim2.new(0, 8, 1, -42), Size = UDim2.new(1, -16, 0, 34), BackgroundColor3 = WHITE, Text = "FIT", TextColor3 = DARK_TEXT })
					local gunForFit = gunsmithGun
					fit.Activated:Connect(function()
						local slots = gunTryOn[gunForFit]
						if slots then
							slots[slot] = nil
						end
						Remotes.get("SetAttachment"):FireServer(gunForFit, slot, option.Id)
					end)
				else
					local label = `{option.Coins} coins`
					local buy = pillButton(card, { Position = UDim2.new(0, 8, 1, -42), Size = UDim2.new(1, -16, 0, 34), BackgroundColor3 = COIN, Text = label, TextColor3 = DARK_TEXT })
					text({ Position = UDim2.new(0, 10, 1, -62), Size = UDim2.new(1, -20, 0, 18), TextScaled = false, TextSize = 14, Text = `Free at gun level {option.Mastery}`, TextColor3 = GREY_TEXT, TextXAlignment = Enum.TextXAlignment.Left, Parent = card })
					local gunName = Items.Defs[gunsmithGun].DisplayName
					local gunId = gunsmithGun
					buy.Activated:Connect(function()
						if askToBuy then
							askToBuy(`{option.Name} for the {gunName}`, label, COIN, function()
								Remotes.get("BuyAttachment"):FireServer(gunId, option.Id)
							end)
						end
					end)
				end
			end
			order += 10
		end
	end

	player:GetAttributeChangedSignal("EmoteSlots"):Connect(function()
		rebuildLocker()
	end)
	for _, name in { "GunBuilds", "GunMastery", "GunUnlocks" } do
		player:GetAttributeChangedSignal(name):Connect(rebuildGunsmith)
	end

	-- The Locker's loadout: one big card per slot showing what you're wearing in it (a live
	-- picture of your character or the item), then your six emote slots.

end
local function emoteSlots(): { string }
	local decoded: any = decodeAttribute("EmoteSlots")
	local slots = {}
	for i = 1, EMOTE_SLOTS do
		local id = decoded[i] or decoded[tostring(i)]
		slots[i] = if type(id) == "string" then id else ""
	end
	return slots
end

local buildLockerTiles: ({ [string]: boolean }) -> ()
do
	-- Pictures for the cards: a ViewportFrame with a copy of your character or the item in it.
	local function stripCopy(model: Instance)
		for _, d in model:GetDescendants() do
			if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("BillboardGui") then
				d:Destroy()
			end
		end
	end
	local function characterCopy(): Model?
		local character = player.Character
		if not character or not character:FindFirstChild("HumanoidRootPart") then
			return nil
		end
		local was = character.Archivable
		character.Archivable = true
		local ok, copy = pcall(function()
			return character:Clone()
		end)
		character.Archivable = was
		if not ok or not copy then
			return nil
		end
		stripCopy(copy)
		for _, name in { "LockerBreaker", "LockerGun", "RushGlider" } do
			local held = copy:FindFirstChild(name)
			if held then
				held:Destroy()
			end
		end
		local humanoid = copy:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
		copy:PivotTo(CFrame.new(0, 3, 0))
		return copy
	end
	local function picture(parent: Instance, model: Model, view: (Model) -> CFrame, fov: number)
		local frame = create("ViewportFrame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Ambient = Color3.fromRGB(150, 160, 196),
			LightColor = Color3.fromRGB(255, 246, 232),
			LightDirection = Vector3.new(-0.6, -0.8, 1),
			ZIndex = 2,
			Parent = parent,
		})
		local world = Instance.new("WorldModel")
		world.Parent = frame
		model.Parent = world
		local camera = Instance.new("Camera")
		camera.FieldOfView = fov
		camera.CFrame = view(model)
		camera.Parent = frame
		frame.CurrentCamera = camera
	end
	-- Frames a loose item (a Breaker, gun or glider) from the front.
	local function fitView(direction: Vector3, fov: number): (Model) -> CFrame
		return function(model: Model): CFrame
			local box, size = model:GetBoundingBox()
			local radius = size.Magnitude / 2
			local distance = radius / math.tan(math.rad(fov / 2)) * 1.02
			return CFrame.lookAt(box.Position + direction.Unit * distance, box.Position)
		end
	end
	-- A held item, taken off a copy of your character and anchored where it was.
	local function heldItem(build: (Model) -> Model?): Model?
		local copy = characterCopy()
		if not copy then
			return nil
		end
		copy.Parent = workspace -- welds and sizes need it in the world for a moment
		local item = build(copy)
		if item then
			for _, d in item:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
				elseif d:IsA("JointInstance") or d:IsA("WeldConstraint") then
					d:Destroy()
				end
			end
			item.Parent = nil
		end
		copy:Destroy()
		return item
	end
	local function bodyAt(model: Model, name: string, fallback: Vector3): Vector3
		local p = model:FindFirstChild(name) or model:FindFirstChild(if name == "UpperTorso" then "Torso" else name)
		return if p and p:IsA("BasePart") then p.Position else fallback
	end
	local function portrait(card: Instance, key: string)
		local fov = 30
		if key == "Outfit" or key == "Backpack" or key == "Helmet" or key == "Chest" then
			local copy = characterCopy()
			if not copy then
				return
			end
			if key == "Helmet" or key == "Chest" then
				copy.Parent = workspace
				Cosmetics.wearHelmet(copy, player:GetAttribute("EquippedHelmet") :: string?)
				Cosmetics.wearChestPlate(copy, player:GetAttribute("EquippedChest") :: string?)
				copy.Parent = nil
			end
			local head = bodyAt(copy, "Head", Vector3.new(0, 4.5, 0))
			local chest = bodyAt(copy, "UpperTorso", Vector3.new(0, 3, 0))
			picture(card, copy, function(): CFrame
				if key == "Backpack" then
					return CFrame.lookAt(chest + Vector3.new(-1.5, 0.6, 7.5), chest + Vector3.new(0, -0.2, 0))
				elseif key == "Helmet" then
					return CFrame.lookAt(head + Vector3.new(1.1, 0.4, -4.4), head + Vector3.new(0, 0.05, 0))
				elseif key == "Chest" then
					return CFrame.lookAt(chest + Vector3.new(1.2, 0.5, -5.6), chest)
				end
				return CFrame.lookAt(head + Vector3.new(1.4, -0.6, -8.5), head + Vector3.new(0, -1.4, 0))
			end, fov)
		elseif key == "Breaker" then
			local item = heldItem(function(copy)
				return Cosmetics.holdBreaker(copy, player:GetAttribute("EquippedBreaker") :: string?)
			end)
			if item then
				picture(card, item, fitView(Vector3.new(1, 0.3, -0.4), fov), fov)
			end
		elseif key == "GunSkin" or key == "Gunsmith" then
			local item = heldItem(function(copy)
				return Cosmetics.holdGun(copy, if key == "GunSkin" then player:GetAttribute("EquippedGunSkin") :: string? else nil)
			end)
			if item then
				picture(card, item, fitView(Vector3.new(1, 0.25, 0.2), fov), fov)
			end
		elseif key == "Glider" then
			local model = Cosmetics.buildGlider(player:GetAttribute("EquippedGlider") :: string?, player:GetAttribute("EquippedGliderCamo") :: string?)
			stripCopy(model)
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
				end
			end
			picture(card, model, fitView(Vector3.new(0.3, 0.9, -1), fov), fov)
		end
	end

	local lockerHeaderTag: TextLabel
	local lockerHeaderName: TextLabel
	local function setLockerHeader(slot: string, name: string)
		if lockerHeaderTag then
			lockerHeaderTag.Text = slot
			lockerHeaderName.Text = name
		end
	end
	local function equippedName(key: string): string
		if key == "Gunsmith" then
			return "YOUR GUN BUILDS"
		end
		local item = Cosmetics.find(key, player:GetAttribute(`Equipped{key}`) :: string?) or Cosmetics.find(key, Cosmetics.Defaults[key])
		local name = if item then item.Name else "EMPTY"
		if key == "Glider" then
			local camo = Cosmetics.find("GliderCamo", player:GetAttribute("EquippedGliderCamo") :: string?) or Cosmetics.find("GliderCamo", Cosmetics.Defaults.GliderCamo)
			if camo then
				name = `{name} · {camo.Name}`
			end
		end
		return string.upper(name)
	end

	local function lockerCard(parent: Instance, order: number, label: string, key: string, size: Vector2): TextButton
		local item = if key ~= "Gunsmith" then Cosmetics.find(key, player:GetAttribute(`Equipped{key}`) :: string?) else nil
		local card = create("TextButton", {
			Size = UDim2.fromOffset(size.X, size.Y),
			BackgroundColor3 = Color3.new(1, 1, 1),
			AutoButtonColor = false,
			BorderSizePixel = 0,
			Text = "",
			LayoutOrder = order,
			ClipsDescendants = true,
			Parent = parent,
		}, {
			create("UIGradient", { Color = ColorSequence.new(BLUE_LIGHT, BLUE_DARK), Rotation = 90 }),
		})
		local stroke = create("UIStroke", { Color = WHITE, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = card })
		-- Shade at the bottom so the label reads, and a rarity stripe.
		create("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 44),
			BackgroundColor3 = BLUE_DEEP,
			BorderSizePixel = 0,
			ZIndex = 3,
			Parent = card,
		}, {
			create("UIGradient", { Transparency = NumberSequence.new(1, 0.15), Rotation = 90 }),
		})
		italic({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -6), Size = UDim2.new(1, -20, 0, 20), Text = label, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4, Parent = card })
		local rarity = item and Cosmetics.RarityColors[item.Rarity]
		if rarity then
			create("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = rarity, BorderSizePixel = 0, ZIndex = 4, Parent = card })
		end
		card.MouseEnter:Connect(function()
			stroke.Color = TAG_YELLOW
			setLockerHeader(label, equippedName(key))
		end)
		card.MouseLeave:Connect(function()
			stroke.Color = WHITE
		end)
		task.spawn(portrait, card, key)
		return card
	end

	buildLockerTiles = function(owned: { [string]: boolean })
		local _ = owned
		-- Header: the slot you're pointing at and what's in it.
		local header = create("Frame", { Size = UDim2.new(1, 0, 0, 52), BackgroundTransparency = 1, LayoutOrder = 0, Parent = lockerHome })
		local tag = create("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0, 0.5),
			Size = UDim2.fromOffset(0, 32),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = BLUE_DARK,
			BorderSizePixel = 0,
			Parent = header,
		}, {
			create("UIStroke", { Color = BLUE_LIGHT, Thickness = 1 }),
			create("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }),
		})
		lockerHeaderTag = italic({ Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, Text = "SKIN", TextSize = 17, Parent = tag })
		lockerHeaderName = italic({ Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 1, 0), Text = "", TextSize = 32, TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 0.6, TextStrokeColor3 = BLUE_DEEP, Parent = header })
		-- The name sits just right of the tag.
		local function placeName()
			lockerHeaderName.Position = UDim2.fromOffset(tag.AbsoluteSize.X / math.max(uiScale.Scale, 0.01) + 14, 0)
			lockerHeaderName.Size = UDim2.new(1, -(tag.AbsoluteSize.X / math.max(uiScale.Scale, 0.01) + 14), 1, 0)
		end
		tag:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeName)
		task.defer(placeName)
		setLockerHeader("SKIN", equippedName("Outfit"))

		local CARD = Vector2.new(146, 186)
		for row = 0, 1 do
			local cards = create("Frame", {
				Size = UDim2.new(1, 0, 0, CARD.Y),
				BackgroundTransparency = 1,
				LayoutOrder = 1 + row,
				Parent = lockerHome,
			}, {
				create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			for i = 1, 4 do
				local tile = LOCKER_TILES[row * 4 + i]
				local key = tile[2]
				local card = lockerCard(cards, i, tile[1], key, CARD)
				card.Activated:Connect(function()
					emoteSlotTarget = nil
					openLocker(key)
				end)
			end
		end

		-- Emotes: six numbered slots. Tap one to pick what goes in it; play them with G (or 1-6
		-- while the emote menu is open).
		italic({ Size = UDim2.new(1, 0, 0, 30), Text = "EMOTES", TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Bottom, LayoutOrder = 3, Parent = lockerHome })
		local slotRow = create("Frame", { Size = UDim2.new(1, 0, 0, 106), BackgroundTransparency = 1, LayoutOrder = 4, Parent = lockerHome }, {
			create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 11), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		local slots = emoteSlots()
		for i = 1, EMOTE_SLOTS do
			local emote = if slots[i] ~= "" then Cosmetics.find("Emote", slots[i]) else nil
			local slot = create("TextButton", {
				Size = UDim2.fromOffset(94, 106),
				BackgroundColor3 = BLUE_DARK,
				BackgroundTransparency = 0.15,
				AutoButtonColor = true,
				BorderSizePixel = 0,
				FontFace = ITALIC,
				Text = if emote then string.upper(emote.Name) else "+",
				TextSize = if emote then 14 else 26,
				TextWrapped = true,
				TextColor3 = WHITE,
				LayoutOrder = i,
				Parent = slotRow,
			}, {
				create("UIStroke", { Color = if emote then (Cosmetics.RarityColors[emote.Rarity] or WHITE) else Color3.fromRGB(150, 180, 230), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
				create("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 20) }),
			})
			local number = create("Frame", {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, 4, 0, -18),
				Size = UDim2.fromOffset(28, 24),
				BackgroundColor3 = TAG_YELLOW,
				BorderSizePixel = 0,
				Parent = slot,
			})
			italic({ Size = UDim2.fromScale(1, 1), Text = tostring(i), TextSize = 18, TextColor3 = DARK_TEXT, Parent = number })
			slot.MouseEnter:Connect(function()
				setLockerHeader(`EMOTE {i}`, if emote then string.upper(emote.Name) else "EMPTY")
			end)
			slot.Activated:Connect(function()
				emoteSlotTarget = i
				openLocker("Emote")
			end)
		end

		-- Show or hide your armour (the same setting as SETTINGS > Show my armour).
		local footer = create("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, LayoutOrder = 5, Parent = lockerHome })
		local armorOn = setting("ShowArmor") ~= "Off"
		local armorButton = create("TextButton", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0, 0.5),
			Size = UDim2.fromOffset(230, 36),
			BackgroundColor3 = if armorOn then WHITE else BLUE_DARK,
			AutoButtonColor = true,
			BorderSizePixel = 0,
			FontFace = ITALIC,
			Text = `SHOW ARMOUR: {if armorOn then "ON" else "OFF"}`,
			TextSize = 17,
			TextColor3 = if armorOn then DARK_TEXT else WHITE,
			Parent = footer,
		}, { create("UIStroke", { Color = WHITE, Thickness = 1, Transparency = 0.5 }) })
		armorButton.Activated:Connect(function()
			setSetting("ShowArmor", if armorOn then "Off" else "On")
		end)
		text({
			Position = UDim2.fromOffset(244, 0),
			Size = UDim2.new(1, -244, 1, 0),
			TextScaled = false,
			TextSize = 14,
			TextWrapped = true,
			Font = Enum.Font.BuilderSansMedium,
			Text = "Off hides your helmet and chest plate in matches. You keep their protection.",
			TextColor3 = Color3.fromRGB(200, 214, 240),
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = footer,
		})
		italic({
			Size = UDim2.new(1, 0, 0, 22),
			Text = "Pick a tile to change it  -  your loadout saves by itself",
			FontFace = ITALIC_BOLD,
			TextSize = 14,
			TextColor3 = Color3.fromRGB(200, 214, 240),
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = 6,
			Parent = lockerHome,
		})
	end
end

rebuildLocker = function()
	for _, child in lockerScroll:GetChildren() do
		if not child:IsA("UIComponent") and not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
	local owned = ownedSet()
	local favourites = favouriteSet()
	for _, child in lockerHome:GetChildren() do
		if not child:IsA("UIComponent") and not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
	buildLockerTiles(owned)
	local open = lockerOpen
	if not open then
		lockerSpacer = nil
		return
	end
	local sections: { string } = LOCKER_SECTIONS[open] or {}
	for index, category in sections do
		if #sections > 1 then
			heading(lockerScroll, Cosmetics.StoreSectionNames[category], index * 2)
		end
		local cards = grid(lockerScroll, index * 2 + 1, Vector2.new(110, 110))
		local equipped = player:GetAttribute(`Equipped{category}`)
		local mine = {}
		for _, item in Cosmetics.list(category) do
			if Cosmetics.owns(owned, category, item.Id) then
				table.insert(mine, item)
			end
		end
		for order, item in sortedItems(category, mine) do
			do
				local isOn = if category == "Emote" and emoteSlotTarget then emoteSlots()[emoteSlotTarget] == item.Id else item.Id == equipped
				local button = create("TextButton", {
					BackgroundColor3 = Color3.fromRGB(34, 36, 48),
					Text = "",
					AutoButtonColor = true,
					LayoutOrder = order,
					Parent = cards,
				}, {
					corner(12),
					create("UIStroke", {
						ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
						Color = if isOn then YELLOW else Cosmetics.RarityColors[item.Rarity] or Color3.fromRGB(60, 62, 76),
						Thickness = if isOn then 3 elseif item.Rarity then 2 else 1,
					}),
				})
				swatchRow(button, Cosmetics.swatch(category, item), 62)
				text({ Position = UDim2.new(0, 6, 1, -32), Size = UDim2.new(1, -12, 0, 24), Text = item.Name, Parent = button })
				button.Activated:Connect(function()
					if category == "Emote" and emoteSlotTarget then
						Remotes.get("SetEmoteSlot"):FireServer(emoteSlotTarget, item.Id)
					else
						equipRemote:FireServer(category, item.Id)
					end
					if category == "Emote" and player.Character then
						Emotes.play(player.Character, item.Id)
					end
					showOff(category)
				end)
				-- Star to favourite it.
				local starred = favourites[`{category}:{item.Id}`] == true
				local star = create("TextButton", {
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -4, 0, 4),
					Size = UDim2.fromOffset(30, 30),
					BackgroundColor3 = PANEL,
					BackgroundTransparency = 0.2,
					Font = FONT_HEAVY,
					Text = if starred then "★" else "☆",
					TextSize = 22,
					TextColor3 = if starred then YELLOW else WHITE,
					ZIndex = 3,
					Parent = button,
				}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
				star.Activated:Connect(function()
					Remotes.get("Favourite"):FireServer(category, item.Id)
				end)
			end
		end
	end
	if open == "Gunsmith" then
	gunsmithBox = create("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 51,
		Parent = lockerScroll,
	}, { create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) }) })
	rebuildGunsmith()
	end
	text({
		Size = UDim2.new(1, 0, 0, 58),
		TextScaled = false,
		TextSize = 15,
		TextWrapped = true,
		Text = "Drag your character (or use the arrows under it) to turn it round. Looks never change how you play. Your picks are saved and go with you into every match.",
		TextColor3 = GREY_TEXT,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 100,
		Parent = lockerScroll,
	})
	lockerSpacer = nil
	lockerLit = open
end

---------------------------------------------------------------------------
-- STORE page: items change every day; Rush Points and coin packs below them
---------------------------------------------------------------------------

local rotationLabel: any
local weeklyLabel: any
local shownRotation: any
local litJump: any
local lookPreviewOn: any
local stopTryOn: any
local rebuildStore: any
do
	local storePage = makePage("STORE")
	local storeScroll = scrollPage(storePage)
	-- Leave room at the top for the section buttons.
	storeScroll.Position = UDim2.fromOffset(0, 96)
	storeScroll.Size = UDim2.new(1, 0, 1, -96)
	-- The Feature of the Week has its own page, picked with the gold tab above the Store.
	local weeklyScroll = scrollPage(storePage)
	weeklyScroll.Position = UDim2.fromOffset(0, 8)
	weeklyScroll.Size = UDim2.new(1, 0, 1, -8)
	weeklyScroll.Visible = false
	weeklyScroll.BackgroundColor3 = Color3.fromRGB(30, 24, 12)
	create("UIStroke", { Color = Color3.fromRGB(226, 180, 78), Thickness = 2, Transparency = 0.2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = weeklyScroll })
	local storeMode = "Daily"
	-- (declared above) local rotationLabel: TextLabel
	weeklyLabel = nil
	shownRotation = -1
	local sectionAnchors: { [string]: GuiObject } = {}

	local SECTION_INFO = {
		Outfit = "Who you play as. Worn in the lobby and in matches.",
		Backpack = "Sits on your back in the lobby and in matches.",
		Breaker = "Paints your Breaker, the melee you always carry. Tap the colours to try one.",
		GunSkin = "Paints every gun you pick up in a match. Tap the colours to try one.",
		Emote = "Dance, cheer or show off in the lobby. Tap one to see it.",
		Helmet = "Paints any helmet you pick up in a match. Tap the colours to try one.",
		Chest = "Paints any chest plate you pick up in a match. Tap the colours to try one.",
		Glider = "What you fly down on at the start of a match. Tap one to see it.",
		GliderCamo = "Paints your glider.",
	}
	local STORE_ORDER = { "Outfit", "Backpack", "Emote", "Helmet", "Chest", "Glider", "GliderCamo", "Breaker", "GunSkin" }
	-- Where each section sits in the Store (Feature of the Week first, Lockpicks before Melee).
	local STORE_SLOT = { Weekly = -20, Outfit = 10, Backpack = 20, Emote = 30, Helmet = 40, Chest = 50, Glider = 60, GliderCamo = 70, Lockpick = 80, Breaker = 90, GunSkin = 100, Points = 110, Coins = 120 }

	-- Section buttons above the Store: tap one to jump to it.
	local jumpBar = create("Frame", {
		Position = UDim2.fromOffset(0, 8),
		Size = UDim2.new(1, 0, 0, 80),
		BackgroundTransparency = 1,
		Parent = storePage,
	}, {
		create("UIGridLayout", {
			CellSize = UDim2.new(1 / 6, -5, 0, 38),
			CellPadding = UDim2.fromOffset(6, 4),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local JUMPS = {
		{ "SKINS", "Outfit" },
		{ "BACKPACKS", "Backpack" },
		{ "EMOTES", "Emote" },
		{ "HELMETS", "Helmet" },
		{ "CHEST", "Chest" },
		{ "GLIDERS", "Glider" },
		{ "LOCKPICKS", "Lockpick" },
		{ "MELEE", "Breaker" },
		{ "GUNS", "GunSkin" },
		{ "GET RP", "Points" },
		{ "GET COINS", "Coins" },
	}
	local jumpButtons: { [string]: TextButton } = {}
	local highlightJump: () -> ()
	local forcedJump: string? = nil -- the button you tapped, until you scroll by hand
	local forcedAt = 0
	local function jumpColor(key: string): Color3
		return if key == "Points" then POINTS elseif key == "Coins" or key == "Weekly" then COIN else WHITE
	end
	for order, jump in JUMPS do
		local button = create("TextButton", {
			BackgroundColor3 = PANEL,
			BackgroundTransparency = 0.25,
			AutoButtonColor = false,
			Font = FONT_HEAVY,
			Text = jump[1],
			TextScaled = true,
			TextColor3 = jumpColor(jump[2]),
			LayoutOrder = order,
			Parent = jumpBar,
		}, {
			create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			create("UIStroke", { Color = WHITE, Transparency = 0.85, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
			create("UITextSizeConstraint", { MaxTextSize = 20 }),
			create("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }),
		})
		jumpButtons[jump[2]] = button
		button.Activated:Connect(function()
			local anchor = sectionAnchors[jump[2]]
			if anchor then
				local y = anchor.AbsolutePosition.Y - storeScroll.AbsolutePosition.Y + storeScroll.CanvasPosition.Y - 6
				local maxScroll = math.max(0, storeScroll.AbsoluteCanvasSize.Y - storeScroll.AbsoluteWindowSize.Y)
				y = math.clamp(y, 0, maxScroll)
				-- The tapped section stays lit even if it can't scroll to the top.
				forcedJump = jump[2]
				forcedAt = y
				storeScroll.CanvasPosition = Vector2.new(0, y)
				highlightJump()
			end
		end)
	end

	-- Lights up the button of the section you're looking at. Near the bottom the sections
	-- can't reach the top of the list, so the line that decides moves down the list as you
	-- reach the end; that way the last few sections each get their turn.
	litJump = ""
	local function setLit(current: string)
		if current == litJump then
			return
		end
		litJump = current
		for key, button in jumpButtons do
			local on = key == current
			button.BackgroundColor3 = if on then WHITE else PANEL
			button.BackgroundTransparency = if on then 0 else 0.25
			button.TextColor3 = if on then DARK_TEXT else jumpColor(key)
		end
	end
	highlightJump = function()
		if storeMode == "Weekly" then
			return
		end
		if forcedJump and math.abs(storeScroll.CanvasPosition.Y - forcedAt) <= 4 then
			setLit(forcedJump)
			return
		end
		forcedJump = nil
		local maxScroll = math.max(0, storeScroll.AbsoluteCanvasSize.Y - storeScroll.AbsoluteWindowSize.Y)
		local scrolled = storeScroll.CanvasPosition.Y
		-- Empty room at the end of the list lets every section scroll to the top, so each one
		-- gets its turn. Right at the bottom, the last one counts.
		local line = storeScroll.AbsolutePosition.Y + math.max(60, storeScroll.AbsoluteWindowSize.Y * 0.4)
		local current = JUMPS[1][2]
		for _, jump in JUMPS do
			local anchor = sectionAnchors[jump[2]]
			if anchor and anchor.Parent and anchor.AbsolutePosition.Y <= line then
				current = jump[2]
			end
		end
		if maxScroll > 0 and scrolled >= maxScroll - 2 then
			current = JUMPS[#JUMPS][2]
		end
		setLit(current)
	end
	storeScroll:GetPropertyChangedSignal("CanvasPosition"):Connect(highlightJump)
	focusSection = function(category: string)
		if currentPage == "LOCKER" then
			-- Inside a tile the scene already matches it; on the tile grid nothing changes.
			if lockerOpen then
				lockerSetLit(lockerOpen)
			end
		elseif currentPage == "STORE" then
			forcedJump = category
			forcedAt = storeScroll.CanvasPosition.Y
			setLit(category)
		end
	end
	storeScroll:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(highlightJump)

	-- Two tabs above the Store: the gold FEATURE OF THE WEEK page and the daily items.
	local storeModeBar = create("Frame", {
		Position = UDim2.fromOffset(0, -40),
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundTransparency = 1,
		Parent = storePage,
	}, {
		create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local modeButtons: { [string]: TextButton } = {}
	local function setStoreMode(mode: string)
		storeMode = mode
		weeklyScroll.Visible = mode == "Weekly"
		storeScroll.Visible = mode == "Daily"
		jumpBar.Visible = mode == "Daily"
		for key, button in modeButtons do
			local on = key == mode
			local gold = key == "Weekly"
			button.BackgroundColor3 = if on then (if gold then COIN else WHITE) else PANEL
			button.BackgroundTransparency = if on then 0 else 0.25
			button.TextColor3 = if on then DARK_TEXT elseif gold then COIN else WHITE
		end
		if mode == "Weekly" then
			weeklyScroll.CanvasPosition = Vector2.zero
			litJump = ""
			setLit("Weekly")
		else
			litJump = "Weekly"
			forcedJump = nil
			highlightJump()
		end
	end
	for order, mode in { { "★  FEATURE OF THE WEEK", "Weekly" }, { "DAILY STORE", "Daily" } } do
		local button = create("TextButton", {
			Size = UDim2.new(0.5, -4, 1, 0),
			BackgroundColor3 = PANEL,
			AutoButtonColor = false,
			Font = FONT_HEAVY,
			Text = mode[1],
			TextScaled = true,
			TextColor3 = WHITE,
			LayoutOrder = order,
			Parent = storeModeBar,
		}, {
			create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			create("UIStroke", { Color = if mode[2] == "Weekly" then COIN else WHITE, Transparency = if mode[2] == "Weekly" then 0.2 else 0.85, Thickness = if mode[2] == "Weekly" then 2 else 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
			create("UITextSizeConstraint", { MaxTextSize = 20 }),
			create("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }),
		})
		modeButtons[mode[2]] = button
		button.Activated:Connect(function()
			setStoreMode(mode[2])
		end)
	end
	task.defer(setStoreMode, "Daily")

	-- Trying on an outfit or backpack you don't own yet: the server dresses your character
	-- on your stage (only until you leave the Store). Camos are tried on your device.
	local previewRemote = Remotes.get("PreviewLook")
	lookPreviewOn = false
	local function tryOn(category: string, id: string)
		if category == "Emote" then
			if player.Character then
				Emotes.play(player.Character, id)
			end
		elseif category == "GunSkin" or category == "Breaker" or category == "Helmet" or category == "Chest" or category == "Glider" or category == "GliderCamo" then
			previewCamo = { Category = category :: string, Id = id }
		else
			previewRemote:FireServer(category, id)
			lookPreviewOn = true
		end
		showOff(category)
	end
	stopTryOn = function()
		previewCamo = nil
		if lookPreviewOn then
			lookPreviewOn = false
			previewRemote:FireServer(nil, nil)
		end
	end


	-- "Are you sure?" before spending coins or RP.
	local confirmShade = create("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
		ZIndex = 50,
		Parent = gui,
	})
	local confirmBox = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(420, 210),
		BackgroundColor3 = PANEL,
		ZIndex = 51,
		Parent = confirmShade,
	}, { corner(16), create("UIStroke", { Color = WHITE, Transparency = 0.8, Thickness = 1 }) })
	text({ Position = UDim2.fromOffset(20, 18), Size = UDim2.new(1, -40, 0, 34), Font = FONT_HEAVY, Text = "ARE YOU SURE?", ZIndex = 52, Parent = confirmBox })
	local confirmText = text({
		Position = UDim2.fromOffset(20, 60),
		Size = UDim2.new(1, -40, 0, 64),
		TextScaled = false,
		TextSize = 20,
		TextWrapped = true,
		RichText = true,
		Text = "",
		TextColor3 = Color3.fromRGB(210, 212, 220),
		ZIndex = 52,
		Parent = confirmBox,
	})
	local confirmAction: (() -> ())? = nil
	local function closeConfirm()
		confirmShade.Visible = false
		confirmAction = nil
	end
	local cancelButton = pillButton(confirmBox, {
		Position = UDim2.new(0, 20, 1, -64),
		Size = UDim2.new(0.5, -26, 0, 44),
		BackgroundColor3 = Color3.fromRGB(60, 62, 72),
		Text = "CANCEL",
		TextColor3 = WHITE,
		ZIndex = 52,
	})
	local yesButton = pillButton(confirmBox, {
		Position = UDim2.new(0.5, 6, 1, -64),
		Size = UDim2.new(0.5, -26, 0, 44),
		BackgroundColor3 = YELLOW,
		Text = "BUY",
		TextColor3 = DARK_TEXT,
		ZIndex = 52,
	})
	cancelButton.Activated:Connect(closeConfirm)
	confirmShade.Activated:Connect(closeConfirm)
	yesButton.Activated:Connect(function()
		local action = confirmAction
		closeConfirm()
		if action then
			action()
		end
	end)
	local function confirmBuy(what: string, price: string, priceColor: Color3, action: () -> ())
		confirmText.Text = `Buy <b>{what}</b> for <font color="#{priceColor:ToHex()}"><b>{price}</b></font>?`
		yesButton.BackgroundColor3 = priceColor
		confirmAction = action
		confirmShade.Visible = true
	end
	askToBuy = confirmBuy

	local function storeCard(parent: Instance, order: number, category: string, item: any, owned: { [string]: boolean })
		local isOwned = Cosmetics.owns(owned, category, item.Id)
		local rarityColor = Cosmetics.RarityColors[item.Rarity] or Color3.fromRGB(60, 62, 76)
		local cardFrame = create("Frame", {
			BackgroundColor3 = Color3.fromRGB(34, 36, 48),
			LayoutOrder = order,
			Parent = parent,
		}, { corner(12), create("UIStroke", { Color = rarityColor, Transparency = 0.25, Thickness = 2 }) })
		swatchRow(cardFrame, Cosmetics.swatch(category, item), 50)
		-- Tapping anywhere on the card (above the buttons) tries the item on.
		local tapArea = create("TextButton", {
			Size = UDim2.new(1, 0, 1, -48),
			BackgroundTransparency = 1,
			Text = "",
			Parent = cardFrame,
		})
		tapArea.Activated:Connect(function()
			tryOn(category, item.Id)
		end)
		text({ Position = UDim2.fromOffset(10, 66), Size = UDim2.new(1, -20, 0, 30), Font = FONT_HEAVY, Text = item.Name, TextXAlignment = Enum.TextXAlignment.Left, Parent = cardFrame })
		text({
			Position = UDim2.fromOffset(10, 98),
			Size = UDim2.new(1, -20, 0, 20),
			TextScaled = false,
			TextSize = 17,
			Font = FONT_HEAVY,
			Text = if isOwned then `OWNED · {string.upper(item.Rarity or "")}` else string.upper(item.Rarity or Cosmetics.CategoryNames[category]),
			TextColor3 = if isOwned then GREY_TEXT else rarityColor,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = cardFrame,
		})

		if not isOwned then
			-- Tapping the card already previews it, so only the price button(s) here. Items priced
			-- in both coins and RP (Legendary) get one button for each.
			type Price = { Label: string, Color: Color3, WithPoints: boolean }
			local prices: { Price } = {}
			if item.Price then
				table.insert(prices, { Label = `{item.Price} coins`, Color = COIN, WithPoints = false })
			end
			if item.PricePoints then
				table.insert(prices, { Label = `{item.PricePoints} RP`, Color = POINTS, WithPoints = true })
			end
			for index, price in prices do
				local label, color, withPoints = price.Label, price.Color, price.WithPoints
				local width = 1 / #prices
				local buy = pillButton(cardFrame, {
					Position = UDim2.new(width * (index - 1), 8 - (index - 1) * 3, 1, -44),
					Size = UDim2.new(width, if #prices > 1 then -11 else -16, 0, 34),
					BackgroundColor3 = color,
					Text = label,
					TextColor3 = DARK_TEXT,
				})
				buy.Activated:Connect(function()
					confirmBuy(item.Name, label, color, function()
						stopTryOn()
						Remotes.get("Buy"):FireServer(category, item.Id, withPoints)
						showOff(category)
					end)
				end)
			end
			return
		end

		-- Owned items get EQUIP / UNEQUIP.
		local isOn = player:GetAttribute(`Equipped{category}`) == item.Id
		local equip = pillButton(cardFrame, {
			Position = UDim2.new(0, 8, 1, -44),
			Size = UDim2.new(1, -16, 0, 34),
			BackgroundColor3 = if isOn then Color3.fromRGB(60, 62, 70) else WHITE,
			Text = if isOn then "UNEQUIP" else "EQUIP",
			TextColor3 = if isOn then WHITE else DARK_TEXT,
		})
		equip.Activated:Connect(function()
			stopTryOn()
			-- Unequip puts the slot back to its free default.
			equipRemote:FireServer(category, if isOn then Cosmetics.Defaults[category] else item.Id)
			showOff(category)
		end)
	end

	local function smallNote(parent: Instance, message: string, order: number)
		text({
			Size = UDim2.new(1, 0, 0, 20),
			TextScaled = false,
			TextSize = 16,
			TextWrapped = true,
			AutomaticSize = Enum.AutomaticSize.Y,
			Text = message,
			TextColor3 = GREY_TEXT,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			LayoutOrder = order,
			Parent = parent,
		})
	end

	local function robuxLikeButton(parent: Instance, order: number, title: string, price: string, color: Color3, onBuy: () -> ())
		local button = create("TextButton", {
			BackgroundColor3 = Color3.fromRGB(34, 36, 48),
			Text = "",
			LayoutOrder = order,
			Parent = parent,
		}, { corner(12), create("UIStroke", { Color = color, Transparency = 0.5, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }) })
		text({ Position = UDim2.fromOffset(8, 10), Size = UDim2.new(1, -16, 0, 30), Font = FONT_HEAVY, Text = title, Parent = button })
		text({ Position = UDim2.fromOffset(8, 46), Size = UDim2.new(1, -16, 0, 26), Text = price, TextColor3 = color, Parent = button })
		button.Activated:Connect(onBuy)
	end

	local function robuxPack(parent: Instance, order: number, amount: string, robux: number, color: Color3, onBuy: () -> ())
		local button = create("TextButton", {
			BackgroundColor3 = Color3.fromRGB(34, 36, 48),
			Text = "",
			LayoutOrder = order,
			Parent = parent,
		}, { corner(12), create("UIStroke", { Color = color, Transparency = 0.5, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }) })
		text({ Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, 26), Font = FONT_HEAVY, Text = amount, TextColor3 = color, Parent = button })
		text({ Position = UDim2.fromOffset(8, 40), Size = UDim2.new(1, -16, 0, 22), Text = `R$ {robux}`, Parent = button })
		button.Activated:Connect(onBuy)
	end

	local storeSpacer: Frame? = nil
	storeScroll:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(function()
		if storeSpacer then
			storeSpacer.Size = UDim2.new(1, 0, 0, math.max(0, storeScroll.AbsoluteWindowSize.Y - 140))
		end
	end)

	rebuildStore = function()
		for _, scroll in { storeScroll, weeklyScroll } do
			for _, child in scroll:GetChildren() do
				if not child:IsA("UIComponent") and not child:IsA("UIListLayout") then
					child:Destroy()
				end
			end
		end
		table.clear(sectionAnchors)
		local owned = ownedSet()
		shownRotation = Cosmetics.shopRotation(workspace:GetServerTimeNow())

		heading(storeScroll, "TODAY'S STORE", 1)
		rotationLabel = text({
			Size = UDim2.new(1, 0, 0, 18),
			TextScaled = false,
			TextSize = 14,
			Text = "",
			TextColor3 = GREY_TEXT,
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = 2,
			Parent = storeScroll,
		})

		-- Feature of the Week: a matching set, sold only this week. Buy pieces one by one, or the
		-- whole set for less.
		local set = Cosmetics.weeklySet(workspace:GetServerTimeNow())
		weeklyLabel = nil
		if set then
			-- A gold banner, the set's name in big letters, the countdown, then the pieces.
			local banner = create("Frame", {
				Size = UDim2.new(1, 0, 0, 132),
				BackgroundColor3 = COIN,
				LayoutOrder = 1,
				Parent = weeklyScroll,
			}, {
				corner(14),
				create("UIGradient", {
					Color = ColorSequence.new(Color3.fromRGB(255, 214, 120), Color3.fromRGB(150, 96, 30)),
					Rotation = 20,
				}),
			})
			text({ Position = UDim2.fromOffset(18, 12), Size = UDim2.new(1, -36, 0, 22), Font = FONT_HEAVY, Text = "★  FEATURE OF THE WEEK", TextColor3 = DARK_TEXT, TextXAlignment = Enum.TextXAlignment.Left, Parent = banner })
			text({ Position = UDim2.fromOffset(18, 36), Size = UDim2.new(1, -36, 0, 54), Font = FONT_HEAVY, Text = `{string.upper(set.Name)} SET`, TextColor3 = WHITE, TextStrokeTransparency = 0.6, TextXAlignment = Enum.TextXAlignment.Left, Parent = banner })
			weeklyLabel = text({ Position = UDim2.fromOffset(18, 96), Size = UDim2.new(1, -36, 0, 22), Font = FONT_HEAVY, Text = "", TextColor3 = DARK_TEXT, TextXAlignment = Enum.TextXAlignment.Left, Parent = banner })
			smallNote(weeklyScroll, `{set.Blurb} A matching outfit, helmet camo, chest plate camo, gun camo and emote. Only here this week. Tap a piece to try it on.`, 2)
			local cards = grid(weeklyScroll, 3, Vector2.new(165, 172))
			for index, piece in Cosmetics.setItems(set) do
				storeCard(cards, index, piece.Category, piece.Item, owned)
			end
			local setPrice = Cosmetics.setPrice(set, owned)
			if setPrice then
				heading(weeklyScroll, "BUY THE WHOLE SET (SAVE 20%)", 4).TextColor3 = COIN
				local row = create("Frame", {
					Size = UDim2.new(1, 0, 0, 52),
					BackgroundTransparency = 1,
					LayoutOrder = 5,
					Parent = weeklyScroll,
				}, { create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10) }) })
				local coinButton = pillButton(row, {
					Size = UDim2.new(0.5, -5, 1, 0),
					BackgroundColor3 = COIN,
					Text = `{setPrice} coins`,
					TextColor3 = DARK_TEXT,
					LayoutOrder = 1,
				})
				coinButton.Activated:Connect(function()
					confirmBuy(`the {set.Name} set`, `{setPrice} coins`, COIN, function()
						stopTryOn()
						Remotes.get("BuySet"):FireServer(set.Id, false)
					end)
				end)
				local robuxButton = pillButton(row, {
					Size = UDim2.new(0.5, -5, 1, 0),
					BackgroundColor3 = Color3.fromRGB(96, 200, 120),
					Text = `R$ {Config.Economy.WeeklySetPack.Robux}`,
					TextColor3 = DARK_TEXT,
					LayoutOrder = 2,
				})
				robuxButton.Activated:Connect(function()
					stopTryOn()
					Remotes.get("BuySet"):FireServer(set.Id, true)
				end)
			else
				pillButton(weeklyScroll, {
					Size = UDim2.new(1, 0, 0, 46),
					BackgroundColor3 = Color3.fromRGB(60, 62, 72),
					Text = "YOU OWN THE WHOLE SET",
					TextColor3 = GREY_TEXT,
					LayoutOrder = 5,
				})
			end
		else
			smallNote(weeklyScroll, "No set this week. Check back on Monday.", 1)
		end

		-- One section per slot, with today's items for it.
		local byCategory: { [string]: { any } } = {}
		for _, entry in Cosmetics.shopItems(shownRotation) do
			local item = Cosmetics.find(entry.Category, entry.Id)
			if item then
				byCategory[entry.Category] = byCategory[entry.Category] or {}
				table.insert(byCategory[entry.Category], item)
			end
		end
		local order = 10
		for _, category in STORE_ORDER do
			order = STORE_SLOT[category]
			sectionAnchors[category] = heading(storeScroll, Cosmetics.StoreSectionNames[category], order)
			smallNote(storeScroll, SECTION_INFO[category], order + 1)
			local cards = grid(storeScroll, order + 2, Vector2.new(165, 172))
			local todays: { any } = byCategory[category] or {}
			-- Rarest last, so the section builds up to the best item.
			table.sort(todays, function(a, b)
				return Cosmetics.rarityRank(a) < Cosmetics.rarityRank(b)
			end)
			for index, item in todays do
				storeCard(cards, index, category, item, owned)
			end
			order += 10
		end

		-- Lockpicks: not a look. They open locked houses (better loot) in matches.
		local deal = Config.Economy.Lockpick
		local have = (player:GetAttribute("SavedLockpicks") :: number?) or 0
		order = STORE_SLOT.Lockpick
		sectionAnchors.Lockpick = heading(storeScroll, "LOCKPICKS", order)
		smallNote(storeScroll, `Open a locked house (better loot) in a match. Saved until you use one. Up to {deal.MaxOwned}, and 3 per match.`, order + 1)
		local haveCard = create("Frame", {
			Size = UDim2.new(1, 0, 0, 64),
			BackgroundColor3 = Color3.fromRGB(34, 36, 48),
			LayoutOrder = order + 2,
			Parent = storeScroll,
		}, { corner(12), create("UIStroke", { Color = Color3.fromRGB(60, 62, 76), Thickness = 1 }) })
		text({ Position = UDim2.fromOffset(16, 10), Size = UDim2.new(0.5, -16, 0, 44), Text = "YOU HAVE", TextColor3 = GREY_TEXT, TextXAlignment = Enum.TextXAlignment.Left, Parent = haveCard })
		text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 8), Size = UDim2.new(0.5, -16, 0, 48), Font = FONT_HEAVY, Text = `{have} / {deal.MaxOwned}`, TextXAlignment = Enum.TextXAlignment.Right, Parent = haveCard })
		local lockpickRow = grid(storeScroll, order + 3, Vector2.new(165, 100))
		robuxLikeButton(lockpickRow, 1, "1 LOCKPICK", `{deal.Coins} coins`, COIN, function()
			confirmBuy("1 lockpick", `{deal.Coins} coins`, COIN, function()
				Remotes.get("BuyLockpick"):FireServer(false)
			end)
		end)
		robuxLikeButton(lockpickRow, 2, "1 LOCKPICK", `{deal.Points} RP`, POINTS, function()
			confirmBuy("1 lockpick", `{deal.Points} RP`, POINTS, function()
				Remotes.get("BuyLockpick"):FireServer(true)
			end)
		end)
		order += 10

		order = STORE_SLOT.Points
		sectionAnchors.Points = heading(storeScroll, "GET RUSH POINTS", order)
		smallNote(storeScroll, "Bought with Robux. Spend them on PREMIUM items.", order + 1)
		local packs = grid(storeScroll, order + 2, Vector2.new(108, 70))
		for index, pack in Config.Economy.PointPacks do
			robuxPack(packs, index, `{pack.Points} RP`, pack.Robux, POINTS, function()
				Remotes.get("BuyPoints"):FireServer(index)
			end)
		end
		order += 10

		order = STORE_SLOT.Coins
		sectionAnchors.Coins = heading(storeScroll, "GET COINS", order)
		smallNote(storeScroll, "Earned in every match (more for eliminations and wins), or bought with Robux.", order + 1)
		local coinPacks = grid(storeScroll, order + 2, Vector2.new(108, 70))
		for index, pack in Config.Economy.CoinPacks do
			robuxPack(coinPacks, index, `{pack.Coins} coins`, pack.Robux, COIN, function()
				Remotes.get("BuyCoins"):FireServer(index)
			end)
		end
		-- Room at the end so the last sections can scroll up to the top too.
		storeSpacer = create("Frame", {
			Name = "Spacer",
			Size = UDim2.new(1, 0, 0, math.max(0, storeScroll.AbsoluteWindowSize.Y - 140)),
			BackgroundTransparency = 1,
			LayoutOrder = 9999,
			Parent = storeScroll,
		})
		litJump = if storeMode == "Weekly" then "Weekly" else ""
		task.defer(highlightJump)
	end

	-- Your level, coins and Rush Points, at the right end of the top row (big, easy to read).
end
local refreshWallet: any
do
	local levelBadge = create("Frame", {
		Size = UDim2.fromOffset(150, 40),
		BackgroundColor3 = BLUE_DEEP,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		LayoutOrder = 1,
		Parent = rightBar,
	}, { create("UIStroke", { Color = BLUE_LIGHT, Transparency = 0.5, Thickness = 1 }) })
	local levelText = italic({
		Position = UDim2.fromOffset(10, 3),
		Size = UDim2.new(1, -20, 0, 22),
		TextSize = 18,
		RichText = true,
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = levelBadge,
	})
	local levelBarBack = create("Frame", {
		Position = UDim2.fromOffset(10, 29),
		Size = UDim2.new(1, -20, 0, 5),
		BackgroundColor3 = Color3.fromRGB(30, 50, 100),
		BorderSizePixel = 0,
		Parent = levelBadge,
	})
	local levelBarFill = create("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = TAG_YELLOW, BorderSizePixel = 0, Parent = levelBarBack })
	local function refreshLevel()
		local level, into, needed = Progression.fromXP((player:GetAttribute("XP") :: number?) or 0)
		levelText.Text = `LEVEL {level}  <font size="13" color="#9DB4E0">{into}/{needed}</font>`
		levelBarFill.Size = UDim2.fromScale(math.clamp(into / needed, 0, 1), 1)
	end
	player:GetAttributeChangedSignal("XP"):Connect(refreshLevel)
	refreshLevel()

	local function currencyChip(order: number, width: number, iconText: string, iconColor: Color3): TextLabel
		local chip = create("Frame", {
			Size = UDim2.fromOffset(width, 40),
			BackgroundColor3 = BLUE_DEEP,
			BackgroundTransparency = 0.1,
			BorderSizePixel = 0,
			LayoutOrder = order,
			Parent = rightBar,
		}, { create("UIStroke", { Color = BLUE_LIGHT, Transparency = 0.5, Thickness = 1 }) })
		local icon = create("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 7, 0.5, 0),
			Size = UDim2.fromOffset(28, 28),
			BackgroundColor3 = iconColor,
			BorderSizePixel = 0,
			Parent = chip,
		}, {
			create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			create("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.4, Thickness = 2 }),
		})
		-- A minted look: a light-to-deep gold face, an inner rim, and a shine that sweeps across
		-- every few seconds.
		create("UIGradient", {
			Rotation = 60,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, iconColor:Lerp(Color3.new(1, 1, 1), 0.55)),
				ColorSequenceKeypoint.new(0.45, iconColor),
				ColorSequenceKeypoint.new(1, iconColor:Lerp(Color3.new(0, 0, 0), 0.35)),
			}),
			Parent = icon,
		})
		create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -7, 1, -7),
			BackgroundTransparency = 1,
			Parent = icon,
		}, {
			create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			create("UIStroke", { Color = iconColor:Lerp(Color3.new(0, 0, 0), 0.4), Transparency = 0.2, Thickness = 1.5 }),
		})
		local shine = create("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			ZIndex = 3,
			Parent = icon,
		}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		local shineGradient = create("UIGradient", {
			Rotation = 35,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.42, 1),
				NumberSequenceKeypoint.new(0.5, 0.15),
				NumberSequenceKeypoint.new(0.58, 1),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Offset = Vector2.new(-1, 0),
			Parent = shine,
		}) :: UIGradient
		task.spawn(function()
			while shine.Parent do
				shineGradient.Offset = Vector2.new(-1, 0)
				TweenService:Create(shineGradient, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { Offset = Vector2.new(1, 0) }):Play()
				task.wait(3.5 + order * 0.4)
			end
		end)
		italic({ Size = UDim2.fromScale(1, 1), Text = iconText, TextSize = if #iconText > 1 then 12 else 16, TextColor3 = DARK_TEXT, ZIndex = 4, Parent = icon })
		return italic({ Position = UDim2.fromOffset(42, 0), Size = UDim2.new(1, -50, 1, 0), Text = "0", TextSize = 25, TextXAlignment = Enum.TextXAlignment.Left, Parent = chip })
	end
	local coinsText = currencyChip(2, 156, "C", COIN)
	local pointsText = currencyChip(3, 132, "RP", POINTS)
	refreshWallet = function()
		local coins = (player:GetAttribute("Coins") :: number?) or 0
		local points = (player:GetAttribute("Points") :: number?) or 0
		coinsText.Text = withCommas(coins)
		pointsText.Text = withCommas(points)
	end

end
player:GetAttributeChangedSignal("Coins"):Connect(refreshWallet)
player:GetAttributeChangedSignal("Points"):Connect(refreshWallet)
player:GetAttributeChangedSignal("FavouriteItems"):Connect(function()
	rebuildLocker()
end)
player:GetAttributeChangedSignal("SavedLockpicks"):Connect(function()
	rebuildStore()
end)
player:GetAttributeChangedSignal("OwnedItems"):Connect(function()
	rebuildLocker()
	rebuildStore()
end)
for _, category in Cosmetics.Categories do
	player:GetAttributeChangedSignal(`Equipped{category}`):Connect(function()
		rebuildLocker()
		rebuildStore()
	end)
end
refreshWallet()
rebuildLocker()
rebuildStore()
placeTopBar() -- again, now the level and wallet are in the bar

---------------------------------------------------------------------------
-- Messages from the server
---------------------------------------------------------------------------

-- Just under the top bar, clear of the Locker turning arrows at the bottom.
local toast = text({
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 14),
	Size = UDim2.new(0.5, 0, 0, 30),
	Text = "",
	TextColor3 = Color3.fromRGB(255, 230, 150),
	TextStrokeTransparency = 0.3,
	TextTransparency = 1,
	Parent = gui,
})
local toastToken = 0
Remotes.get("Toast").OnClientEvent:Connect(function(message: string)
	toastToken += 1
	local token = toastToken
	toast.Text = message
	toast.TextTransparency = 0
	toast.TextStrokeTransparency = 0.3
	task.delay(5, function()
		if token == toastToken then
			TweenService:Create(toast, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end)

---------------------------------------------------------------------------
-- Camera and queue panel, every frame
---------------------------------------------------------------------------

local FIELD_OF_VIEW = 50
local PODIUM_SPAN = 27 -- studs from the outside of the left podium to the right one, plus a little room
local MENU_WIDTH = 440 -- the menu column on the right, with padding
local OWN_PODIUM = Vector3.new(3.25, 0, 0) -- your podium on the stage (LobbyStage PODIUMS[2])

-- Bottom-of-screen warning while you're queued but browsing the Locker or Store.
local WARN_SECONDS = 15
local queueBanner = create("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -70),
	Size = UDim2.fromOffset(420, 46),
	BackgroundColor3 = PANEL,
	BackgroundTransparency = 0.15,
	Visible = false,
	Parent = gui,
}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
local bannerStroke = create("UIStroke", { Color = YELLOW, Thickness = 2, Transparency = 0.6, Parent = queueBanner })
local bannerText = text({
	Position = UDim2.fromOffset(20, 10),
	Size = UDim2.new(1, -40, 1, -20),
	Font = FONT_HEAVY,
	Text = "",
	Parent = queueBanner,
})

local startsIn = -1
local startsInSetAt = os.clock()
player:GetAttributeChangedSignal("QueueStartsIn"):Connect(function()
	startsIn = (player:GetAttribute("QueueStartsIn") :: number?) or -1
	startsInSetAt = os.clock()
end)

-- Locker: arrows under your character turn it, and so does dragging it.
local turnBar = create("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Size = UDim2.fromOffset(250, 40),
	BackgroundColor3 = PANEL,
	BackgroundTransparency = 0.25,
	Visible = false,
	Parent = gui,
}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }), create("UIStroke", { Color = WHITE, Transparency = 0.85, Thickness = 1 }) })
text({
	Position = UDim2.fromOffset(48, 0),
	Size = UDim2.new(1, -96, 1, 0),
	TextScaled = false,
	TextSize = 15,
	Text = "DRAG TO TURN",
	TextColor3 = GREY_TEXT,
	Parent = turnBar,
})
for _, side in { -1, 1 } do
	local arrow = create("TextButton", {
		AnchorPoint = Vector2.new(if side < 0 then 0 else 1, 0.5),
		Position = UDim2.new(if side < 0 then 0 else 1, side * -4, 0.5, 0),
		Size = UDim2.fromOffset(32, 32),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.85,
		Font = FONT_HEAVY,
		Text = if side < 0 then "<" else ">",
		TextSize = 20,
		TextColor3 = WHITE,
		Parent = turnBar,
	}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	arrow.Activated:Connect(function()
		targetYaw += side * math.pi / 4
	end)
end

local dragging: InputObject? = nil
local lastDragX = 0
local function menuWidth(): number
	return MENU_WIDTH * uiScale.Scale
end
-- Where the menu column is on this page: "right" (Store, and the Locker's bench tiles), "left"
-- (the Locker's loadout, with your character on the right) or "none" (Home, Settings).
local function lockerOnBench(): boolean
	return lockerLit == "GunSkin" or lockerLit == "Gunsmith"
end
local function menuLayout(): (string, number)
	if currentPage == "STORE" or (currentPage == "LOCKER" and lockerOnBench()) then
		return "right", menuWidth()
	elseif currentPage == "LOCKER" then
		return "left", (LOCKER_WIDTH + 56) * uiScale.Scale
	end
	return "none", 0
end
-- The part of the screen (0-1 across) left free for your character.
local function freeSpan(): (number, number)
	local viewport = workspace.CurrentCamera.ViewportSize
	local side, width = menuLayout()
	if side == "right" then
		return 0.03, math.clamp((viewport.X - width) / math.max(viewport.X, 1), 0.4, 0.9)
	elseif side == "left" then
		return math.clamp(width / math.max(viewport.X, 1), 0.1, 0.62), 0.97
	end
	return 0.03, 0.97
end
local function overCharacterArea(position: Vector3): boolean
	local viewport = workspace.CurrentCamera.ViewportSize
	local left, right = freeSpan()
	return position.X > left * viewport.X and position.X < right * viewport.X
end
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed or (currentPage ~= "LOCKER" and currentPage ~= "STORE") then
		return
	end
	local isPointer = input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	if isPointer and overCharacterArea(input.Position) then
		dragging = input
		lastDragX = input.Position.X
	end
end)
UserInputService.InputChanged:Connect(function(input: InputObject)
	if not dragging then
		return
	end
	local moved = input.UserInputType == Enum.UserInputType.MouseMovement
		or (input.UserInputType == Enum.UserInputType.Touch and input == dragging)
	if moved then
		local dx = input.Position.X - lastDragX
		lastDragX = input.Position.X
		targetYaw += dx * 0.012
		yaw = targetYaw -- follow the finger straight away
	end
end)
UserInputService.InputEnded:Connect(function(input: InputObject)
	if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1) then
		dragging = nil
	end
end)

-- The Breaker (or a gun, after you look at gun camos) in your hand while you're in the
-- Locker or Store, so you can see your pick.
local heldModel: Model? = nil
local heldKey: string? = nil
local function updateHeldItem()
	local character = player.Character
	local inMenu = currentPage == "LOCKER" or currentPage == "STORE"
	if not inMenu then
		heldSlot = "Breaker"
	end
	if currentPage ~= "STORE" and (previewCamo or lookPreviewOn) then
		stopTryOn()
	end
	local wanted: string? = nil
	-- Put the Breaker (or gun) away while an emote plays, unless the emote uses it.
	local emoting = character ~= nil and Emotes.isPlaying(character) and not Emotes.usesBreaker(character)
	-- Hands are on the glider's bar while a glider is shown.
	local gliding = character ~= nil and character:FindFirstChild("RushGlider") ~= nil
	if inMenu and character and not emoting and not gliding then
		local id = (player:GetAttribute(`Equipped{heldSlot}`) :: string?) or Cosmetics.Defaults[heldSlot]
		if previewCamo and previewCamo.Category == heldSlot then
			id = previewCamo.Id
		end
		wanted = `{heldSlot}:{id}`
	end
	local stillThere = heldModel and heldModel.Parent == character and heldModel:FindFirstChildWhichIsA("BasePart") ~= nil
	if wanted == heldKey and (stillThere or not wanted) then
		return
	end
	if heldModel then
		heldModel:Destroy()
		heldModel = nil
	end
	heldKey = nil
	if wanted and character then
		local id = string.sub(wanted, #heldSlot + 2)
		heldModel = if heldSlot == "GunSkin" then Cosmetics.holdGun(character, id) else Cosmetics.holdBreaker(character, id)
		heldKey = if heldModel then wanted else nil
	end
end


-- Armour and gliders in the Locker and Store (on your device only): looking at helmet or chest
-- plate camos puts both pieces on your character; looking at gliders holds one over your head.
local wornKey = ""
local wornGear: Instance? = nil
local gliderModel: Model? = nil
local function lookId(category: string): string
	if previewCamo and previewCamo.Category == category then
		return previewCamo.Id
	end
	return (player:GetAttribute(`Equipped{category}`) :: string?) or Cosmetics.Defaults[category]
end
local function wornMode(): string
	local lit = if currentPage == "LOCKER" then lockerLit elseif currentPage == "STORE" then litJump else ""
	local tried = previewCamo and previewCamo.Category or ""
	if currentPage == "STORE" and lit == "Weekly" and (tried == "Helmet" or tried == "Chest") then
		return "Armor"
	end
	if lit == "Helmet" or lit == "Chest" then
		return "Armor"
	elseif lit == "Glider" then
		return "Glider"
	end
	return ""
end
local function updateWorn()
	local character = player.Character
	if not character then
		return
	end
	local mode = wornMode()
	local key = mode
	if mode == "Armor" then
		key = `Armor:{lookId("Helmet")}:{lookId("Chest")}`
	elseif mode == "Glider" then
		key = `Glider:{lookId("Glider")}:{lookId("GliderCamo")}`
	end
	local gear = character:FindFirstChild("RushGear")
	local stillThere = (mode == "Armor" and character:FindFirstChild("RushHelmet") ~= nil and gear == wornGear)
		or (mode == "Glider" and gliderModel ~= nil and gliderModel.Parent == character)
		or mode == ""
	if key == wornKey and stillThere then
		return
	end
	wornKey = key
	wornGear = gear
	Cosmetics.removeHelmet(character)
	Cosmetics.removeChestPlate(character)
	if gliderModel then
		gliderModel:Destroy()
		gliderModel = nil
	end
	if mode == "Armor" then
		Cosmetics.wearHelmet(character, lookId("Helmet"))
		Cosmetics.wearChestPlate(character, lookId("Chest"))
	elseif mode == "Glider" then
		local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
		if torso and torso:IsA("BasePart") then
			local model = Cosmetics.buildGlider(lookId("Glider"), lookId("GliderCamo"))
			-- Hands up on the bar (the glide pose raises the arms; see GLIDE_POSE).
			model:PivotTo(torso.CFrame * CFrame.new(0, 1.9, 0))
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = torso
			weld.Part1 = model.PrimaryPart :: BasePart
			weld.Parent = model.PrimaryPart
			model.Parent = character
			gliderModel = model
		end
	end
end

---------------------------------------------------------------------------
-- EMOTE button (bottom left, or press G): pick one of your emotes to play.
---------------------------------------------------------------------------

local emoteButton = create("TextButton", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 20, 1, -20),
	Size = UDim2.fromOffset(130, 44),
	BackgroundColor3 = BLUE_DEEP,
	BackgroundTransparency = 0.1,
	AutoButtonColor = true,
	FontFace = ITALIC,
	Text = "EMOTE (G)",
	TextScaled = true,
	TextColor3 = WHITE,
	Parent = gui,
}, {
	create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
	create("UIStroke", { Color = WHITE, Transparency = 0.8, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	create("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }),
})
local emoteMenu = create("Frame", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 20, 1, -72),
	Size = UDim2.fromOffset(300, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = PANEL,
	BackgroundTransparency = 0.1,
	Visible = false,
	Parent = gui,
}, {
	corner(14),
	create("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10) }),
	create("UIGridLayout", { CellSize = UDim2.new(0.5, -5, 0, 40), CellPadding = UDim2.fromOffset(10, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
})
-- The emote menu shows your six emote slots (set in the Locker). Press 1-6 while it's open.
local function playSlot(i: number)
	local id = emoteSlots()[i]
	if id ~= "" and player.Character then
		emoteMenu.Visible = false
		Emotes.play(player.Character, id)
	end
end
local function rebuildEmoteMenu()
	for _, child in emoteMenu:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	local slots = emoteSlots()
	for i = 1, EMOTE_SLOTS do
		local emote = if slots[i] ~= "" then Cosmetics.find("Emote", slots[i]) else nil
		local color = if emote then (Cosmetics.RarityColors[emote.Rarity] or Color3.fromRGB(150, 180, 230)) else Color3.fromRGB(70, 90, 130)
		local button = create("TextButton", {
			BackgroundColor3 = BLUE_DARK,
			AutoButtonColor = true,
			BorderSizePixel = 0,
			FontFace = ITALIC,
			Text = `{i}   {if emote then string.upper(emote.Name) else "EMPTY"}`,
			TextSize = 17,
			TextColor3 = if emote then WHITE else Color3.fromRGB(150, 170, 210),
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = i,
			Parent = emoteMenu,
		}, {
			create("UIStroke", { Color = color, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
			create("UIPadding", { PaddingLeft = UDim.new(0, 12) }),
		})
		button.Activated:Connect(function()
			playSlot(i)
		end)
	end
end
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed or not emoteMenu.Visible then
		return
	end
	local numbers = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five, Enum.KeyCode.Six }
	for i, code in numbers do
		if input.KeyCode == code then
			playSlot(i)
		end
	end
end)
local function toggleEmoteMenu()
	if not emoteMenu.Visible then
		rebuildEmoteMenu()
	end
	emoteMenu.Visible = not emoteMenu.Visible
end
emoteButton.Activated:Connect(toggleEmoteMenu)
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if not processed and input.KeyCode == Enum.KeyCode.G then
		toggleEmoteMenu()
	end
end)

local lockerBlend = 0 -- 0 = the whole stage, 1 = close up on you (Locker)
local homeRoot: BasePart? = nil
local homeOffset = Vector3.zero
-- Gun camos and the Gunsmith show the gun on a workbench instead of your character.
-- Switching there and back fades through black.
local benchShown = false
-- The Locker and Store have their own room (LockerRoom): just you on one podium.
local roomName: string? = nil -- "Locker" or "Store" while that room shows
-- Showing off the melee: your character lifts the Breaker and the camera moves in on it.
local meleeBlend = 0
local gliderBlend = 0
-- Both hands forward, holding the Breaker level across the chest.
local MELEE_POSE = {
	-- Upper arms forward, forearms nearly level, and the wrists bent so the hands wrap the bar.
	RightShoulder = Vector3.new(52, 0, -10),
	LeftShoulder = Vector3.new(52, 0, 10),
	RightElbow = Vector3.new(30, 0, 0),
	LeftElbow = Vector3.new(30, 0, 0),
	RightWrist = Vector3.new(-35, 0, 0),
	LeftWrist = Vector3.new(-35, 0, 0),
	Neck = Vector3.new(-9, 0, 0),
}
-- Hanging from a glider's bar: the pose lives in Shared.Emotes (Emotes.glidePose), shared
-- with the match so both look the same.
local GLIDE_LIFT = 1.6 -- how high your character floats while showing a glider
local wasShowingMelee = false
-- While showing off, the Breaker leaves the hand's weld and is held up level in front of
-- the chest (blended smoothly), so its whole length faces the camera.
local meleeRest: { [BasePart]: CFrame } = {}
local function placeMelee(character: Model, blend: number)
	local model = character:FindFirstChild("LockerBreaker")
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not (model and hand and hand:IsA("BasePart") and root and root:IsA("BasePart")) then
		table.clear(meleeRest)
		return
	end
	local parts = {}
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") then
			table.insert(parts, child)
			if not meleeRest[child] then
				meleeRest[child] = hand.CFrame:ToObjectSpace(child.CFrame)
			end
		end
	end
	local first = parts[1]
	if not first then
		return
	end
	if blend <= 0.01 then
		-- Back in the hand: put every part where its weld expects it, then weld again.
		for _, child in parts do
			if child.Anchored then
				child.CFrame = hand.CFrame * meleeRest[child]
				child.Anchored = false
				local weld = child:FindFirstChildOfClass("WeldConstraint")
				if weld then
					weld.Enabled = true
				end
			end
		end
		return
	end
	-- Held in both hands: the grip in the right hand, the bar running through the left hand,
	-- the head out past it. (Falls back to a spot in front of the chest if a hand is missing.)
	local leftHand = character:FindFirstChild("LeftHand") or character:FindFirstChild("Left Arm")
	local display: CFrame
	if leftHand and leftHand:IsA("BasePart") then
		-- Through the middle of each fist (R6 arms: their lower end).
		local function fist(part: BasePart): Vector3
			if part.Name == "RightHand" or part.Name == "LeftHand" then
				-- A little below the middle of the hand, where the fingers close.
				return part.Position - part.CFrame.UpVector * part.Size.Y * 0.15
			end
			return (part.CFrame * CFrame.new(0, -part.Size.Y * 0.4, 0)).Position
		end
		local rightAt = fist(hand)
		local leftAt = fist(leftHand)
		local along = leftAt - rightAt
		if along.Magnitude < 0.2 then
			along = -root.CFrame.RightVector
		end
		-- The bar's own -Z is its head end; its grip wrap sits 0.6 toward +Z from its middle.
		local middle = rightAt + along.Unit * 0.6
		display = CFrame.lookAt(middle, middle + along.Unit, root.CFrame.UpVector)
	else
		display = root.CFrame * CFrame.new(0, 0.85, -1.5) * CFrame.Angles(0, math.rad(90), 0)
	end
	local fromHand = hand.CFrame * meleeRest[first]
	local middle = fromHand:Lerp(display, blend)
	for _, child in parts do
		local weld = child:FindFirstChildOfClass("WeldConstraint")
		if weld then
			weld.Enabled = false
		end
		child.Anchored = true
		local relative = meleeRest[first]:ToObjectSpace(meleeRest[child])
		child.CFrame = middle * relative
	end
end
-- Moving between your character and the bench: the camera pushes in and blurs, then the
-- other scene eases in from a little further back.
local TRANSITION_TIME = 1.1 -- gentle (FREDO: Locker to Store felt abrupt)
local transitionTo: string? = nil -- "Stage", "Room" or "Bench"
local transitionTime = 0
local blur = Instance.new("BlurEffect")
blur.Size = 0
blur.Parent = workspace.CurrentCamera
-- Depth of field (only on this screen): whatever the camera looks at stays sharp and the
-- far wall softens a little, like a real lens.
local depth = Instance.new("DepthOfFieldEffect")
depth.FarIntensity = 0.25
depth.NearIntensity = 0
depth.InFocusRadius = 6
depth.FocusDistance = 12
depth.Parent = game:GetService("Lighting")
if IS_VR then
	-- Blur and depth of field feel bad in a headset.
	depth.Enabled = false
	blur.Enabled = false
end
local fade = create("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ZIndex = 0,
	Parent = gui,
})
local lastFrame = os.clock()
local smoothCamera: CFrame? = nil
local snapCamera = true

-- Scene lighting: each scene can swap some Lighting (and lighting effect) properties while it
-- shows; the lobby's own values come back when it goes. Only on your device.
local savedLighting: { [Instance]: { [string]: any } } = {}
local shownLighting = "?"
local function sceneLighting(room: Room): { [string]: { [string]: any } }
	local result: { [string]: { [string]: any } } = {}
	for target, props in (room.Lighting or {}) :: { [string]: { [string]: any } } do
		result[target] = table.clone(props)
	end
	local lightingProps: { [string]: any } = result.Lighting or {}
	if room.Ambient then
		lightingProps.Ambient = room.Ambient
	end
	result.Lighting = lightingProps
	return result
end
local function applySceneLighting(overrides: { [string]: { [string]: any } }?)
	for instance, props in savedLighting do
		for key, value in props do
			pcall(function()
				(instance :: any)[key] = value
			end)
		end
	end
	table.clear(savedLighting)
	if not overrides then
		return
	end
	local lighting = game:GetService("Lighting")
	for name, props in overrides do
		local instance = if name == "Lighting" then lighting else lighting:FindFirstChild(name)
		if instance then
			local saved = {}
			for key, value in props do
				pcall(function()
					saved[key] = (instance :: any)[key]
					;(instance :: any)[key] = value
				end)
			end
			savedLighting[instance] = saved
		end
	end
end

showPage("HOME")

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	local dt = math.min(now - lastFrame, 0.1)
	lastFrame = now

	-- Camera: looks at your stage, drifting gently. Your character sits on the left side.
	-- In the Locker it moves in close to you.
	local stage = player:GetAttribute("StagePosition") :: Vector3?
	local camera = workspace.CurrentCamera
	-- The Store gets the same close-up and turning as the Locker.
	local inLocker = currentPage == "LOCKER" or currentPage == "STORE"
	lockerBlend += ((if inLocker then 1 else 0) - lockerBlend) * math.min(1, dt * 6)
	if not inLocker then
		targetYaw = 0
		dragging = nil
	end
	updateHeldItem()
	updateWorn()

	-- Turn the character (only on this screen; nobody else sees your stage).
	if not dragging then
		yaw += (targetYaw - yaw) * math.min(1, dt * 7)
	end
	-- Where you stand: your stage podium, or the Locker room's podium while it shows. Showing a
	-- glider lifts you into the air with a gentle sway, as if you're gliding.
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if character and root and root.Anchored and stage then
		if homeRoot ~= root then
			-- The server just put this character on its podium: remember how high it stands.
			homeRoot = root
			homeOffset = root.Position - (stage + OWN_PODIUM)
		end
		local loading = if transitionTo and ROOMS[transitionTo] then ROOMS[transitionTo] else nil
		if loading then
			loading.ensure(stage)
		end
		local room = roomName and ROOMS[roomName]
		if room then
			room.ensure(stage)
		end
		local podium = if room then room.spot() else stage + OWN_PODIUM
		if room and room.update then
			room.update(dt)
		end
		local clock = os.clock()
		local lift = gliderBlend * (GLIDE_LIFT + 0.25 * math.sin(clock * 1.6))
		local bank = gliderBlend * math.rad(3) * math.sin(clock * 0.9)
		-- Lean forward toward the camera while gliding, so the top of the glider faces you.
		local pitch = gliderBlend * math.rad(-22)
		local want = CFrame.new(podium + homeOffset + Vector3.new(0, lift, 0)) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, bank)
		if not root.CFrame:FuzzyEq(want, 1e-4) then
			character:PivotTo(want * root.CFrame:ToObjectSpace(character:GetPivot()))
		end
	end

	-- Workbench: when the Locker is showing gun camos or the Gunsmith.
	local benchWanted = stage ~= nil
		and ((currentPage == "LOCKER" and (lockerLit == "GunSkin" or lockerLit == "Gunsmith")) or (currentPage == "STORE" and litJump == "GunSkin"))
	local pageRoom = if currentPage == "STORE" then "Store" else "Home"
	local sceneWanted = if benchWanted then "Bench" elseif pageRoom and stage ~= nil then pageRoom else "Stage"
	local sceneNow = if benchShown then "Bench" elseif roomName then roomName else "Stage"
	if sceneWanted ~= sceneNow and transitionTo == nil then
		transitionTo = sceneWanted
		transitionTime = 0
	end
	-- push > 0: the old scene moving in; push < 0: the new scene settling.
	local push = 0
	local haze = 0
	if transitionTo ~= nil then
		transitionTime += dt
		local half = TRANSITION_TIME / 2
		if transitionTime < half then
			local k = transitionTime / half
			k = k * k * (3 - 2 * k) -- smoothstep: no sudden start
			push = 1.4 * k
			haze = k
		else
			benchShown = transitionTo == "Bench"
			-- The bench is opened from the Locker, so you stay in the room behind it.
			roomName = if transitionTo and ROOMS[transitionTo] then transitionTo
				elseif transitionTo == "Bench" then pageRoom
				else nil
			snapCamera = true
			local k = 1 - math.clamp((transitionTime - half) / half, 0, 1)
			k = k * k * (3 - 2 * k)
			push = -1.2 * k
			haze = k
			if transitionTime >= TRANSITION_TIME then
				transitionTo = nil
			end
		end
	end
	-- Each scene's own light (the Home town is at night, the workshop is a closed room the sun
	-- can't reach). It swaps in the middle of the blur, so it isn't seen.
	local lightingKey = if benchShown then "Bench" elseif roomName then roomName else ""
	if lightingKey ~= shownLighting then
		shownLighting = lightingKey
		applySceneLighting(if benchShown then { Lighting = { Ambient = Color3.fromRGB(96, 92, 88) } }
			elseif roomName then sceneLighting(ROOMS[roomName])
			else nil)
	end
	fade.BackgroundTransparency = 1 - 0.85 * haze
	blur.Size = 16 * haze
	if blur.Parent ~= camera then
		blur.Parent = camera
	end
	benchPanel.Visible = benchShown
	emoteButton.Visible = not benchShown and currentPage ~= "STORE" and currentPage ~= "SETTINGS"
	if not emoteButton.Visible then
		emoteMenu.Visible = false
	end

	local showMelee = ((currentPage == "LOCKER" and lockerLit == "Breaker") or (currentPage == "STORE" and litJump == "Breaker")) and not benchShown
	if showMelee then
		heldSlot = "Breaker"
		-- Face the camera once when the section opens; after that you can turn freely.
		if not wasShowingMelee then
			targetYaw = 0
		end
	end
	wasShowingMelee = showMelee
	meleeBlend += ((if showMelee then 1 else 0) - meleeBlend) * math.min(1, dt * 5)
	local showGlider = wornMode() == "Glider" and not benchShown
	gliderBlend += ((if showGlider then 1 else 0) - gliderBlend) * math.min(1, dt * 5)
	if meleeBlend < 0.01 and not showMelee then
		meleeBlend = 0
	end
	if character then
		if gliderBlend > meleeBlend then
			Emotes.hold(character, Emotes.glidePose(os.clock()), gliderBlend, true)
		else
			Emotes.hold(character, MELEE_POSE, meleeBlend)
		end
		placeMelee(character, meleeBlend)
	end

	local viewport = camera.ViewportSize
	turnBar.Visible = inLocker and stage ~= nil and not benchShown
	local left, right = freeSpan()
	turnBar.Position = UDim2.new(0, (left + right) / 2 * viewport.X / uiScale.Scale, 1, -22)

	if stage then
		camera.CameraType = Enum.CameraType.Scriptable
		-- Fits all four podiums into the space left of the menu, as close as the screen allows.
		-- The camera looks along +Z, so moving it toward -X slides the podiums left on screen.
		local aspect = viewport.X / math.max(viewport.Y, 1)
		local tanHalf = math.tan(math.rad(FIELD_OF_VIEW / 2))
		local distance = math.clamp(PODIUM_SPAN / ((right - left) * 2 * tanHalf * aspect), 13, 27)
		local visibleWidth = 2 * distance * tanHalf * aspect
		local shift = (0.5 - (left + right) / 2) * visibleWidth
		local target = stage + Vector3.new(-shift, 4.4, 0)
		-- The camera holds still: any drift makes the thin bright strips on the wall shimmer.
		local eye = stage + Vector3.new(-shift, 5.2, -distance)

		-- Locker close-up: just you, in the middle of the space left of the menu.
		local closeDistance = 10.5
		local closeWidth = 2 * closeDistance * tanHalf * aspect
		local closeShift = (0.5 - (left + right) / 2) * closeWidth
		local you = if roomName then ROOMS[roomName].spot() else stage + OWN_PODIUM
		local closeTarget = you + Vector3.new(-closeShift, 4.1, 0)
		local closeEye = you + Vector3.new(-closeShift, 4.6, -closeDistance)

		-- Melee close-up: nearer, and aimed at the Breaker in your hand.
		local meleeDistance = 7.5
		local meleeWidth = 2 * meleeDistance * tanHalf * aspect
		local meleeShift = (0.5 - (left + right) / 2) * meleeWidth
		local meleeTarget = you + Vector3.new(-meleeShift, 4.6, 0)
		local meleeEye = you + Vector3.new(-meleeShift, 5.0, -meleeDistance)
		closeTarget = closeTarget:Lerp(meleeTarget, meleeBlend)
		closeEye = closeEye:Lerp(meleeEye, meleeBlend)
		-- Glider: further back and higher, so the whole wing fits.
		local gliderDistance = 23
		local gliderShift = (0.5 - (left + right) / 2) * 2 * gliderDistance * tanHalf * aspect
		-- (Looking slightly up, under the wing, with you floating in the air.)
		-- From above, looking down on the canopy (you lean toward the camera), so its top and
		-- its colours show.
		closeTarget = closeTarget:Lerp(you + Vector3.new(-gliderShift, 7, 0), gliderBlend)
		closeEye = closeEye:Lerp(you + Vector3.new(-gliderShift, 14, -gliderDistance), gliderBlend)

		local wanted: CFrame
		if roomName == "Home" then
			-- The town square: a wide shot of you and your squad's podiums, easing in close
			-- (with you on the right) for the Locker.
			local homeEye = you + Vector3.new(0, 6.4, -20)
			local homeTarget = you + Vector3.new(0, 4.4, 4)
			wanted = CFrame.lookAt(homeEye:Lerp(closeEye, lockerBlend), homeTarget:Lerp(closeTarget, lockerBlend))
		else
			local blend = if roomName then 1 else lockerBlend
			wanted = CFrame.lookAt(eye:Lerp(closeEye, blend), target:Lerp(closeTarget, blend))
		end
		-- Glide between shots in the same scene; jump straight there after a scene change.
		if snapCamera or not smoothCamera then
			smoothCamera = wanted
			snapCamera = false
		else
			smoothCamera = (smoothCamera :: CFrame):Lerp(wanted, math.min(1, dt * 7))
		end
		camera.CFrame = smoothCamera :: CFrame
		camera.FieldOfView = FIELD_OF_VIEW

		if benchShown and stage then
			local build = workingBuild(gunsmithGun)
			-- In the Store, a gun camo you tapped is tried on the bench gun.
			local skinId = player:GetAttribute("EquippedGunSkin") :: string?
			if currentPage == "STORE" and previewCamo and previewCamo.Category == "GunSkin" then
				skinId = previewCamo.Id
			end
			Workbench.show(stage, gunsmithGun, skinId, build)
			Workbench.update()
			-- The gun sits in the middle of the space right of the stats card and left of the menu.
			-- The stats card shrinks to fit the screen's height.
			local available = (screenGui.AbsoluteSize.Y / uiScale.Scale) - 80
			local natural = benchPanel.AbsoluteSize.Y / math.max(uiScale.Scale * benchScale.Scale, 0.01)
			benchScale.Scale = math.clamp(available / math.max(natural, 1), 0.5, 1)
			local benchLeft = math.clamp((benchPanel.AbsolutePosition.X + benchPanel.AbsoluteSize.X + 10) / math.max(viewport.X, 1), 0, 0.6)
			-- Pull the camera back on narrow screens so the whole gun fits between the card and the menu.
			local free = math.max(right - benchLeft, 0.2)
			local benchDistance = math.clamp(Workbench.Distance * (0.51 * 16 / 9) / (free * aspect), Workbench.Distance, 12)
			local benchWidth = 2 * benchDistance * tanHalf * aspect
			camera.CFrame = Workbench.camera((0.5 - (benchLeft + right) / 2) * benchWidth, benchDistance)
		end
		if push ~= 0 then
			camera.CFrame = camera.CFrame * CFrame.new(0, 0, -push)
		end
		-- Keep the focus on what the camera is aimed at (your character, or the gun on the bench).
		local focusPoint = if benchShown then Workbench.focus() else (if root then root.Position else nil)
		if focusPoint then
			depth.FocusDistance = (camera.CFrame.Position - focusPoint).Magnitude
			depth.InFocusRadius = if benchShown then 3 else 6
		end
	end

	-- New Store items at the end of each day (server time).
	local serverTime = workspace:GetServerTimeNow()
	if Cosmetics.shopRotation(serverTime) ~= shownRotation then
		rebuildStore()
	end
	local nextRotation = (shownRotation + 1) * Cosmetics.ShopRotationSeconds
	local untilNew = math.max(0, nextRotation - serverTime)
	rotationLabel.Text = string.format("New items in %d:%02d:%02d", untilNew // 3600, (untilNew % 3600) // 60, untilNew % 60)
	if weeklyLabel then
		local weekLeft = math.max(0, Cosmetics.weekEnds(serverTime) - serverTime)
		weeklyLabel.Text = string.format("Leaves in %dd %dh %02dm", weekLeft // 86400, (weekLeft % 86400) // 3600, (weekLeft % 3600) // 60)
	end

	-- Where the menus sit: the Locker's loadout on the left (your character on the right),
	-- the Store and the bench tiles in the right column.
	local side = menuLayout()
	if currentPage == "LOCKER" then
		if side == "left" then
			lockerPage.AnchorPoint = Vector2.new(0, 0)
			lockerPage.Position = UDim2.fromOffset(28, 16)
			lockerPage.Size = UDim2.new(0, LOCKER_WIDTH, 1, -32)
		else
			lockerPage.AnchorPoint = Vector2.new(1, 0)
			lockerPage.Position = UDim2.new(1, -28, 0, 44)
			lockerPage.Size = UDim2.new(0, 380, 1, -68)
		end
	end
	menuFade.Visible = side ~= "none" and not benchShown
	if side == "left" then
		menuFade.AnchorPoint = Vector2.new(0, 0)
		menuFade.Position = UDim2.fromScale(0, 0)
		menuFadeGradient.Rotation = 180
	else
		menuFade.AnchorPoint = Vector2.new(1, 0)
		menuFade.Position = UDim2.fromScale(1, 0)
		menuFadeGradient.Rotation = 0
	end
	-- + INVITE over the squad podiums, only on the Home page.
	local showInvites = currentPage == "HOME" and roomName == "Home" and transitionTo == nil and lockerBlend < 0.05
	if roomName == "Home" then
		ensureInvites()
	end
	for _, board in inviteGuis do
		board.Enabled = showInvites
	end
	nameTag.Visible = lockerBlend < 0.05

	local state = player:GetAttribute("QueueState") or "Idle"
	local remaining = if startsIn >= 0 then startsIn - (os.clock() - startsInSetAt) else -1
	if (state == "Queued" or state == "Teleporting") and currentPage ~= "HOME" then
		queueBanner.Visible = true
		if state == "Teleporting" then
			bannerText.Text = "MATCH FOUND. DROPPING YOU IN..."
			bannerText.TextColor3 = YELLOW
			bannerStroke.Transparency = 0
		elseif remaining >= 0 and remaining <= WARN_SECONDS then
			bannerText.Text = `MATCH STARTING IN {math.max(0, math.ceil(remaining))}`
			bannerText.TextColor3 = YELLOW
			-- Pulses to catch your eye.
			bannerStroke.Transparency = 0.5 + 0.5 * math.sin(os.clock() * 8)
		else
			bannerText.Text = if remaining >= 0 then `In queue. Match starts in {formatTime(remaining)}` else "In queue. Waiting for players..."
			bannerText.TextColor3 = WHITE
			bannerStroke.Transparency = 0.6
		end
	else
		queueBanner.Visible = false
	end

	if state == "Queued" then
		queuePanel.Visible = true
		queueTitle.Text = "IN QUEUE"
		local count = (player:GetAttribute("QueueCount") :: number?) or 1
		queueCount.Text = `Players: {count} / {Config.Queue.MaxPlayers}`
		countFill.Size = UDim2.fromScale(math.clamp(count / Config.Queue.MaxPlayers, 0.02, 1), 1)
		if startsIn >= 0 then
			queueTimer.Text = `Match starts in {formatTime(startsIn - (os.clock() - startsInSetAt))}`
		else
			queueTimer.Text = `Waiting for {Config.Queue.MinPlayers} players...`
		end
		playButton.Text = "CANCEL"
		playButton.BackgroundColor3 = Color3.fromRGB(200, 70, 70)
		playButton.TextColor3 = WHITE
	elseif state == "Teleporting" then
		queuePanel.Visible = true
		queueTitle.Text = "MATCH FOUND"
		queueTimer.Text = "Dropping you in..."
		playButton.Text = "JOINING..."
		playButton.BackgroundColor3 = Color3.fromRGB(110, 110, 120)
		playButton.TextColor3 = WHITE
	else
		queuePanel.Visible = false
		playButton.Text = "PLAY!"
		playButton.BackgroundColor3 = TAG_YELLOW
		playButton.TextColor3 = DARK_TEXT
	end
end)
