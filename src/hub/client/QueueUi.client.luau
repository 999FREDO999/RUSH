--!strict
-- The hub's Play button and queue status, on each player's screen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer
local joinRemote = Remotes.get("QueueJoin")
local leaveRemote = Remotes.get("QueueLeave")

local gui = Instance.new("ScreenGui")
gui.Name = "RushHubUi"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local title = Instance.new("TextLabel")
title.AnchorPoint = Vector2.new(0.5, 0)
title.Position = UDim2.new(0.5, 0, 0, 10)
title.Size = UDim2.fromOffset(300, 50)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBlack
title.TextScaled = true
title.TextColor3 = Color3.fromRGB(255, 190, 40)
title.TextStrokeTransparency = 0.3
title.Text = Config.GameName
title.Parent = gui

local status = Instance.new("TextLabel")
status.AnchorPoint = Vector2.new(0.5, 1)
status.Position = UDim2.new(0.5, 0, 1, -100)
status.Size = UDim2.fromOffset(420, 30)
status.BackgroundTransparency = 1
status.Font = Enum.Font.GothamBold
status.TextScaled = true
status.TextColor3 = Color3.new(1, 1, 1)
status.TextStrokeTransparency = 0.3
status.Text = ""
status.Parent = gui

local button = Instance.new("TextButton")
button.AnchorPoint = Vector2.new(0.5, 1)
button.Position = UDim2.new(0.5, 0, 1, -30)
button.Size = UDim2.fromOffset(240, 64)
button.Font = Enum.Font.GothamBlack
button.TextScaled = true
button.Parent = gui
corner(button, 12)

local toast = Instance.new("TextLabel")
toast.AnchorPoint = Vector2.new(0.5, 0.5)
toast.Position = UDim2.fromScale(0.5, 0.3)
toast.Size = UDim2.new(0.8, 0, 0, 32)
toast.BackgroundTransparency = 1
toast.Font = Enum.Font.GothamBold
toast.TextScaled = true
toast.TextColor3 = Color3.fromRGB(255, 230, 150)
toast.TextStrokeTransparency = 0.2
toast.TextTransparency = 1
toast.TextStrokeTransparency = 1
toast.Parent = gui

local toastToken = 0
Remotes.get("Toast").OnClientEvent:Connect(function(text: string)
	toastToken += 1
	local token = toastToken
	toast.Text = text
	toast.TextTransparency = 0
	toast.TextStrokeTransparency = 0.2
	task.delay(4, function()
		if token == toastToken then
			TweenService:Create(toast, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end)

button.Activated:Connect(function()
	local state = player:GetAttribute("QueueState")
	if state == "Queued" then
		leaveRemote:FireServer()
	elseif state ~= "Teleporting" then
		joinRemote:FireServer()
	end
end)

-- The server updates "starts in" every few seconds; count down smoothly in between.
local startsIn = -1
local startsInSetAt = os.clock()
player:GetAttributeChangedSignal("QueueStartsIn"):Connect(function()
	startsIn = (player:GetAttribute("QueueStartsIn") :: number?) or -1
	startsInSetAt = os.clock()
end)

RunService.RenderStepped:Connect(function()
	local state = player:GetAttribute("QueueState") or "Idle"
	if state == "Queued" then
		button.Text = "CANCEL"
		button.BackgroundColor3 = Color3.fromRGB(200, 70, 70)
		button.TextColor3 = Color3.new(1, 1, 1)
		local count = (player:GetAttribute("QueueCount") :: number?) or 1
		local text = `In queue: {count}/{Config.Queue.MaxPlayers} players`
		if startsIn >= 0 then
			local left = math.max(0, math.ceil(startsIn - (os.clock() - startsInSetAt)))
			text ..= `  ·  starting in {left}s`
		else
			text ..= `  ·  waiting for {Config.Queue.MinPlayers} players`
		end
		status.Text = text
	elseif state == "Teleporting" then
		button.Text = "JOINING..."
		button.BackgroundColor3 = Color3.fromRGB(120, 120, 120)
		button.TextColor3 = Color3.new(1, 1, 1)
		status.Text = "Match found! Sending you to the island..."
	else
		button.Text = "PLAY  (Solo)"
		button.BackgroundColor3 = Color3.fromRGB(255, 190, 40)
		button.TextColor3 = Color3.fromRGB(30, 30, 30)
		status.Text = ""
	end
end)
