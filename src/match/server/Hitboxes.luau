--!strict
-- One hitbox for every character (FREDO, 2026-12-12): whatever the skin's height, build or
-- gender, bullets hit the same invisible shape, so no character is easier or harder to hit.
--
-- Shots are traced through the world WITHOUT the characters' own parts (meshes, hair,
-- backpacks, helmets), then tested against this standard shape, worked out from where the
-- character's feet are and which way it faces:
--   body: a box 2.2 wide, 1.4 deep, from the feet up to the neck (4.1 studs)
--   head: a ball 0.72 across the radius, centred 4.75 studs above the feet
-- Crouching shrinks both heights. Leaning players use Lean's leaned head and chest spots.

local Players = game:GetService("Players")

local Lean = require(script.Parent.Lean)

local Hitboxes = {}

Hitboxes.BodyWidth = 2.2
Hitboxes.BodyDepth = 1.4
Hitboxes.BodyHeight = 4.1
Hitboxes.HeadHeight = 4.75
Hitboxes.HeadRadius = 0.72
Hitboxes.CrouchScale = 0.72

-- Folders in Workspace that hold non-player characters (test bots, practice dummies).
local NPC_FOLDERS = { "Bots", "PracticeDummies" }

export type Target = {
	Model: Model,
	Humanoid: Humanoid,
	Root: BasePart,
}

-- Every living character that can be shot, except the shooter.
function Hitboxes.targets(shooter: Model?): { Target }
	local list: { Target } = {}
	local function add(model: Instance?)
		if not model or model == shooter or not model:IsA("Model") then
			return
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local root = model:FindFirstChild("HumanoidRootPart")
		if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
			table.insert(list, { Model = model, Humanoid = humanoid, Root = root })
		end
	end
	for _, player in Players:GetPlayers() do
		add(player.Character)
	end
	for _, name in NPC_FOLDERS do
		local folder = workspace:FindFirstChild(name)
		if folder then
			for _, child in folder:GetChildren() do
				add(child)
			end
		end
	end
	return list
end

-- Models a world ray should pass through (so only the standard hitboxes count).
function Hitboxes.models(targets: { Target }): { Instance }
	local list: { Instance } = {}
	for _, t in targets do
		table.insert(list, t.Model)
	end
	return list
end

-- Ray (unit direction) against a ball: distance along the ray, or nil.
local function raySphere(origin: Vector3, dir: Vector3, center: Vector3, radius: number): number?
	local m = origin - center
	local b = m:Dot(dir)
	local c = m:Dot(m) - radius * radius
	if c > 0 and b > 0 then
		return nil
	end
	local disc = b * b - c
	if disc < 0 then
		return nil
	end
	return math.max(0, -b - math.sqrt(disc))
end

-- Ray (unit direction) against a box given by its CFrame and size: distance, or nil.
local function rayBox(origin: Vector3, dir: Vector3, cf: CFrame, size: Vector3): number?
	local o = cf:PointToObjectSpace(origin)
	local d = cf:VectorToObjectSpace(dir)
	local half = size / 2
	local tMin, tMax = -math.huge, math.huge
	for _, axis in { "X", "Y", "Z" } do
		local oa = (o :: any)[axis] :: number
		local da = (d :: any)[axis] :: number
		local h = (half :: any)[axis] :: number
		if math.abs(da) < 1e-6 then
			if oa < -h or oa > h then
				return nil
			end
		else
			local t1 = (-h - oa) / da
			local t2 = (h - oa) / da
			if t1 > t2 then
				t1, t2 = t2, t1
			end
			tMin = math.max(tMin, t1)
			tMax = math.min(tMax, t2)
			if tMin > tMax then
				return nil
			end
		end
	end
	if tMax < 0 then
		return nil
	end
	return math.max(tMin, 0)
end

-- The standard shape of one character right now.
function Hitboxes.shape(t: Target): (CFrame, Vector3, Vector3, number)
	local root = t.Root
	local feetY = root.Position.Y - root.Size.Y / 2 - math.max(t.Humanoid.HipHeight, 0)
	local crouch = if t.Model:GetAttribute("Crouching") then Hitboxes.CrouchScale else 1
	local bodyH = Hitboxes.BodyHeight * crouch
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(0, 0, -1)
	end
	local base = Vector3.new(root.Position.X, feetY, root.Position.Z)
	local bodyCF = CFrame.lookAt(base + Vector3.new(0, bodyH / 2, 0), base + Vector3.new(0, bodyH / 2, 0) + flat.Unit)
	local bodySize = Vector3.new(Hitboxes.BodyWidth, bodyH, Hitboxes.BodyDepth)
	local headCenter = base + Vector3.new(0, Hitboxes.HeadHeight * crouch, 0)
	return bodyCF, bodySize, headCenter, Hitboxes.HeadRadius
end

-- The nearest character a ray hits within maxDist: (humanoid, distance, headshot).
function Hitboxes.cast(origin: Vector3, dir: Vector3, maxDist: number, targets: { Target }): (Humanoid?, number, boolean)
	local bestHumanoid: Humanoid? = nil
	local best = maxDist
	local bestHead = false
	for _, t in targets do
		-- Skip anyone well away from the ray, cheaply.
		local toRoot = t.Root.Position - origin
		local along = toRoot:Dot(dir)
		if along > -4 and along < best + 4 and (toRoot - dir * along).Magnitude < 6 then
			local bodyCF, bodySize, headCenter, headRadius = Hitboxes.shape(t)
			local leanSpots = Lean.hitOffsets(t.Model) -- empty unless leaning
			-- Head first, so a shot that clips both counts as a headshot.
			local headT: number? = nil
			if #leanSpots > 0 then
				for _, spot in leanSpots do
					local hit = raySphere(origin, dir, spot.Position, spot.Radius)
					if hit and hit < best then
						if spot.IsHead then
							headT = hit
						else
							best, bestHumanoid, bestHead = hit, t.Humanoid, false
						end
					end
				end
			else
				headT = raySphere(origin, dir, headCenter, headRadius)
			end
			local bodyT = rayBox(origin, dir, bodyCF, bodySize)
			if headT and headT < best and (not bodyT or headT <= bodyT + 0.3) then
				best, bestHumanoid, bestHead = headT, t.Humanoid, true
			elseif bodyT and bodyT < best then
				best, bestHumanoid, bestHead = bodyT, t.Humanoid, false
			end
		end
	end
	return bestHumanoid, best, bestHead
end

return Hitboxes
