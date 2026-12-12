--!strict
-- Looks you can pick in the lobby Locker. They only change how you look, never how you play.
-- Each outfit recolours the body and adds gear (helmets, vests, packs...) built from parts.
-- (Owning and saving them comes with the saving system in Phase 3. For now everything is free
-- to try, and your choice lasts until you leave the game.)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Items = require(ReplicatedStorage.Shared.Items)
local Emotes = require(ReplicatedStorage.Shared.Emotes)
local GunLooks = require(ReplicatedStorage.Shared.GunLooks)

local Cosmetics = {}

-- A piece of gear built from parts and welded onto the character.
-- Kinds: Vest, Belt, Backpack, Helmet, Cap, Beanie, Visor, Scarf, KneePads, Gloves, plus the detailed
-- kinds for rarer outfits: TacHelmet, Headset, Headphones, Goggles, Mask, Brimmed, PlateCarrier,
-- ChestRig, Bandolier, Hood, Coat, Holster, ShoulderPads, ElbowPads, Boots, GlowLines, Ghillie.
export type Gear = {
	Kind: string,
	Color: Color3,
	Material: Enum.Material?,
	Accent: Color3?, -- optional detail colour (patches, lenses, stripes, shells)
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
local stableFinish: (Enum.Material) -> Enum.Material -- set further down, next to paintWeapon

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
		} :: { Gear },
	},
	{
		Id = "Stormchaser",
		Name = "Stormchaser",
		Head = SKIN,
		Torso = Color3.fromRGB(58, 54, 74),
		Arms = Color3.fromRGB(46, 44, 58),
		Legs = Color3.fromRGB(34, 34, 42),
		Gear = {
			{ Kind = "Vest", Color = Color3.fromRGB(40, 40, 50), Material = FABRIC },
			{ Kind = "Scarf", Color = Color3.fromRGB(96, 78, 130), Material = FABRIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(30, 30, 36), Material = FABRIC },
			{ Kind = "KneePads", Color = Color3.fromRGB(56, 54, 66), Material = PLASTIC },
		} :: { Gear },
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
		} :: { Gear },
	},
	{
		Id = "Quarry",
		Name = "Quarry Crew",
		Head = SKIN,
		Torso = Color3.fromRGB(88, 84, 78),
		Arms = Color3.fromRGB(88, 84, 78),
		Legs = Color3.fromRGB(70, 72, 80),
		Gear = {
			{ Kind = "Vest", Color = Color3.fromRGB(196, 110, 50), Material = FABRIC },
			{ Kind = "Belt", Color = Color3.fromRGB(56, 44, 34), Material = PLASTIC },
			{ Kind = "KneePads", Color = Color3.fromRGB(46, 46, 50), Material = PLASTIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(150, 120, 80), Material = FABRIC },
		} :: { Gear },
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
		} :: { Gear },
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
		} :: { Gear },
	},

	-- Store outfits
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
		} :: { Gear },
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
		} :: { Gear },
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
		} :: { Gear },
	},
	-- Rare: a step up from the basics, mixed military and everyday looks.
	{
		Id = "Ashfall",
		Name = "Ashfall",
		Rarity = "Rare",
		Head = SKIN,
		Torso = Color3.fromRGB(92, 92, 94),
		Arms = Color3.fromRGB(70, 70, 74),
		Legs = Color3.fromRGB(52, 52, 56),
		Gear = {
			{ Kind = "Headset", Color = Color3.fromRGB(36, 36, 40), Material = PLASTIC },
			{ Kind = "Mask", Color = Color3.fromRGB(140, 74, 50), Material = FABRIC },
			{ Kind = "ChestRig", Color = Color3.fromRGB(48, 48, 52), Material = FABRIC },
			{ Kind = "KneePads", Color = Color3.fromRGB(40, 40, 44), Material = PLASTIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(34, 34, 38), Material = FABRIC },
			{ Kind = "Boots", Color = Color3.fromRGB(36, 34, 32), Material = PLASTIC },
		} :: { Gear },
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
			{ Kind = "Cap", Color = Color3.fromRGB(150, 60, 56), Material = FABRIC },
			{ Kind = "ChestRig", Color = Color3.fromRGB(84, 88, 94), Material = FABRIC, Accent = Color3.fromRGB(170, 50, 46) },
			{ Kind = "Holster", Color = Color3.fromRGB(56, 56, 60), Material = FABRIC },
			{ Kind = "ElbowPads", Color = Color3.fromRGB(56, 60, 66), Material = PLASTIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(110, 150, 170), Material = PLASTIC },
			{ Kind = "Boots", Color = Color3.fromRGB(40, 40, 44), Material = PLASTIC },
		} :: { Gear },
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
			{ Kind = "Brimmed", Color = Color3.fromRGB(96, 80, 58), Material = FABRIC, Accent = Color3.fromRGB(60, 46, 34) },
			{ Kind = "Scarf", Color = Color3.fromRGB(120, 110, 84), Material = FABRIC },
			{ Kind = "Bandolier", Color = Color3.fromRGB(70, 52, 38), Material = FABRIC, Accent = Color3.fromRGB(176, 140, 70) },
			{ Kind = "Holster", Color = Color3.fromRGB(80, 60, 42), Material = FABRIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(120, 96, 70), Material = FABRIC },
			{ Kind = "Boots", Color = Color3.fromRGB(70, 52, 38), Material = PLASTIC },
		} :: { Gear },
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
			{ Kind = "Headset", Color = Color3.fromRGB(190, 100, 44), Material = PLASTIC },
			{ Kind = "Vest", Color = Color3.fromRGB(176, 130, 56), Material = FABRIC, Accent = Color3.fromRGB(200, 200, 190) },
			{ Kind = "Belt", Color = Color3.fromRGB(58, 52, 46), Material = PLASTIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(96, 84, 70), Material = FABRIC },
			{ Kind = "Boots", Color = Color3.fromRGB(80, 60, 40), Material = PLASTIC },
		} :: { Gear },
	},
	{
		Id = "Streetline",
		Name = "Streetline",
		Rarity = "Rare",
		Head = SKIN,
		Torso = Color3.fromRGB(44, 46, 50),
		Arms = Color3.fromRGB(44, 46, 50),
		Legs = Color3.fromRGB(70, 72, 76),
		Gear = {
			{ Kind = "Hood", Color = Color3.fromRGB(44, 46, 50), Material = FABRIC, Accent = Color3.fromRGB(200, 196, 186) },
			{ Kind = "Headphones", Color = Color3.fromRGB(28, 28, 30), Material = PLASTIC, Accent = Color3.fromRGB(176, 70, 56) },
			{ Kind = "Mask", Color = Color3.fromRGB(24, 24, 26), Material = FABRIC },
			{ Kind = "SlingPack", Color = Color3.fromRGB(110, 104, 92), Material = FABRIC },
			{ Kind = "Boots", Color = Color3.fromRGB(210, 206, 196), Material = PLASTIC },
		} :: { Gear },
	},

	-- Epic: layered kit, plates and extra detail.
	{
		Id = "StormWarden",
		Name = "Storm Warden",
		Rarity = "Epic",
		Head = SKIN,
		Torso = Color3.fromRGB(64, 74, 92),
		Arms = Color3.fromRGB(64, 74, 92),
		Legs = Color3.fromRGB(44, 50, 62),
		Gear = {
			{ Kind = "Headset", Color = Color3.fromRGB(32, 34, 42), Material = PLASTIC },
			{ Kind = "PlateCarrier", Color = Color3.fromRGB(46, 52, 66), Material = FABRIC, Accent = Color3.fromRGB(120, 100, 170) },
			{ Kind = "ShoulderPads", Color = Color3.fromRGB(56, 64, 80), Material = PLASTIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(34, 38, 48), Material = FABRIC },
			{ Kind = "ElbowPads", Color = Color3.fromRGB(50, 56, 72), Material = PLASTIC },
			{ Kind = "KneePads", Color = Color3.fromRGB(50, 56, 72), Material = PLASTIC },
			{ Kind = "Holster", Color = Color3.fromRGB(40, 44, 56), Material = FABRIC },
			{ Kind = "Boots", Color = Color3.fromRGB(30, 32, 38), Material = PLASTIC },
		} :: { Gear },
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
			{ Kind = "Hood", Color = Color3.fromRGB(210, 210, 212), Material = FABRIC, Accent = Color3.fromRGB(120, 126, 134) },
			{ Kind = "Goggles", Color = Color3.fromRGB(60, 62, 66), Material = PLASTIC, Accent = Color3.fromRGB(200, 130, 60) },
			{ Kind = "Mask", Color = Color3.fromRGB(220, 220, 222), Material = FABRIC },
			{ Kind = "ChestRig", Color = Color3.fromRGB(170, 174, 180), Material = FABRIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(90, 94, 100), Material = FABRIC },
			{ Kind = "KneePads", Color = Color3.fromRGB(130, 134, 140), Material = PLASTIC },
			{ Kind = "Boots", Color = Color3.fromRGB(110, 114, 120), Material = PLASTIC },
		} :: { Gear },
	},
	{
		Id = "Drifter",
		Name = "Drifter",
		Rarity = "Epic",
		Head = SKIN,
		Torso = Color3.fromRGB(110, 84, 60),
		Arms = Color3.fromRGB(110, 84, 60),
		Legs = Color3.fromRGB(58, 56, 54),
		Gear = {
			{ Kind = "Brimmed", Color = Color3.fromRGB(50, 44, 40), Material = FABRIC, Accent = Color3.fromRGB(140, 110, 70) },
			{ Kind = "Coat", Color = Color3.fromRGB(110, 84, 60), Material = FABRIC, Accent = Color3.fromRGB(80, 60, 42) },
			{ Kind = "Mask", Color = Color3.fromRGB(130, 60, 48), Material = FABRIC },
			{ Kind = "Bandolier", Color = Color3.fromRGB(56, 42, 32), Material = FABRIC, Accent = Color3.fromRGB(180, 150, 80) },
			{ Kind = "Holster", Color = Color3.fromRGB(64, 48, 36), Material = FABRIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(60, 46, 36), Material = FABRIC },
			{ Kind = "Boots", Color = Color3.fromRGB(56, 42, 32), Material = PLASTIC },
		} :: { Gear },
	},

	-- Legendary: full kit with a signature detail (night vision, glow lines, ghillie).
	{
		Id = "NightOps",
		Name = "Night Ops",
		Rarity = "Legendary",
		Head = Color3.fromRGB(150, 116, 92),
		Torso = Color3.fromRGB(30, 36, 38),
		Arms = Color3.fromRGB(30, 36, 38),
		Legs = Color3.fromRGB(24, 28, 30),
		Gear = {
			{ Kind = "Headset", Color = Color3.fromRGB(22, 24, 26), Material = PLASTIC },
			{ Kind = "Mask", Color = Color3.fromRGB(20, 22, 24), Material = FABRIC },
			{ Kind = "PlateCarrier", Color = Color3.fromRGB(26, 30, 32), Material = FABRIC, Accent = Color3.fromRGB(70, 160, 140) },
			{ Kind = "GlowLines", Color = Color3.fromRGB(70, 160, 140), Material = Enum.Material.Neon },
			{ Kind = "Gloves", Color = Color3.fromRGB(20, 22, 24), Material = FABRIC },
			{ Kind = "ElbowPads", Color = Color3.fromRGB(36, 42, 44), Material = PLASTIC },
			{ Kind = "KneePads", Color = Color3.fromRGB(36, 42, 44), Material = PLASTIC },
			{ Kind = "Holster", Color = Color3.fromRGB(26, 30, 32), Material = FABRIC },
			{ Kind = "Boots", Color = Color3.fromRGB(20, 22, 24), Material = PLASTIC },
		} :: { Gear },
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
			{ Kind = "Headset", Color = Color3.fromRGB(30, 30, 34), Material = PLASTIC },
			{ Kind = "PlateCarrier", Color = Color3.fromRGB(62, 64, 70), Material = METAL, Accent = Color3.fromRGB(150, 60, 50) },
			{ Kind = "ShoulderPads", Color = Color3.fromRGB(70, 72, 78), Material = METAL },
			{ Kind = "GlowLines", Color = Color3.fromRGB(170, 66, 52), Material = Enum.Material.Neon },
			{ Kind = "Gloves", Color = Color3.fromRGB(30, 30, 34), Material = FABRIC },
			{ Kind = "ElbowPads", Color = Color3.fromRGB(70, 72, 78), Material = METAL },
			{ Kind = "KneePads", Color = Color3.fromRGB(70, 72, 78), Material = METAL },
			{ Kind = "Boots", Color = Color3.fromRGB(30, 30, 34), Material = PLASTIC },
		} :: { Gear },
	},
	{
		Id = "Bramble",
		Name = "Bramble",
		Rarity = "Legendary",
		Head = Color3.fromRGB(150, 116, 92),
		Torso = Color3.fromRGB(70, 74, 52),
		Arms = Color3.fromRGB(70, 74, 52),
		Legs = Color3.fromRGB(62, 64, 46),
		Gear = {
			{ Kind = "Ghillie", Color = Color3.fromRGB(86, 92, 58), Material = Enum.Material.Grass, Accent = Color3.fromRGB(110, 96, 64) },
			{ Kind = "Mask", Color = Color3.fromRGB(70, 74, 52), Material = FABRIC },
			{ Kind = "ChestRig", Color = Color3.fromRGB(80, 76, 56), Material = FABRIC },
			{ Kind = "Holster", Color = Color3.fromRGB(70, 66, 48), Material = FABRIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(56, 54, 42), Material = FABRIC },
			{ Kind = "KneePads", Color = Color3.fromRGB(66, 64, 48), Material = PLASTIC },
			{ Kind = "Boots", Color = Color3.fromRGB(56, 46, 36), Material = PLASTIC },
		} :: { Gear },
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

-- Armour camos: paint the helmet or chest plate you wear in a match (the armour itself is
-- looted there). Same shape as a gun camo: a main colour, a second colour and a finish.
export type ArmorCamo = GunSkin

local function camoList(defaultName: string, defaultPrimary: Color3, defaultSecondary: Color3, list: { ArmorCamo }): { ArmorCamo }
	table.insert(list, 1, { Id = "Standard", Name = defaultName, Primary = defaultPrimary, Secondary = defaultSecondary, Material = PLASTIC })
	return list
end

Cosmetics.HelmetCamos = camoList("Standard Issue", Color3.fromRGB(84, 88, 70), Color3.fromRGB(52, 54, 46), {
	{ Id = "Woodland", Name = "Woodland", Rarity = "Uncommon", Primary = Color3.fromRGB(70, 84, 56), Secondary = Color3.fromRGB(96, 78, 56), Material = FABRIC },
	{ Id = "Desert", Name = "Desert", Rarity = "Uncommon", Primary = Color3.fromRGB(170, 150, 110), Secondary = Color3.fromRGB(120, 100, 72), Material = FABRIC },
	{ Id = "Urban", Name = "Urban", Rarity = "Uncommon", Primary = Color3.fromRGB(110, 112, 116), Secondary = Color3.fromRGB(56, 58, 62), Material = PLASTIC },
	{ Id = "Coyote", Name = "Coyote", Rarity = "Uncommon", Primary = Color3.fromRGB(140, 116, 82), Secondary = Color3.fromRGB(70, 60, 46), Material = PLASTIC },
	{ Id = "Midnight", Name = "Midnight", Rarity = "Rare", Primary = Color3.fromRGB(34, 38, 48), Secondary = Color3.fromRGB(70, 76, 92), Material = PLASTIC },
	{ Id = "Arctic", Name = "Arctic", Rarity = "Rare", Primary = Color3.fromRGB(200, 206, 212), Secondary = Color3.fromRGB(120, 128, 138), Material = PLASTIC },
	{ Id = "Tiger", Name = "Tiger Stripe", Rarity = "Rare", Primary = Color3.fromRGB(150, 100, 52), Secondary = Color3.fromRGB(40, 36, 32), Material = FABRIC },
	{ Id = "Riot", Name = "Riot", Rarity = "Rare", Primary = Color3.fromRGB(24, 26, 30), Secondary = Color3.fromRGB(150, 156, 166), Material = PLASTIC },
	{ Id = "Carbon", Name = "Carbon", Rarity = "Epic", Primary = Color3.fromRGB(30, 30, 34), Secondary = Color3.fromRGB(62, 62, 68), Material = Enum.Material.DiamondPlate },
	{ Id = "Bloodstone", Name = "Bloodstone", Rarity = "Epic", Primary = Color3.fromRGB(96, 34, 34), Secondary = Color3.fromRGB(30, 26, 28), Material = METAL },
	{ Id = "Gilded", Name = "Gilded", Rarity = "Legendary", Primary = Color3.fromRGB(200, 160, 70), Secondary = Color3.fromRGB(60, 50, 34), Material = Enum.Material.Foil },
})

Cosmetics.ChestCamos = camoList("Standard Issue", Color3.fromRGB(80, 84, 68), Color3.fromRGB(48, 50, 44), {
	{ Id = "Woodland", Name = "Woodland", Rarity = "Uncommon", Primary = Color3.fromRGB(70, 84, 56), Secondary = Color3.fromRGB(96, 78, 56), Material = FABRIC },
	{ Id = "Desert", Name = "Desert", Rarity = "Uncommon", Primary = Color3.fromRGB(170, 150, 110), Secondary = Color3.fromRGB(120, 100, 72), Material = FABRIC },
	{ Id = "Ranger", Name = "Ranger Green", Rarity = "Uncommon", Primary = Color3.fromRGB(60, 70, 52), Secondary = Color3.fromRGB(40, 44, 36), Material = FABRIC },
	{ Id = "Slate", Name = "Slate", Rarity = "Uncommon", Primary = Color3.fromRGB(80, 86, 92), Secondary = Color3.fromRGB(46, 50, 54), Material = FABRIC },
	{ Id = "Multicam", Name = "Multi-terrain", Rarity = "Rare", Primary = Color3.fromRGB(130, 120, 90), Secondary = Color3.fromRGB(80, 90, 62), Material = FABRIC },
	{ Id = "Arctic", Name = "Arctic", Rarity = "Rare", Primary = Color3.fromRGB(200, 206, 212), Secondary = Color3.fromRGB(120, 128, 138), Material = FABRIC },
	{ Id = "Navy", Name = "Navy", Rarity = "Rare", Primary = Color3.fromRGB(44, 56, 80), Secondary = Color3.fromRGB(90, 100, 120), Material = FABRIC },
	{ Id = "Hazard", Name = "Hazard", Rarity = "Rare", Primary = Color3.fromRGB(176, 140, 50), Secondary = Color3.fromRGB(40, 40, 42), Material = PLASTIC },
	{ Id = "Carbon", Name = "Carbon", Rarity = "Epic", Primary = Color3.fromRGB(30, 30, 34), Secondary = Color3.fromRGB(62, 62, 68), Material = Enum.Material.DiamondPlate },
	{ Id = "Glacier", Name = "Glacier", Rarity = "Epic", Primary = Color3.fromRGB(150, 180, 196), Secondary = Color3.fromRGB(70, 90, 110), Material = PLASTIC },
	{ Id = "Obsidian", Name = "Obsidian", Rarity = "Legendary", Primary = Color3.fromRGB(24, 22, 28), Secondary = Color3.fromRGB(90, 60, 120), Material = Enum.Material.Basalt },
})

-- Gliders: what you fly down on at the start of a match (the match does the flying). A glider
-- is a shape; a glider camo paints it (Canopy = cloth, Accent = pattern, Frame = struts/bar).
export type Glider = {
	Id: string,
	Name: string,
	Shape: string, -- "Delta", "Parafoil", "Kite", "Swept", "Bat", "Phoenix", "Dart", "Manta", "Biplane" or "Canopy"
	Size: number?, -- 1 = normal; smaller or bigger gliders scale round the control bar
	Rarity: string?,
	Price: number?,
	PricePoints: number?,
}

export type GliderCamo = {
	Id: string,
	Name: string,
	Canopy: Color3,
	Accent: Color3,
	Frame: Color3,
	Pattern: string?, -- "Stripe" (default), "Split", "Chevron" or "Tips"
	Material: Enum.Material?,
	Rarity: string?,
	Price: number?,
	PricePoints: number?,
}

Cosmetics.Gliders = {
	{ Id = "Basic", Name = "Delta Glider", Shape = "Delta" },
	{ Id = "Parafoil", Name = "Parafoil", Shape = "Parafoil", Rarity = "Uncommon" },
	{ Id = "Kite", Name = "Box Kite", Shape = "Kite", Rarity = "Uncommon" },
	{ Id = "Swept", Name = "Swept Wing", Shape = "Swept", Rarity = "Rare" },
	{ Id = "Batwing", Name = "Batwing", Shape = "Bat", Rarity = "Epic" },
	{ Id = "Phoenix", Name = "Phoenix", Shape = "Phoenix", Rarity = "Legendary" },
	-- Different sizes and shapes (FREDO: "they don't have to be the same shape").
	{ Id = "Dart", Name = "Dart", Shape = "Dart", Rarity = "Uncommon", Size = 0.8 },
	{ Id = "Manta", Name = "Manta Ray", Shape = "Manta", Rarity = "Rare", Size = 1.2 },
	{ Id = "Biplane", Name = "Twin Deck", Shape = "Biplane", Rarity = "Rare" },
	{ Id = "Brolly", Name = "Storm Brolly", Shape = "Canopy", Rarity = "Epic", Size = 0.9 },
	{ Id = "Condor", Name = "Condor", Shape = "Swept", Rarity = "Epic", Size = 1.45 },
} :: { Glider }

Cosmetics.GliderCamos = {
	{ Id = "Standard", Name = "Standard", Canopy = Color3.fromRGB(96, 100, 84), Accent = Color3.fromRGB(150, 150, 140), Frame = Color3.fromRGB(60, 62, 66) },
	{ Id = "Signal", Name = "Signal", Rarity = "Uncommon", Canopy = Color3.fromRGB(160, 80, 60), Accent = Color3.fromRGB(220, 210, 190), Frame = Color3.fromRGB(60, 62, 66), Pattern = "Split" },
	{ Id = "Dusk", Name = "Dusk", Rarity = "Uncommon", Canopy = Color3.fromRGB(70, 70, 100), Accent = Color3.fromRGB(190, 130, 90), Frame = Color3.fromRGB(40, 40, 44) },
	{ Id = "Dune", Name = "Dune", Rarity = "Uncommon", Canopy = Color3.fromRGB(176, 156, 116), Accent = Color3.fromRGB(110, 90, 64), Frame = Color3.fromRGB(80, 70, 56), Pattern = "Tips" },
	{ Id = "Field", Name = "Field", Rarity = "Uncommon", Canopy = Color3.fromRGB(70, 84, 56), Accent = Color3.fromRGB(40, 44, 36), Frame = Color3.fromRGB(50, 52, 50), Pattern = "Chevron" },
	{ Id = "Coastal", Name = "Coastal", Rarity = "Rare", Canopy = Color3.fromRGB(60, 110, 140), Accent = Color3.fromRGB(230, 230, 220), Frame = Color3.fromRGB(170, 172, 176) },
	{ Id = "Ember", Name = "Ember", Rarity = "Rare", Canopy = Color3.fromRGB(140, 50, 36), Accent = Color3.fromRGB(230, 150, 60), Frame = Color3.fromRGB(36, 34, 34), Pattern = "Chevron" },
	{ Id = "Ranger", Name = "Ranger", Rarity = "Rare", Canopy = Color3.fromRGB(56, 72, 52), Accent = Color3.fromRGB(180, 160, 100), Frame = Color3.fromRGB(46, 46, 44), Pattern = "Split" },
	{ Id = "Stormwing", Name = "Stormwing", Rarity = "Epic", Canopy = Color3.fromRGB(70, 50, 110), Accent = Color3.fromRGB(150, 110, 220), Frame = Color3.fromRGB(30, 30, 36), Pattern = "Chevron" },
	{ Id = "Nightjar", Name = "Nightjar", Rarity = "Epic", Canopy = Color3.fromRGB(28, 30, 36), Accent = Color3.fromRGB(90, 160, 150), Frame = Color3.fromRGB(20, 20, 22), Pattern = "Tips" },
	{ Id = "Blaze", Name = "Blaze", Rarity = "Legendary", Canopy = Color3.fromRGB(190, 100, 40), Accent = Color3.fromRGB(240, 200, 90), Frame = Color3.fromRGB(60, 40, 30), Pattern = "Chevron", Material = Enum.Material.Foil },
} :: { GliderCamo }

---------------------------------------------------------------------------
-- Item of the Week: a matching set (outfit, helmet camo, chest plate camo, gun camo and an
-- emote) that is only sold in its week. Set items are Epic (coins), so the whole set can be
-- bought at once for less (SetDiscount). Sets take turns, one per week.
---------------------------------------------------------------------------

export type WeeklySet = {
	Id: string,
	Name: string,
	Blurb: string,
	Items: { [string]: string }, -- Category = item id
}

Cosmetics.SetDiscount = 0.2 -- the whole set costs 20% less than buying each piece
Cosmetics.SetOrder = { "Outfit", "Helmet", "Chest", "GunSkin", "Emote" }

-- One set's pieces. Each look is added to its normal list with Set = the set's id, which keeps
-- it out of the daily Store (it's only sold in its week) but in the Locker once you own it.
local function setPieces(id: string, name: string, colors: { Main: Color3, Dark: Color3, Light: Color3, Accent: Color3 }, gear: { Gear }, material: Enum.Material)
	table.insert(Cosmetics.Outfits, {
		Id = id,
		Name = name,
		Rarity = "Epic",
		Set = id,
		Head = SKIN,
		Torso = colors.Main,
		Arms = colors.Main,
		Legs = colors.Dark,
		Gear = gear,
	} :: any)
	table.insert(Cosmetics.HelmetCamos, { Id = id, Name = name, Rarity = "Epic", Set = id, Primary = colors.Main, Secondary = colors.Accent, Material = material } :: any)
	table.insert(Cosmetics.ChestCamos, { Id = id, Name = name, Rarity = "Epic", Set = id, Primary = colors.Main, Secondary = colors.Dark, Material = material } :: any)
	table.insert(Cosmetics.GunSkins, { Id = id, Name = name, Rarity = "Epic", Set = id, Primary = colors.Main, Secondary = colors.Accent, Material = material } :: any)
end

Cosmetics.WeeklySets = {
	{ Id = "Wolfpack", Name = "Wolfpack", Blurb = "Grey and white winter kit.", Items = { Outfit = "Wolfpack", Helmet = "Wolfpack", Chest = "Wolfpack", GunSkin = "Wolfpack", Emote = "Signal" } },
	{ Id = "Viper", Name = "Viper", Blurb = "Black and venom green.", Items = { Outfit = "Viper", Helmet = "Viper", Chest = "Viper", GunSkin = "Viper", Emote = "Drill" } },
	{ Id = "Sandstorm", Name = "Sandstorm", Blurb = "Desert tan with burnt orange.", Items = { Outfit = "Sandstorm", Helmet = "Sandstorm", Chest = "Sandstorm", GunSkin = "Sandstorm", Emote = "Signal" } },
	{ Id = "Crimson", Name = "Crimson", Blurb = "Deep red and gunmetal.", Items = { Outfit = "Crimson", Helmet = "Crimson", Chest = "Crimson", GunSkin = "Crimson", Emote = "Drill" } },
} :: { WeeklySet }

setPieces("Wolfpack", "Wolfpack", { Main = Color3.fromRGB(150, 154, 160), Dark = Color3.fromRGB(80, 84, 92), Light = Color3.fromRGB(210, 212, 214), Accent = Color3.fromRGB(210, 212, 214) }, {
	{ Kind = "Hood", Color = Color3.fromRGB(190, 192, 196), Material = FABRIC, Accent = Color3.fromRGB(110, 114, 120) },
	{ Kind = "Mask", Color = Color3.fromRGB(120, 124, 130), Material = FABRIC },
	{ Kind = "ChestRig", Color = Color3.fromRGB(100, 104, 110), Material = FABRIC },
	{ Kind = "Gloves", Color = Color3.fromRGB(60, 62, 68), Material = FABRIC },
	{ Kind = "Boots", Color = Color3.fromRGB(70, 72, 78), Material = PLASTIC },
}, FABRIC)
setPieces("Viper", "Viper", { Main = Color3.fromRGB(40, 44, 40), Dark = Color3.fromRGB(26, 28, 26), Light = Color3.fromRGB(120, 170, 70), Accent = Color3.fromRGB(110, 160, 60) }, {
	{ Kind = "Headset", Color = Color3.fromRGB(26, 28, 26), Material = PLASTIC },
	{ Kind = "Mask", Color = Color3.fromRGB(34, 38, 34), Material = FABRIC },
	{ Kind = "ChestRig", Color = Color3.fromRGB(46, 52, 44), Material = FABRIC, Accent = Color3.fromRGB(110, 160, 60) },
	{ Kind = "GlowLines", Color = Color3.fromRGB(110, 160, 60), Material = Enum.Material.Neon },
	{ Kind = "Gloves", Color = Color3.fromRGB(24, 26, 24), Material = FABRIC },
	{ Kind = "Boots", Color = Color3.fromRGB(30, 32, 30), Material = PLASTIC },
}, PLASTIC)
setPieces("Sandstorm", "Sandstorm", { Main = Color3.fromRGB(170, 146, 106), Dark = Color3.fromRGB(110, 90, 64), Light = Color3.fromRGB(210, 190, 150), Accent = Color3.fromRGB(176, 96, 50) }, {
	{ Kind = "Brimmed", Color = Color3.fromRGB(150, 126, 88), Material = FABRIC, Accent = Color3.fromRGB(176, 96, 50) },
	{ Kind = "Goggles", Color = Color3.fromRGB(70, 60, 46), Material = PLASTIC, Accent = Color3.fromRGB(200, 120, 50) },
	{ Kind = "Scarf", Color = Color3.fromRGB(176, 96, 50), Material = FABRIC },
	{ Kind = "Bandolier", Color = Color3.fromRGB(110, 90, 64), Material = FABRIC, Accent = Color3.fromRGB(176, 140, 70) },
	{ Kind = "Gloves", Color = Color3.fromRGB(120, 100, 72), Material = FABRIC },
	{ Kind = "Boots", Color = Color3.fromRGB(90, 70, 50), Material = PLASTIC },
}, FABRIC)
setPieces("Crimson", "Crimson", { Main = Color3.fromRGB(110, 36, 36), Dark = Color3.fromRGB(54, 56, 60), Light = Color3.fromRGB(170, 60, 56), Accent = Color3.fromRGB(60, 62, 68) }, {
	{ Kind = "Headset", Color = Color3.fromRGB(40, 40, 44), Material = PLASTIC },
	{ Kind = "Coat", Color = Color3.fromRGB(90, 30, 30), Material = FABRIC, Accent = Color3.fromRGB(60, 62, 68) },
	{ Kind = "Holster", Color = Color3.fromRGB(40, 40, 44), Material = FABRIC },
	{ Kind = "Gloves", Color = Color3.fromRGB(30, 30, 34), Material = FABRIC },
	{ Kind = "Boots", Color = Color3.fromRGB(34, 34, 38), Material = PLASTIC },
}, METAL)

---------------------------------------------------------------------------
-- Rarity and prices
---------------------------------------------------------------------------

-- Every Store item has a rarity. The rarity sets its price, so prices are all changed here.
-- Uncommon to Epic cost coins. Legendary items cost Rush Points (RP) OR coins
-- (LegendaryCoins), whichever the player picks.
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
	Helmet = { Uncommon = 700, Rare = 1100, Epic = 1600, Legendary = 600 },
	Chest = { Uncommon = 800, Rare = 1200, Epic = 1800, Legendary = 700 },
	Glider = { Uncommon = 1000, Rare = 1500, Epic = 2200, Legendary = 900 },
	GliderCamo = { Uncommon = 500, Rare = 800, Epic = 1200, Legendary = 500 },
}

-- The coin price of Legendary items (they can also be bought with the RP price above).
Cosmetics.LegendaryCoins = {
	Outfit = 4000,
	Backpack = 2300,
	GunSkin = 2700,
	Breaker = 1800,
	Emote = 1500,
	Helmet = 2400,
	Chest = 2700,
	Glider = 3300,
	GliderCamo = 1800,
}

-- Emotes live in Shared.Emotes (with their animations); the Locker and Store list them here.
Cosmetics.Emotes = Emotes.List

local LISTS = {
	Outfit = Cosmetics.Outfits,
	Backpack = Cosmetics.Backpacks,
	GunSkin = Cosmetics.GunSkins,
	Breaker = Cosmetics.BreakerSkins,
	Emote = Cosmetics.Emotes,
	Helmet = Cosmetics.HelmetCamos,
	Chest = Cosmetics.ChestCamos,
	Glider = Cosmetics.Gliders,
	GliderCamo = Cosmetics.GliderCamos,
}
for category, items in LISTS do
	for _, item in items :: { any } do
		local rarity = item.Rarity
		if rarity then
			local price = Cosmetics.Prices[category][rarity]
			if rarity == "Legendary" then
				item.PricePoints = price
				item.Price = Cosmetics.LegendaryCoins[category]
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
-- Helmet and Chest are camos for the armour you loot in a match; Glider is the glider you drop on.
Cosmetics.Categories = { "Outfit", "Backpack", "GunSkin", "Breaker", "Emote", "Helmet", "Chest", "Glider", "GliderCamo" }
Cosmetics.CategoryNames = {
	Outfit = "SKIN",
	Backpack = "BACKPACK",
	GunSkin = "GUN CAMO",
	Breaker = "MELEE CAMO",
	Emote = "EMOTE",
	Helmet = "HELMET CAMO",
	Chest = "CHEST PLATE CAMO",
	Glider = "GLIDER",
	GliderCamo = "GLIDER CAMO",
}
-- Section titles in the Store.
Cosmetics.StoreSectionNames = {
	Outfit = "SKINS",
	Backpack = "BACKPACKS",
	GunSkin = "GUN CAMOS",
	Breaker = "MELEE CAMOS",
	Emote = "EMOTES",
	Helmet = "HELMET CAMOS",
	Chest = "CHEST PLATE CAMOS",
	Glider = "GLIDERS",
	GliderCamo = "GLIDER CAMOS",
}
Cosmetics.Defaults = { Outfit = "Avatar", Backpack = "None", GunSkin = "Factory", Breaker = "Classic", Emote = "Wave", Helmet = "Standard", Chest = "Standard", Glider = "Basic", GliderCamo = "Standard" }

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
	elseif category == "Helmet" then
		return Cosmetics.HelmetCamos
	elseif category == "Chest" then
		return Cosmetics.ChestCamos
	elseif category == "Glider" then
		return Cosmetics.Gliders
	elseif category == "GliderCamo" then
		return Cosmetics.GliderCamos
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
	elseif category == "GunSkin" or category == "Helmet" or category == "Chest" then
		return if item.Primary then { item.Primary, item.Secondary } else { Color3.fromRGB(46, 48, 52), Color3.fromRGB(88, 92, 98) }
	elseif category == "GliderCamo" then
		return { item.Canopy, item.Accent, item.Frame }
	elseif category == "Glider" then
		return { Cosmetics.RarityColors[item.Rarity] or Color3.fromRGB(96, 100, 84), Color3.fromRGB(60, 62, 66) }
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
-- ShopPerCategory of each kind, in Cosmetics.Categories order. Each section shows ONE top item
-- (Epic or Legendary, ShopTopPerCategory) a day and fills the rest with Uncommon/Rare items.
-- Each pool works through ALL its items in a shuffled order (a "cycle") before any item comes
-- back, so nothing is gone for good. Every cycle gets a fresh order, and the first day of a cycle
-- never repeats the last day of the one before. More items = a longer cycle.
Cosmetics.ShopTopPerCategory = 1
local TOP_RARITY = { Epic = true, Legendary = true }

local function shuffled(key: string, cycle: number, items: { string }): { string }
	local order = table.clone(items)
	local seed = cycle * 7919 + #key * 104729 + string.byte(key, 1) * 31 + string.byte(key, #key) * 17 + 13
	local random = Random.new(seed)
	for i = #order, 2, -1 do
		local j = random:NextInteger(1, i)
		order[i], order[j] = order[j], order[i]
	end
	return order
end

-- `per` items from `pool` for this rotation, cycling through the whole pool before repeats.
local function cyclePicks(key: string, pool: { string }, per: number, rotation: number): { string }
	local count = #pool
	if count == 0 or per <= 0 then
		return {}
	end
	per = math.min(per, count)
	local days = math.max(1, math.ceil(count / per))
	local cycle = rotation // days
	local day = rotation % days
	local order = shuffled(key, cycle, pool)
	if days >= 3 then
		-- Keep last cycle's final items off this cycle's first day (swap them into day 2).
		local before = shuffled(key, cycle - 1, pool)
		local lastDay: { [string]: boolean } = {}
		for i = (days - 1) * per + 1, count do
			lastDay[before[i]] = true
		end
		local spare = per + 1
		for i = 1, per do
			if lastDay[order[i]] then
				while spare <= math.min(2 * per, count) and lastDay[order[spare]] do
					spare += 1
				end
				if spare <= math.min(2 * per, count) then
					order[i], order[spare] = order[spare], order[i]
					spare += 1
				end
			end
		end
	end
	-- The last day of a cycle may be short; top it up from the start of the cycle.
	local picks = {}
	for i = 1, per do
		table.insert(picks, order[(day * per + i - 1) % count + 1])
	end
	return picks
end

function Cosmetics.shopItems(rotation: number): { { Category: string, Id: string } }
	local per = Cosmetics.ShopPerCategory
	local picks = {}
	for _, category in Cosmetics.Categories do
		local top: { string } = {}
		local rest: { string } = {}
		for _, item in Cosmetics.list(category) do
			if (item.Price or item.PricePoints) and not item.Set then
				table.insert(if TOP_RARITY[item.Rarity or ""] then top else rest, item.Id)
			end
		end
		local topCount = math.min(Cosmetics.ShopTopPerCategory, #top)
		if #rest < per - topCount then
			-- Not enough everyday items to fill the section: use more top ones.
			topCount = math.min(#top, per - #rest)
		end
		for _, id in cyclePicks(category .. "Top", top, topCount, rotation) do
			table.insert(picks, { Category = category, Id = id })
		end
		for _, id in cyclePicks(category, rest, per - topCount, rotation) do
			table.insert(picks, { Category = category, Id = id })
		end
	end
	return picks
end

-- Item of the Week: one Epic or Legendary item from any section, changing every Monday at
-- 00:00 (server time, UTC). Works through every top item before any comes back.
Cosmetics.WeekSeconds = 7 * 24 * 60 * 60
local WEEK_START = 4 * 24 * 60 * 60 -- 1 Jan 1970 was a Thursday; the first Monday is 4 days later

function Cosmetics.weekNumber(serverTime: number): number
	return math.floor((serverTime - WEEK_START) / Cosmetics.WeekSeconds)
end

-- When the current week's item changes (server time).
function Cosmetics.weekEnds(serverTime: number): number
	return (Cosmetics.weekNumber(serverTime) + 1) * Cosmetics.WeekSeconds + WEEK_START
end

function Cosmetics.weeklySet(serverTime: number): WeeklySet?
	local sets = Cosmetics.WeeklySets
	if #sets == 0 then
		return nil
	end
	return sets[Cosmetics.weekNumber(serverTime) % #sets + 1]
end

-- The set's pieces in Store order, each as { Category, Id, Item }.
function Cosmetics.setItems(set: WeeklySet): { { Category: string, Id: string, Item: any } }
	local pieces = {}
	for _, category in Cosmetics.SetOrder do
		local id = set.Items[category]
		local item = id and Cosmetics.find(category, id)
		if item then
			table.insert(pieces, { Category = category, Id = id :: string, Item = item })
		end
	end
	return pieces
end

-- Coins for the pieces of the set you don't own yet, with the set discount (nil if you own
-- them all). Only coin-priced pieces count.
function Cosmetics.setPrice(set: WeeklySet, owned: { [string]: boolean }): number?
	local total, missing = 0, 0
	for _, piece in Cosmetics.setItems(set) do
		if not Cosmetics.owns(owned, piece.Category, piece.Id) and piece.Item.Price then
			total += piece.Item.Price
			missing += 1
		end
	end
	if missing == 0 then
		return nil
	end
	if missing == 1 then
		return total
	end
	return math.floor(total * (1 - Cosmetics.SetDiscount) / 10 + 0.5) * 10
end

function Cosmetics.inShop(serverTime: number, category: string, id: string): boolean
	local set = Cosmetics.weeklySet(serverTime)
	if set and set.Items[category] == id then
		return true
	end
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

local buildDetailedGear: (Model, Model, Gear, boolean, BasePart?, BasePart?, Gear) -> ()

-- Head gear sizing that works on any rig. The skull size `s` comes from the head's narrower
-- horizontal side (a tall head box, a classic 2-wide R6 head or a big custom mesh would otherwise
-- blow gear up), clamped to sane limits. `lift` moves gear designed around a head s tall so it sits
-- on the real head's top instead of its centre.
local function headFit(head: BasePart): (number, number)
	local size = head.Size
	local s = math.clamp(math.min(size.X, size.Z, math.max(size.Y, 1)), 0.9, 1.8)
	local lift = math.clamp(size.Y / 2 - s / 2, -0.3, 0.6)
	return s, lift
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

local DARK = Color3.fromRGB(26, 26, 28)
local BRASS = Color3.fromRGB(176, 140, 70)

-- Small helper: a cylinder part (its length runs along the part's own X).
local function addCylinder(folder: Model, attachTo: BasePart, length: number, width: number, offset: CFrame, gear: Gear): Part
	local part = addPart(folder, attachTo, Vector3.new(length, width, width), offset, gear)
	part.Shape = Enum.PartType.Cylinder
	return part
end

-- Backpack straps that look like real webbing: a thin band over each shoulder and down the
-- chest (not a hoop round the whole body), a buckle at the bottom and a sternum strap.
local function packStraps(folder: Model, torso: BasePart, t: Vector3, trim: Gear)
	local band = math.clamp(t.X * 0.085, 0.12, 0.22)
	local thick = 0.05
	local buckle: Gear = { Kind = trim.Kind, Color = DARK, Material = PLASTIC }
	for _, side in { -1, 1 } do
		local x = side * t.X * 0.24
		-- Over the shoulder (front to back across the top).
		addPart(folder, torso, Vector3.new(band, thick, t.Z * 0.98), CFrame.new(x, t.Y * 0.5 + thick / 2, 0), trim)
		-- Down the chest, angled in a little towards the bottom.
		addPart(folder, torso, Vector3.new(band, t.Y * 0.62, thick), CFrame.new(x * 0.9, t.Y * 0.18, -t.Z * 0.5 - thick / 2) * CFrame.Angles(0, 0, math.rad(side * 6)), trim)
		addPart(folder, torso, Vector3.new(band * 1.15, band * 0.7, thick * 1.6), CFrame.new(x * 0.8, -t.Y * 0.14, -t.Z * 0.5 - thick), buckle)
	end
	addPart(folder, torso, Vector3.new(t.X * 0.42, band * 0.45, thick), CFrame.new(0, t.Y * 0.22, -t.Z * 0.5 - thick), trim)
	addPart(folder, torso, Vector3.new(band * 0.6, band * 0.6, thick * 1.8), CFrame.new(0, t.Y * 0.22, -t.Z * 0.5 - thick * 1.4), buckle)
end

-- A detailed pack body: rounded top, front pocket with a zip, compression straps, side bottle
-- pockets, a grab handle and zip pulls. `at` is the centre of the bag on the back.
local function packBody(folder: Model, torso: BasePart, size: Vector3, at: CFrame, gear: Gear, trim: Gear)
	local w, h, d = size.X, size.Y, size.Z
	local zip: Gear = { Kind = gear.Kind, Color = DARK, Material = PLASTIC }
	local metal: Gear = { Kind = gear.Kind, Color = Color3.fromRGB(150, 150, 150), Material = Enum.Material.Metal }
	-- Main body (slightly shorter, so the round top makes up the height).
	addPart(folder, torso, Vector3.new(w, h * 0.82, d), at * CFrame.new(0, -h * 0.09, 0), gear)
	addCylinder(folder, torso, w, d, at * CFrame.new(0, h * 0.32, 0), gear)
	-- Zip round the top and down the sides.
	addCylinder(folder, torso, w * 1.01, d * 0.3, at * CFrame.new(0, h * 0.32, d * 0.36), zip)
	-- Front pocket with its own zip and two pulls.
	local pocket = at * CFrame.new(0, -h * 0.2, d / 2 + d * 0.18)
	addPart(folder, torso, Vector3.new(w * 0.78, h * 0.42, d * 0.36), pocket, gear, true)
	addPart(folder, torso, Vector3.new(w * 0.62, 0.04, 0.04), pocket * CFrame.new(0, h * 0.13, d * 0.17), zip)
	for _, side in { -1, 1 } do
		addPart(folder, torso, Vector3.new(0.05, 0.16, 0.03), pocket * CFrame.new(side * w * 0.08, h * 0.13 - 0.08, d * 0.19), metal)
	end
	-- Two compression straps across the front, with buckles.
	for _, y in { h * 0.18, -h * 0.02 } do
		addPart(folder, torso, Vector3.new(w * 1.02, 0.07, d * 1.02), at * CFrame.new(0, y, 0.01), trim)
		addPart(folder, torso, Vector3.new(0.14, 0.11, 0.05), at * CFrame.new(w * 0.22, y, d / 2 + 0.03), zip)
	end
	-- Mesh bottle pockets on the sides.
	for _, side in { -1, 1 } do
		addPart(folder, torso, Vector3.new(0.14, h * 0.32, d * 0.7), at * CFrame.new(side * (w / 2 + 0.07), -h * 0.28, 0), trim, true)
	end
	-- Grab handle on top and a darker base.
	addPart(folder, torso, Vector3.new(w * 0.3, 0.06, 0.12), at * CFrame.new(0, h * 0.32 + d * 0.5 + 0.04, -d * 0.1), trim)
	addPart(folder, torso, Vector3.new(w * 1.01, h * 0.1, d * 1.01), at * CFrame.new(0, -h * 0.47, 0), trim)
end

-- The detailed gear used by Rare, Epic and Legendary outfits: layered kit (plates, pouches, comms,
-- night vision, holsters) and a few everyday pieces (hoods, coats, wide hats, headphones).
-- In a body part's own space, -Z is the front.
buildDetailedGear = function(character: Model, folder: Model, gear: Gear, isR15: boolean, torso: BasePart?, head: BasePart?, trim: Gear)
	local kind = gear.Kind
	local function tone(color: Color3, material: Enum.Material?): Gear
		return { Kind = kind, Color = color, Material = material or gear.Material }
	end
	local accent = tone(gear.Accent or gear.Color:Lerp(Color3.new(1, 1, 1), 0.3))
	local dark = tone(DARK, PLASTIC)

	if head and kind == "TacHelmet" then
		-- High-cut helmet: shell, side rails, front shroud, rear battery pouch. Night vision if Accent.
		local s, lift = headFit(head)
		local up = CFrame.new(0, lift, 0)
		addPart(folder, head, Vector3.new(s * 1.13, s * 0.9, s * 1.17), up * CFrame.new(0, s * 0.2, s * 0.06), gear, true)
		for _, side in { -1, 1 } do
			addPart(folder, head, Vector3.new(0.07, s * 0.12, s * 0.58), up * CFrame.new(side * s * 0.565, s * 0.16, s * 0.05), trim)
		end
		addPart(folder, head, Vector3.new(s * 0.26, s * 0.16, 0.08), up * CFrame.new(0, s * 0.4, -s * 0.47) * CFrame.Angles(math.rad(-24), 0, 0), trim)
		addPart(folder, head, Vector3.new(s * 0.32, s * 0.18, 0.12), up * CFrame.new(0, s * 0.3, s * 0.62) * CFrame.Angles(math.rad(18), 0, 0), trim)
		if gear.Accent then
			local lens = tone(gear.Accent, Enum.Material.Glass)
			for _, side in { -1, 1 } do
				-- Tubes flipped up, lenses glinting.
				local at = up * CFrame.new(side * s * 0.1, s * 0.52, -s * 0.56) * CFrame.Angles(math.rad(70), 0, 0) * CFrame.Angles(0, math.rad(90), 0)
				addCylinder(folder, head, 0.36, 0.17, at, dark)
				addCylinder(folder, head, 0.04, 0.15, at * CFrame.new(0.19, 0, 0), lens)
			end
			addPart(folder, head, Vector3.new(s * 0.34, 0.08, 0.1), up * CFrame.new(0, s * 0.44, -s * 0.54), dark)
		end
	elseif head and (kind == "Headset" or kind == "Headphones") then
		local s, lift = headFit(head)
		local up = CFrame.new(0, lift, 0)
		local cups = if kind == "Headphones" and gear.Accent then accent else gear
		for _, side in { -1, 1 } do
			addCylinder(folder, head, 0.18, s * 0.42, up * CFrame.new(side * s * 0.56, -s * 0.02, 0.02), cups)
		end
		-- Band over the top (hidden under helmets).
		addPart(folder, head, Vector3.new(s * 1.12, 0.09, 0.16), up * CFrame.new(0, s * 0.54, 0.02), gear)
		if kind == "Headset" then
			-- Boom mic from the left cup to the mouth.
			addPart(folder, head, Vector3.new(0.05, 0.05, s * 0.48), up * CFrame.new(-s * 0.5, -s * 0.2, -s * 0.24) * CFrame.Angles(0, math.rad(-28), 0), dark)
			addPart(folder, head, Vector3.new(0.12, 0.12, 0.12), up * CFrame.new(-s * 0.36, -s * 0.22, -s * 0.48), dark, true)
		end
	elseif head and kind == "Goggles" then
		local s, lift = headFit(head)
		local up = CFrame.new(0, lift, 0)
		addPart(folder, head, Vector3.new(s * 1.1, s * 0.12, s * 1.12), up * CFrame.new(0, s * 0.1, 0.02), trim, true)
		addPart(folder, head, Vector3.new(s * 0.78, s * 0.28, 0.1), up * CFrame.new(0, s * 0.1, -s * 0.53), gear)
		local lens = tone(gear.Accent or Color3.fromRGB(70, 80, 90), Enum.Material.Glass)
		for _, side in { -1, 1 } do
			addPart(folder, head, Vector3.new(s * 0.3, s * 0.2, 0.06), up * CFrame.new(side * s * 0.18, s * 0.1, -s * 0.585), lens)
		end
	elseif head and kind == "Mask" then
		-- Neck gaiter pulled up to the nose.
		local s, lift = headFit(head)
		local up = CFrame.new(0, lift, 0)
		addPart(folder, head, Vector3.new(s * 1.06, s * 0.62, s * 1.1), up * CFrame.new(0, -s * 0.2, 0.01), gear, true)
	elseif head and kind == "Brimmed" then
		-- Wide-brim hat with a band.
		local s, lift = headFit(head)
		local up = CFrame.new(0, lift, 0)
		local flat = CFrame.Angles(0, 0, math.rad(90))
		addCylinder(folder, head, 0.08, s * 1.7, up * CFrame.new(0, s * 0.22, 0.02) * flat, gear)
		addCylinder(folder, head, s * 0.46, s * 1.02, up * CFrame.new(0, s * 0.44, 0.02) * flat, gear)
		addCylinder(folder, head, s * 0.12, s * 1.04, up * CFrame.new(0, s * 0.27, 0.02) * flat, accent)
	elseif torso and (kind == "PlateCarrier" or kind == "ChestRig") then
		local t = torso.Size
		local front, back = -(t.Z * 0.5 + 0.1), t.Z * 0.5 + 0.1
		local h = if isR15 then t.Y * 0.84 else t.Y * 0.66
		local y = if isR15 then -t.Y * 0.04 else t.Y * 0.1
		local top = t.Y * 0.5
		if kind == "PlateCarrier" then
			addPart(folder, torso, Vector3.new(t.X * 0.86, h, 0.22), CFrame.new(0, y, front), gear)
			addPart(folder, torso, Vector3.new(t.X * 0.86, h, 0.22), CFrame.new(0, y, back), gear)
			for _, side in { -1, 1 } do
				-- Cummerbund wrapping the sides.
				addPart(folder, torso, Vector3.new(t.X * 0.16, h * 0.6, t.Z * 1.28), CFrame.new(side * t.X * 0.46, y - h * 0.16, 0), trim)
			end
		else
			-- Lighter chest rig: a pouch panel low on the chest, crossed straps on the back.
			addPart(folder, torso, Vector3.new(t.X * 0.84, h * 0.42, 0.2), CFrame.new(0, y - h * 0.18, front), gear)
			for _, tilt in { -32, 32 } do
				addPart(folder, torso, Vector3.new(t.X * 0.13, t.Y * 0.98, 0.08), CFrame.new(0, 0, t.Z * 0.5 + 0.05) * CFrame.Angles(0, 0, math.rad(tilt)), trim)
			end
		end
		-- Shoulder straps over the top.
		local plateTop = if kind == "PlateCarrier" then y + h * 0.5 else y - h * 0.18 + h * 0.21
		for _, side in { -1, 1 } do
			local x = side * t.X * 0.27
			local riseFront = top - plateTop
			addPart(folder, torso, Vector3.new(t.X * 0.17, riseFront + 0.06, 0.14), CFrame.new(x, plateTop + riseFront * 0.5, front + 0.02), trim)
			addPart(folder, torso, Vector3.new(t.X * 0.17, 0.12, t.Z * 1.26), CFrame.new(x, top + 0.02, 0), trim)
			if kind == "PlateCarrier" then
				addPart(folder, torso, Vector3.new(t.X * 0.17, riseFront + 0.06, 0.14), CFrame.new(x, plateTop + riseFront * 0.5, back - 0.02), trim)
			end
		end
		-- Magazine pouches with flaps and the mags' tips showing.
		local pouchY = if kind == "PlateCarrier" then y - h * 0.22 else y - h * 0.18
		local count = if kind == "PlateCarrier" then 3 else 4
		local spacing = t.X * (if count == 3 then 0.25 else 0.2)
		for i = 1, count do
			local x = (i - (count + 1) / 2) * spacing
			addPart(folder, torso, Vector3.new(spacing * 0.84, h * 0.32, 0.2), CFrame.new(x, pouchY, front - 0.2), gear)
			addPart(folder, torso, Vector3.new(spacing * 0.88, h * 0.08, 0.23), CFrame.new(x, pouchY + h * 0.15, front - 0.2), trim)
			addPart(folder, torso, Vector3.new(spacing * 0.5, h * 0.05, 0.12), CFrame.new(x, pouchY + h * 0.21, front - 0.19), dark)
		end
		if kind == "PlateCarrier" then
			-- Admin panel and a patch up top, radio on the left side.
			addPart(folder, torso, Vector3.new(t.X * 0.34, h * 0.2, 0.08), CFrame.new(-t.X * 0.14, y + h * 0.26, front - 0.14), trim)
			addPart(folder, torso, Vector3.new(t.X * 0.22, h * 0.15, 0.05), CFrame.new(t.X * 0.22, y + h * 0.27, front - 0.13), accent)
			addPart(folder, torso, Vector3.new(t.X * 0.15, h * 0.36, t.Z * 0.46), CFrame.new(-t.X * 0.58, y - h * 0.05, t.Z * 0.12), trim)
			addPart(folder, torso, Vector3.new(0.05, t.Y * 0.7, 0.05), CFrame.new(-t.X * 0.58, y + h * 0.42, t.Z * 0.26), dark)
		elseif gear.Accent then
			-- A patch on the rig (a cross for the medic look).
			addPart(folder, torso, Vector3.new(t.X * 0.24, h * 0.07, 0.05), CFrame.new(0, y + h * 0.18, front + 0.07), accent)
			addPart(folder, torso, Vector3.new(t.X * 0.08, h * 0.22, 0.05), CFrame.new(0, y + h * 0.18, front + 0.07), accent)
		end
	elseif torso and kind == "Bandolier" then
		local t = torso.Size
		local strap = CFrame.Angles(0, 0, math.rad(-38))
		addPart(folder, torso, Vector3.new(t.X * 0.15, t.Y * 1.3, t.Z * 1.14), strap, gear)
		local shell = tone(gear.Accent or BRASS, METAL)
		for i = -3, 3 do
			addCylinder(folder, torso, 0.2, 0.1, strap * CFrame.new(0, i * t.Y * 0.13, -(t.Z * 0.57 + 0.05)), shell)
		end
	elseif torso and kind == "Hood" then
		-- Hood down behind the neck, drawstrings and a front pocket.
		local t = torso.Size
		addPart(folder, torso, Vector3.new(t.X * 0.64, t.Y * 0.34, t.Z * 0.95), CFrame.new(0, t.Y * 0.44, t.Z * 0.4), gear, true)
		addPart(folder, torso, Vector3.new(t.X * 0.7, t.Y * 0.14, t.Z * 1.2), CFrame.new(0, t.Y * 0.47, 0.02), trim, true)
		for _, side in { -1, 1 } do
			addPart(folder, torso, Vector3.new(0.05, t.Y * 0.3, 0.05), CFrame.new(side * t.X * 0.1, t.Y * 0.27, -(t.Z * 0.5 + 0.04)), accent)
		end
		addPart(folder, torso, Vector3.new(t.X * 0.56, t.Y * 0.22, 0.06), CFrame.new(0, -t.Y * 0.26, -(t.Z * 0.5 + 0.03)), trim)
	elseif torso and kind == "Coat" then
		-- Long open coat: collar and lapels on the chest, tails on each upper leg.
		local t = torso.Size
		addPart(folder, torso, Vector3.new(t.X * 0.62, t.Y * 0.18, 0.12), CFrame.new(0, t.Y * 0.54, t.Z * 0.42), gear)
		for _, side in { -1, 1 } do
			addPart(folder, torso, Vector3.new(0.12, t.Y * 0.18, t.Z * 0.6), CFrame.new(side * t.X * 0.3, t.Y * 0.54, t.Z * 0.1) * CFrame.Angles(0, side * math.rad(-12), 0), gear)
			addPart(folder, torso, Vector3.new(t.X * 0.12, t.Y * 0.62, 0.05), CFrame.new(side * t.X * 0.2, t.Y * 0.12, -(t.Z * 0.5 + 0.03)) * CFrame.Angles(0, 0, side * math.rad(-14)), accent)
			local leg = bodyPart(character, if side < 0 then "LeftUpperLeg" else "RightUpperLeg", if side < 0 then "Left Leg" else "Right Leg")
			if leg then
				local g = leg.Size
				local len = if isR15 then g.Y * 1.1 else g.Y * 0.6
				local y = if isR15 then g.Y * 0.5 - len * 0.5 else g.Y * 0.5 - len * 0.5
				addPart(folder, leg, Vector3.new(g.X * 1.12, len, 0.1), CFrame.new(0, y, g.Z * 0.56), gear)
				addPart(folder, leg, Vector3.new(0.1, len, g.Z * 1.12), CFrame.new(side * g.X * 0.56, y, 0), gear)
			end
		end
	elseif kind == "Holster" then
		local leg = bodyPart(character, "RightUpperLeg", "Right Leg")
		if leg then
			local g = leg.Size
			local y = if isR15 then 0 else g.Y * 0.22
			local span = if isR15 then g.Y * 0.6 else g.Y * 0.3
			addPart(folder, leg, Vector3.new(0.1, span, g.Z * 0.62), CFrame.new(g.X * 0.55, y, 0), gear)
			addPart(folder, leg, Vector3.new(0.24, span * 0.8, g.Z * 0.42), CFrame.new(g.X * 0.64, y - span * 0.08, -g.Z * 0.04), trim)
			addPart(folder, leg, Vector3.new(0.2, 0.36, 0.18), CFrame.new(g.X * 0.64, y + span * 0.46, g.Z * 0.06) * CFrame.Angles(math.rad(-15), 0, 0), dark)
			for _, dy in { span * 0.3, -span * 0.3 } do
				addPart(folder, leg, Vector3.new(g.X * 1.08, 0.1, g.Z * 1.08), CFrame.new(0, y + dy, 0), trim)
			end
		end
	elseif kind == "ShoulderPads" or kind == "ElbowPads" or kind == "GlowLines" then
		for _, side in { "Left", "Right" } do
			local sign = if side == "Left" then -1 else 1
			local upper = bodyPart(character, `{side}UpperArm`, `{side} Arm`)
			if upper and kind == "ShoulderPads" then
				local a = upper.Size
				local y = if isR15 then a.Y * 0.24 else a.Y * 0.32
				addPart(folder, upper, Vector3.new(a.X * 1.3, a.Y * (if isR15 then 0.55 else 0.3), a.Z * 1.3), CFrame.new(sign * a.X * 0.1, y, 0), gear, true)
				addPart(folder, upper, Vector3.new(a.X * 1.12, 0.08, a.Z * 1.12), CFrame.new(sign * a.X * 0.04, y - a.Y * 0.14, 0), trim)
			elseif kind == "ElbowPads" then
				local lower = bodyPart(character, `{side}LowerArm`, `{side} Arm`)
				if lower then
					local a = lower.Size
					local y = if isR15 then a.Y * 0.38 else 0
					addPart(folder, lower, Vector3.new(a.X * 0.86, math.min(a.Y * 0.3, 0.5), 0.2), CFrame.new(0, y, a.Z * 0.55), gear)
				end
			elseif upper and kind == "GlowLines" then
				-- Thin lit lines down the outside of the arms and legs.
				local a = upper.Size
				addPart(folder, upper, Vector3.new(0.05, a.Y * 0.7, 0.05), CFrame.new(sign * (a.X * 0.5 + 0.02), 0, 0), gear)
				local leg = bodyPart(character, `{side}UpperLeg`, `{side} Leg`)
				if leg then
					local g = leg.Size
					addPart(folder, leg, Vector3.new(0.05, g.Y * 0.7, 0.05), CFrame.new(sign * (g.X * 0.5 + 0.02), 0, 0), gear)
				end
			end
		end
	elseif kind == "Boots" then
		for _, side in { "Left", "Right" } do
			local foot = bodyPart(character, `{side}Foot`)
			if foot then
				foot.Color = gear.Color
				foot.Material = gear.Material or PLASTIC
			else
				local leg = bodyPart(character, `{side} Leg`)
				if leg then
					local g = leg.Size
					addPart(folder, leg, Vector3.new(g.X * 1.06, g.Y * 0.2, g.Z * 1.06), CFrame.new(0, -g.Y * 0.4, 0), gear)
				end
			end
		end
	elseif kind == "Ghillie" then
		-- Ragged strips over the head, shoulders and back. Same layout every time.
		local rng = Random.new(7)
		local spots: { { part: BasePart?, size: Vector3, min: Vector3, max: Vector3 } } = {}
		if head then
			local s = headFit(head)
			table.insert(spots, { part = head, size = Vector3.new(s, s, s), min = Vector3.new(-0.5, 0.25, -0.2), max = Vector3.new(0.5, 0.55, 0.55) })
		end
		if torso then
			table.insert(spots, { part = torso, size = torso.Size, min = Vector3.new(-0.5, 0.35, -0.3), max = Vector3.new(0.5, 0.55, 0.55) })
			table.insert(spots, { part = torso, size = torso.Size, min = Vector3.new(-0.45, -0.45, 0.52), max = Vector3.new(0.45, 0.45, 0.6) })
		end
		for _, side in { "Left", "Right" } do
			local arm = bodyPart(character, `{side}UpperArm`, `{side} Arm`)
			if arm then
				table.insert(spots, { part = arm, size = arm.Size, min = Vector3.new(-0.5, 0.1, -0.5), max = Vector3.new(0.5, 0.5, 0.5) })
			end
		end
		for _, spot in spots do
			local count = if spot.part == head then 14 else 10
			for _ = 1, count do
				local u = Vector3.new(rng:NextNumber(spot.min.X, spot.max.X), rng:NextNumber(spot.min.Y, spot.max.Y), rng:NextNumber(spot.min.Z, spot.max.Z))
				local color = gear.Color:Lerp(gear.Accent or trim.Color, rng:NextNumber())
				local strip = tone(color)
				local at = CFrame.new(u * spot.size) * CFrame.Angles(rng:NextNumber(-0.6, 0.6), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.6, 0.6))
				addPart(folder, spot.part :: BasePart, Vector3.new(rng:NextNumber(0.35, 0.7), 0.1, rng:NextNumber(0.25, 0.55)), at, strip)
			end
		end
	end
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
		local s, lift = headFit(head)
		local up = CFrame.new(0, lift, 0)
		if kind == "Helmet" then
			addPart(folder, head, Vector3.new(s * 1.13, s * 0.92, s * 1.17), up * CFrame.new(0, s * 0.19, s * 0.06), gear, true)
			addPart(folder, head, Vector3.new(s * 1.16, s * 0.07, s * 1.2), up * CFrame.new(0, s * 0.1, s * 0.06), trim, true)
		elseif kind == "Cap" then
			addPart(folder, head, Vector3.new(s * 1.1, s * 0.74, s * 1.14), up * CFrame.new(0, s * 0.26, s * 0.04), gear, true)
			addPart(folder, head, Vector3.new(s * 0.82, 0.06, s * 0.46), up * CFrame.new(0, s * 0.17, -s * 0.6) * CFrame.Angles(math.rad(-8), 0, 0), trim)
		elseif kind == "Beanie" then
			addPart(folder, head, Vector3.new(s * 1.12, s * 0.9, s * 1.15), up * CFrame.new(0, s * 0.22, s * 0.04), gear, true)
			addPart(folder, head, Vector3.new(s * 1.15, s * 0.16, s * 1.18), up * CFrame.new(0, s * 0.1, s * 0.04), trim, true)
		else -- Visor
			addPart(folder, head, Vector3.new(s * 0.92, s * 0.2, 0.1), up * CFrame.new(0, s * 0.14, -s * 0.52), gear)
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
		if gear.Accent then
			-- Reflective stripes, front and back.
			local stripe: Gear = { Kind = kind, Color = gear.Accent, Material = Enum.Material.SmoothPlastic }
			for _, dy in { height * 0.12, -height * 0.22 } do
				addPart(folder, torso, Vector3.new(t.X * 1.08, height * 0.07, t.Z * 1.26), CFrame.new(0, y + dy, 0), stripe)
			end
		end
	elseif torso and kind == "Backpack" then
		local t = torso.Size
		local size = Vector3.new(t.X * 0.7, t.Y * (if isR15 then 0.86 else 0.7), t.Z * 0.55)
		packBody(folder, torso, size, CFrame.new(0, -t.Y * 0.02, t.Z * 0.5 + size.Z / 2 + 0.02), gear, trim)
		packStraps(folder, torso, t, trim)
	elseif torso and kind == "Rucksack" then
		local t = torso.Size
		local size = Vector3.new(t.X * 0.82, t.Y * (if isR15 then 1.0 else 0.85), t.Z * 0.72)
		packBody(folder, torso, size, CFrame.new(0, t.Y * 0.03, t.Z * 0.5 + size.Z / 2 + 0.02), gear, trim)
		-- Rolled bedroll on top.
		local roll: Part = addPart(folder, torso, Vector3.new(t.X * 0.95, t.Z * 0.45, t.Z * 0.45), CFrame.new(0, t.Y * 0.62, t.Z * 0.9), { Kind = kind, Color = Color3.fromRGB(120, 100, 76), Material = FABRIC })
		roll.Shape = Enum.PartType.Cylinder
		-- Tie-downs round the bedroll.
		for _, side in { -1, 1 } do
			addCylinder(folder, torso, 0.08, t.Z * 0.48, CFrame.new(side * t.X * 0.3, t.Y * 0.62, t.Z * 0.9), trim)
		end
		packStraps(folder, torso, t, trim)
	elseif torso and kind == "SlingPack" then
		local t = torso.Size
		-- One strap across the chest, a small pack on the back.
		-- A thin strap on the front and back only (not a block through the body).
		local band = math.clamp(t.X * 0.09, 0.12, 0.22)
		for _, z in { -1, 1 } do
			addPart(folder, torso, Vector3.new(band, t.Y * 1.15, 0.05), CFrame.new(0, 0, z * (t.Z * 0.5 + 0.025)) * CFrame.Angles(0, 0, math.rad(40)), trim)
		end
		addPart(folder, torso, Vector3.new(band, 0.05, t.Z * 0.98), CFrame.new(-t.X * 0.3, t.Y * 0.5 + 0.025, 0), trim)
		local size = Vector3.new(t.X * 0.55, t.Y * 0.48, t.Z * 0.42)
		packBody(folder, torso, size, CFrame.new(-t.X * 0.12, -t.Y * 0.12, t.Z * 0.5 + size.Z / 2 + 0.02) * CFrame.Angles(0, 0, math.rad(40)), gear, trim)
	elseif torso and kind == "RadioPack" then
		local t = torso.Size
		local size = Vector3.new(t.X * 0.68, t.Y * (if isR15 then 0.82 else 0.7), t.Z * 0.55)
		local back = t.Z * 0.5 + size.Z / 2 + 0.02
		packBody(folder, torso, size, CFrame.new(0, 0, back), gear, trim)
		-- Radio face: a dark panel with a dial and a small screen.
		local face = CFrame.new(t.X * 0.2, t.Y * 0.2, back + size.Z / 2 + 0.05)
		addPart(folder, torso, Vector3.new(t.X * 0.28, t.Y * 0.2, 0.08), face, { Kind = kind, Color = Color3.fromRGB(30, 30, 32), Material = PLASTIC })
		addPart(folder, torso, Vector3.new(t.X * 0.12, t.Y * 0.07, 0.03), face * CFrame.new(-t.X * 0.05, 0, 0.05), { Kind = kind, Color = Color3.fromRGB(110, 170, 120), Material = Enum.Material.Neon })
		addCylinder(folder, torso, 0.08, 0.14, face * CFrame.new(t.X * 0.09, 0, 0.06) * CFrame.Angles(0, math.rad(90), 0), { Kind = kind, Color = Color3.fromRGB(60, 60, 62), Material = Enum.Material.Metal })
		-- Antenna.
		addPart(folder, torso, Vector3.new(0.05, t.Y * 1.5, 0.05), CFrame.new(t.X * 0.25, t.Y * 1.05, back), { Kind = kind, Color = Color3.fromRGB(30, 30, 32), Material = METAL })
		packStraps(folder, torso, t, trim)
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
	else
		buildDetailedGear(character, folder, gear, isR15, torso, head, trim)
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
		local k = gear.Kind
		if k == "Helmet" or k == "Cap" or k == "Beanie" or k == "TacHelmet" or k == "Brimmed" or k == "Ghillie" then
			return true
		end
	end
	return false
end

local function hasFaceGear(outfit: Outfit): boolean
	for _, gear in (outfit.Gear or {}) :: { Gear } do
		if gear.Kind == "Mask" or gear.Kind == "Goggles" then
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
				-- Hats and hair would poke through helmets and caps.
				description.HatAccessory = ""
				description.HairAccessory = ""
			end
			if hasFaceGear(outfit) then
				-- Glasses and face accessories would clip through masks and goggles.
				description.FaceAccessory = ""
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

---------------------------------------------------------------------------
-- Armour and gliders (shared: the lobby previews them, the match puts them on players).
---------------------------------------------------------------------------

-- Hides or shows outfit gear that would clash with armour (helmets were removed from outfits,
-- but hats and plate carriers would poke through).
local function hideOutfitGear(character: Model, kinds: { [string]: boolean }, hidden: boolean)
	local gear = character:FindFirstChild("RushGear")
	if not gear then
		return
	end
	for _, part in gear:GetDescendants() do
		if part:IsA("BasePart") and kinds[part.Name] then
			if hidden then
				if part:GetAttribute("RushTransparency") == nil then
					part:SetAttribute("RushTransparency", part.Transparency)
				end
				part.Transparency = 1
			else
				local before = part:GetAttribute("RushTransparency")
				part.Transparency = if type(before) == "number" then before else 0
				part:SetAttribute("RushTransparency", nil)
			end
		end
	end
end

local HEAD_CLASH = { Cap = true, Beanie = true, Brimmed = true, Helmet = true }

-- Hides (or brings back) the avatar's own hair and hats so they don't poke through a helmet.
local function hideHeadAccessories(character: Model, hidden: boolean)
	for _, accessory in character:GetChildren() do
		if accessory:IsA("Accessory") and (accessory.AccessoryType == Enum.AccessoryType.Hair or accessory.AccessoryType == Enum.AccessoryType.Hat) then
			for _, part in accessory:GetDescendants() do
				if part:IsA("BasePart") then
					if hidden then
						if part:GetAttribute("RushTransparency") == nil then
							part:SetAttribute("RushTransparency", part.Transparency)
						end
						part.Transparency = 1
					else
						local before = part:GetAttribute("RushTransparency")
						part.Transparency = if type(before) == "number" then before else 0
						part:SetAttribute("RushTransparency", nil)
					end
				end
			end
		end
	end
end
local CHEST_CLASH = { PlateCarrier = true, ChestRig = true, Vest = true }

-- Puts a helmet on the character, painted with a helmet camo (camoId nil = Standard).
-- tier 1 = light helmet, 2 = combat helmet (default), 3 = combat helmet with night vision.
-- Calling it again replaces the old one. Returns the helmet model ("RushHelmet").
-- Armour looks are MINIMAL (FREDO, 2026-12-12): thin and light, barely there, so the
-- character still shows. Same slim pieces as the match (src/match/server/ArmorLooks.luau),
-- sized from the body itself (shoulder width), which also works on custom rigs.
local ARMOR_TIER_COLORS = { Color3.fromRGB(120, 130, 110), Color3.fromRGB(90, 140, 210), Color3.fromRGB(176, 90, 240) }
local function armorMeasure(character: Model): (number, number, number, number)
	local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")) :: BasePart?
	local head = character:FindFirstChild("Head") :: BasePart?
	local left = (character:FindFirstChild("LeftUpperArm") or character:FindFirstChild("Left Arm")) :: BasePart?
	local right = (character:FindFirstChild("RightUpperArm") or character:FindFirstChild("Right Arm")) :: BasePart?
	local width = 2
	if left and right then
		width = (right.Position - left.Position).Magnitude * 0.62
	elseif torso then
		width = torso.Size.X
	end
	if torso then
		width = math.min(width, torso.Size.X)
	end
	width = math.clamp(width, 1, 4)
	local headSize = width * 0.58
	if head then
		headSize = math.min(headSize, head.Size.X, head.Size.Z)
	end
	return width, width * 0.78, width * 0.5, math.max(headSize, 0.6)
end
local function armorPiece(model: Model, to: BasePart, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?, round: boolean?): Part
	local p = Instance.new("Part")
	p.Size = size
	p.Color = color
	p.Material = material
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.CFrame = to.CFrame * offset
	if round then
		-- An ellipsoid that follows the part's size (a Ball part is always a perfect sphere).
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = to
	weld.Part1 = p
	weld.Parent = p
	p.Parent = model
	return p
end

function Cosmetics.wearHelmet(character: Model, camoId: string?, tier: number?): Model?
	Cosmetics.removeHelmet(character)
	local head = character:FindFirstChild("Head") :: BasePart?
	if not head then
		return nil
	end
	local camo = (Cosmetics.find("Helmet", camoId) or Cosmetics.HelmetCamos[1]) :: ArmorCamo
	local color = camo.Primary or Color3.fromRGB(84, 88, 70)
	local material = stableFinish(camo.Material or PLASTIC)
	local folder = Instance.new("Model")
	folder.Name = "RushHelmet"
	-- Sized from the head's own width/depth (any rig), so it is a rounded shell that hugs the
	-- skull instead of a box. Its lower half sits inside the head; only the dome shows.
	local s = headFit(head)
	local w = math.clamp(head.Size.X, s * 0.85, s * 1.25)
	local d = math.clamp(head.Size.Z, s * 0.85, s * 1.25)
	local top = head.Size.Y / 2
	local dark = camo.Secondary or color:Lerp(Color3.new(0, 0, 0), 0.3)
	local domeHeight = s * 0.78
	local centreY = top - s * 0.12
	armorPiece(folder, head, Vector3.new(w * 1.1, domeHeight, d * 1.12), CFrame.new(0, centreY, 0.02), color, material, nil, true)
	-- Rolled rim at the brow, a slightly flared edge all round, and a short peak at the front.
	local rimY = centreY - domeHeight * 0.2
	armorPiece(folder, head, Vector3.new(w * 1.16, 0.07, d * 1.18), CFrame.new(0, rimY, 0.02), dark, material, nil, true)
	armorPiece(folder, head, Vector3.new(w * 0.7, 0.05, d * 0.3), CFrame.new(0, rimY + 0.01, -d * 0.52) * CFrame.Angles(math.rad(-8), 0, 0), dark, material, nil, true)
	-- A low ridge front to back, side rails and a mount plate (thin, just enough to read as kit).
	armorPiece(folder, head, Vector3.new(w * 0.14, 0.06, d * 0.9), CFrame.new(0, centreY + domeHeight * 0.48, 0.02), dark, material, nil, true)
	for _, side in { -1, 1 } do
		armorPiece(folder, head, Vector3.new(0.05, 0.08, d * 0.5), CFrame.new(side * w * 0.53, rimY + domeHeight * 0.12, 0.05), dark, PLASTIC)
	end
	armorPiece(folder, head, Vector3.new(w * 0.22, 0.12, 0.04), CFrame.new(0, rimY + domeHeight * 0.18, -d * 0.55) * CFrame.Angles(math.rad(-18), 0, 0), dark, PLASTIC)
	if tier then
		armorPiece(folder, head, Vector3.new(w * 0.26, 0.05, 0.03), CFrame.new(0, rimY + domeHeight * 0.32, -d * 0.54) * CFrame.Angles(math.rad(-25), 0, 0), ARMOR_TIER_COLORS[math.clamp(tier, 1, 3)], PLASTIC)
	end
	folder.Parent = character
	hideOutfitGear(character, HEAD_CLASH, true)
	hideHeadAccessories(character, true)
	return folder
end

function Cosmetics.removeHelmet(character: Model)
	local old = character:FindFirstChild("RushHelmet")
	if old then
		old:Destroy()
		hideOutfitGear(character, HEAD_CLASH, false)
		hideHeadAccessories(character, false)
	end
end

-- Puts a chest plate on the character, painted with a chest plate camo (camoId nil = Standard).
-- tier 1 = soft vest, 2 = plate carrier (default), 3 = plate carrier with shoulder guards.
-- Returns the model ("RushChestPlate").
function Cosmetics.wearChestPlate(character: Model, camoId: string?, tier: number?): Model?
	Cosmetics.removeChestPlate(character)
	local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")) :: BasePart?
	if not torso then
		return nil
	end
	local camo = (Cosmetics.find("Chest", camoId) or Cosmetics.ChestCamos[1]) :: ArmorCamo
	local color = camo.Primary or Color3.fromRGB(80, 84, 68)
	local material = stableFinish(camo.Material or PLASTIC)
	local width, height, depth = armorMeasure(character)
	local folder = Instance.new("Model")
	folder.Name = "RushChestPlate"
	local thick = 0.08 + (tier or 2) * 0.02 -- thin; a touch thicker per level
	-- Centre the plates on the chest from the shoulders (works when the torso part is offset).
	local left = (character:FindFirstChild("LeftUpperArm") or character:FindFirstChild("Left Arm")) :: BasePart?
	local right = (character:FindFirstChild("RightUpperArm") or character:FindFirstChild("Right Arm")) :: BasePart?
	local centre = torso.CFrame
	if left and right then
		local mid = torso.CFrame:PointToObjectSpace((left.Position + right.Position) / 2)
		centre = torso.CFrame * CFrame.new(0, mid.Y - height * 0.22, 0)
	end
	local rel = torso.CFrame:ToObjectSpace(centre)
	-- Hug the torso part itself (re-rigged skins have their own torso size).
	local z = math.min(depth, torso.Size.Z) / 2
	width = math.min(width, torso.Size.X)
	local dark = camo.Secondary or color:Lerp(Color3.new(0, 0, 0), 0.3)
	-- Each plate is a shallow moulded shell (an ellipsoid lens): thickest in the middle and
	-- tapering to nothing at the edges, half inside the body, so it follows the chest's curve
	-- instead of standing off it like a flat board.
	local bulge = thick * 2.4
	local plate = Vector3.new(width * 0.66, height * 0.56, bulge)
	for _, side in { -1, 1 } do
		armorPiece(folder, torso, plate, rel * CFrame.new(0, 0, side * (z - bulge * 0.2)), color, material, nil, true)
		-- A thin edge trim just inside the plate's rim.
		armorPiece(folder, torso, Vector3.new(plate.X * 1.04, plate.Y * 1.04, bulge * 0.6), rel * CFrame.new(0, 0, side * (z - bulge * 0.26)), dark, material, nil, true)
	end
	-- Thin straps over the shoulders and short side straps.
	for _, side in { -1, 1 } do
		armorPiece(folder, torso, Vector3.new(width * 0.09, 0.04, z * 2 + 0.04), rel * CFrame.new(side * width * 0.2, height * 0.3 + 0.02, 0), dark, material)
		armorPiece(folder, torso, Vector3.new(0.04, height * 0.18, z * 1.6), rel * CFrame.new(side * (torso.Size.X / 2 + 0.02), -height * 0.05, 0), dark, material)
	end
	if tier then
		armorPiece(folder, torso, Vector3.new(width * 0.18, 0.05, 0.03), rel * CFrame.new(0, height * 0.18, -z - bulge * 0.32), ARMOR_TIER_COLORS[math.clamp(tier, 1, 3)], PLASTIC)
	end
	folder.Parent = character
	return folder
end

function Cosmetics.removeChestPlate(character: Model)
	local old = character:FindFirstChild("RushChestPlate")
	if old then
		old:Destroy()
		hideOutfitGear(character, CHEST_CLASH, false)
	end
end

-- Both at once: a camo id puts that piece on, nil takes it off.
function Cosmetics.applyArmor(character: Model, helmetCamo: string?, chestCamo: string?, helmetTier: number?, chestTier: number?)
	if helmetCamo then
		Cosmetics.wearHelmet(character, helmetCamo, helmetTier)
	else
		Cosmetics.removeHelmet(character)
	end
	if chestCamo then
		Cosmetics.wearChestPlate(character, chestCamo, chestTier)
	else
		Cosmetics.removeChestPlate(character)
	end
end

-- Builds a glider (shape from gliderId, colours from camoId), not parented. Its PrimaryPart
-- "Root" (invisible, 1x1x1) sits 0.6 below the control bar (bar at Root + (0, 0.6, -0.45)):
-- with both arms raised, put Root about 1.9 above the upper torso's middle so the hands
-- hold the bar, and weld it there. The canopy is about 4 studs above the bar. The front is -Z, about 10 studs wide.
-- All parts are unanchored, massless and don't collide.
function Cosmetics.buildGlider(gliderId: string?, camoId: string?): Model
	local glider = (Cosmetics.find("Glider", gliderId) or Cosmetics.Gliders[1]) :: Glider
	local camo = (Cosmetics.find("GliderCamo", camoId) or Cosmetics.GliderCamos[1]) :: GliderCamo
	local model = Instance.new("Model")
	model.Name = "RushGlider"
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(1, 1, 1)
	root.Transparency = 1
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Massless = true
	root.CFrame = CFrame.new()
	root.Parent = model
	model.PrimaryPart = root
	local cloth = camo.Material or FABRIC
	local function piece(size: Vector3, at: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
		local part = Instance.new("Part")
		part.Size = size
		part.CFrame = at
		part.Color = color
		part.Material = material
		if shape then
			part.Shape = shape
		end
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CastShadow = false
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = part
		weld.Parent = part
		part.Parent = model
		return part
	end
	local pattern = camo.Pattern or "Stripe"
	-- A wing panel from the centre out to one side: `span` long, `chord` deep, swept back by
	-- `sweep` degrees and tilted up by `dihedral`. Pattern bands go on top of it.
	local function wing(side: number, span: number, chord: number, sweep: number, dihedral: number, height: number)
		local base = CFrame.new(0, height, 0) * CFrame.Angles(0, math.rad(-side * sweep), 0) * CFrame.Angles(0, 0, math.rad(side * dihedral))
		local center = base * CFrame.new(side * span / 2, 0, 0)
		piece(Vector3.new(span, 0.16, chord), center, camo.Canopy, cloth)
		if pattern == "Stripe" then
			piece(Vector3.new(span * 0.96, 0.1, chord * 0.14), center * CFrame.new(0, 0, -chord * 0.2), camo.Accent, cloth)
		elseif pattern == "Split" then
			piece(Vector3.new(span * 0.5, 0.1, chord * 0.98), center * CFrame.new(side * span * 0.25, 0, 0), camo.Accent, cloth)
		elseif pattern == "Chevron" then
			for i = 0, 2 do
				piece(Vector3.new(span * 0.9, 0.1, chord * 0.08), center * CFrame.new(0, 0, chord * (-0.3 + i * 0.25)), camo.Accent, cloth)
			end
		elseif pattern == "Tips" then
			piece(Vector3.new(span * 0.22, 0.1, chord * 0.98), center * CFrame.new(side * span * 0.39, 0, 0), camo.Accent, cloth)
		end
		-- Leading-edge spar.
		piece(Vector3.new(span, 0.14, 0.14), center * CFrame.new(0, -0.05, -chord / 2), camo.Frame, METAL)
		return center
	end
	local shape = glider.Shape
	local top = 4.2
	if shape == "Canopy" then
		-- A round umbrella canopy: panels in a ring tilted down from the top, ribs and a shaft.
		local panels = 10
		for i = 0, panels - 1 do
			local angle = i / panels * math.pi * 2
			local at = CFrame.new(0, top + 0.6, 0) * CFrame.Angles(0, angle, 0) * CFrame.new(0, -0.5, -1.9) * CFrame.Angles(math.rad(-28), 0, 0)
			local color = if (pattern == "Split" and i < panels / 2) or (pattern ~= "Split" and i % 2 == 0) then camo.Accent else camo.Canopy
			piece(Vector3.new(2.25, 0.12, 3.9), at, color, cloth)
		end
		piece(Vector3.new(0.6, 0.6, 0.6), CFrame.new(0, top + 0.9, 0), camo.Frame, METAL, Enum.PartType.Ball)
		piece(Vector3.new(0.12, top, 0.12), CFrame.new(0, 0.6 + top / 2, -0.45), camo.Frame, METAL)
	elseif shape == "Biplane" then
		-- Two stacked wings joined by struts.
		for _, level in { top - 0.6, top + 1.2 } do
			for _, side in { -1, 1 } do
				wing(side, 4.4, 1.7, 6, 1, level)
			end
		end
		for _, side in { -1, 1 } do
			for _, x in { 1.6, 3.6 } do
				piece(Vector3.new(0.1, 1.8, 0.1), CFrame.new(side * x, top + 0.3, -0.3), camo.Frame, METAL)
			end
		end
		piece(Vector3.new(0.16, 0.16, 2.6), CFrame.new(0, top - 0.6, 0.3), camo.Frame, METAL)
		for _, side in { -1, 1 } do
			local from = Vector3.new(side * 0.9, 0.6, -0.45)
			local to = Vector3.new(0, top - 0.6, -0.3)
			local mid = (from + to) / 2
			piece(Vector3.new(0.12, (to - from).Magnitude, 0.12), CFrame.lookAt(mid, to) * CFrame.Angles(math.rad(90), 0, 0), camo.Frame, METAL)
		end
	elseif shape == "Parafoil" then
		-- Curved cell canopy high up on lines.
		for i = -3, 3 do
			local angle = i * 9
			local at = CFrame.new(0, top - 1.2, 0) * CFrame.Angles(0, 0, math.rad(angle)) * CFrame.new(0, 3, 0)
			local color = if (pattern == "Split" and i > 0) or (pattern == "Tips" and math.abs(i) == 3) or (pattern ~= "Split" and pattern ~= "Tips" and i % 2 == 0) then camo.Accent else camo.Canopy
			piece(Vector3.new(1.5, 0.35, 3.2), at, color, cloth)
		end
		for _, side in { -1, 1 } do
			for _, z in { -1.2, 1.2 } do
				local from = Vector3.new(0, 0.9, 0)
				local to = Vector3.new(side * 4.2, top + 1.1, z)
				local mid = (from + to) / 2
				piece(Vector3.new(0.05, (to - from).Magnitude, 0.05), CFrame.lookAt(mid, to) * CFrame.Angles(math.rad(90), 0, 0), camo.Frame, PLASTIC)
			end
		end
	else
		local span, chord, sweep, dihedral = 5, 2.6, 28, 6
		if shape == "Kite" then
			span, chord, sweep, dihedral = 4.2, 3.4, 10, 2
		elseif shape == "Swept" then
			span, chord, sweep, dihedral = 5.4, 1.9, 40, 4
		elseif shape == "Bat" then
			span, chord, sweep, dihedral = 5, 2.4, 18, 10
		elseif shape == "Phoenix" then
			span, chord, sweep, dihedral = 5.2, 2.2, 30, 12
		elseif shape == "Dart" then
			span, chord, sweep, dihedral = 3.2, 3, 55, 2
		elseif shape == "Manta" then
			span, chord, sweep, dihedral = 6.4, 3.4, 22, -4
		end
		for _, side in { -1, 1 } do
			local center = wing(side, span, chord, sweep, dihedral, top)
			if shape == "Bat" then
				-- Scalloped trailing edge: dark notches.
				for i = -1, 1 do
					piece(Vector3.new(span * 0.18, 0.1, 0.5), center * CFrame.new(i * span * 0.3, 0, chord / 2 + 0.2), camo.Canopy:Lerp(Color3.new(0, 0, 0), 0.2), cloth)
				end
			elseif shape == "Phoenix" then
				-- Feather tips fanning out past the wing.
				for i = 0, 3 do
					piece(Vector3.new(1.4, 0.06, 0.32), center * CFrame.new(side * (span / 2 + 0.4), 0, -chord * 0.3 + i * 0.42) * CFrame.Angles(0, math.rad(side * (10 + i * 12)), 0), if i % 2 == 0 then camo.Accent else camo.Canopy, cloth)
				end
			elseif shape == "Kite" then
				piece(Vector3.new(0.1, 1.4, 0.1), center * CFrame.new(side * span * 0.45, -0.7, 0), camo.Frame, METAL)
			elseif shape == "Manta" then
				-- Curled wing tips.
				piece(Vector3.new(0.9, 0.12, chord * 0.7), center * CFrame.new(side * (span / 2 + 0.3), 0.35, 0) * CFrame.Angles(0, 0, math.rad(side * 40)), camo.Accent, cloth)
			elseif shape == "Dart" then
				-- Little tail fins.
				piece(Vector3.new(0.1, 0.9, 1.1), center * CFrame.new(side * span * 0.4, 0.45, chord * 0.35), camo.Accent, cloth)
			end
		end
		-- Keel down the middle, then the A-frame down to the control bar in front of the hands.
		piece(Vector3.new(0.16, 0.16, chord + 1.6), CFrame.new(0, top, 0.3), camo.Frame, METAL)
		for _, side in { -1, 1 } do
			local from = Vector3.new(side * 0.9, 0.6, -0.45)
			local to = Vector3.new(0, top, -0.3)
			local mid = (from + to) / 2
			piece(Vector3.new(0.12, (to - from).Magnitude, 0.12), CFrame.lookAt(mid, to) * CFrame.Angles(math.rad(90), 0, 0), camo.Frame, METAL)
		end
	end
	-- Control bar the hands hold.
	piece(Vector3.new(2, 0.14, 0.14), CFrame.new(0, 0.6, -0.45), camo.Frame, METAL)
	-- Smaller or bigger gliders grow round the bar, so the hands stay on it.
	local scale = glider.Size or 1
	if scale ~= 1 then
		local bar = CFrame.new(0, 0.6, -0.45)
		for _, part in model:GetChildren() do
			if part:IsA("BasePart") and part ~= root then
				local relative = bar:ToObjectSpace(part.CFrame)
				part.Size *= scale
				part.CFrame = bar * (relative - relative.Position + relative.Position * scale)
			end
		end
	end
	return model
end

-- Puts FREDO's own model for `itemId` (if there is one) into `holder`, welded to the hand.
-- Its parts become direct children of `holder`, because the Locker's melee pose moves those.
local function holdCustom(holder: Model, hand: BasePart, itemId: string, length: number, frame: CFrame, paint: ((Model) -> ())?): boolean
	local custom = GunLooks.place(itemId, length, frame)
	if not custom then
		return false
	end
	if paint then
		paint(custom)
	end
	for _, d in custom:GetDescendants() do
		if d:IsA("BasePart") then
			d.Parent = holder
		end
	end
	custom:Destroy()
	for _, child in holder:GetChildren() do
		if child:IsA("BasePart") then
			child.Anchored = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = hand
			weld.Part1 = child
			weld.Parent = child
		end
	end
	return true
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
	-- FREDO's own Breaker model, painted with the camo (the default Classic keeps its look).
	local isDefault = skin == Cosmetics.BreakerSkins[1]
	if holdCustom(model, hand, "Breaker", 2.9, base, if isDefault then nil else function(custom: Model)
		Cosmetics.paintWeapon(custom, skin.Color, skin.Color:Lerp(Color3.new(0, 0, 0), 0.35), skin.Material)
	end) then
		model.Parent = character
		return model
	end
	local STEEL = Color3.fromRGB(150, 154, 160)
	local function piece(at: CFrame, size: Vector3, color: Color3, material: Enum.Material)
		return { At = at, Size = size, Color = color, Material = material }
	end
	local pieces = {
		piece(CFrame.new(), Vector3.new(0.3, 0.3, 2.6), skin.Color, stableFinish(skin.Material)),
		piece(CFrame.new(0, 0, 0.6), Vector3.new(0.36, 0.36, 1), Color3.fromRGB(40, 40, 40), FABRIC),
		piece(CFrame.new(0, 0.25, -1.4), Vector3.new(0.34, 0.8, 0.34), STEEL, METAL),
		piece(CFrame.new(0, 0.55, -1.2) * CFrame.Angles(math.rad(40), 0, 0), Vector3.new(0.3, 0.5, 0.3), STEEL, METAL),
		piece(CFrame.new(0, -0.2, -1.45), Vector3.new(0.38, 0.2, 0.2), Color3.fromRGB(160, 50, 40), METAL),
	}
	-- Camo trim made of real parts, so the camo still looks detailed when Roblox drops material
	-- textures (lower graphics quality, phones, VR, or Studio's automatic quality dipping).
	for _, extra in Cosmetics.breakerTrim(skin) do
		table.insert(pieces, piece(extra.At, extra.Size, extra.Color, extra.Material))
	end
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
		if spec.Material == METAL or spec.Material == Enum.Material.Foil or spec.Material == Enum.Material.DiamondPlate then
			part.Reflectance = 0.12
		end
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

-- Extra pieces that give a melee camo its look without relying on material textures: three
-- bands in a darker shade of the camo, and a lighter strip along the top edge of the bar.
-- Positions are on the Breaker bar (0.3 x 0.3 x 2.6, running along Z, -Z is the head end).
function Cosmetics.breakerTrim(skin: BreakerSkin): { { At: CFrame, Size: Vector3, Color: Color3, Material: Enum.Material } }
	local dark = skin.Color:Lerp(Color3.new(0, 0, 0), 0.4)
	local light = skin.Color:Lerp(Color3.new(1, 1, 1), 0.3)
	local trim = {}
	for _, z in { -1.0, -0.6, -0.2 } do
		table.insert(trim, { At = CFrame.new(0, 0, z), Size = Vector3.new(0.32, 0.32, 0.06), Color = dark, Material = stableFinish(skin.Material) })
	end
	local edge = if skin.Material == Enum.Material.Neon or skin.Material == Enum.Material.Glass then skin.Material else Enum.Material.SmoothPlastic
	table.insert(trim, { At = CFrame.new(0, 0.15, -0.5), Size = Vector3.new(0.1, 0.02, 1.2), Color = light, Material = edge })
	return trim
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
	local material = stableFinish(skin.Material or PLASTIC)
	local dark = Color3.fromRGB(28, 28, 30)
	local model = Instance.new("Model")
	model.Name = "LockerGun"
	local isR6 = hand.Name == "Right Arm"
	-- Held at the hip, muzzle (-Z) pointing forward and a little down.
	local gripAt = if isR6 then CFrame.new(0, -hand.Size.Y * 0.45, 0) else CFrame.new(0, -0.05, 0)
	local base = hand.CFrame * gripAt * CFrame.Angles(math.rad(-25), 0, 0)
	-- FREDO's own Ranger model, if there is one, painted with the camo.
	if holdCustom(model, hand, "Ranger", 2.9, base * CFrame.new(0, 0.3, -0.6), if skin.Primary then function(custom: Model)
		Cosmetics.paintWeapon(custom, main, second, material)
	end else nil) then
		model.Parent = character
		return model
	end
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

-- Camo finishes whose texture Roblox drops and brings back as the graphics quality changes
-- (FREDO saw effect camos flicker between textured and plain, e.g. Gilded on the Gunsmith
-- bench). They get a finish that looks the same at every quality level instead.
local FLICKERY: { [Enum.Material]: Enum.Material } = {
	[Enum.Material.Foil] = Enum.Material.Metal,
	[Enum.Material.DiamondPlate] = Enum.Material.Metal,
	[Enum.Material.CorrodedMetal] = Enum.Material.Metal,
	[Enum.Material.Ice] = Enum.Material.Glass,
	[Enum.Material.Basalt] = Enum.Material.SmoothPlastic,
	[Enum.Material.Marble] = Enum.Material.SmoothPlastic,
	[Enum.Material.Slate] = Enum.Material.SmoothPlastic,
	[Enum.Material.WoodPlanks] = Enum.Material.Wood,
}
stableFinish = function(material: Enum.Material): Enum.Material
	return FLICKERY[material] or material
end

Cosmetics.stableFinish = function(material: Enum.Material): Enum.Material
	return stableFinish(material)
end

-- Paints a weapon with camo colours. The rarity stripe, glass, glow, fabric and tiny details
-- keep their colours; the main part (the biggest, unless one is given) takes `primary` and
-- the other bigger parts `secondary`. Painted parts lose their own textures (MeshPart
-- TextureID, SurfaceAppearance, Textures and Decals), or the camo colour wouldn't show on
-- textured models like FREDO's free gun models.
function Cosmetics.paintWeapon(root: Instance, primary: Color3, secondary: Color3?, material: Enum.Material?, mainPart: BasePart?)
	local rarityColors = {}
	for _, rarity in Items.Rarities do
		rarityColors[rarity.Color:ToHex()] = true
	end
	local keep = {
		[Enum.Material.Glass] = true,
		[Enum.Material.Neon] = true,
		[Enum.Material.Rubber] = true,
		[Enum.Material.Fabric] = true,
	}
	local painted: { BasePart } = {}
	local biggest, biggestVolume = nil, -1
	for _, part in root:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 and not keep[part.Material] and not rarityColors[part.Color:ToHex()] then
			local volume = part.Size.X * part.Size.Y * part.Size.Z
			if part == mainPart or volume >= 0.015 then
				table.insert(painted, part)
				if volume > biggestVolume then
					biggest, biggestVolume = part, volume
				end
			end
		end
	end
	local main = if mainPart and mainPart.Transparency < 1 then mainPart else biggest
	for _, part in painted do
		part.Color = if part == main then primary else secondary or primary
		if material then
			part.Material = stableFinish(material)
		end
		if part:IsA("MeshPart") then
			part.TextureID = ""
		end
		for _, child in part:GetChildren() do
			if child:IsA("SurfaceAppearance") or child:IsA("Decal") then -- Texture is a kind of Decal
				child:Destroy()
			end
		end
	end
end

-- Recolours a gun tool with a gun skin (server, in matches): the Handle (or, on a custom
-- model, its biggest part) takes the main colour and the bigger parts the second colour.
function Cosmetics.skinGun(tool: Tool, skinId: string?)
	local skin = Cosmetics.find("GunSkin", skinId) :: GunSkin?
	if not skin or not skin.Primary then
		return
	end
	local handle = tool:FindFirstChild("Handle")
	Cosmetics.paintWeapon(tool, skin.Primary, skin.Secondary, skin.Material, if handle and handle:IsA("BasePart") then handle else nil)
end

return Cosmetics
