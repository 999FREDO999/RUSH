--!strict
-- Starts the match server: builds the island, turns on weapons, then runs rounds forever.

-- Rojo marks each Studio place with the project it was last connected to. Rojo never
-- deletes scripts from an earlier connection, so if this place is now the Hub,
-- these leftover Match scripts switch themselves off.
if workspace:GetAttribute("RushPlace") == "Hub" then
	warn("[RUSH] Leftover Match scripts found in the Hub place. They are switched off. (Safe to delete ServerScriptService > Match.)")
	return
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- The match decides when players spawn, so Roblox shouldn't spawn them by itself.
Players.CharacterAutoLoads = false

local Config = require(ReplicatedStorage.Shared.Config)

local MapBuilder = require(script.Parent.MapBuilder)
local Weapons = require(script.Parent.Weapons)
local Match = require(script.Parent.Match)
local Dummies = require(script.Parent.Dummies)

print(`[{Config.GameName}] Match server starting (v{Config.Version}).`)

local spots = MapBuilder.build()
Weapons.init()
Dummies.spawn()
Match.start(spots)
