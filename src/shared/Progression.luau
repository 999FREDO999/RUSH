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

export type XPLine = { Label: string, Detail: string?, XP: number }

-- Every action that earned XP this match, one line each, plus the total.
-- stages: storm stages the player was still alive for (optional).
function Progression.breakdown(placement: number, kills: number, won: boolean, stages: number?): ({ XPLine }, number)
	local xp = Config.Progression.XP
	local lines: { XPLine } = {}
	local function add(label: string, detail: string?, amount: number)
		if amount > 0 then
			table.insert(lines, { Label = label, Detail = detail, XP = amount })
		end
	end

	if won then
		add("Victory", "Last one standing", xp.Win)
	elseif placement <= 3 then
		add("Placement", `Top 3`, xp.Top3)
	elseif placement <= 5 then
		add("Placement", "Top 5", xp.Top5)
	elseif placement <= 10 then
		add("Placement", "Top 10", xp.Top10)
	elseif placement <= 25 then
		add("Placement", "Top 25", xp.Top25)
	end
	add("Eliminations", `x{kills}`, kills * xp.Elimination)
	if kills >= 10 then
		add("Rampage", "10+ eliminations", xp.TenKills)
	elseif kills >= 5 then
		add("Hot streak", "5+ eliminations", xp.FiveKills)
	end
	local s = math.max(0, math.floor(stages or 0))
	add("Storm survived", `{s} stage{if s == 1 then "" else "s"}`, s * xp.StormStage)
	add("Match finished", nil, xp.Finish)

	local total = 0
	for _, line in lines do
		total += line.XP
	end
	return lines, total
end

-- XP for one match.
function Progression.matchXP(placement: number, kills: number, won: boolean, stages: number?): number
	local _, total = Progression.breakdown(placement, kills, won, stages)
	return total
end

return Progression
