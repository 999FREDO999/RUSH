--!strict
-- Sync test. If you see this message in Studio's Output window when you press Play,
-- Rojo is working and code from GitHub is reaching Studio. Safe to delete later.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

print(`[{Config.GameName}] Hub server is running (v{Config.Version}). Rojo sync works!`)
