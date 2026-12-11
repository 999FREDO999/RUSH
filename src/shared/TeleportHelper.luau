--!strict
-- Moves players between the hub and match places, with retries.
-- Server only. Teleports never work inside Studio's Play test, only in the published game.

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local TeleportHelper = {}

type Pending = { Send: ({ Player }) -> (), Tries: number }
local pending: { [Player]: Pending } = {}
local MAX_TRIES = 3

local resolvedOther: number? = nil

-- The place ID to teleport to. If Config.luau has one, that is used. Otherwise the game
-- looks up the experience's places and picks the one that isn't this place, so with
-- exactly two places (Hub and Match) nobody needs to copy any IDs.
function TeleportHelper.resolvePlaceId(configured: number): number
	if configured ~= 0 or RunService:IsStudio() then
		return configured
	end
	if resolvedOther then
		return resolvedOther
	end
	local ok, err = pcall(function(): boolean
		local pages = AssetService:GetGamePlacesAsync()
		while true do
			for _, place in pages:GetCurrentPage() do
				if place.PlaceId ~= game.PlaceId then
					resolvedOther = place.PlaceId
					return true
				end
			end
			if pages.IsFinished then
				return false
			end
			pages:AdvanceToNextPageAsync()
		end
	end)
	if not ok then
		warn(`[RUSH] Couldn't look up the experience's places: {err}`)
	end
	return resolvedOther or 0
end

-- Returns false and a reason when teleporting can't work right now.
function TeleportHelper.canTeleport(placeId: number): (boolean, string?)
	if RunService:IsStudio() then
		return false, "Teleports only work in the published game, not in Studio."
	end
	if placeId == 0 then
		return false, "The other place wasn't found. Add the Match place to the experience (see docs/PUBLISHING.md)."
	end
	return true, nil
end

local function run(players: { Player }, send: ({ Player }) -> ()): boolean
	if #players == 0 then
		return true
	end
	for _, player in players do
		pending[player] = { Send = send, Tries = 1 }
	end
	for attempt = 1, MAX_TRIES do
		local ok, err = pcall(function()
			send(players)
		end)
		if ok then
			return true
		end
		warn(`[RUSH] Teleport attempt {attempt} failed: {err}`)
		task.wait(attempt * 2)
	end
	return false
end

-- Sends players to a normal (public) server of a place, e.g. back to the hub.
function TeleportHelper.teleport(placeId: number, players: { Player }): boolean
	return run(players, function(group)
		TeleportService:TeleportAsync(placeId, group)
	end)
end

-- Sends players together into a private match server made with ReserveServer.
function TeleportHelper.teleportToReserved(placeId: number, accessCode: string, players: { Player }, data: any?): boolean
	return run(players, function(group)
		TeleportService:TeleportToPrivateServer(placeId, accessCode, group, nil, data)
	end)
end

-- If one player's teleport fails after it started, try again for just that player.
TeleportService.TeleportInitFailed:Connect(function(player, result, message)
	local info = pending[player]
	if not info or info.Tries >= MAX_TRIES or result == Enum.TeleportResult.IsTeleporting then
		return
	end
	info.Tries += 1
	warn(`[RUSH] Teleport failed for {player.Name} ({result.Name}: {message}). Retrying.`)
	task.wait(2)
	pcall(function()
		info.Send({ player })
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	pending[player] = nil
end)

return TeleportHelper
