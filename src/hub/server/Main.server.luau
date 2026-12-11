--!strict
-- Starts the hub server: builds the hub and runs the matchmaking queue.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local HubBuilder = require(script.Parent.HubBuilder)
local Queue = require(script.Parent.Queue)

print(`[{Config.GameName}] Hub server starting (v{Config.Version}).`)

local hub = HubBuilder.build()
Queue.start()

-- Stepping on the Play pad joins the queue.
local debounce: { [Player]: number } = {}
hub.PlayPad.Touched:Connect(function(hit)
	local character = hit:FindFirstAncestorOfClass("Model")
	local player = character and Players:GetPlayerFromCharacter(character)
	if not player then
		return
	end
	if os.clock() - (debounce[player] or 0) < 2 then
		return
	end
	debounce[player] = os.clock()
	if player:GetAttribute("QueueState") == "Idle" then
		Queue.join(player)
	end
end)
Players.PlayerRemoving:Connect(function(player)
	debounce[player] = nil
end)
