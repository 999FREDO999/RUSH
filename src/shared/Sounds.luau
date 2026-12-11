--!strict
-- Sound effects used in matches. All free sounds made by Roblox (Creator Store).
-- An id of 0 means "no sound yet" and is skipped quietly.
--
-- You can also use your own: put a Sound named after the weapon (Sparrow, Ranger, Thumper)
-- in ReplicatedStorage > GunSounds and it is used instead of the one listed here.

local Sounds = {}

-- Gunshots, heard by everyone nearby (louder close up, fading with distance).
Sounds.Guns = {
	Sparrow = { Id = 0, Volume = 0.8, Pitch = 1.0 },
	Ranger = { Id = 0, Volume = 0.75, Pitch = 1.0 },
	Thumper = { Id = 0, Volume = 0.95, Pitch = 1.0 },
} :: { [string]: { Id: number, Volume: number, Pitch: number } }

Sounds.Reload = { Id = 0, Volume = 0.6, Pitch = 1.0 }

-- Footsteps by what you're walking on. Materials not listed use "Default".
Sounds.Steps = {
	Default = { Id = 0, Volume = 0.35, Pitch = 1.0 },
	Grass = { Id = 0, Volume = 0.35, Pitch = 1.0 },
	Stone = { Id = 0, Volume = 0.4, Pitch = 1.0 },
	Wood = { Id = 0, Volume = 0.4, Pitch = 1.0 },
	Metal = { Id = 0, Volume = 0.4, Pitch = 1.0 },
	Gravel = { Id = 0, Volume = 0.4, Pitch = 1.0 },
	Sand = { Id = 0, Volume = 0.35, Pitch = 1.0 },
	Water = { Id = 0, Volume = 0.45, Pitch = 1.0 },
} :: { [string]: { Id: number, Volume: number, Pitch: number } }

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
