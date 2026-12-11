--!strict
-- Levels from XP. Shared, so the lobby screen and the servers agree.
-- The numbers live in Config.Progression.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Progression = {}

-- XP needed to go from this level to the next.
function Progression.needed(level: number): number
	local p = Config.Progression
	return math.min(p.FirstLevel + (level - 1) * p.ExtraPerLevel, p.MaxPerLevel)
end

-- Turns total XP into (level, XP into this level, XP this level needs).
function Progression.fromXP(totalXP: number): (number, number, number)
	local level = 1
	local left = math.max(0, math.floor(totalXP))
	while left >= Progression.needed(level) do
		left -= Progression.needed(level)
		level += 1
	end
	return level, left, Progression.needed(level)
end

-- XP for one match.
function Progression.matchXP(placement: number, kills: number, won: boolean): number
	local xp = Config.Progression.XP
	local total = xp.Finish + kills * xp.Elimination
	if won then
		total += xp.Win + xp.Top5
	elseif placement <= 5 then
		total += xp.Top5
	elseif placement <= 10 then
		total += xp.Top10
	elseif placement <= 25 then
		total += xp.Top25
	end
	return total
end

return Progression
