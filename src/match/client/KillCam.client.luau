--!strict
-- Final kill replay (server/KillCam.luau sends it when the winning elimination happens).
-- Copies of the winner and the last player out re-run their last few seconds, with the
-- shots drawn in, while the camera watches from over the winner's shoulder. The end is in
-- slow motion. The results screen comes back afterwards.

if workspace:GetAttribute("RushPlace") == "Hub" then
	return
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RushKillCam") :: RemoteEvent

local SLOW_FROM = 1.6 -- the last this-many seconds play in slow motion
local SLOW_SPEED = 0.35

type Frame = { T: number, CFrame: CFrame }

local playing = false

-- A frozen copy of a character to move around.
local function ghost(source: Model?): Model?
	if not source then
		return nil
	end
	local was = source.Archivable
	source.Archivable = true
	local ok, copy = pcall(function()
		return source:Clone()
	end)
	source.Archivable = was
	if not ok or not copy then
		return nil
	end
	for _, d in copy:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("ForceField") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	copy.Name = "ReplayGhost"
	return copy
end

local function sample(list: { Frame }, t: number): CFrame?
	if #list == 0 then
		return nil
	end
	if t <= list[1].T then
		return list[1].CFrame
	end
	for i = 2, #list do
		local b = list[i]
		if t <= b.T then
			local a = list[i - 1]
			local alpha = (t - a.T) / math.max(b.T - a.T, 1e-3)
			return a.CFrame:Lerp(b.CFrame, alpha)
		end
	end
	return list[#list].CFrame
end

local function tracer(from: Vector3, to: Vector3)
	local length = (to - from).Magnitude
	if length < 0.5 then
		return
	end
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Material = Enum.Material.Neon
	part.Color = Color3.fromRGB(255, 220, 150)
	part.Size = Vector3.new(0.12, 0.12, length)
	part.CFrame = CFrame.lookAt((from + to) / 2, to)
	part.Parent = workspace
	task.delay(0.12, function()
		part:Destroy()
	end)
end

local function setHidden(character: Model?, hidden: boolean)
	if not character then
		return
	end
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			(d :: any).LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
end

local function play(data: any)
	if playing or type(data) ~= "table" then
		return
	end
	local killer = data.Killer :: Player?
	local victim = data.Victim :: Player?
	local killerFrames = data.KillerFrames :: { Frame }
	local victimFrames = data.VictimFrames :: { Frame }
	local shots = (data.Shots or {}) :: { { T: number, From: Vector3, To: { Vector3 } } }
	local length = (data.Length :: number?) or 6
	if not (killer and victim) then
		return
	end
	local killerGhost = ghost(killer.Character)
	local victimGhost = ghost(victim.Character)
	if not killerGhost then
		return
	end
	playing = true

	-- Out of the way while it plays: the HUD, and the real characters.
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local hidden: { ScreenGui } = {}
	if playerGui then
		for _, g in playerGui:GetChildren() do
			if g:IsA("ScreenGui") and g.Enabled and g.Name ~= "RushKillCamGui" then
				g.Enabled = false
				table.insert(hidden, g)
			end
		end
	end
	setHidden(killer.Character, true)
	setHidden(victim.Character, true)

	local folder = Instance.new("Folder")
	folder.Name = "KillCamReplay"
	folder.Parent = workspace
	killerGhost.Parent = folder
	if victimGhost then
		victimGhost.Parent = folder
	end

	-- Letterbox bars and a title.
	local gui = Instance.new("ScreenGui")
	gui.Name = "RushKillCamGui"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 40
	gui.Parent = playerGui
	for _, top in { true, false } do
		local bar = Instance.new("Frame")
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = Color3.new(0, 0, 0)
		bar.Size = UDim2.new(1, 0, 0.1, 0)
		bar.Position = if top then UDim2.fromScale(0, 0) else UDim2.fromScale(0, 0.9)
		bar.Parent = gui
	end
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0.1, 0)
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(235, 225, 200)
	title.Text = `FINAL KILL  ·  {killer.DisplayName} eliminates {victim.DisplayName}`
	title.Parent = gui
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0.25, 0)
	padding.PaddingBottom = UDim.new(0.25, 0)
	padding.Parent = title

	local camera = workspace.CurrentCamera
	local oldType = camera.CameraType
	camera.CameraType = Enum.CameraType.Scriptable

	local t = 0
	local shotIndex = 1
	table.sort(shots, function(a, b)
		return a.T < b.T
	end)
	local connection: RBXScriptConnection
	local done = false
	connection = RunService.RenderStepped:Connect(function(dt: number)
		local speed = if t > length - SLOW_FROM then SLOW_SPEED else 1
		t = math.min(length, t + dt * speed)
		local kcf = sample(killerFrames, t)
		local vcf = sample(victimFrames, math.min(t, victimFrames[#victimFrames].T))
		if kcf then
			killerGhost:PivotTo(kcf)
		end
		if vcf and victimGhost then
			victimGhost:PivotTo(vcf)
		end
		while shots[shotIndex] and shots[shotIndex].T <= t do
			for _, to in shots[shotIndex].To do
				tracer(shots[shotIndex].From, to)
			end
			shotIndex += 1
		end
		if kcf then
			-- Over the winner's right shoulder, looking at the other player (or ahead).
			local look = if vcf then vcf.Position else (kcf * CFrame.new(0, 0, -20)).Position
			local eye = (kcf * CFrame.new(2.2, 2.4, 7)).Position
			camera.CFrame = camera.CFrame:Lerp(CFrame.lookAt(eye, look), math.min(1, dt * 8))
		end
		if t >= length then
			connection:Disconnect()
			done = true
		end
	end)
	while not done do
		task.wait()
	end
	task.wait(1)

	folder:Destroy()
	gui:Destroy()
	setHidden(killer.Character, false)
	setHidden(victim.Character, false)
	camera.CameraType = if oldType == Enum.CameraType.Scriptable then Enum.CameraType.Custom else oldType
	local myHumanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if myHumanoid then
		camera.CameraSubject = myHumanoid
	end
	for _, g in hidden do
		if g.Parent then
			g.Enabled = true
		end
	end
	playing = false
end

remote.OnClientEvent:Connect(function(data)
	task.spawn(play, data)
end)
