--!strict
-- Where things are on the grey-box island. Used by the server to build the map
-- and by the client to draw the minimap.
--
-- 1 stud is about 0.28 m, so a 1000-stud radius is an island about 560 m across.
-- That is smaller than the design doc's final 1.5 km, which suits early tests with few players.

local MapLayout = {}

MapLayout.Radius = 1000
MapLayout.Center = Vector3.new(0, 0, 0)

-- Ground height is Y = 0. The sea sits a little lower.
MapLayout.SeaLevel = -4

-- The warm-up island floats off the coast. Players wait here before the drop.
MapLayout.LobbyPosition = Vector3.new(0, 250, MapLayout.Radius + 450)

-- Loot tier: "high" places spawn more and better loot.
export type Place = {
	Name: string,
	Kind: string,
	Position: Vector3,
	Tier: string,
}

MapLayout.Places = {
	{ Name = "Old Town", Kind = "Town", Position = Vector3.new(-40, 0, -60), Tier = "high" },
	{ Name = "Harbor", Kind = "Port", Position = Vector3.new(700, 0, 260), Tier = "medium" },
	{ Name = "Haybrook Farm", Kind = "Farm", Position = Vector3.new(-560, 0, 380), Tier = "medium" },
	{ Name = "Grit Quarry", Kind = "Quarry", Position = Vector3.new(-470, 0, -540), Tier = "medium" },
	{ Name = "Signal Hill", Kind = "Tower", Position = Vector3.new(430, 0, -560), Tier = "low" },
	{ Name = "Megamart", Kind = "Mall", Position = Vector3.new(330, 0, 70), Tier = "high" },
	{ Name = "Pinewood Camp", Kind = "Camp", Position = Vector3.new(-80, 0, 640), Tier = "low" },
} :: { Place }

return MapLayout
