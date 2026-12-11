--!strict
-- Starts the lobby server: builds each player's stage, handles the Locker, and runs the
-- matchmaking queue.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local LobbyStage = require(script.Parent.LobbyStage)
local Queue = require(script.Parent.Queue)

print(`[{Config.GameName}] Lobby server starting (v{Config.Version}).`)

LobbyStage.init()
Queue.start()

Remotes.get("Equip").OnServerEvent:Connect(LobbyStage.equip)
