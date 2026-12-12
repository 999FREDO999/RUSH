--!strict
-- Settings shared by BOTH places (the hub and the match).
-- Lives in ReplicatedStorage.Shared.Config, so server and client scripts can read it.

local Config = {
	GameName = "RUSH",
	Version = "0.4.0",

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

	-- Money. Two currencies, and both only buy looks, never an advantage.
	--   Coins: earned in matches, or bought with Robux (CoinPacks).
	--   Rush Points (RP): only bought with Robux (PointPacks). They buy premium Store items.
	Economy = {
		-- Coins for one match: everyone who plays gets PlayCoins, plus EliminationCoins per
		-- elimination, plus WinCoins for the winner.
		PlayCoins = 20,
		EliminationCoins = 20,
		WinCoins = 750, -- FREDO: way more for a win (was 150)

		-- TESTING VALUE: new players in Studio start with this many coins and Rush Points so
		-- the Store can be tried. Real players start with 0.
		StudioStarterCoins = 2000,
		StudioStarterPoints = 500,

		-- Packs sold for Robux. Each needs a Developer Product made on the Creator Dashboard
		-- after publishing (see docs/STORE.md); paste its ID in ProductId.
		-- The Robux price is set on the dashboard; the one here is only shown on the button.
		PointPacks = {
			{ Points = 100, Robux = 25, ProductId = 0 },
			{ Points = 250, Robux = 49, ProductId = 0 },
			{ Points = 600, Robux = 99, ProductId = 0 },
			{ Points = 1300, Robux = 199, ProductId = 0 },
			{ Points = 2800, Robux = 399, ProductId = 0 },
			{ Points = 6000, Robux = 799, ProductId = 0 },
		},
		CoinPacks = {
			{ Coins = 400, Robux = 25, ProductId = 0 },
			{ Coins = 1000, Robux = 49, ProductId = 0 },
			{ Coins = 2500, Robux = 99, ProductId = 0 },
			{ Coins = 5500, Robux = 199, ProductId = 0 },
			{ Coins = 12000, Robux = 399, ProductId = 0 },
			{ Coins = 25000, Robux = 799, ProductId = 0 },
		},

		-- Item of the Week for Robux: one Developer Product that always gives that week's whole
		-- set (it can also be bought with coins in the Store).
		WeeklySetPack = { Robux = 399, ProductId = 0 },

		-- Lockpicks open locked houses in matches. Bought one at a time with coins OR Rush
		-- Points, and saved until used. (Rare ones found in a match are only for that match.)
		Lockpick = {
			Coins = 300,
			Points = 30,
			MaxOwned = 10,
		},
	},

	-- Levels. XP is earned in matches and fills your level bar (see Shared.Progression).
	Progression = {
		XP = {
			Finish = 50, -- for playing a match to the end (being eliminated counts)
			Elimination = 75, -- per elimination
			StormStage = 20, -- per storm stage you were still alive for
			-- Placement bonus (only the best one counts; a win replaces it).
			Top25 = 40,
			Top10 = 90,
			Top5 = 150,
			Top3 = 220, -- 2nd and 3rd place
			Win = 500,
			-- Elimination streak bonuses (only the best one counts).
			FiveKills = 100, -- 5+ eliminations
			TenKills = 250, -- 10+ eliminations
		},
		-- XP needed to go from level 1 to 2. Every level after that needs ExtraPerLevel more,
		-- up to MaxPerLevel.
		FirstLevel = 400,
		ExtraPerLevel = 50,
		MaxPerLevel = 1500,
	},
}

return Config
