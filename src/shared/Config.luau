--!strict
-- Settings shared by BOTH places (the hub and the match).
-- Lives in ReplicatedStorage.Shared.Config, so server and client scripts can read it.

local Config = {
	GameName = "RUSH",
	Version = "0.1.0",

	-- Place IDs get filled in once both places exist in your Roblox experience.
	-- (See docs/SETUP.md, "Two places".) 0 means "not set yet".
	PlaceIds = {
		Hub = 0,
		Match = 0,
	},
}

return Config
