--!strict
-- Every item in a match: weapons, heals and ammo, plus rarities and the loot table.
-- All weapon names are original to RUSH.

local Items = {}

---------------------------------------------------------------------------
-- Rarities (design doc: grey, green, blue, purple)
-- Damage and Reload multiply the weapon's base numbers.
---------------------------------------------------------------------------

export type Rarity = {
	Name: string,
	Color: Color3,
	Damage: number,
	Reload: number,
	Weight: number,
}

Items.Rarities = {
	{ Name = "Common", Color = Color3.fromRGB(176, 176, 176), Damage = 1.00, Reload = 1.00, Weight = 50 },
	{ Name = "Uncommon", Color = Color3.fromRGB(86, 200, 86), Damage = 1.06, Reload = 0.95, Weight = 30 },
	{ Name = "Rare", Color = Color3.fromRGB(70, 140, 255), Damage = 1.12, Reload = 0.90, Weight = 15 },
	{ Name = "Epic", Color = Color3.fromRGB(176, 90, 240), Damage = 1.20, Reload = 0.85, Weight = 5 },
	-- Never rolled: exactly LegendaryPerGame of these are placed each match (Loot.spawnFromSpots).
	{ Name = "Legendary", Color = Color3.fromRGB(232, 172, 52), Damage = 1.28, Reload = 0.78, Weight = 0 },
} :: { Rarity }

Items.Legendary = 5
Items.LegendaryPerGame = { Min = 2, Max = 3 }

function Items.getRarity(index: number?): Rarity
	return Items.Rarities[index or 1] or Items.Rarities[1]
end

---------------------------------------------------------------------------
-- Item definitions
--   Kind "Melee": the starting tool, never dropped.
--   Kind "Gun":   Damage is per bullet (per pellet for the shotgun). FireDelay = seconds between shots.
--                 Spread is in degrees. Range is in studs.
--   Kind "Heal" / "Shield": stack in one slot.
--   Kind "Ammo":  goes into your ammo pockets, not a slot.
---------------------------------------------------------------------------

Items.Defs = {
	Breaker = {
		Kind = "Melee",
		DisplayName = "Breaker",
		Damage = 20,
		FireDelay = 0.5,
		Range = 10,
		Size = Vector3.new(0.4, 0.4, 3),
		Color = Color3.fromRGB(120, 85, 60),
	},

	-- Used when you have nothing selected: click to punch.
	Fists = {
		Kind = "Melee",
		DisplayName = "Fists",
		Damage = 12,
		FireDelay = 0.45,
		Range = 7,
		Size = Vector3.new(1, 1, 1),
	},

	Sparrow = {
		Kind = "Gun",
		DisplayName = "Sparrow Pistol",
		AmmoType = "Light",
		Damage = 24,
		HeadMultiplier = 1.5,
		FireDelay = 0.22,
		Automatic = false,
		Pellets = 1,
		Spread = 1.2,
		Range = 600,
		MagSize = 12,
		ReloadTime = 1.3,
		Size = Vector3.new(0.4, 0.8, 1.4),
	},

	Ranger = {
		Kind = "Gun",
		DisplayName = "Ranger Rifle",
		AmmoType = "Medium",
		Damage = 26,
		HeadMultiplier = 1.5,
		FireDelay = 0.13,
		Automatic = true,
		Pellets = 1,
		Spread = 2.0,
		Range = 900,
		MagSize = 30,
		ReloadTime = 2.2,
		Size = Vector3.new(0.4, 0.9, 3),
	},

	Thumper = {
		Kind = "Gun",
		DisplayName = "Thumper Shotgun",
		AmmoType = "Shells",
		Damage = 11,
		HeadMultiplier = 1.25,
		FireDelay = 0.9,
		Automatic = false,
		Pellets = 8,
		Spread = 6,
		Range = 110,
		-- Close-range gun (FREDO: far too strong far away): full damage up to 18 studs,
		-- fading to 12% by 60 studs and beyond.
		FalloffStart = 18,
		FalloffEnd = 60,
		FalloffMin = 0.12,
		MagSize = 5,
		ReloadTime = 3.5,
		Size = Vector3.new(0.5, 0.8, 2.6),
	},

	Bandage = {
		Kind = "Heal",
		DisplayName = "Bandage",
		Amount = 15,
		Cap = 75, -- bandages can't heal you above 75 health
		UseTime = 2.5,
		MaxStack = 15,
		PickupCount = 5,
		Size = Vector3.new(1, 0.6, 1),
		Color = Color3.fromRGB(240, 240, 240),
	},

	-- Armour (replaces shields, FREDO): found in matches, worn at once (no slot). The helmet
	-- soaks part of head hits, the chest plate part of body hits, until it breaks.
	-- Your Locker camo paints it (Cosmetics.wearHelmet / wearChestPlate).
	Helmet1 = { Kind = "Armor", Slot = "Helmet", Level = 1, DisplayName = "Helmet Lv.1", Size = Vector3.new(1.4, 1, 1.5), Color = Color3.fromRGB(120, 130, 110) },
	Helmet2 = { Kind = "Armor", Slot = "Helmet", Level = 2, DisplayName = "Helmet Lv.2", Size = Vector3.new(1.4, 1, 1.5), Color = Color3.fromRGB(90, 140, 210) },
	Helmet3 = { Kind = "Armor", Slot = "Helmet", Level = 3, DisplayName = "Helmet Lv.3", Size = Vector3.new(1.4, 1, 1.5), Color = Color3.fromRGB(176, 90, 240) },
	Chest1 = { Kind = "Armor", Slot = "Chest", Level = 1, DisplayName = "Chest Plate Lv.1", Size = Vector3.new(2, 2.2, 0.8), Color = Color3.fromRGB(120, 130, 110) },
	Chest2 = { Kind = "Armor", Slot = "Chest", Level = 2, DisplayName = "Chest Plate Lv.2", Size = Vector3.new(2, 2.2, 0.8), Color = Color3.fromRGB(90, 140, 210) },
	Chest3 = { Kind = "Armor", Slot = "Chest", Level = 3, DisplayName = "Chest Plate Lv.3", Size = Vector3.new(2, 2.2, 0.8), Color = Color3.fromRGB(176, 90, 240) },

	ShieldCell = {
		Kind = "Shield",
		DisplayName = "Shield Cell",
		Amount = 25,
		Cap = 100,
		UseTime = 3,
		MaxStack = 6,
		PickupCount = 2,
		Size = Vector3.new(0.8, 1.2, 0.8),
		Color = Color3.fromRGB(70, 170, 255),
	},

	LightAmmo = {
		Kind = "Ammo",
		DisplayName = "Light Ammo",
		AmmoType = "Light",
		Amount = 60,
		Size = Vector3.new(1.8, 1.2, 1.2),
		Color = Color3.fromRGB(220, 200, 120),
	},

	MediumAmmo = {
		Kind = "Ammo",
		DisplayName = "Medium Ammo",
		AmmoType = "Medium",
		Amount = 60,
		Size = Vector3.new(1.8, 1.2, 1.2),
		Color = Color3.fromRGB(110, 140, 90),
	},

	-- Very rare. Opens a locked house (see server/Doors.luau). Doesn't use a slot,
	-- and is lost when the match ends (bought lockpicks are saved separately).
	Lockpick = {
		Kind = "Lockpick",
		DisplayName = "Lockpick",
		Size = Vector3.new(1.4, 0.4, 0.8),
		Color = Color3.fromRGB(190, 165, 90),
	},

	Shells = {
		Kind = "Ammo",
		DisplayName = "Shells",
		AmmoType = "Shells",
		Amount = 16,
		Size = Vector3.new(1.8, 1.2, 1.2),
		Color = Color3.fromRGB(200, 80, 60),
	},
} :: { [string]: any }

-- Which pickup gives which ammo type.
Items.AmmoPickupFor = {
	Light = "LightAmmo",
	Medium = "MediumAmmo",
	Shells = "Shells",
} :: { [string]: string }

-- The most ammo of each type you can carry.
Items.AmmoMax = {
	Light = 360,
	Medium = 360,
	Shells = 80,
} :: { [string]: number }

-- A gun picked up off the floor for the first time also drops this many magazines'
-- worth of spare ammo straight into your pockets.
Items.SpareMagsWithGun = 2

Items.AmmoTypes = { "Light", "Medium", "Shells" }

-- How many slots you have for weapons and heals (the Breaker doesn't use one).
Items.MaxSlots = 8

---------------------------------------------------------------------------
-- Floor loot table. Weights are relative chances.
---------------------------------------------------------------------------

Items.LootCategories = {
	{ Kind = "Weapon", Weight = 34 },
	{ Kind = "Ammo", Weight = 28 },
	{ Kind = "Bandage", Weight = 16 },
	{ Kind = "Armor", Weight = 22 }, -- FREDO: armour must turn up often (was 11)
	{ Kind = "Nothing", Weight = 6 },
}

-- Chance that a loot spot ALSO gets a lockpick (very rare), by the spot's tier.
Items.LockpickChance = { low = 0.006, medium = 0.01, high = 0.015, vault = 0 } :: { [string]: number }
-- The most found lockpicks you can carry in a match.
Items.MaxFoundLockpicks = 3

Items.WeaponWeights = {
	{ Id = "Sparrow", Weight = 40 },
	{ Id = "Ranger", Weight = 30 },
	{ Id = "Thumper", Weight = 30 },
}

-- Armour levels: how much it can take before breaking, and how much of each hit it soaks.
Items.ArmorStats = {
	Helmet = { { Durability = 40, Absorb = 0.30 }, { Durability = 60, Absorb = 0.40 }, { Durability = 80, Absorb = 0.55 } },
	Chest = { { Durability = 50, Absorb = 0.30 }, { Durability = 75, Absorb = 0.40 }, { Durability = 100, Absorb = 0.55 } },
}
-- Chance of each level when armour is found, by loot spot tier (vault spots give better).
Items.ArmorLevelWeights = {
	low = { 70, 25, 5 },
	medium = { 55, 35, 10 },
	high = { 40, 40, 20 },
	vault = { 15, 45, 40 },
}

function Items.armorId(slot: string, level: number): string
	return `{slot}{math.clamp(level, 1, 3)}`
end

-- Damage multiplier at a distance, for guns with FalloffStart/FalloffEnd (the shotgun).
function Items.falloff(def: any, distance: number): number
	local start, finish = def.FalloffStart, def.FalloffEnd
	if not start or not finish then
		return 1
	end
	local t = math.clamp((distance - start) / math.max(finish - start, 1), 0, 1)
	return 1 - t * (1 - (def.FalloffMin or 0))
end

-- Picks one entry from a list of { Weight = n } tables.
function Items.pickWeighted<T>(list: { T }, rng: Random): T
	local total = 0
	for _, entry in list do
		total += (entry :: any).Weight
	end
	local roll = rng:NextNumber() * total
	for _, entry in list do
		roll -= (entry :: any).Weight
		if roll <= 0 then
			return entry
		end
	end
	return list[#list]
end

-- Picks a rarity index (1 to 4). Bonus > 0 shifts the odds toward better loot.
-- Better spots (bonus > 0) lean a little toward rarer guns, mostly the top tiers, but the
-- order always holds: Common is always the most common, then Uncommon, Rare, Epic (FREDO).
local BONUS_SHARE = { 0, 0.15, 0.35, 0.6 }
function Items.rollRarity(rng: Random, bonus: number): number
	local weighted = {}
	local previous = math.huge
	for index, rarity in Items.Rarities do
		if rarity.Weight <= 0 then
			continue -- Legendary is placed, never rolled
		end
		local weight = rarity.Weight * (1 + bonus * (BONUS_SHARE[index] or 0.6))
		-- Each tier stays clearly rarer than the one below it.
		weight = math.min(weight, previous * 0.85)
		previous = weight
		table.insert(weighted, { Index = index, Weight = weight })
	end
	return Items.pickWeighted(weighted, rng).Index
end

return Items
