--!strict
-- The SETTINGS button (top bar, right of the chat button) and its panel: camera options and key bindings.
-- Roblox doesn't let games add their own options to Roblox's Esc menu, so they live here.
-- Values are kept in Settings.luau and saved between matches.

if workspace:GetAttribute("RushPlace") == "Hub" then
	return
end

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Settings = require(script.Parent.Settings)

local player = Players.LocalPlayer

local PANEL = Color3.fromRGB(24, 27, 31)
local ROW = Color3.fromRGB(38, 42, 48)
local BUTTON = Color3.fromRGB(58, 64, 72)
local ACCENT = Color3.fromRGB(236, 182, 64)
local WHITE = Color3.fromRGB(235, 232, 225)
local FONT = Enum.Font.GothamBold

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

local function corner(r: number?): any
	return make("UICorner", { CornerRadius = UDim.new(0, r or 6) })
end

local gui = make("ScreenGui", {
	Name = "RushSettings",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 20,
	Parent = player:WaitForChild("PlayerGui"),
})

-- The button sits in Roblox's top bar, just right of the Roblox menu and chat buttons
-- (FREDO: the chat window used to cover it).
local buttonGui = make("ScreenGui", {
	Name = "RushSettingsButton",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 20,
	Parent = player:WaitForChild("PlayerGui"),
})
local openButton = make("TextButton", {
	Position = UDim2.fromOffset(150, 12),
	Size = UDim2.fromOffset(96, 28),
	BackgroundColor3 = PANEL,
	BackgroundTransparency = 0.25,
	Text = "SETTINGS",
	Font = FONT,
	TextSize = 13,
	TextColor3 = WHITE,
	Parent = buttonGui,
}, { corner() })
local GuiService = game:GetService("GuiService")
local function placeButton()
	local inset = GuiService.TopbarInset
	local height = inset.Height
	if height <= 0 then
		openButton.Position = UDim2.fromOffset(150, 12)
		return
	end
	openButton.Position = UDim2.fromOffset(inset.Min.X + 8, inset.Min.Y + math.max(0, (height - 28) / 2))
end
placeButton()
GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(placeButton)

local panel = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(0, 440, 0.86, 0),
	BackgroundColor3 = PANEL,
	BackgroundTransparency = 0.05,
	Visible = false,
	Parent = gui,
}, {
	corner(10),
	make("UISizeConstraint", { MaxSize = Vector2.new(440, 620) }),
	make("UIStroke", { Color = Color3.fromRGB(80, 84, 90), Thickness = 1 }),
})
make("TextLabel", {
	Position = UDim2.fromOffset(16, 8),
	Size = UDim2.new(1, -80, 0, 32),
	BackgroundTransparency = 1,
	Text = "SETTINGS",
	Font = FONT,
	TextSize = 20,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = WHITE,
	Parent = panel,
})
local closeButton = make("TextButton", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -10, 0, 10),
	Size = UDim2.fromOffset(30, 28),
	BackgroundColor3 = BUTTON,
	Text = "X",
	Font = FONT,
	TextSize = 14,
	TextColor3 = WHITE,
	Parent = panel,
}, { corner() })

local list = make("ScrollingFrame", {
	Position = UDim2.fromOffset(10, 48),
	Size = UDim2.new(1, -20, 1, -58),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	Parent = panel,
}, { make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }) })

local order = 0
local refreshers: { () -> () } = {}

local function header(text: string)
	order += 1
	make("TextLabel", {
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, 26),
		BackgroundTransparency = 1,
		Text = text,
		Font = FONT,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = ACCENT,
		Parent = list,
	})
end

local function row(label: string): Frame
	order += 1
	local frame = make("Frame", {
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, 36),
		BackgroundColor3 = ROW,
		Parent = list,
	}, { corner() })
	make("TextLabel", {
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(0.5, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = label,
		Font = Enum.Font.GothamMedium,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = WHITE,
		Parent = frame,
	})
	return frame
end

local function smallButton(parent: Instance, text: string, x: number, width: number): TextButton
	return make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, x, 0.5, 0),
		Size = UDim2.fromOffset(width, 26),
		BackgroundColor3 = BUTTON,
		Text = text,
		Font = FONT,
		TextSize = 13,
		TextColor3 = WHITE,
		Parent = parent,
	}, { corner() })
end

-- A row with two or more choices; the chosen one is highlighted.
local function choiceRow(label: string, name: string, choices: { string })
	local frame = row(label)
	local buttons: { [string]: TextButton } = {}
	local x = -8
	for i = #choices, 1, -1 do
		local choice = choices[i]
		local b = smallButton(frame, string.upper(choice), x, 70)
		x -= 76
		buttons[choice] = b
		b.Activated:Connect(function()
			Settings.set(name, choice)
		end)
	end
	table.insert(refreshers, function()
		for choice, b in buttons do
			local on = Settings.get(name) == choice
			b.BackgroundColor3 = if on then ACCENT else BUTTON
			b.TextColor3 = if on then Color3.fromRGB(25, 25, 25) else WHITE
		end
	end)
end

-- A row with - value + buttons.
local function numberRow(label: string, name: string, step: number, min: number, max: number, decimals: number)
	local frame = row(label)
	local plus = smallButton(frame, "+", -8, 30)
	local value = make("TextLabel", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -42, 0.5, 0),
		Size = UDim2.fromOffset(56, 26),
		BackgroundTransparency = 1,
		Font = FONT,
		TextSize = 14,
		TextColor3 = WHITE,
		Parent = frame,
	})
	local minus = smallButton(frame, "-", -102, 30)
	local function change(dir: number)
		local v = (Settings.get(name) :: number) + step * dir
		v = math.clamp(math.round(v / step) * step, min, max)
		Settings.set(name, v)
	end
	plus.Activated:Connect(function()
		change(1)
	end)
	minus.Activated:Connect(function()
		change(-1)
	end)
	table.insert(refreshers, function()
		value.Text = string.format(`%.{decimals}f`, Settings.get(name) :: number)
	end)
end

-- Key binding rows: click, then press the new key.
local listeningFor: string? = nil
local keyButtons: { [string]: TextButton } = {}
local function keyRow(action: string, label: string)
	local frame = row(label)
	local b = smallButton(frame, "", -8, 110)
	keyButtons[action] = b
	b.Activated:Connect(function()
		listeningFor = action
		b.Text = "Press a key..."
		b.BackgroundColor3 = ACCENT
		b.TextColor3 = Color3.fromRGB(25, 25, 25)
	end)
	table.insert(refreshers, function()
		if listeningFor ~= action then
			b.Text = Settings.key(action).Name
			b.BackgroundColor3 = BUTTON
			b.TextColor3 = WHITE
		end
	end)
end

header("CAMERA")
choiceRow("Gun camera", "GunView", { "Auto", "Shoulder", "First" })
choiceRow("Shoulder", "Shoulder", { "Left", "Right" })
numberRow("Camera distance", "CameraDistance", 1, 6, 18, 0)
numberRow("Field of view", "FieldOfView", 5, 60, 100, 0)
numberRow("Look sensitivity", "Sensitivity", 0.1, 0.2, 3, 1)
numberRow("Aim sensitivity", "AimSensitivity", 0.05, 0.2, 1.5, 2)
choiceRow("Aim down sights", "AimMode", { "Hold", "Toggle" })
choiceRow("Show my armour", "ShowArmor", { "On", "Off" })
if UserInputService.MouseEnabled then
	choiceRow("Mouse wheel", "Wheel", { "Zoom", "Items" })
end

if UserInputService.KeyboardEnabled then
	header("KEYS  (click, then press a key)")
	for _, entry in Settings.KeyActions do
		keyRow(entry.Id, entry.Name)
	end
	order += 1
	make("TextLabel", {
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, 34),
		BackgroundTransparency = 1,
		Text = "Right click: aim down sights.  E: pick up / open.  Esc cancels a key change.",
		Font = Enum.Font.GothamMedium,
		TextSize = 12,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(170, 170, 165),
		Parent = list,
	})
end

order += 1
local resetRow = make("Frame", { LayoutOrder = order, Size = UDim2.new(1, -8, 0, 40), BackgroundTransparency = 1, Parent = list })
local resetButton = smallButton(resetRow, "RESET TO DEFAULTS", 0, 170)

local function refresh()
	for _, f in refreshers do
		f()
	end
end
refresh()
Settings.Changed:Connect(refresh)

resetButton.Activated:Connect(function()
	Settings.reset()
end)

local function setOpen(open: boolean)
	panel.Visible = open
	listeningFor = nil
	refresh()
	-- Free the mouse while the panel is open (the gun camera locks it to the middle).
	gui:SetAttribute("Open", open)
end
openButton.Activated:Connect(function()
	setOpen(not panel.Visible)
end)
closeButton.Activated:Connect(function()
	setOpen(false)
end)

UserInputService.InputBegan:Connect(function(input)
	local action = listeningFor
	if not action or input.UserInputType ~= Enum.UserInputType.Keyboard then
		return
	end
	listeningFor = nil
	if input.KeyCode ~= Enum.KeyCode.Escape then
		Settings.setKey(action, input.KeyCode)
	end
	refresh()
end)
