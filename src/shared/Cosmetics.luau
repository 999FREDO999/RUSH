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
			{ Kind = "Helmet", Color = Color3.fromRGB(70, 66, 88), Material = PLASTIC },
			{ Kind = "Visor", Color = Color3.fromRGB(120, 100, 170), Material = Enum.Material.Glass },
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
			{ Kind = "Helmet", Color = Color3.fromRGB(196, 160, 60), Material = PLASTIC },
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
			{ Kind = "TacHelmet", Color = Color3.fromRGB(64, 64, 68), Material = PLASTIC },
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
			{ Kind = "Helmet", Color = Color3.fromRGB(196, 164, 70), Material = PLASTIC },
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
			{ Kind = "TacHelmet", Color = Color3.fromRGB(56, 64, 80), Material = PLASTIC },
			{ Kind = "Visor", Color = Color3.fromRGB(110, 130, 170), Material = Enum.Material.Glass },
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
			{ Kind = "TacHelmet", Color = Color3.fromRGB(34, 40, 42), Material = PLASTIC, Accent = Color3.fromRGB(70, 160, 140) },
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
			{ Kind = "TacHelmet", Color = Color3.fromRGB(70, 72, 78), Material = METAL },
			{ Kind = "Visor", Color = Color3.fromRGB(150, 60, 50), Material = Enum.Material.Glass },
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
			if item.Price or item.PricePoints then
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

local buildDetailedGear: (Model, Model, Gear, boolean, BasePart?, BasePart?, Gear) -> ()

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
		local s = math.max(head.Size.Y, 1.15)
		addPart(folder, head, Vector3.new(s * 1.16, s * 0.74, s * 1.2), CFrame.new(0, s * 0.33, 0.03), gear, true)
		for _, side in { -1, 1 } do
			addPart(folder, head, Vector3.new(0.08, s * 0.14, s * 0.62), CFrame.new(side * s * 0.57, s * 0.2, 0.02), trim)
		end
		addPart(folder, head, Vector3.new(s * 0.3, s * 0.2, 0.1), CFrame.new(0, s * 0.42, -s * 0.6) * CFrame.Angles(math.rad(-18), 0, 0), trim)
		addPart(folder, head, Vector3.new(s * 0.36, s * 0.22, 0.16), CFrame.new(0, s * 0.38, s * 0.62) * CFrame.Angles(math.rad(14), 0, 0), trim)
		if gear.Accent then
			local lens = tone(gear.Accent, Enum.Material.Glass)
			for _, side in { -1, 1 } do
				-- Tubes flipped up, lenses glinting.
				local at = CFrame.new(side * s * 0.11, s * 0.62, -s * 0.66) * CFrame.Angles(math.rad(70), 0, 0) * CFrame.Angles(0, math.rad(90), 0)
				addCylinder(folder, head, 0.36, 0.17, at, dark)
				addCylinder(folder, head, 0.04, 0.15, at * CFrame.new(0.19, 0, 0), lens)
			end
			addPart(folder, head, Vector3.new(s * 0.4, 0.1, 0.12), CFrame.new(0, s * 0.53, -s * 0.66), dark)
		end
	elseif head and (kind == "Headset" or kind == "Headphones") then
		local s = math.max(head.Size.Y, 1.15)
		local cups = if kind == "Headphones" and gear.Accent then accent else gear
		for _, side in { -1, 1 } do
			addCylinder(folder, head, 0.18, s * 0.42, CFrame.new(side * s * 0.56, -s * 0.02, 0.02), cups)
		end
		-- Band over the top (hidden under helmets).
		addPart(folder, head, Vector3.new(s * 1.12, 0.09, 0.16), CFrame.new(0, s * 0.54, 0.02), gear)
		if kind == "Headset" then
			-- Boom mic from the left cup to the mouth.
			addPart(folder, head, Vector3.new(0.05, 0.05, s * 0.48), CFrame.new(-s * 0.5, -s * 0.2, -s * 0.24) * CFrame.Angles(0, math.rad(-28), 0), dark)
			addPart(folder, head, Vector3.new(0.12, 0.12, 0.12), CFrame.new(-s * 0.36, -s * 0.22, -s * 0.48), dark, true)
		end
	elseif head and kind == "Goggles" then
		local s = math.max(head.Size.Y, 1.15)
		addPart(folder, head, Vector3.new(s * 1.1, s * 0.12, s * 1.12), CFrame.new(0, s * 0.1, 0.02), trim, true)
		addPart(folder, head, Vector3.new(s * 0.78, s * 0.28, 0.1), CFrame.new(0, s * 0.1, -s * 0.53), gear)
		local lens = tone(gear.Accent or Color3.fromRGB(70, 80, 90), Enum.Material.Glass)
		for _, side in { -1, 1 } do
			addPart(folder, head, Vector3.new(s * 0.3, s * 0.2, 0.06), CFrame.new(side * s * 0.18, s * 0.1, -s * 0.585), lens)
		end
	elseif head and kind == "Mask" then
		-- Neck gaiter pulled up to the nose.
		local s = math.max(head.Size.Y, 1.15)
		addPart(folder, head, Vector3.new(s * 1.06, s * 0.62, s * 1.1), CFrame.new(0, -s * 0.2, 0.01), gear, true)
	elseif head and kind == "Brimmed" then
		-- Wide-brim hat with a band.
		local s = math.max(head.Size.Y, 1.15)
		local flat = CFrame.Angles(0, 0, math.rad(90))
		addCylinder(folder, head, 0.08, s * 1.75, CFrame.new(0, s * 0.3, 0.02) * flat, gear)
		addCylinder(folder, head, s * 0.46, s * 1.02, CFrame.new(0, s * 0.54, 0.02) * flat, gear)
		addCylinder(folder, head, s * 0.12, s * 1.04, CFrame.new(0, s * 0.37, 0.02) * flat, accent)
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
			local s = math.max(head.Size.Y, 1.15)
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
		if gear.Accent then
			-- Reflective stripes, front and back.
			local stripe: Gear = { Kind = kind, Color = gear.Accent, Material = Enum.Material.SmoothPlastic }
			for _, dy in { height * 0.12, -height * 0.22 } do
				addPart(folder, torso, Vector3.new(t.X * 1.08, height * 0.07, t.Z * 1.26), CFrame.new(0, y + dy, 0), stripe)
			end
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
				-- Hats would poke through helmets and caps; hair stays.
				description.HatAccessory = ""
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
		piece(CFrame.new(), Vector3.new(0.3, 0.3, 2.6), skin.Color, skin.Material),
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
		table.insert(trim, { At = CFrame.new(0, 0, z), Size = Vector3.new(0.32, 0.32, 0.06), Color = dark, Material = skin.Material })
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
	local material = skin.Material or PLASTIC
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
			part.Material = material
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
