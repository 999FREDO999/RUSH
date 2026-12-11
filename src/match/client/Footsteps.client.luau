--!strict
-- Footsteps that sound different on grass, stone, wood, metal, gravel, sand and water, for
-- every character (you, other players and bots). Faster steps when running, none while
-- crouched-walking slowly or in the air. Sounds are listed in ReplicatedStorage.Shared.Sounds.
-- Roblox's own single walking sound is turned down on every character.

if workspace:GetAttribute("RushPlace") == "Hub" then
	return
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Sounds = require(ReplicatedStorage.Shared.Sounds)

local HEAR_DISTANCE = 90

type Walker = { Humanoid: Humanoid, Root: BasePart, Next: number, Left: boolean }
local walkers: { [Model]: Walker } = {}

local function groupFor(humanoid: Humanoid): string
	if humanoid:GetState() == Enum.HumanoidStateType.Swimming then
		return "Water"
	end
	return Sounds.StepMaterial[humanoid.FloorMaterial.Name] or "Default"
end

local function play(root: BasePart, group: string)
	local entry = Sounds.Steps[group]
	if not entry or #entry.Ids == 0 then
		entry = Sounds.Steps.Default
	end
	if #entry.Ids == 0 then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = Sounds.asset(entry.Ids[math.random(1, #entry.Ids)])
	sound.Volume = entry.Volume
	sound.PlaybackSpeed = entry.Pitch * (0.92 + math.random() * 0.16)
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = 6
	sound.RollOffMaxDistance = HEAR_DISTANCE
	sound.Parent = root
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	task.delay(3, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

-- Turns Roblox's built-in walking sound down (it's made on each character by Roblox).
local function muteDefault(root: BasePart)
	local function mute(child: Instance)
		if child:IsA("Sound") and child.Name == "Running" then
			child.Volume = 0
		end
	end
	for _, child in root:GetChildren() do
		mute(child)
	end
	root.ChildAdded:Connect(mute)
end

local function track(character: Model)
	task.spawn(function()
		local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
		local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
		if not humanoid or not root then
			return
		end
		muteDefault(root)
		walkers[character] = { Humanoid = humanoid, Root = root, Next = 0, Left = false }
	end)
end

local function watchPlayer(other: Player)
	if other.Character then
		track(other.Character)
	end
	other.CharacterAdded:Connect(track)
end
for _, other in Players:GetPlayers() do
	watchPlayer(other)
end
Players.PlayerAdded:Connect(watchPlayer)

-- Bots (server/Bots.luau) live in workspace.Bots.
local function watchBots(folder: Instance)
	for _, child in folder:GetChildren() do
		if child:IsA("Model") then
			track(child)
		end
	end
	folder.ChildAdded:Connect(function(child)
		if child:IsA("Model") then
			track(child)
		end
	end)
end
workspace.ChildAdded:Connect(function(child)
	if child.Name == "Bots" then
		watchBots(child)
	end
end)
local existing = workspace:FindFirstChild("Bots")
if existing then
	watchBots(existing)
end

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	local camera = workspace.CurrentCamera
	local ear = camera.CFrame.Position
	for character, w in walkers do
		if character.Parent == nil or w.Humanoid.Health <= 0 then
			walkers[character] = nil
			continue
		end
		local velocity = w.Root.AssemblyLinearVelocity
		local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
		local grounded = w.Humanoid.FloorMaterial ~= Enum.Material.Air or w.Humanoid:GetState() == Enum.HumanoidStateType.Swimming
		if speed > 3 and grounded and now >= w.Next then
			-- About 2 steps a second walking, more when running.
			w.Next = now + math.clamp(5.2 / speed, 0.24, 0.6)
			if (w.Root.Position - ear).Magnitude < HEAR_DISTANCE then
				play(w.Root, groupFor(w.Humanoid))
			end
		elseif speed <= 3 then
			w.Next = math.max(w.Next, now + 0.05)
		end
	end
end)

