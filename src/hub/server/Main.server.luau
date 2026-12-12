--!strict
-- Starts the lobby server: saved data and the Store, each player's stage, and the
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

local LobbyLighting = require(script.Parent.LobbyLighting)
local LobbyStage = require(script.Parent.LobbyStage)
local PlayerSettings = require(script.Parent.PlayerSettings)
local Queue = require(script.Parent.Queue)
local Shop = require(script.Parent.Shop)

print(`[{Config.GameName}] Lobby server starting (v{Config.Version}).`)

LobbyLighting.apply()
Shop.init()
PlayerSettings.init()
LobbyStage.init(Shop.loadPlayer)
Queue.start()
