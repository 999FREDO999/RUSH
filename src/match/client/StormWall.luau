--!strict
-- Draws the storm wall on this player's screen and tints the screen purple
-- when you are standing in the storm. The wall only exists on your device;
-- the server does the damage using the same circle math (Shared.StormMath).

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local StormMath = require(ReplicatedStorage.Shared.StormMath)

local StormWall = {}

local SEGMENTS = 72
local WALL_HEIGHT = 1400
local WALL_CENTER_Y = 500
local WALL_COLOR = Color3.fromRGB(150, 60, 230)

function StormWall.start()
	local player = Players.LocalPlayer
	local matchState = ReplicatedStorage:WaitForChild("MatchState")

	local folder = Instance.new("Folder")
	folder.Name = "StormWall (local)"
	folder.Parent = workspace

	local segments: { Part } = {}
	for i = 1, SEGMENTS do
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = WALL_COLOR
		p.Transparency = 0.6
		p.Size = Vector3.new(1, WALL_HEIGHT, 1)
		p.Parent = folder
		segments[i] = p
	end

	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "StormTint"
	tint.Enabled = false
	tint.TintColor = Color3.fromRGB(215, 170, 255)
	tint.Saturation = -0.3
	tint.Parent = Lighting

	local lastCenter = Vector3.new(math.huge, 0, 0)
	local lastRadius = -1
	local visible = true

	local function setVisible(show: boolean)
		if show == visible then
			return
		end
		visible = show
		folder.Parent = if show then workspace else nil
	end

	RunService.RenderStepped:Connect(function()
		local state = StormMath.read(matchState)
		if not state.Active then
			setVisible(false)
			tint.Enabled = false
			return
		end
		setVisible(true)

		local center, radius = StormMath.current(state, workspace:GetServerTimeNow())
		if (center - lastCenter).Magnitude > 0.05 or math.abs(radius - lastRadius) > 0.05 then
			lastCenter, lastRadius = center, radius
			local r = math.max(radius, 0.5)
			local width = math.max(2 * math.pi * r / SEGMENTS * 1.08, 1)
			for i, p in segments do
				local angle = (i - 1) / SEGMENTS * math.pi * 2
				local pos = Vector3.new(center.X + math.cos(angle) * r, WALL_CENTER_Y, center.Z + math.sin(angle) * r)
				local facing = Vector3.new(center.X, WALL_CENTER_Y, center.Z)
				p.Size = Vector3.new(width, WALL_HEIGHT, 1)
				p.CFrame = if (facing - pos).Magnitude > 0.01 then CFrame.lookAt(pos, facing) else CFrame.new(pos)
			end
		end

		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		tint.Enabled = root ~= nil and player:GetAttribute("Alive") == true and StormMath.isOutside(root.Position, center, radius)
	end)
end

return StormWall
