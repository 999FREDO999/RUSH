--!strict
-- Sync test, client side. Prints once for each player who joins.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

print(`[{Config.GameName}] Hub client loaded for {Players.LocalPlayer.Name}.`)
