--!strict
-- A plain loading screen while the server builds the island (takes a few seconds).
-- Without it you'd see the camera stuck staring at the bare ground before you spawn.

if workspace:GetAttribute("RushPlace") == "Hub" then
	return
end

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "RushLoading"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 50
gui.Parent = player:WaitForChild("PlayerGui")

local back = Instance.new("Frame")
back.Size = UDim2.fromScale(1, 1)
back.BackgroundColor3 = Color3.fromRGB(22, 24, 26)
back.BorderSizePixel = 0
back.Parent = gui

local title = Instance.new("TextLabel")
title.AnchorPoint = Vector2.new(0.5, 0.5)
title.Position = UDim2.fromScale(0.5, 0.45)
title.Size = UDim2.fromOffset(400, 70)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBlack
title.TextSize = 60
title.TextColor3 = Color3.fromRGB(235, 230, 215)
title.Text = "RUSH"
title.Parent = back

local sub = Instance.new("TextLabel")
sub.AnchorPoint = Vector2.new(0.5, 0)
sub.Position = UDim2.new(0.5, 0, 0.45, 44)
sub.Size = UDim2.fromOffset(400, 24)
sub.BackgroundTransparency = 1
sub.Font = Enum.Font.GothamBold
sub.TextSize = 18
sub.TextColor3 = Color3.fromRGB(170, 168, 160)
sub.Text = "Building the island..."
sub.Parent = back

local function ready(): boolean
	return player.Character ~= nil and workspace:FindFirstChild("RushMap") ~= nil
end

local started = os.clock()
while not ready() and os.clock() - started < 90 do
	task.wait(0.2)
end
task.wait(0.5) -- let the camera settle on your character first
for _, label in { title, sub } do
	TweenService:Create(label, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
end
local fade = TweenService:Create(back, TweenInfo.new(0.6), { BackgroundTransparency = 1 })
fade:Play()
fade.Completed:Wait()
gui:Destroy()
