--!strict
-- Every number you might want to tweak for a match lives here.
-- Change a value, save the file, and Rojo puts it into Studio. Press Play to try it.
--
-- "Studio" values are used when you press Play inside Roblox Studio, so testing is quick.
-- The other values are used in the real, published game.

local RunService = game:GetService("RunService")
local IS_STUDIO = RunService:IsStudio()

local MatchConfig = {}

MatchConfig.IsStudio = IS_STUDIO

---------------------------------------------------------------------------
-- Players and timing
---------------------------------------------------------------------------

MatchConfig.MaxPlayers = 50

-- How many players must be in the server before the warm-up countdown starts.
-- In Studio it is 1, so you can test alone.
MatchConfig.MinPlayers = if IS_STUDIO then 1 else 2

-- Warm-up on the starting island before the drop (design doc: about 45 seconds).
MatchConfig.WarmupSeconds = if IS_STUDIO then 15 else 45

-- How long the flyover takes to cross the whole map. Anyone still on it at the end is dropped.
MatchConfig.FlyoverSeconds = 60 -- slower airship (FREDO): players drop more spread out across the island
MatchConfig.FlyoverHeight = 450

-- Gliding after you jump: falling speed (studs per second) and steering speed.
MatchConfig.GlideFallSpeed = 45
MatchConfig.GlideSteerSpeed = 55

-- How long the results screen shows before a new round starts.
MatchConfig.ResultsSeconds = 15

MatchConfig.WalkSpeed = 20
MatchConfig.MaxShield = 100

-- If you were hit by a player in the last 10 seconds and then die (even to the storm),
-- that player gets the elimination.
MatchConfig.KillCreditSeconds = 10

---------------------------------------------------------------------------
-- Storm (from the design doc, "Storm rules")
---------------------------------------------------------------------------

-- Makes the whole storm run faster. 1 = normal (21 minutes to fully closed).
-- In Studio it runs 2x faster (about 11 minutes) so you can test a full match sooner.
-- Set the Studio value to 1 to test real timing.
MatchConfig.StormSpeed = if IS_STUDIO then 2 else 1

-- For the first StormOutrunStages stages the storm's edge never moves faster than this
-- (studs per second; you run at 16), so you can always outrun it early on.
MatchConfig.StormMaxEdgeSpeed = 11
MatchConfig.StormOutrunStages = 4

-- Wait/Shrink are in seconds. Size is the circle's radius as a fraction of the map radius.
-- Damage is health lost per second outside the circle. It ramps up every stage, and while a
-- circle is shrinking it climbs smoothly toward the next stage's value.
-- SpeedUpBelow is for a 50-player match and is scaled to the real match size.
export type StormStage = {
	Wait: number,
	Shrink: number,
	Size: number,
	Damage: number,
	SpeedUpBelow: number,
}

MatchConfig.StormStages = {
	{ Wait = 180, Shrink = 120, Size = 0.70, Damage = 1, SpeedUpBelow = 40 },
	{ Wait = 150, Shrink = 90, Size = 0.50, Damage = 2, SpeedUpBelow = 30 },
	{ Wait = 120, Shrink = 90, Size = 0.32, Damage = 4, SpeedUpBelow = 20 },
	{ Wait = 90, Shrink = 75, Size = 0.18, Damage = 7, SpeedUpBelow = 12 },
	{ Wait = 75, Shrink = 60, Size = 0.09, Damage = 11, SpeedUpBelow = 8 },
	{ Wait = 60, Shrink = 45, Size = 0.04, Damage = 16, SpeedUpBelow = 4 },
	{ Wait = 45, Shrink = 60, Size = 0.00, Damage = 22, SpeedUpBelow = 2 },
} :: { StormStage }

-- Damage per second once the storm has fully closed.
MatchConfig.StormClosedDamage = 30

-- A stage that speeds up has its wait and shrink times multiplied by this (cut by a third).
MatchConfig.StormSpeedUpFactor = 2 / 3

-- The player counts in SpeedUpBelow are written for this match size.
MatchConfig.StormReferencePlayers = 50

---------------------------------------------------------------------------
-- Testing helpers
---------------------------------------------------------------------------

-- In Studio, a few practice dummies stand in the town so you can try weapons alone.
-- They never count as players. Set to 0 to turn them off.
MatchConfig.PracticeDummies = if IS_STUDIO then 5 else 0

-- Bots: computer players that loot-walk, fight and go down, so you can test a real match alone.
-- They are already on the island when the airship sets off. Set to 0 to turn them off.
-- (Published games use 0, so bots never join real matches unless you change it.)
MatchConfig.Bots = if IS_STUDIO then 14 else 0
-- Extra aim spread in degrees on top of the gun's own (higher = bots miss more).
MatchConfig.BotAccuracy = 3.5
-- Bot damage multiplier (0.6 = 60% of a player's damage with the same gun).
MatchConfig.BotDamage = 0.6
-- Seconds a bot takes to react after spotting you.
MatchConfig.BotReaction = 0.7

return MatchConfig
