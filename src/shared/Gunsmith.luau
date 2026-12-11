--!strict
-- The Gunsmith: attachments for each gun type, set up in the lobby Locker.
-- Your build is put on every gun of that type you pick up in a match, so you still loot
-- your guns, but they handle the way you like.
--
-- Fairness: every attachment is a trade-off (better at one thing, worse at another), and
-- none changes damage. A brand-new player with a plain gun still has a fair fight.
--
-- Unlocking: each gun type has its own mastery. Eliminations with that gun earn mastery
-- points, and each mastery level unlocks the next attachment for free. Or buy one early
-- with coins.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Items = require(ReplicatedStorage.Shared.Items)

local Gunsmith = {}

-- Guns you can build, in the order the Gunsmith shows them.
Gunsmith.Guns = { "Sparrow", "Ranger", "Thumper" }

-- The attachment slots, in the order the Gunsmith shows them.
Gunsmith.Slots = { "Barrel", "Magazine", "Grip" }
Gunsmith.SlotNames = { Barrel = "BARREL", Magazine = "MAGAZINE", Grip = "GRIP" }

export type Attachment = {
	Id: string,
	Name: string,
	Slot: string,
	-- Multiplies the gun's numbers (Items.Defs). Lower FireDelay = faster firing.
	Effects: { [string]: number },
	-- Short text for the card: what's better (Good) and what's worse (Bad).
	Good: string,
	Bad: string,
	Mastery: number, -- unlocked for free at this gun level (Gun XP)
	Coins: number, -- or bought early for this many coins
}

-- The same attachments exist for every gun; each gun unlocks its own copies.
Gunsmith.Attachments = {
	{
		Id = "QuickMag",
		Name = "Quick Mag",
		Slot = "Magazine",
		Effects = { ReloadTime = 0.8, MagSize = 0.8 },
		Good = "20% faster reload",
		Bad = "20% smaller mag",
		Mastery = 3,
		Coins = 750,
	},
	{
		Id = "LightGrip",
		Name = "Light Grip",
		Slot = "Grip",
		Effects = { ReloadTime = 0.9, Spread = 1.12 },
		Good = "10% faster reload",
		Bad = "12% more spread",
		Mastery = 5,
		Coins = 750,
	},
	{
		Id = "ShortBarrel",
		Name = "Short Barrel",
		Slot = "Barrel",
		Effects = { FireDelay = 0.93, Range = 0.8, Spread = 1.1 },
		Good = "7% faster firing",
		Bad = "20% less range, 10% more spread",
		Mastery = 7,
		Coins = 1000,
	},
	{
		Id = "ExtendedMag",
		Name = "Extended Mag",
		Slot = "Magazine",
		Effects = { MagSize = 1.4, ReloadTime = 1.2 },
		Good = "40% bigger mag",
		Bad = "20% slower reload",
		Mastery = 10,
		Coins = 1000,
	},
	{
		Id = "SteadyGrip",
		Name = "Steady Grip",
		Slot = "Grip",
		Effects = { Spread = 0.82, ReloadTime = 1.1 },
		Good = "18% less spread",
		Bad = "10% slower reload",
		Mastery = 13,
		Coins = 1250,
	},
	{
		Id = "LongBarrel",
		Name = "Long Barrel",
		Slot = "Barrel",
		Effects = { Range = 1.25, Spread = 0.88, FireDelay = 1.08 },
		Good = "25% more range, 12% less spread",
		Bad = "8% slower firing",
		Mastery = 16,
		Coins = 1250,
	},
} :: { Attachment }

-- Gun XP (called "mastery" in the code and saved data): each gun type levels up on its own.
-- Gun XP needed to reach each level (level 1 = 0). An elimination with a gun gives
-- MasteryPerElimination Gun XP to that gun; winning gives more to every gun type you hold.
-- 20 levels; the last attachment unlocks at level 16, and max level takes about 230 eliminations.
Gunsmith.MasteryLevels = (function(): { number }
	local levels, total = { 0 }, 0
	for step = 3, 21 do
		total += step * 100
		table.insert(levels, total)
	end
	return levels
end)()
Gunsmith.MasteryPerElimination = 100
Gunsmith.MasteryForWin = 300 -- for every gun type you're holding when you win
Gunsmith.MaxMastery = #Gunsmith.MasteryLevels

export type Build = { [string]: string } -- Slot = attachment Id (missing = stock)

function Gunsmith.find(id: any): Attachment?
	for _, attachment in Gunsmith.Attachments do
		if attachment.Id == id then
			return attachment
		end
	end
	return nil
end

function Gunsmith.isGun(gunId: any): boolean
	return type(gunId) == "string" and table.find(Gunsmith.Guns, gunId) ~= nil
end

-- Gun id from its name in the kill feed ("Ranger Rifle" -> "Ranger").
function Gunsmith.gunFromName(name: string?): string?
	for _, gunId in Gunsmith.Guns do
		local def = Items.Defs[gunId]
		if def and def.DisplayName == name then
			return gunId
		end
	end
	return nil
end

-- Mastery level for a number of points, plus progress to the next level (0-1).
function Gunsmith.masteryLevel(points: number): (number, number)
	local level = 1
	for index, needed in Gunsmith.MasteryLevels do
		if points >= needed then
			level = index
		end
	end
	if level >= Gunsmith.MaxMastery then
		return level, 1
	end
	local from = Gunsmith.MasteryLevels[level]
	local to = Gunsmith.MasteryLevels[level + 1]
	return level, (points - from) / (to - from)
end

-- Is this attachment unlocked for this gun? (by mastery, or bought: unlocks["Gun:Id"])
function Gunsmith.unlocked(unlocks: { [string]: boolean }, mastery: { [string]: number }, gunId: string, id: string): boolean
	local attachment = Gunsmith.find(id)
	if not attachment then
		return false
	end
	if unlocks[`{gunId}:{id}`] then
		return true
	end
	local level = Gunsmith.masteryLevel(mastery[gunId] or 0)
	return level >= attachment.Mastery
end

-- Turns a build into a short text for a Tool attribute: "LongBarrel,ExtendedMag".
function Gunsmith.encode(build: Build?): string
	local parts = {}
	if build then
		for _, slot in Gunsmith.Slots do
			local id = build[slot]
			if id and Gunsmith.find(id) then
				table.insert(parts, id)
			end
		end
	end
	return table.concat(parts, ",")
end

local defCache: { [string]: any } = {}

-- The numbers for one gun with these attachments (text from Gunsmith.encode).
function Gunsmith.stats(gunId: string, encoded: string?): any
	local base = Items.Defs[gunId]
	if not base or base.Kind ~= "Gun" or not encoded or encoded == "" then
		return base
	end
	local cacheKey = `{gunId}|{encoded}`
	local cached = defCache[cacheKey]
	if cached then
		return cached
	end
	local def: { [string]: any } = table.clone(base)
	for _, id in string.split(encoded, ",") do
		local attachment = Gunsmith.find(id)
		if attachment then
			for stat, factor in attachment.Effects do
				local value = def[stat]
				if type(value) == "number" then
					def[stat] = value * factor
				end
			end
		end
	end
	def.MagSize = math.max(1, math.floor((def.MagSize :: number) + 0.5))
	def.Attachments = encoded
	defCache[cacheKey] = def
	return def
end

-- The numbers for a Tool in a match: its gun type with the build its holder put on it.
function Gunsmith.defFor(tool: Instance?): any
	if not tool then
		return nil
	end
	local itemId = tool:GetAttribute("ItemId")
	if type(itemId) ~= "string" then
		return nil
	end
	return Gunsmith.stats(itemId, tool:GetAttribute("Build") :: string?)
end

return Gunsmith
