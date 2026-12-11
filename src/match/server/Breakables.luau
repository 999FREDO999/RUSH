--!strict
-- Things that break when shot: for now, glass windows.
-- A window part has the attribute Breakable = "Glass" (see Map/Kit.luau, Kit.glass).
-- A hit either cracks it (still standing) or shatters it into falling shards (see
-- Breakables.hit). Bullets carry on through either way.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sounds = require(ReplicatedStorage.Shared.Sounds)

local Breakables = {}

local rng = Random.new()

function Breakables.isBreakable(part: Instance): boolean
	return part:IsA("BasePart") and part:GetAttribute("Breakable") ~= nil
end

-- Smashes a pane. hitPoint and direction make the shards fly away from the shot.
function Breakables.shatter(pane: BasePart, hitPoint: Vector3, direction: Vector3)
	if pane:GetAttribute("Broken") then
		return
	end
	pane:SetAttribute("Broken", true)
	local size = pane.Size
	local cf = pane.CFrame
	local count = math.clamp(math.floor(size.X * size.Y / 2), 5, 12)
	for _ = 1, count do
		local shard = Instance.new("Part")
		shard.Name = "GlassShard"
		shard.Size = Vector3.new(rng:NextNumber(0.3, 0.9), rng:NextNumber(0.3, 0.9), 0.08)
		shard.CFrame = cf
			* CFrame.new(rng:NextNumber(-size.X / 2, size.X / 2), rng:NextNumber(-size.Y / 2, size.Y / 2), 0)
			* CFrame.Angles(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1))
		shard.Color = pane.Color
		shard.Material = Enum.Material.Glass
		shard.Transparency = 0.4
		shard.CanCollide = false
		shard.CanQuery = false
		shard.CanTouch = false
		shard.Massless = true
		shard.CastShadow = false
		shard.AssemblyLinearVelocity = direction.Unit * rng:NextNumber(8, 18) + Vector3.new(rng:NextNumber(-3, 3), rng:NextNumber(0, 5), rng:NextNumber(-3, 3))
		shard.Parent = workspace
		Debris:AddItem(shard, 2.5)
	end
	-- A little burst of sparkle where it was hit.
	local burst = Instance.new("Attachment")
	burst.WorldPosition = hitPoint
	burst.Parent = workspace.Terrain
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Color = ColorSequence.new(Color3.fromRGB(220, 235, 240))
	sparkle.Size = NumberSequence.new(0.3, 0)
	sparkle.Lifetime = NumberRange.new(0.3, 0.6)
	sparkle.Speed = NumberRange.new(6, 12)
	sparkle.SpreadAngle = Vector2.new(60, 60)
	sparkle.Rate = 0
	sparkle.Parent = burst
	sparkle:Emit(14)
	-- Shatter sound, heard by everyone nearby.
	local ids = Sounds.Glass.Ids
	if #ids > 0 then
		local sound = Instance.new("Sound")
		sound.SoundId = Sounds.asset(ids[rng:NextInteger(1, #ids)])
		sound.Volume = Sounds.Glass.Volume
		sound.PlaybackSpeed = rng:NextNumber(0.92, 1.08)
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = 10
		sound.RollOffMaxDistance = 160
		sound.Parent = burst
		sound:Play()
	end
	Debris:AddItem(burst, 3)
	pane:Destroy()
end

-- A cracked pane: still standing, but milky with dark crack lines across it, and a
-- lighter crack sound. The next hit smashes it.
local function crack(pane: BasePart, hitPoint: Vector3)
	pane:SetAttribute("Cracked", true)
	pane.Transparency = math.max(0.25, pane.Transparency - 0.25)
	pane.Color = pane.Color:Lerp(Color3.fromRGB(225, 230, 232), 0.35)
	local local0 = pane.CFrame:PointToObjectSpace(hitPoint)
	local size = pane.Size
	local thin = math.min(size.X, size.Y, size.Z)
	for i = 1, 6 do
		local angle = i / 6 * math.pi * 2 + rng:NextNumber(-0.35, 0.35)
		local length = rng:NextNumber(0.8, 2.2)
		local line = Instance.new("Part")
		line.Name = "Crack"
		line.Anchored = true
		line.CanCollide = false
		line.CanQuery = false
		line.CanTouch = false
		line.CastShadow = false
		line.Color = Color3.fromRGB(70, 76, 80)
		line.Material = Enum.Material.SmoothPlastic
		line.Transparency = 0.35
		line.Size = Vector3.new(length, 0.06, thin + 0.04)
		local centre = Vector3.new(local0.X, local0.Y, 0) + Vector3.new(math.cos(angle), math.sin(angle), 0) * length / 2
		line.CFrame = pane.CFrame * CFrame.new(centre) * CFrame.Angles(0, 0, angle)
		line.Parent = pane
	end
	local ids = Sounds.Glass.Ids
	if #ids > 0 then
		local sound = Instance.new("Sound")
		sound.SoundId = Sounds.asset(ids[rng:NextInteger(1, #ids)])
		sound.Volume = Sounds.Glass.Volume * 0.45
		sound.PlaybackSpeed = rng:NextNumber(1.35, 1.5)
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = 8
		sound.RollOffMaxDistance = 100
		sound.Parent = pane
		sound:Play()
	end
end

-- What a hit does to glass (FREDO): fists crack it first and break it on the second hit;
-- the Breaker smashes it at once; a bullet smashes it 85% of the time and cracks it 15%
-- (a cracked pane always smashes on the next hit). Returns true if the pane is gone.
Breakables.GunCrackChance = 0.15
function Breakables.hit(pane: BasePart, hitPoint: Vector3, direction: Vector3, by: string): boolean
	if pane:GetAttribute("Broken") then
		return true
	end
	if not pane:GetAttribute("Cracked") then
		local cracks = by == "Fists" or (by == "Gun" and rng:NextNumber() < Breakables.GunCrackChance)
		if cracks then
			crack(pane, hitPoint)
			return false
		end
	end
	Breakables.shatter(pane, hitPoint, direction)
	return true
end

-- Raycasts like workspace:Raycast, but breaks (or cracks) any glass in the way and keeps going.
function Breakables.raycast(origin: Vector3, vector: Vector3, params: RaycastParams): RaycastResult?
	local direction = vector.Unit
	local remaining = vector.Magnitude
	local from = origin
	for _ = 1, 6 do
		local result = workspace:Raycast(from, direction * remaining, params)
		if result and Breakables.isBreakable(result.Instance) then
			Breakables.hit(result.Instance :: BasePart, result.Position, direction, "Gun")
			local travelled = (result.Position - from).Magnitude + 0.05
			remaining -= travelled
			from = result.Position + direction * 0.05
			if remaining <= 0 then
				return nil
			end
		else
			return result
		end
	end
	return nil
end

return Breakables
