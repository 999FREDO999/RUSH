--!strict
-- Arms up on the glider's bar while anyone glides down (their "Gliding" attribute),
-- the same pose the lobby shows for gliders. Uses the shared Emotes pose blending.

if workspace:GetAttribute("RushPlace") == "Hub" then
	return
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Emotes = require(ReplicatedStorage.Shared.Emotes)

local v = Vector3.new
local POSE = {
	RightShoulder = v(0, 0, 168),
	LeftShoulder = v(0, 0, -168),
	RightElbow = v(0, 0, 8),
	LeftElbow = v(0, 0, -8),
	RightHip = v(-12, 0, 0),
	LeftHip = v(-12, 0, 0),
}

local weights: { [Model]: number } = {}

RunService.Heartbeat:Connect(function(dt: number)
	for _, other in Players:GetPlayers() do
		local character = other.Character
		if character then
			local target = if other:GetAttribute("Gliding") == true then 1 else 0
			local current = weights[character] or 0
			if current ~= target then
				current += math.clamp(target - current, -dt * 5, dt * 5)
				weights[character] = current
				Emotes.hold(character, POSE :: any, current)
			end
		end
	end
	for character in weights do
		if character.Parent == nil then
			weights[character] = nil
		end
	end
end)
