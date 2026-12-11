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

print(`[{Config.GameName}] Match server starting (v{Config.Version}).`)

local spots = MapBuilder.build()
Weapons.init()
Dummies.spawn()
Match.start(spots)
