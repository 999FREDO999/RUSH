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

type Entry = { Weight: number, Phase: number }
local entries: { [Model]: Entry } = {}

RunService.Heartbeat:Connect(function(dt: number)
	local clock = os.clock()
	for _, other in Players:GetPlayers() do
		local character = other.Character
		if character then
			local gliding = other:GetAttribute("Gliding") == true
			local entry = entries[character]
			if not entry and gliding then
				entry = { Weight = 0, Phase = math.random() * 6 }
				entries[character] = entry
			end
			if entry then
				local target = if gliding then 1 else 0
				entry.Weight += math.clamp(target - entry.Weight, -dt * 5, dt * 5)
				-- The shared, animated glide pose (arms up, waist and head moving, legs kicking).
				Emotes.hold(character, Emotes.glidePose(clock, entry.Phase), entry.Weight, true)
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
