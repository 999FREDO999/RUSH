--!strict
-- Looks you can pick in the lobby Locker. They only change how you look, never how you play.
-- Each outfit recolours the body and adds gear (helmets, vests, packs...) built from parts.
-- (Owning and saving them comes with the saving system in Phase 3. For now everything is free
-- to try, and your choice lasts until you leave the game.)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Items = require(ReplicatedStorage.Shared.Items)
local Emotes = require(ReplicatedStorage.Shared.Emotes)

local Cosmetics = {}

-- A piece of gear built from parts and welded onto the character.
-- Kinds: Vest, Belt, Backpack, Helmet, Cap, Beanie, Visor, Scarf, KneePads, Gloves.
export type Gear = {
	Kind: string,
	Color: Color3,
	Material: Enum.Material?,
}

export type Outfit = {
	Id: string,
	Name: string,
	-- nil = keep your own Roblox avatar
	Head: Color3?,
	Torso: Color3?,
	Arms: Color3?,
	Legs: Color3?,
	Gear: { Gear }?,
	Rarity: string?, -- Store items: Uncommon, Rare, Epic or Legendary (sets the price)
	Price: number?, -- coins in the Store; nil = everyone has it
	PricePoints: number?, -- or Rush Points instead of coins (Legendary items)
}

export type BreakerSkin = {
	Id: string,
	Name: string,
	Color: Color3,
	Material: Enum.Material,
	Rarity: string?,
	Price: number?,
	PricePoints: number?,
}

export type Backpack = {
	Id: string,
	Name: string,
	Gear: Gear?, -- nil = no backpack
	Rarity: string?,
	Price: number?,
	PricePoints: number?,
}

-- Recolours your guns in matches. nil colours = the gun's normal look.
export type GunSkin = {
	Id: string,
	Name: string,
	Primary: Color3?,
	Secondary: Color3?,
	Material: Enum.Material?,
	Rarity: string?,
	Price: number?,
	PricePoints: number?,
}

local SKIN = Color3.fromRGB(214, 172, 136)
local FABRIC = Enum.Material.Fabric
local METAL = Enum.Material.Metal
local PLASTIC = Enum.Material.SmoothPlastic

-- Muted, grounded colours to fit the art direction.
Cosmetics.Outfits = {
	{ Id = "Avatar", Name = "My Avatar" },
	{
		Id = "Rookie",
		Name = "Rookie",
		Head = SKIN,
		Torso = Color3.fromRGB(122, 116, 96),
		Arms = SKIN,
		Legs = Color3.fromRGB(58, 60, 66),
		Gear = {
			{ Kind = "Cap", Color = Color3.fromRGB(70, 76, 60), Material = FABRIC },
			{ Kind = "Belt", Color = Color3.fromRGB(64, 48, 36), Material = PLASTIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(46, 46, 50), Material = FABRIC },
		},
	},
	{
		Id = "Stormchaser",
		Name = "Stormchaser",
		Head = SKIN,
		Torso = Color3.fromRGB(58, 54, 74),
		Arms = Color3.fromRGB(46, 44, 58),
		Legs = Color3.fromRGB(34, 34, 42),
		Gear = {
			{ Kind = "Helmet", Color = Color3.fromRGB(70, 66, 88), Material = PLASTIC },
			{ Kind = "Visor", Color = Color3.fromRGB(120, 100, 170), Material = Enum.Material.Glass },
			{ Kind = "Vest", Color = Color3.fromRGB(40, 40, 50), Material = FABRIC },
			{ Kind = "Scarf", Color = Color3.fromRGB(96, 78, 130), Material = FABRIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(30, 30, 36), Material = FABRIC },
			{ Kind = "KneePads", Color = Color3.fromRGB(56, 54, 66), Material = PLASTIC },
		},
	},
	{
		Id = "Harbor",
		Name = "Harbor Hand",
		Head = SKIN,
		Torso = Color3.fromRGB(52, 68, 92),
		Arms = Color3.fromRGB(52, 68, 92),
		Legs = Color3.fromRGB(64, 66, 72),
		Gear = {
			{ Kind = "Beanie", Color = Color3.fromRGB(140, 60, 50), Material = FABRIC },
			{ Kind = "Backpack", Color = Color3.fromRGB(150, 136, 104), Material = FABRIC },
			{ Kind = "Belt", Color = Color3.fromRGB(40, 36, 32), Material = PLASTIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(170, 150, 90), Material = PLASTIC },
		},
	},
	{
		Id = "Quarry",
		Name = "Quarry Crew",
		Head = SKIN,
		Torso = Color3.fromRGB(88, 84, 78),
		Arms = Color3.fromRGB(88, 84, 78),
		Legs = Color3.fromRGB(70, 72, 80),
		Gear = {
			{ Kind = "Helmet", Color = Color3.fromRGB(196, 160, 60), Material = PLASTIC },
			{ Kind = "Vest", Color = Color3.fromRGB(196, 110, 50), Material = FABRIC },
			{ Kind = "Belt", Color = Color3.fromRGB(56, 44, 34), Material = PLASTIC },
			{ Kind = "KneePads", Color = Color3.fromRGB(46, 46, 50), Material = PLASTIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(150, 120, 80), Material = FABRIC },
		},
	},
	{
		Id = "Pinewood",
		Name = "Pinewood Ranger",
		Head = SKIN,
		Torso = Color3.fromRGB(74, 92, 64),
		Arms = Color3.fromRGB(74, 92, 64),
		Legs = Color3.fromRGB(96, 82, 62),
		Gear = {
			{ Kind = "Cap", Color = Color3.fromRGB(110, 96, 70), Material = FABRIC },
			{ Kind = "Scarf", Color = Color3.fromRGB(140, 120, 84), Material = FABRIC },
			{ Kind = "Backpack", Color = Color3.fromRGB(70, 80, 58), Material = FABRIC },
			{ Kind = "Belt", Color = Color3.fromRGB(64, 48, 36), Material = PLASTIC },
		},
	},
	{
		Id = "Midnight",
		Name = "Midnight",
		Head = Color3.fromRGB(150, 116, 92),
		Torso = Color3.fromRGB(26, 26, 30),
		Arms = Color3.fromRGB(26, 26, 30),
		Legs = Color3.fromRGB(22, 22, 26),
		Gear = {
			{ Kind = "Beanie", Color = Color3.fromRGB(34, 34, 40), Material = FABRIC },
			{ Kind = "Scarf", Color = Color3.fromRGB(40, 40, 46), Material = FABRIC },
			{ Kind = "Vest", Color = Color3.fromRGB(38, 40, 44), Material = FABRIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(20, 20, 24), Material = FABRIC },
			{ Kind = "KneePads", Color = Color3.fromRGB(44, 44, 50), Material = PLASTIC },
		},
	},

	-- Store outfits
	{
		Id = "Ashfall",
		Name = "Ashfall",
		Rarity = "Rare",
		Head = SKIN,
		Torso = Color3.fromRGB(92, 92, 94),
		Arms = Color3.fromRGB(70, 70, 74),
		Legs = Color3.fromRGB(52, 52, 56),
		Gear = {
			{ Kind = "Helmet", Color = Color3.fromRGB(60, 60, 64), Material = PLASTIC },
			{ Kind = "Scarf", Color = Color3.fromRGB(140, 74, 50), Material = FABRIC },
			{ Kind = "Vest", Color = Color3.fromRGB(48, 48, 52), Material = FABRIC },
			{ Kind = "KneePads", Color = Color3.fromRGB(40, 40, 44), Material = PLASTIC },
		},
	},
	{
		Id = "RidgeRunner",
		Name = "Ridge Runner",
		Rarity = "Uncommon",
		Head = SKIN,
		Torso = Color3.fromRGB(150, 132, 98),
		Arms = SKIN,
		Legs = Color3.fromRGB(84, 90, 64),
		Gear = {
			{ Kind = "Cap", Color = Color3.fromRGB(84, 90, 64), Material = FABRIC },
			{ Kind = "Scarf", Color = Color3.fromRGB(110, 60, 50), Material = FABRIC },
			{ Kind = "Belt", Color = Color3.fromRGB(70, 52, 38), Material = PLASTIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(120, 96, 70), Material = FABRIC },
		},
	},
	{
		Id = "FieldMedic",
		Name = "Field Medic",
		Rarity = "Rare",
		Head = SKIN,
		Torso = Color3.fromRGB(196, 194, 186),
		Arms = Color3.fromRGB(196, 194, 186),
		Legs = Color3.fromRGB(70, 76, 84),
		Gear = {
			{ Kind = "Beanie", Color = Color3.fromRGB(150, 60, 56), Material = FABRIC },
			{ Kind = "Vest", Color = Color3.fromRGB(150, 60, 56), Material = FABRIC },
			{ Kind = "Belt", Color = Color3.fromRGB(56, 56, 60), Material = PLASTIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(110, 150, 170), Material = PLASTIC },
		},
	},
	{
		Id = "NightOps",
		Name = "Night Ops",
		Rarity = "Legendary",
		Head = Color3.fromRGB(150, 116, 92),
		Torso = Color3.fromRGB(30, 36, 38),
		Arms = Color3.fromRGB(30, 36, 38),
		Legs = Color3.fromRGB(24, 28, 30),
		Gear = {
			{ Kind = "Helmet", Color = Color3.fromRGB(34, 40, 42), Material = PLASTIC },
			{ Kind = "Visor", Color = Color3.fromRGB(70, 140, 130), Material = Enum.Material.Glass },
			{ Kind = "Vest", Color = Color3.fromRGB(26, 30, 32), Material = FABRIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(20, 22, 24), Material = FABRIC },
			{ Kind = "KneePads", Color = Color3.fromRGB(36, 42, 44), Material = PLASTIC },
		},
	},
	{
		Id = "Farmhand",
		Name = "Farmhand",
		Rarity = "Uncommon",
		Head = SKIN,
		Torso = Color3.fromRGB(128, 64, 52),
		Arms = SKIN,
		Legs = Color3.fromRGB(62, 74, 96),
		Gear = {
			{ Kind = "Cap", Color = Color3.fromRGB(150, 126, 88), Material = FABRIC },
			{ Kind = "Belt", Color = Color3.fromRGB(74, 54, 38), Material = PLASTIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(130, 104, 74), Material = FABRIC },
		},
	},
	{
		Id = "Dockworker",
		Name = "Dockworker",
		Rarity = "Uncommon",
		Head = SKIN,
		Torso = Color3.fromRGB(70, 78, 90),
		Arms = Color3.fromRGB(70, 78, 90),
		Legs = Color3.fromRGB(52, 56, 64),
		Gear = {
			{ Kind = "Beanie", Color = Color3.fromRGB(170, 96, 52), Material = FABRIC },
			{ Kind = "Vest", Color = Color3.fromRGB(176, 150, 62), Material = FABRIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(60, 60, 64), Material = FABRIC },
		},
	},
	{
		Id = "Tracker",
		Name = "Tracker",
		Rarity = "Rare",
		Head = SKIN,
		Torso = Color3.fromRGB(104, 96, 72),
		Arms = Color3.fromRGB(104, 96, 72),
		Legs = Color3.fromRGB(74, 66, 52),
		Gear = {
			{ Kind = "Cap", Color = Color3.fromRGB(82, 74, 56), Material = FABRIC },
			{ Kind = "Scarf", Color = Color3.fromRGB(120, 110, 84), Material = FABRIC },
			{ Kind = "Vest", Color = Color3.fromRGB(88, 80, 60), Material = FABRIC },
			{ Kind = "KneePads", Color = Color3.fromRGB(64, 58, 46), Material = PLASTIC },
		},
	},
	{
		Id = "QuarryForeman",
		Name = "Quarry Foreman",
		Rarity = "Rare",
		Head = SKIN,
		Torso = Color3.fromRGB(150, 140, 120),
		Arms = Color3.fromRGB(150, 140, 120),
		Legs = Color3.fromRGB(74, 70, 66),
		Gear = {
			{ Kind = "Helmet", Color = Color3.fromRGB(196, 164, 70), Material = PLASTIC },
			{ Kind = "Vest", Color = Color3.fromRGB(160, 120, 60), Material = FABRIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(96, 84, 70), Material = FABRIC },
			{ Kind = "Belt", Color = Color3.fromRGB(58, 52, 46), Material = PLASTIC },
		},
	},
	{
		Id = "StormWarden",
		Name = "Storm Warden",
		Rarity = "Epic",
		Head = SKIN,
		Torso = Color3.fromRGB(64, 74, 92),
		Arms = Color3.fromRGB(64, 74, 92),
		Legs = Color3.fromRGB(44, 50, 62),
		Gear = {
			{ Kind = "Helmet", Color = Color3.fromRGB(56, 64, 80), Material = PLASTIC },
			{ Kind = "Visor", Color = Color3.fromRGB(110, 130, 170), Material = Enum.Material.Glass },
			{ Kind = "Scarf", Color = Color3.fromRGB(96, 84, 130), Material = FABRIC },
			{ Kind = "Vest", Color = Color3.fromRGB(46, 52, 66), Material = FABRIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(34, 38, 48), Material = FABRIC },
			{ Kind = "KneePads", Color = Color3.fromRGB(50, 56, 72), Material = PLASTIC },
		},
	},
	{
		Id = "Whiteout",
		Name = "Whiteout",
		Rarity = "Epic",
		Head = SKIN,
		Torso = Color3.fromRGB(196, 198, 200),
		Arms = Color3.fromRGB(196, 198, 200),
		Legs = Color3.fromRGB(150, 154, 160),
		Gear = {
			{ Kind = "Beanie", Color = Color3.fromRGB(210, 210, 212), Material = FABRIC },
			{ Kind = "Scarf", Color = Color3.fromRGB(120, 126, 134), Material = FABRIC },
			{ Kind = "Vest", Color = Color3.fromRGB(170, 174, 180), Material = FABRIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(90, 94, 100), Material = FABRIC },
			{ Kind = "KneePads", Color = Color3.fromRGB(130, 134, 140), Material = PLASTIC },
		},
	},
	{
		Id = "IronWolf",
		Name = "Iron Wolf",
		Rarity = "Legendary",
		Head = Color3.fromRGB(150, 116, 92),
		Torso = Color3.fromRGB(48, 50, 54),
		Arms = Color3.fromRGB(48, 50, 54),
		Legs = Color3.fromRGB(36, 38, 42),
		Gear = {
			{ Kind = "Helmet", Color = Color3.fromRGB(70, 72, 78), Material = METAL },
			{ Kind = "Visor", Color = Color3.fromRGB(150, 60, 50), Material = Enum.Material.Glass },
			{ Kind = "Vest", Color = Color3.fromRGB(56, 58, 62), Material = METAL },
			{ Kind = "Gloves", Color = Color3.fromRGB(30, 30, 34), Material = FABRIC },
			{ Kind = "KneePads", Color = Color3.fromRGB(70, 72, 78), Material = METAL },
		},
	},
} :: { Outfit }

Cosmetics.BreakerSkins = {
	{ Id = "Classic", Name = "Classic", Color = Color3.fromRGB(120, 85, 60), Material = Enum.Material.Wood },
	{ Id = "Steel", Name = "Steel", Color = Color3.fromRGB(170, 175, 185), Material = Enum.Material.Metal },
	{ Id = "Gold", Name = "Gold Rush", Color = Color3.fromRGB(255, 200, 50), Material = Enum.Material.Foil },
	{ Id = "Storm", Name = "Storm", Color = Color3.fromRGB(150, 60, 230), Material = Enum.Material.Neon },
	{ Id = "Ice", Name = "Ice", Color = Color3.fromRGB(160, 220, 255), Material = Enum.Material.Glass },
	-- Store Breakers
	{ Id = "Rebar", Name = "Rebar", Rarity = "Uncommon", Color = Color3.fromRGB(120, 76, 50), Material = Enum.Material.CorrodedMetal },
	{ Id = "Gunmetal", Name = "Gunmetal", Rarity = "Uncommon", Color = Color3.fromRGB(58, 62, 68), Material = Enum.Material.Metal },
	{ Id = "Olive", Name = "Olive Drab", Rarity = "Uncommon", Color = Color3.fromRGB(84, 90, 62), Material = Enum.Material.SmoothPlastic },
	{ Id = "Driftwood", Name = "Driftwood", Rarity = "Uncommon", Color = Color3.fromRGB(150, 140, 120), Material = Enum.Material.WoodPlanks },
	{ Id = "Slate", Name = "Slate", Rarity = "Uncommon", Color = Color3.fromRGB(80, 86, 92), Material = Enum.Material.Slate },
	{ Id = "Ember", Name = "Ember", Rarity = "Rare", Color = Color3.fromRGB(130, 50, 40), Material = Enum.Material.Metal },
	{ Id = "Copper", Name = "Copper", Rarity = "Rare", Color = Color3.fromRGB(150, 96, 66), Material = Enum.Material.Metal },
	{ Id = "Brass", Name = "Brass", Rarity = "Rare", Color = Color3.fromRGB(170, 140, 80), Material = Enum.Material.Metal },
	{ Id = "Cobalt", Name = "Cobalt", Rarity = "Rare", Color = Color3.fromRGB(60, 80, 120), Material = Enum.Material.Metal },
	{ Id = "Damascus", Name = "Damascus", Rarity = "Epic", Color = Color3.fromRGB(96, 98, 104), Material = Enum.Material.DiamondPlate },
	{ Id = "Frostbite", Name = "Frostbite", Rarity = "Epic", Color = Color3.fromRGB(170, 196, 210), Material = Enum.Material.Ice },
	{ Id = "Bone", Name = "Bone", Rarity = "Legendary", Color = Color3.fromRGB(206, 198, 178), Material = Enum.Material.SmoothPlastic },
	{ Id = "Blackthorn", Name = "Blackthorn", Rarity = "Legendary", Color = Color3.fromRGB(34, 30, 32), Material = Enum.Material.Basalt },
} :: { BreakerSkin }

Cosmetics.Backpacks = {
	{ Id = "None", Name = "No Backpack" },
	{ Id = "Daypack", Name = "Daypack", Gear = { Kind = "Backpack", Color = Color3.fromRGB(96, 92, 80), Material = FABRIC } },
	-- Store backpacks
	{ Id = "Rucksack", Name = "Rucksack", Rarity = "Uncommon", Gear = { Kind = "Rucksack", Color = Color3.fromRGB(84, 92, 66), Material = FABRIC } },
	{ Id = "SlingPack", Name = "Sling Pack", Rarity = "Uncommon", Gear = { Kind = "SlingPack", Color = Color3.fromRGB(70, 74, 84), Material = FABRIC } },
	{ Id = "HikerPack", Name = "Hiker Pack", Rarity = "Uncommon", Gear = { Kind = "Rucksack", Color = Color3.fromRGB(140, 84, 56), Material = FABRIC } },
	{ Id = "CourierBag", Name = "Courier Bag", Rarity = "Uncommon", Gear = { Kind = "SlingPack", Color = Color3.fromRGB(150, 128, 92), Material = FABRIC } },
	{ Id = "MedicPack", Name = "Medic Pack", Rarity = "Rare", Gear = { Kind = "Backpack", Color = Color3.fromRGB(190, 186, 176), Material = FABRIC } },
	{ Id = "RangerPack", Name = "Ranger Pack", Rarity = "Rare", Gear = { Kind = "Backpack", Color = Color3.fromRGB(56, 72, 52), Material = FABRIC } },
	{ Id = "FieldRadio", Name = "Field Radio", Rarity = "Rare", Gear = { Kind = "RadioPack", Color = Color3.fromRGB(150, 134, 100), Material = PLASTIC } },
	{ Id = "RadioPack", Name = "Radio Pack", Rarity = "Epic", Gear = { Kind = "RadioPack", Color = Color3.fromRGB(64, 70, 60), Material = PLASTIC } },
	{ Id = "StormPack", Name = "Storm Pack", Rarity = "Epic", Gear = { Kind = "Rucksack", Color = Color3.fromRGB(62, 70, 92), Material = FABRIC } },
	{ Id = "Ironclad", Name = "Ironclad", Rarity = "Legendary", Gear = { Kind = "RadioPack", Color = Color3.fromRGB(70, 72, 78), Material = METAL } },
} :: { Backpack }

Cosmetics.GunSkins = {
	{ Id = "Factory", Name = "Factory" },
	-- Store gun skins
	{ Id = "Woodland", Name = "Woodland", Rarity = "Uncommon", Primary = Color3.fromRGB(70, 84, 56), Secondary = Color3.fromRGB(96, 78, 56), Material = PLASTIC },
	{ Id = "Desert", Name = "Desert", Rarity = "Uncommon", Primary = Color3.fromRGB(170, 150, 110), Secondary = Color3.fromRGB(120, 100, 72), Material = PLASTIC },
	{ Id = "Urban", Name = "Urban", Rarity = "Uncommon", Primary = Color3.fromRGB(110, 112, 116), Secondary = Color3.fromRGB(56, 58, 62), Material = PLASTIC },
	{ Id = "Swamp", Name = "Swamp", Rarity = "Uncommon", Primary = Color3.fromRGB(72, 76, 50), Secondary = Color3.fromRGB(50, 46, 36), Material = PLASTIC },
	{ Id = "Arctic", Name = "Arctic", Rarity = "Rare", Primary = Color3.fromRGB(200, 206, 212), Secondary = Color3.fromRGB(120, 128, 138), Material = PLASTIC },
	{ Id = "Rust", Name = "Rust", Rarity = "Rare", Primary = Color3.fromRGB(120, 70, 44), Secondary = Color3.fromRGB(80, 52, 36), Material = Enum.Material.CorrodedMetal },
	{ Id = "Tiger", Name = "Tiger", Rarity = "Rare", Primary = Color3.fromRGB(160, 100, 50), Secondary = Color3.fromRGB(40, 36, 32), Material = PLASTIC },
	{ Id = "Navy", Name = "Navy", Rarity = "Rare", Primary = Color3.fromRGB(44, 56, 80), Secondary = Color3.fromRGB(90, 100, 120), Material = PLASTIC },
	{ Id = "Carbon", Name = "Carbon", Rarity = "Epic", Primary = Color3.fromRGB(30, 30, 34), Secondary = Color3.fromRGB(62, 62, 68), Material = PLASTIC },
	{ Id = "Bloodstone", Name = "Bloodstone", Rarity = "Epic", Primary = Color3.fromRGB(96, 34, 34), Secondary = Color3.fromRGB(30, 26, 28), Material = METAL },
	{ Id = "Glacier", Name = "Glacier", Rarity = "Epic", Primary = Color3.fromRGB(150, 180, 196), Secondary = Color3.fromRGB(70, 90, 110), Material = Enum.Material.Ice },
	{ Id = "Gilded", Name = "Gilded", Rarity = "Legendary", Primary = Color3.fromRGB(200, 160, 70), Secondary = Color3.fromRGB(60, 50, 34), Material = Enum.Material.Foil },
	{ Id = "Obsidian", Name = "Obsidian", Rarity = "Legendary", Primary = Color3.fromRGB(24, 22, 28), Secondary = Color3.fromRGB(90, 60, 120), Material = Enum.Material.Basalt },
} :: { GunSkin }

---------------------------------------------------------------------------
-- Rarity and prices
---------------------------------------------------------------------------

-- Every Store item has a rarity. The rarity sets its price, so prices are all changed here.
-- Uncommon to Epic cost coins. Legendary items cost Rush Points (RP) instead.
Cosmetics.Rarities = { "Uncommon", "Rare", "Epic", "Legendary" }
Cosmetics.RarityColors = {
	Uncommon = Color3.fromRGB(120, 170, 96),
	Rare = Color3.fromRGB(86, 140, 206),
	Epic = Color3.fromRGB(156, 108, 206),
	Legendary = Color3.fromRGB(222, 164, 64),
}
Cosmetics.Prices = {
	--           Uncommon  Rare  Epic   Legendary (RP)
	Outfit = { Uncommon = 1200, Rare = 1800, Epic = 2600, Legendary = 1000 },
	Backpack = { Uncommon = 600, Rare = 1000, Epic = 1500, Legendary = 500 },
	GunSkin = { Uncommon = 800, Rare = 1200, Epic = 1800, Legendary = 700 },
	Breaker = { Uncommon = 500, Rare = 800, Epic = 1200, Legendary = 400 },
	Emote = { Uncommon = 400, Rare = 700, Epic = 1000, Legendary = 400 },
}

-- Emotes live in Shared.Emotes (with their animations); the Locker and Store list them here.
Cosmetics.Emotes = Emotes.List

local LISTS = {
	Outfit = Cosmetics.Outfits,
	Backpack = Cosmetics.Backpacks,
	GunSkin = Cosmetics.GunSkins,
	Breaker = Cosmetics.BreakerSkins,
	Emote = Cosmetics.Emotes,
}
for category, items in LISTS do
	for _, item in items :: { any } do
		local rarity = item.Rarity
		if rarity then
			local price = Cosmetics.Prices[category][rarity]
			if rarity == "Legendary" then
				item.PricePoints = price
			else
				item.Price = price
			end
		end
	end
end

-- How rare-looking order is: Uncommon 1 ... Legendary 4, free items 0.
function Cosmetics.rarityRank(item: any): number
	return table.find(Cosmetics.Rarities, item.Rarity) or 0
end

---------------------------------------------------------------------------
-- Categories, ownership and the Store
---------------------------------------------------------------------------

-- The four Locker slots. Each player's pick is saved as player attribute Equipped<Slot>.
Cosmetics.Categories = { "Outfit", "Backpack", "GunSkin", "Breaker", "Emote" }
Cosmetics.CategoryNames = { Outfit = "OUTFIT", Backpack = "BACKPACK", GunSkin = "GUN CAMO", Breaker = "MELEE CAMO", Emote = "EMOTE" }
-- Section titles in the Store.
Cosmetics.StoreSectionNames = { Outfit = "OUTFITS", Backpack = "BACKPACKS", GunSkin = "GUN CAMOS", Breaker = "MELEE CAMOS", Emote = "EMOTES" }
Cosmetics.Defaults = { Outfit = "Avatar", Backpack = "None", GunSkin = "Factory", Breaker = "Classic", Emote = "Wave" }

-- How many items of each kind are in the Store each day, and how often they change.
Cosmetics.ShopPerCategory = 3
Cosmetics.ShopRotationSeconds = 24 * 60 * 60

function Cosmetics.list(category: string): { any }
	if category == "Outfit" then
		return Cosmetics.Outfits
	elseif category == "Backpack" then
		return Cosmetics.Backpacks
	elseif category == "GunSkin" then
		return Cosmetics.GunSkins
	elseif category == "Breaker" then
		return Cosmetics.BreakerSkins
	elseif category == "Emote" then
		return Cosmetics.Emotes
	end
	return {}
end

-- The item with this id, or nil if there isn't one.
function Cosmetics.find(category: string, id: any): any?
	for _, item in Cosmetics.list(category) do
		if item.Id == id then
			return item
		end
	end
	return nil
end

-- Free items (no price in coins or Rush Points) belong to everyone. Bought ones are in `owned`, keyed "Category:Id".
function Cosmetics.owns(owned: { [string]: boolean }, category: string, id: string): boolean
	local item = Cosmetics.find(category, id)
	if not item then
		return false
	end
	return (item.Price == nil and item.PricePoints == nil) or owned[`{category}:{id}`] == true
end

-- A few colours that show what an item looks like, for the Locker and Store cards.
function Cosmetics.swatch(category: string, item: any): { Color3 }
	if category == "Outfit" then
		if item.Head then
			return { item.Torso, item.Arms, item.Legs }
		end
		return { Color3.fromRGB(90, 90, 110) }
	elseif category == "Backpack" then
		return if item.Gear then { item.Gear.Color } else { Color3.fromRGB(50, 52, 60) }
	elseif category == "GunSkin" then
		return if item.Primary then { item.Primary, item.Secondary } else { Color3.fromRGB(46, 48, 52), Color3.fromRGB(88, 92, 98) }
	elseif category == "Emote" then
		return { Cosmetics.RarityColors[item.Rarity] or Color3.fromRGB(90, 92, 104) }
	end
	return { item.Color }
end

-- Which rotation number it is at this time (server time, so every server agrees).
function Cosmetics.shopRotation(serverTime: number): number
	return math.floor(serverTime / Cosmetics.ShopRotationSeconds)
end

-- The items for sale in one rotation: the same on every server and every device.
-- ShopPerCategory of each kind, in Cosmetics.Categories order.
function Cosmetics.shopItems(rotation: number): { { Category: string, Id: string } }
	local random = Random.new(rotation * 7919 + 13)
	local picks = {}
	for _, category in Cosmetics.Categories do
		local priced = {}
		for _, item in Cosmetics.list(category) do
			if item.Price or item.PricePoints then
				table.insert(priced, { Category = category, Id = item.Id })
			end
		end
		for i = #priced, 2, -1 do
			local j = random:NextInteger(1, i)
			priced[i], priced[j] = priced[j], priced[i]
		end
		for i = 1, math.min(Cosmetics.ShopPerCategory, #priced) do
			table.insert(picks, priced[i])
		end
	end
	return picks
end

function Cosmetics.inShop(serverTime: number, category: string, id: string): boolean
	for _, entry in Cosmetics.shopItems(Cosmetics.shopRotation(serverTime)) do
		if entry.Category == category and entry.Id == id then
			return true
		end
	end
	return false
end

function Cosmetics.getOutfit(id: string?): Outfit
	for _, outfit in Cosmetics.Outfits do
		if outfit.Id == id then
			return outfit
		end
	end
	return Cosmetics.Outfits[1]
end

function Cosmetics.getBreakerSkin(id: string?): BreakerSkin
	for _, skin in Cosmetics.BreakerSkins do
		if skin.Id == id then
			return skin
		end
	end
	return Cosmetics.BreakerSkins[1]
end

---------------------------------------------------------------------------
-- Gear: small parts welded onto the body. Sizes come from the body parts, so they fit
-- both R15 and R6 characters and any body scale.
---------------------------------------------------------------------------

local function bodyPart(character: Model, ...: string): BasePart?
	for _, name in { ... } do
		local part = character:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			return part
		end
	end
	return nil
end

local function addPart(folder: Model, attachTo: BasePart, size: Vector3, offset: CFrame, gear: Gear, round: boolean?): Part
	local part = Instance.new("Part")
	part.Name = gear.Kind
	part.Size = size
	part.Color = gear.Color
	part.Material = gear.Material or METAL
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
	part.CFrame = attachTo.CFrame * offset
	if round then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = attachTo
	weld.Part1 = part
	weld.Parent = part
	part.Parent = folder
	return part
end

-- In a body part's own space, -Z is the front.
local function buildGear(character: Model, folder: Model, gear: Gear)
	local isR15 = character:FindFirstChild("UpperTorso") ~= nil
	local torso = bodyPart(character, "UpperTorso", "Torso")
	local lower = bodyPart(character, "LowerTorso", "Torso")
	local head = bodyPart(character, "Head")
	local kind = gear.Kind
	local trim: Gear = { Kind = kind, Color = gear.Color:Lerp(Color3.new(0, 0, 0), 0.35), Material = gear.Material }

	if head and (kind == "Helmet" or kind == "Cap" or kind == "Beanie" or kind == "Visor") then
		local s = math.max(head.Size.Y, 1.15)
		if kind == "Helmet" then
			addPart(folder, head, Vector3.new(s * 1.14, s * 0.78, s * 1.18), CFrame.new(0, s * 0.3, 0.02), gear, true)
			addPart(folder, head, Vector3.new(s * 1.06, s * 0.08, s * 1.1), CFrame.new(0, s * 0.08, 0.02), trim, true)
		elseif kind == "Cap" then
			addPart(folder, head, Vector3.new(s * 1.08, s * 0.6, s * 1.1), CFrame.new(0, s * 0.36, 0.03), gear, true)
			addPart(folder, head, Vector3.new(s * 0.86, 0.06, s * 0.5), CFrame.new(0, s * 0.27, -s * 0.62) * CFrame.Angles(math.rad(-8), 0, 0), trim)
		elseif kind == "Beanie" then
			addPart(folder, head, Vector3.new(s * 1.1, s * 0.82, s * 1.12), CFrame.new(0, s * 0.3, 0.02), gear, true)
			addPart(folder, head, Vector3.new(s * 1.12, s * 0.16, s * 1.14), CFrame.new(0, s * 0.12, 0.02), trim, true)
		else -- Visor
			addPart(folder, head, Vector3.new(s * 0.92, s * 0.2, 0.1), CFrame.new(0, s * 0.14, -s * 0.52), gear)
		end
	elseif torso and kind == "Vest" then
		local t = torso.Size
		local height = if isR15 then t.Y * 0.86 else t.Y * 0.7
		local y = if isR15 then -t.Y * 0.02 else t.Y * 0.1
		addPart(folder, torso, Vector3.new(t.X * 1.06, height, t.Z * 1.22), CFrame.new(0, y, 0), gear)
		for _, side in { -1, 1 } do
			addPart(folder, torso, Vector3.new(t.X * 0.22, height * 0.26, t.Z * 0.22), CFrame.new(side * t.X * 0.24, y - height * 0.16, -t.Z * 0.7), trim)
			addPart(folder, torso, Vector3.new(t.X * 0.14, height * 0.98, t.Z * 1.26), CFrame.new(side * t.X * 0.36, y, 0), trim)
		end
	elseif torso and kind == "Backpack" then
		local t = torso.Size
		addPart(folder, torso, Vector3.new(t.X * 0.72, t.Y * (if isR15 then 0.9 else 0.7), t.Z * 0.6), CFrame.new(0, 0, t.Z * 0.78), gear)
		addPart(folder, torso, Vector3.new(t.X * 0.5, t.Y * 0.22, t.Z * 0.22), CFrame.new(0, -t.Y * 0.1, t.Z * 1.12), trim)
		for _, side in { -1, 1 } do
			addPart(folder, torso, Vector3.new(t.X * 0.1, t.Y * 0.95, t.Z * 1.12), CFrame.new(side * t.X * 0.26, 0, 0.02), trim)
		end
	elseif torso and kind == "Rucksack" then
		local t = torso.Size
		addPart(folder, torso, Vector3.new(t.X * 0.85, t.Y * (if isR15 then 1.05 else 0.85), t.Z * 0.8), CFrame.new(0, t.Y * 0.05, t.Z * 0.88), gear)
		addPart(folder, torso, Vector3.new(t.X * 0.6, t.Y * 0.25, t.Z * 0.25), CFrame.new(0, -t.Y * 0.15, t.Z * 1.36), trim)
		-- Rolled bedroll on top.
		local roll: Part = addPart(folder, torso, Vector3.new(t.X * 0.95, t.Z * 0.45, t.Z * 0.45), CFrame.new(0, t.Y * 0.62, t.Z * 0.9), { Kind = kind, Color = Color3.fromRGB(120, 100, 76), Material = FABRIC })
		roll.Shape = Enum.PartType.Cylinder
		for _, side in { -1, 1 } do
			addPart(folder, torso, Vector3.new(t.X * 0.1, t.Y * 0.95, t.Z * 1.12), CFrame.new(side * t.X * 0.26, 0, 0.02), trim)
		end
	elseif torso and kind == "SlingPack" then
		local t = torso.Size
		-- One strap across the chest, a small pack on the back.
		addPart(folder, torso, Vector3.new(t.X * 0.14, t.Y * 1.25, t.Z * 1.14), CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, math.rad(40)), trim)
		addPart(folder, torso, Vector3.new(t.X * 0.55, t.Y * 0.5, t.Z * 0.45), CFrame.new(-t.X * 0.12, -t.Y * 0.12, t.Z * 0.7) * CFrame.Angles(0, 0, math.rad(40)), gear)
	elseif torso and kind == "RadioPack" then
		local t = torso.Size
		addPart(folder, torso, Vector3.new(t.X * 0.7, t.Y * (if isR15 then 0.85 else 0.7), t.Z * 0.6), CFrame.new(0, 0, t.Z * 0.78), gear)
		addPart(folder, torso, Vector3.new(t.X * 0.4, t.Y * 0.18, 0.08), CFrame.new(0, t.Y * 0.12, t.Z * 1.1), { Kind = kind, Color = Color3.fromRGB(30, 30, 32), Material = PLASTIC })
		-- Antenna.
		addPart(folder, torso, Vector3.new(0.06, t.Y * 1.6, 0.06), CFrame.new(t.X * 0.25, t.Y * 1.05, t.Z * 0.85), { Kind = kind, Color = Color3.fromRGB(30, 30, 32), Material = METAL })
		for _, side in { -1, 1 } do
			addPart(folder, torso, Vector3.new(t.X * 0.1, t.Y * 0.95, t.Z * 1.12), CFrame.new(side * t.X * 0.26, 0, 0.02), trim)
		end
	elseif torso and kind == "Scarf" then
		local t = torso.Size
		local top = if isR15 then t.Y * 0.46 else t.Y * 0.48
		addPart(folder, torso, Vector3.new(t.X * 0.72, t.Y * 0.2, t.Z * 1.3), CFrame.new(0, top, 0), gear, true)
		addPart(folder, torso, Vector3.new(t.X * 0.16, t.Y * 0.4, 0.12), CFrame.new(t.X * 0.16, top - t.Y * 0.22, -t.Z * 0.56), gear)
	elseif lower and kind == "Belt" then
		local l = lower.Size
		local y = if isR15 then l.Y * 0.05 else -l.Y * 0.42
		local height = if isR15 then l.Y * 0.4 else l.Y * 0.12
		addPart(folder, lower, Vector3.new(l.X * 1.05, height, l.Z * 1.12), CFrame.new(0, y, 0), gear)
		addPart(folder, lower, Vector3.new(l.X * 0.16, height * 1.1, 0.1), CFrame.new(0, y, -l.Z * 0.58), { Kind = kind, Color = Color3.fromRGB(150, 140, 110), Material = METAL })
		addPart(folder, lower, Vector3.new(l.X * 0.22, height * 1.6, l.Z * 0.4), CFrame.new(l.X * 0.46, y - height * 0.2, 0), trim)
	elseif kind == "KneePads" then
		for _, side in { "Left", "Right" } do
			local leg = bodyPart(character, `{side}LowerLeg`, `{side} Leg`)
			if leg then
				local g = leg.Size
				local y = if isR15 then g.Y * 0.36 else 0
				addPart(folder, leg, Vector3.new(g.X * 0.9, math.min(g.Y * 0.3, 0.55), 0.22), CFrame.new(0, y, -g.Z * 0.55), gear)
			end
		end
	elseif kind == "Gloves" then
		for _, side in { "Left", "Right" } do
			local hand = bodyPart(character, `{side}Hand`)
			if hand then
				-- Colour the hand itself, so it keeps its shape (no blocky box over it).
				hand.Color = gear.Color
				hand.Material = gear.Material or FABRIC
			else
				local arm = bodyPart(character, `{side} Arm`)
				if arm then
					local a = arm.Size
					addPart(folder, arm, Vector3.new(a.X * 1.08, a.Y * 0.24, a.Z * 1.08), CFrame.new(0, -a.Y * 0.39, 0), gear)
				end
			end
		end
	end
end

local function isBackpackKind(kind: string): boolean
	return kind == "Backpack" or kind == "Rucksack" or kind == "SlingPack" or kind == "RadioPack"
end

-- Builds the outfit's gear, plus the chosen backpack (which replaces any backpack the outfit has).
local function applyGear(character: Model, outfit: Outfit, backpack: Backpack?)
	local old = character:FindFirstChild("RushGear")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Model")
	folder.Name = "RushGear"
	folder.Parent = character
	local backpackGear = backpack and backpack.Gear
	for _, gear in (outfit.Gear or {}) :: { Gear } do
		if not (backpackGear and isBackpackKind(gear.Kind)) then
			buildGear(character, folder, gear)
		end
	end
	if backpackGear then
		buildGear(character, folder, backpackGear)
	end
end

local function hasHeadwear(outfit: Outfit): boolean
	for _, gear in (outfit.Gear or {}) :: { Gear } do
		if gear.Kind == "Helmet" or gear.Kind == "Cap" or gear.Kind == "Beanie" then
			return true
		end
	end
	return false
end

local avatarCache: { [number]: HumanoidDescription } = {}

-- Changes a character's look (server only). Outfits recolour the body and take off
-- clothing so the colours show; "My Avatar" puts your own avatar back.
function Cosmetics.applyOutfit(player: Player, humanoid: Humanoid, outfitId: string?, backpackId: string?)
	local outfit = Cosmetics.getOutfit(outfitId)
	local backpack = Cosmetics.find("Backpack", backpackId) :: Backpack?
	local ok, err = pcall(function(): boolean
		local base = avatarCache[player.UserId]
		if not base then
			-- Test players in Studio have negative IDs; they borrow a default look.
			base = Players:GetHumanoidDescriptionFromUserId(math.max(player.UserId, 1))
			avatarCache[player.UserId] = base
		end
		local description = (base :: HumanoidDescription):Clone()
		if outfit.Head then
			description.HeadColor = outfit.Head :: Color3
			description.TorsoColor = outfit.Torso :: Color3
			description.LeftArmColor = outfit.Arms :: Color3
			description.RightArmColor = outfit.Arms :: Color3
			description.LeftLegColor = outfit.Legs :: Color3
			description.RightLegColor = outfit.Legs :: Color3
			description.Shirt = 0
			description.Pants = 0
			description.GraphicTShirt = 0
			if hasHeadwear(outfit) then
				-- Hats would poke through helmets and caps; hair stays.
				description.HatAccessory = ""
			end
		end
		humanoid:ApplyDescription(description)
		local character = humanoid.Parent
		if character and character:IsA("Model") then
			applyGear(character, outfit, backpack)
		end
		return true
	end)
	if not ok then
		warn(`[RUSH] Couldn't apply outfit: {err}`)
	end
end

-- Puts a Breaker in the character's right hand, for the Locker preview (lobby client only,
-- so nobody else sees it). The bar takes the skin's colour; the head, hook and grip match the
-- match's Breaker. Returns the model so it can be removed again.
function Cosmetics.holdBreaker(character: Model, skinId: string?): Model?
	local hand = bodyPart(character, "RightHand", "Right Arm")
	if not hand then
		return nil
	end
	local skin = Cosmetics.getBreakerSkin(skinId)
	local model = Instance.new("Model")
	model.Name = "LockerBreaker"
	local isR6 = hand.Name == "Right Arm"
	-- The bar runs along its own Z; -Z is the head end. Hang it down from the hand, the head
	-- low and a little forward, with the grip in the hand.
	local gripAt = if isR6 then CFrame.new(0, -hand.Size.Y * 0.45, 0) else CFrame.new(0, -0.05, 0)
	local base = hand.CFrame * gripAt * CFrame.Angles(math.rad(-75), 0, 0) * CFrame.new(0, 0, -0.85)
	local STEEL = Color3.fromRGB(150, 154, 160)
	local function piece(at: CFrame, size: Vector3, color: Color3, material: Enum.Material)
		return { At = at, Size = size, Color = color, Material = material }
	end
	local pieces = {
		piece(CFrame.new(), Vector3.new(0.3, 0.3, 2.6), skin.Color, skin.Material),
		piece(CFrame.new(0, 0, 0.6), Vector3.new(0.36, 0.36, 1), Color3.fromRGB(40, 40, 40), FABRIC),
		piece(CFrame.new(0, 0.25, -1.4), Vector3.new(0.34, 0.8, 0.34), STEEL, METAL),
		piece(CFrame.new(0, 0.55, -1.2) * CFrame.Angles(math.rad(40), 0, 0), Vector3.new(0.3, 0.5, 0.3), STEEL, METAL),
		piece(CFrame.new(0, -0.2, -1.45), Vector3.new(0.38, 0.2, 0.2), Color3.fromRGB(160, 50, 40), METAL),
	}
	for _, spec in pieces do
		local part = Instance.new("Part")
		part.Size = spec.Size
		part.Color = spec.Color
		part.Material = spec.Material
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CFrame = base * spec.At
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = hand
		weld.Part1 = part
		weld.Parent = part
		part.Parent = model
	end
	model.Parent = character
	return model
end

-- Puts a simple rifle in the character's right hand, painted with a gun camo, for the Locker
-- and Store preview (lobby client only). Same colour rules as skinGun: the body takes the
-- camo's main colour and the bigger parts its second colour.
function Cosmetics.holdGun(character: Model, skinId: string?): Model?
	local hand = bodyPart(character, "RightHand", "Right Arm")
	if not hand then
		return nil
	end
	local skin = (Cosmetics.find("GunSkin", skinId) or Cosmetics.GunSkins[1]) :: GunSkin
	local main = skin.Primary or Color3.fromRGB(46, 48, 52)
	local second = skin.Secondary or skin.Primary or Color3.fromRGB(88, 92, 98)
	local material = skin.Material or PLASTIC
	local dark = Color3.fromRGB(28, 28, 30)
	local model = Instance.new("Model")
	model.Name = "LockerGun"
	local isR6 = hand.Name == "Right Arm"
	-- Held at the hip, muzzle (-Z) pointing forward and a little down.
	local gripAt = if isR6 then CFrame.new(0, -hand.Size.Y * 0.45, 0) else CFrame.new(0, -0.05, 0)
	local base = hand.CFrame * gripAt * CFrame.Angles(math.rad(-25), 0, 0)
	local function piece(at: CFrame, size: Vector3, color: Color3, mat: Enum.Material, round: boolean?)
		return { At = at, Size = size, Color = color, Material = mat, Round = round == true }
	end
	local pieces = {
		piece(CFrame.new(0, 0.32, -0.45), Vector3.new(0.34, 0.42, 1.5), main, material), -- body
		piece(CFrame.new(0, 0.26, 0.75), Vector3.new(0.28, 0.4, 0.95), second, material), -- stock
		piece(CFrame.new(0, 0.02, 0), Vector3.new(0.22, 0.5, 0.26), second, material), -- grip
		piece(CFrame.new(0, 0.0, -0.75), Vector3.new(0.24, 0.62, 0.32), second, material), -- magazine
		piece(CFrame.new(0, 0.3, -1.45), Vector3.new(0.3, 0.3, 0.6), main, material), -- handguard
		piece(CFrame.new(0, 0.34, -2.1) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(0.8, 0.14, 0.14), dark, METAL, true), -- barrel
		piece(CFrame.new(0, 0.62, -0.45), Vector3.new(0.16, 0.16, 0.6), dark, METAL), -- sight
	}
	for _, spec in pieces do
		local part = Instance.new("Part")
		part.Size = spec.Size
		part.Color = spec.Color
		part.Material = spec.Material
		if spec.Round then
			part.Shape = Enum.PartType.Cylinder
		end
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CastShadow = false
		part.CFrame = base * spec.At
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = hand
		weld.Part1 = part
		weld.Parent = part
		part.Parent = model
	end
	model.Parent = character
	return model
end

-- Recolours a gun tool with a gun skin (server, in matches). The rarity stripe, glass,
-- glow and tiny details keep their colours; the body takes the skin's main colour and
-- the bigger parts its second colour.
function Cosmetics.skinGun(tool: Tool, skinId: string?)
	local skin = Cosmetics.find("GunSkin", skinId) :: GunSkin?
	if not skin or not skin.Primary then
		return
	end
	local rarityColors = {}
	for _, rarity in Items.Rarities do
		table.insert(rarityColors, rarity.Color)
	end
	local keep = {
		[Enum.Material.Glass] = true,
		[Enum.Material.Neon] = true,
		[Enum.Material.Rubber] = true,
		[Enum.Material.Fabric] = true,
	}
	for _, part in tool:GetDescendants() do
		if part:IsA("BasePart") and not keep[part.Material] then
			local isRarity = false
			for _, color in rarityColors do
				if part.Color == color then
					isRarity = true
				end
			end
			local volume = part.Size.X * part.Size.Y * part.Size.Z
			if not isRarity and (part.Name == "Handle" or volume >= 0.015) then
				part.Color = if part.Name == "Handle" then skin.Primary :: Color3 else skin.Secondary or skin.Primary :: Color3
				part.Material = skin.Material or part.Material
			end
		end
	end
end

return Cosmetics
