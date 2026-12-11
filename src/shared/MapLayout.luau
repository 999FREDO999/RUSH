--!strict
-- Where things are on the RUSH island. Used by the server to build the map
-- and by the client to draw the minimap.
--
-- 1 stud is about 0.28 m, so a 1400-stud radius is an island about 780 m across:
-- sized for 50 players on foot, with a named place every 400 to 500 studs.

local MapLayout = {}

MapLayout.Radius = 1400
MapLayout.Center = Vector3.new(0, 0, 0)

-- Ground height in towns is about Y = 0. The sea sits a little lower.
-- Keep this a multiple of 4 (the terrain is built in 4-stud blocks).
MapLayout.SeaLevel = -4

-- The warm-up island floats off the coast. Players wait here before the drop.
MapLayout.LobbyPosition = Vector3.new(0, 250, MapLayout.Radius + 500)

-- Loot tier: "high" places spawn more and better loot.
-- Position.Y is the height the ground is flattened to.
-- Radius is how far the flat ground reaches before it blends into the hills.
export type Place = {
	Name: string,
	Kind: string,
	Position: Vector3,
	Radius: number,
	Tier: string,
}

MapLayout.Places = {
	-- Old Town must stay first: the practice dummies stand there in Studio.
	{ Name = "Old Town", Kind = "Town", Position = Vector3.new(-60, 0, -80), Radius = 210, Tier = "high" },
	{ Name = "Harbor", Kind = "Port", Position = Vector3.new(1060, 0, 300), Radius = 190, Tier = "medium" },
	{ Name = "Haybrook Farm", Kind = "Farm", Position = Vector3.new(-760, 0, 500), Radius = 190, Tier = "medium" },
	{ Name = "Grit Quarry", Kind = "Quarry", Position = Vector3.new(-560, -16, -600), Radius = 130, Tier = "medium" },
	{ Name = "Signal Hill", Kind = "Tower", Position = Vector3.new(560, 72, -820), Radius = 70, Tier = "low" },
	{ Name = "Megamart", Kind = "Mall", Position = Vector3.new(470, 0, 40), Radius = 170, Tier = "high" },
	{ Name = "Pinewood Camp", Kind = "Camp", Position = Vector3.new(-120, 0, 860), Radius = 110, Tier = "low" },
	{ Name = "Maple Grove", Kind = "Suburb", Position = Vector3.new(-640, 0, -90), Radius = 180, Tier = "medium" },
	{ Name = "Fort Rook", Kind = "Fort", Position = Vector3.new(-60, 0, -1000), Radius = 150, Tier = "high" },
	{ Name = "Timber Yard", Kind = "Sawmill", Position = Vector3.new(400, 0, 760), Radius = 140, Tier = "medium" },
	{ Name = "Sunny Sands", Kind = "Beach", Position = Vector3.new(-700, 0, 980), Radius = 150, Tier = "low" },
	{ Name = "Volt Station", Kind = "Power", Position = Vector3.new(960, 0, -380), Radius = 150, Tier = "medium" },
	{ Name = "Gull Point", Kind = "Lighthouse", Position = Vector3.new(-1130, 0, -330), Radius = 90, Tier = "low" },
	{ Name = "Mirror Lake", Kind = "Lake", Position = Vector3.new(160, 2, 380), Radius = 120, Tier = "low" },
} :: { Place }

-- Roads join places, by name. Each road is a chain of stops.
-- A stop can also be a plain point (Vector3) to bend a road.
MapLayout.Roads = {
	{ "Fort Rook", "Old Town", "Mirror Lake", "Pinewood Camp" },
	{ "Gull Point", "Maple Grove", "Old Town", "Megamart", "Harbor" },
	{ "Maple Grove", "Haybrook Farm", "Sunny Sands" },
	{ "Megamart", "Volt Station" },
	{ "Mirror Lake", "Timber Yard", "Harbor" },
	{ "Old Town", Vector3.new(-300, 0, -300), "Grit Quarry" },
	{ "Fort Rook", Vector3.new(300, 0, -760), "Volt Station" },
	{ "Pinewood Camp", "Sunny Sands" },
} :: { { any } }

-- Big hills (on top of the gentle rolling ground). Signal Hill sits on the first one.
export type Hill = {
	Position: Vector3,
	Height: number,
	Radius: number,
}

MapLayout.Hills = {
	{ Position = Vector3.new(560, 0, -820), Height = 72, Radius = 330 },
	{ Position = Vector3.new(-250, 0, -560), Height = 38, Radius = 170 },
	{ Position = Vector3.new(780, 0, 620), Height = 42, Radius = 220 },
	{ Position = Vector3.new(-1000, 0, 180), Height = 36, Radius = 200 },
	{ Position = Vector3.new(-420, 0, 420), Height = 26, Radius = 170 },
	{ Position = Vector3.new(260, 0, -380), Height = 24, Radius = 160 },
} :: { Hill }

-- The paper map (M key and minimap) is a grid of cells the server fills in when it builds
-- the island, stored in ReplicatedStorage.MapData as one letter per cell, row by row.
MapLayout.MapGridSize = 112
MapLayout.MapHalfWidth = 1650 -- studs from the center to the edge of the paper map

function MapLayout.findPlace(name: string): Place?
	for _, place in MapLayout.Places do
		if place.Name == name then
			return place
		end
	end
	return nil
end

return MapLayout
