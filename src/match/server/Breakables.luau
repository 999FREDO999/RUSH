--!strict
-- Things that break when shot: for now, glass windows.
-- A window part has the attribute Breakable = "Glass" (see Map/Kit.luau, Kit.glass).
-- When a bullet or a melee swing hits one, it shatters into falling shards and is gone,
-- and the bullet carries on through.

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

-- Raycasts like workspace:Raycast, but smashes any glass in the way and keeps going.
function Breakables.raycast(origin: Vector3, vector: Vector3, params: RaycastParams): RaycastResult?
	local direction = vector.Unit
	local remaining = vector.Magnitude
	local from = origin
	for _ = 1, 6 do
		local result = workspace:Raycast(from, direction * remaining, params)
		if result and Breakables.isBreakable(result.Instance) then
			Breakables.shatter(result.Instance :: BasePart, result.Position, direction)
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
