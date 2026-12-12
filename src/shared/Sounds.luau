--!strict
-- Sound effects used in matches. All free, public Creator Store sounds (mostly the
-- ProSoundEffects library licensed to Roblox, and Roblox's own footsteps).
-- An id of 0 means "no sound yet" and is skipped quietly.
--
-- You can also use your own: put a Sound named after the weapon (Sparrow, Ranger, Thumper)
-- in ReplicatedStorage > GunSounds and it is used instead of the one listed here.

local Sounds = {}

-- Gunshots, heard by everyone nearby (louder close up, fading with distance).
Sounds.Guns = {
	Sparrow = { Id = 9117396996, Volume = 0.8, Pitch = 1.0 }, -- Pistol Single Shots 1
	Ranger = { Id = 9113180934, Volume = 0.7, Pitch = 1.0 }, -- Assault Rifle 13
	-- Thumper: a short, punchy pump-shotgun "pop" (FREDO). The take is long, so only the first
	-- Cut seconds play (then a quick fade), and the pump rack follows after PumpDelay.
	Thumper = { Id = 9112912844, Volume = 1.0, Pitch = 1.05, Cut = 0.7, Pump = 9112913049, PumpDelay = 0.45 }, -- 12 Gauge Shotgun 301 (direct) + Shotgun 1 (quick pump)
} :: { [string]: { Id: number, Volume: number, Pitch: number, Cut: number?, Pump: number?, PumpDelay: number? } }

-- Window glass smashing (Breakables.luau).
Sounds.Glass = { Ids = { 9114591164, 9114591322, 9114591567, 9114593260 }, Volume = 0.7 } :: { Ids: { number }, Volume: number }

-- Bare fists: a light, soft punch (the Breaker keeps its own heavier swing and hit).
Sounds.FistSwing = { Ids = { 9120704519 }, Volume = 0.35, Pitch = 1.15 } :: { Ids: { number }, Volume: number, Pitch: number }
Sounds.FistHit = { Ids = { 9113516030, 9118167346, 9114457160 }, Volume = 0.45, Pitch = 1.05 } :: { Ids: { number }, Volume: number, Pitch: number }

Sounds.Reload = { Id = 9113104176, Volume = 0.6, Pitch = 1.0 } -- Ammo Magazine 1

-- Footsteps by what you're walking on (one picked at random each step). Kept quiet (FREDO).
-- Materials not listed use "Default". An empty list falls back to "Default".
local DIRT = { -- Roblox's own PlayerStep_Dirt set
	108235777827778, 79623150381806, 129087653644939, 79021138650416, 133165108109516,
	114668109461378, 88686787814061, 111137416468667, 123482534263519, 131036728500739,
}
Sounds.Steps = {
	Default = { Ids = DIRT, Volume = 0.17, Pitch = 1.0 },
	Grass = { Ids = { 137761308530922, 85788728301404 }, Volume = 0.17, Pitch = 1.0 },
	Stone = { Ids = { 77458802348961 }, Volume = 0.20, Pitch = 1.0 },
	Wood = { Ids = { 92705710431057 }, Volume = 0.23, Pitch = 1.0 },
	Metal = { Ids = { 77055406789652, 122798701932752 }, Volume = 0.20, Pitch = 1.0 },
	Gravel = { Ids = DIRT, Volume = 0.20, Pitch = 0.95 },
	Sand = { Ids = { 83979720599000, 133266114465637 }, Volume = 0.17, Pitch = 1.0 },
	Water = { Ids = { 9125701959 }, Volume = 0.4, Pitch = 1.0 },
} :: { [string]: { Ids: { number }, Volume: number, Pitch: number } }

-- Which footstep set each ground material uses.
Sounds.StepMaterial = {
	Grass = "Grass",
	LeafyGrass = "Grass",
	Ground = "Gravel",
	Mud = "Gravel",
	Pebble = "Gravel",
	Slate = "Stone",
	Rock = "Stone",
	Basalt = "Stone",
	Limestone = "Stone",
	Concrete = "Stone",
	Asphalt = "Stone",
	Pavement = "Stone",
	Cobblestone = "Stone",
	Brick = "Stone",
	Granite = "Stone",
	Marble = "Stone",
	SmoothPlastic = "Stone",
	Plastic = "Stone",
	Wood = "Wood",
	WoodPlanks = "Wood",
	Metal = "Metal",
	DiamondPlate = "Metal",
	CorrodedMetal = "Metal",
	Sand = "Sand",
	Sandstone = "Sand",
	Salt = "Sand",
	Snow = "Sand",
	Water = "Water",
} :: { [string]: string }

function Sounds.asset(id: number): string
	return `rbxassetid://{id}`
end

return Sounds
