--!strict
-- While anyone glides down (their "Gliding" attribute): arms straight up on the glider's
-- bar and legs kicking, the same pose the lobby shows for gliders. Set exactly (absolute),
-- so Roblox's falling animation (arms out to the sides) can't fight it.

if workspace:GetAttribute("RushPlace") == "Hub" then
	return
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Emotes = require(ReplicatedStorage.Shared.Emotes)

local v = Vector3.new
local function newPose(): { [string]: Vector3 }
	return {
		RightShoulder = v(172, 0, -4),
		LeftShoulder = v(172, 0, 4),
		RightElbow = v(4, 0, 0),
		LeftElbow = v(4, 0, 0),
		RightWrist = v(0, 0, 0),
		LeftWrist = v(0, 0, 0),
		Waist = v(0, 0, 0),
		RightHip = v(0, 0, 0),
		LeftHip = v(0, 0, 0),
		RightKnee = v(0, 0, 0),
		LeftKnee = v(0, 0, 0),
		Neck = v(6, 0, 0),
	}
end

type Entry = { Weight: number, Pose: { [string]: Vector3 }, Phase: number }
local entries: { [Model]: Entry } = {}

RunService.Heartbeat:Connect(function(dt: number)
	local clock = os.clock()
	for _, other in Players:GetPlayers() do
		local character = other.Character
		if character then
			local gliding = other:GetAttribute("Gliding") == true
			local entry = entries[character]
			if not entry and gliding then
				entry = { Weight = 0, Pose = newPose(), Phase = math.random() * 6 }
				entries[character] = entry
			end
			if entry then
				local target = if gliding then 1 else 0
				entry.Weight += math.clamp(target - entry.Weight, -dt * 5, dt * 5)
				-- Kicking legs.
				local swing = math.sin(clock * 5 + entry.Phase)
				entry.Pose.RightHip = v(10 + 28 * swing, 0, 0)
				entry.Pose.LeftHip = v(10 - 28 * swing, 0, 0)
				entry.Pose.RightKnee = v(-30 - 25 * math.max(0, -swing), 0, 0)
				entry.Pose.LeftKnee = v(-30 - 25 * math.max(0, swing), 0, 0)
				Emotes.hold(character, entry.Pose :: any, entry.Weight, true)
				if not gliding and entry.Weight <= 0.001 then
					entries[character] = nil
				end
			end
		end
	end
	for character in entries do
		if character.Parent == nil then
			entries[character] = nil
		end
	end
end)
