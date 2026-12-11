--!strict
-- Starts the lobby server: builds each player's stage, handles the Locker, and runs the
-- matchmaking queue.

-- Rojo marks each Studio place with the project it was last connected to. Rojo never
-- deletes scripts from an earlier connection, so if this place is now the Match,
-- these leftover Hub scripts switch themselves off.
if workspace:GetAttribute("RushPlace") == "Match" then
	warn("[RUSH] Leftover Hub scripts found in the Match place. They are switched off. (Safe to delete ServerScriptService > Hub.)")
	return
end

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local LobbyStage = require(script.Parent.LobbyStage)
local Queue = require(script.Parent.Queue)

print(`[{Config.GameName}] Lobby server starting (v{Config.Version}).`)

LobbyStage.init()
Queue.start()

Remotes.get("Equip").OnServerEvent:Connect(LobbyStage.equip)
