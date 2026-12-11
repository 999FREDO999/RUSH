--!strict
-- Settings shared by BOTH places (the hub and the match).
-- Lives in ReplicatedStorage.Shared.Config, so server and client scripts can read it.

local Config = {
	GameName = "RUSH",
	Version = "0.2.0",

	-- Place IDs of the two places in your Roblox experience.
	-- Leave them at 0: the game finds the other place by itself when the experience has
	-- exactly two places. Only fill them in if you ever add more places.
	PlaceIds = {
		Hub = 0,
		Match = 0,
	},

	-- Matchmaking queue (in the hub).
	Queue = {
		MaxPlayers = 50,

		-- TESTING VALUE: 1 lets you queue into a match alone.
		-- The design doc says 12 at launch.
		MinPlayers = 1,

		-- If the queue isn't full, the match starts this many seconds after the first
		-- player joined it (as long as MinPlayers are queued).
		-- TESTING VALUE: the design doc says 60.
		FillSeconds = 20,
	},
}

return Config
