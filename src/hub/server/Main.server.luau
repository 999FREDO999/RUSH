--!strict
-- Starts the lobby server: builds each player's stage, handles the Locker, and runs the
-- matchmaking queue.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local LobbyStage = require(script.Parent.LobbyStage)
local Queue = require(script.Parent.Queue)

-- One Studio place per project: Rojo doesn't remove scripts from a project you connected
-- to earlier, so warn if this place still has the other place's scripts in it.
if game:GetService("ServerScriptService"):FindFirstChild("Match") then
	warn("[RUSH] This place also contains Match scripts from an earlier Rojo connection. Both are running at once. Open a fresh Baseplate for the Hub (lobby) instead (see docs/PUBLISHING.md).")
end

print(`[{Config.GameName}] Lobby server starting (v{Config.Version}).`)

LobbyStage.init()
Queue.start()

Remotes.get("Equip").OnServerEvent:Connect(LobbyStage.equip)
