--!strict
-- Damage, armour and who gets credit for an elimination.
-- Only the server changes health, so nobody can cheat it in.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchConfig = require(ReplicatedStorage.Shared.MatchConfig)
local Items = require(ReplicatedStorage.Shared.Items)

local Combat = {}

-- Player damage only counts during the drop and the match itself, not in the warm-up.
local function damageCounts(): boolean
	local matchState = ReplicatedStorage:FindFirstChild("MatchState")
	local state = matchState and matchState:GetAttribute("State")
	return state == "Drop" or state == "Live"
end

export type DamageResult = {
	Dealt: number,
	Eliminated: boolean,
	Armor: boolean?, -- some of the hit landed on armour
	ArmorBroke: boolean?, -- and it broke
}

-- Armour lives as attributes on the player (or on a bot's model):
--   HelmetLevel / HelmetHP and ChestLevel / ChestHP (level 0 = none).
-- The helmet takes head hits, the chest plate everything else. Each soaks a share of the
-- hit (Items.ArmorStats) and loses that much durability; at 0 it breaks and is gone.
local function soak(holder: Instance, amount: number, isHead: boolean?, result: DamageResult): number
	local slot = if isHead then "Helmet" else "Chest"
	local level = (holder:GetAttribute(slot .. "Level") :: number?) or 0
	local hp = (holder:GetAttribute(slot .. "HP") :: number?) or 0
	if level <= 0 or hp <= 0 then
		return amount
	end
	local stats = Items.ArmorStats[slot][level]
	local absorbed = math.min(amount * stats.Absorb, hp)
	hp -= absorbed
	result.Armor = true
	if hp <= 0.01 then
		holder:SetAttribute(slot .. "Level", 0)
		holder:SetAttribute(slot .. "HP", 0)
		result.ArmorBroke = true
	else
		holder:SetAttribute(slot .. "HP", hp)
	end
	return amount - absorbed
end

-- Gives (or replaces) a piece of armour.
function Combat.setArmor(holder: Instance, slot: string, level: number, hp: number?)
	holder:SetAttribute(slot .. "Level", level)
	holder:SetAttribute(slot .. "HP", if level > 0 then (hp or Items.ArmorStats[slot][level].Durability) else 0)
end

-- Deals damage to a character. attacker is nil for storm damage.
-- ignoreShield (armour) is used by the storm, which hurts health directly. isHead picks
-- the helmet instead of the chest plate.
function Combat.damage(humanoid: Humanoid, amount: number, attacker: Player?, weaponName: string?, ignoreShield: boolean?, isHead: boolean?): DamageResult
	local result: DamageResult = { Dealt = 0, Eliminated = false }
	if humanoid.Health <= 0 or amount <= 0 then
		return result
	end

	local character = humanoid.Parent
	local victim = character and Players:GetPlayerFromCharacter(character)

	if victim then
		if victim == attacker then
			return result
		end
		if victim:GetAttribute("Alive") ~= true or victim:GetAttribute("OnCarrier") == true then
			return result
		end
		if attacker and not damageCounts() then
			return result
		end

		local remaining = amount
		if not ignoreShield then
			remaining = soak(victim, remaining, isHead, result)
		end

		if attacker then
			victim:SetAttribute("LastBot", nil)
			victim:SetAttribute("LastAttackerId", attacker.UserId)
			victim:SetAttribute("LastAttackTime", os.clock())
			victim:SetAttribute("LastWeapon", weaponName or "")
		end

		local before = humanoid.Health
		humanoid.Health = math.max(before - remaining, 0)
		result.Dealt = amount
		result.Eliminated = humanoid.Health <= 0
		return result
	end

	-- A bot (see Bots.luau): has a shield like a player, and remembers who hit it.
	if character and character:GetAttribute("Bot") then
		if not damageCounts() then
			return result
		end
		local remaining = amount
		if not ignoreShield then
			remaining = soak(character, remaining, isHead, result)
		end
		if attacker then
			character:SetAttribute("LastAttackerId", attacker.UserId)
			character:SetAttribute("LastBotAttacker", nil)
			character:SetAttribute("LastAttackTime", os.clock())
			character:SetAttribute("LastWeapon", weaponName or "")
		end
		humanoid.Health = math.max(humanoid.Health - remaining, 0)
		result.Dealt = amount
		result.Eliminated = humanoid.Health <= 0
		return result
	end

	-- Not a player: a practice dummy. Always takes damage.
	if character and character:GetAttribute("PracticeDummy") then
		local before = humanoid.Health
		humanoid.Health = math.max(before - amount, 0)
		result.Dealt = amount
		result.Eliminated = humanoid.Health <= 0
	end
	return result
end

-- Damage dealt by a bot. Remembers the bot's name so the kill feed can credit it.
function Combat.botDamage(humanoid: Humanoid, amount: number, botName: string, weaponName: string): DamageResult
	local character = humanoid.Parent
	if character and character:GetAttribute("Bot") then
		character:SetAttribute("LastAttackerId", nil)
		character:SetAttribute("LastBotAttacker", botName)
		character:SetAttribute("LastAttackTime", os.clock())
		character:SetAttribute("LastWeapon", weaponName)
		return Combat.damage(humanoid, amount, nil, weaponName)
	end
	local victim = character and Players:GetPlayerFromCharacter(character)
	if victim and victim:GetAttribute("Alive") == true and damageCounts() then
		victim:SetAttribute("LastAttackerId", nil)
		victim:SetAttribute("LastBot", botName)
		victim:SetAttribute("LastAttackTime", os.clock())
		victim:SetAttribute("LastWeapon", weaponName)
		return Combat.damage(humanoid, amount, nil, weaponName)
	end
	return { Dealt = 0, Eliminated = false }
end

-- The bot that last hit a player, if recent enough (nil otherwise).
function Combat.getBotKiller(victim: Player): (string?, string?)
	local bot = victim:GetAttribute("LastBot") :: string?
	local attackTime = victim:GetAttribute("LastAttackTime") :: number?
	if not bot or not attackTime or os.clock() - attackTime > MatchConfig.KillCreditSeconds then
		return nil, nil
	end
	return bot, victim:GetAttribute("LastWeapon") :: string?
end

-- Who gets credit when a player is eliminated: the last player who hit them,
-- if that was recent enough. Returns nil if nobody (for example, only the storm).
function Combat.getKiller(victim: Player): (Player?, string?)
	local attackerId = victim:GetAttribute("LastAttackerId") :: number?
	local attackTime = victim:GetAttribute("LastAttackTime") :: number?
	if not attackerId or not attackTime then
		return nil, nil
	end
	if os.clock() - attackTime > MatchConfig.KillCreditSeconds then
		return nil, nil
	end
	local killer = Players:GetPlayerByUserId(attackerId)
	if killer == victim then
		return nil, nil
	end
	return killer, victim:GetAttribute("LastWeapon") :: string?
end

function Combat.clearAttacker(player: Player)
	player:SetAttribute("LastAttackerId", nil)
	player:SetAttribute("LastAttackTime", nil)
	player:SetAttribute("LastWeapon", nil)
	player:SetAttribute("LastBot", nil)
end

return Combat
