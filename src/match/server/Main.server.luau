--!strict
-- Starts the match server: builds the island, turns on weapons, then runs rounds forever.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- The match decides when players spawn, so Roblox shouldn't spawn them by itself.
Players.CharacterAutoLoads = false

local Config = require(ReplicatedStorage.Shared.Config)

local MapBuilder = require(script.Parent.MapBuilder)
local Weapons = require(script.Parent.Weapons)
local Match = require(script.Parent.Match)
local Dummies = require(script.Parent.Dummies)

-- One Studio place per project: Rojo doesn't remove scripts from a project you connected
-- to earlier, so warn if this place still has the other place's scripts in it.
if game:GetService("ServerScriptService"):FindFirstChild("Hub") then
	warn("[RUSH] This place also contains Hub scripts from an earlier Rojo connection. Both are running at once. Open a fresh Baseplate for the Match instead (see docs/PUBLISHING.md).")
end

print(`[{Config.GameName}] Match server starting (v{Config.Version}).`)

local spots = MapBuilder.build()
Weapons.init()
Dummies.spawn()
Match.start(spots)
