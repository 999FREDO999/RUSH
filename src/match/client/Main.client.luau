--!strict
-- Starts everything on the player's device: the HUD, weapon controls and the storm wall.

-- Leftover Match scripts in the Hub place switch themselves off (see the server Main script).
if workspace:GetAttribute("RushPlace") == "Hub" then
	return
end

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Config = require(ReplicatedStorage.Shared.Config)

local Hud = require(script.Parent.Hud)
local WeaponInput = require(script.Parent.WeaponInput)
local StormWall = require(script.Parent.StormWall)

Hud.start()
WeaponInput.start()
StormWall.start()

print(`[{Config.GameName}] Match client ready for {Players.LocalPlayer.Name}.`)
