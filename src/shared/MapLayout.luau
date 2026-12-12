--!strict
-- Where things are on the RUSH island. Used by the server to build the map
-- and by the client to draw the minimap.
--
-- 1 stud is about 0.28 m, so a 1260-stud radius is an island about 700 m across:
-- sized for 50 players on foot, with a named place every 350 to 450 studs.

local MapLayout = {}

MapLayout.Radius = 1260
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
	-- Look of the place: "Rundown" (old, abandoned, decayed) or "Posh" (rich suburb with
	-- big houses and better loot). nil = normal.
	Style: string?,
}

MapLayout.Places = {
	-- Old Town must stay first: the practice dummies stand there in Studio.
	{ Name = "Old Town", Kind = "Town", Position = Vector3.new(-54, 0, -72), Radius = 210, Tier = "medium", Style = "Rundown" },
	{ Name = "Harbor", Kind = "Port", Position = Vector3.new(954, 0, 270), Radius = 190, Tier = "medium" },
	{ Name = "Haybrook Farm", Kind = "Farm", Position = Vector3.new(-684, 0, 450), Radius = 190, Tier = "medium" },
	{ Name = "Grit Quarry", Kind = "Quarry", Position = Vector3.new(-504, -16, -540), Radius = 130, Tier = "medium" },
	{ Name = "Signal Hill", Kind = "Tower", Position = Vector3.new(504, 72, -738), Radius = 70, Tier = "low" },
	{ Name = "Megamart", Kind = "Mall", Position = Vector3.new(423, 0, 36), Radius = 170, Tier = "high" },
	{ Name = "Pinewood Camp", Kind = "Camp", Position = Vector3.new(-108, 0, 774), Radius = 110, Tier = "low" },
	{ Name = "Maple Grove", Kind = "Suburb", Position = Vector3.new(-576, 0, -81), Radius = 180, Tier = "high", Style = "Posh" },
	{ Name = "Fort Rook", Kind = "Fort", Position = Vector3.new(-54, 0, -900), Radius = 150, Tier = "high" },
	{ Name = "Timber Yard", Kind = "Sawmill", Position = Vector3.new(360, 0, 684), Radius = 140, Tier = "medium" },
	{ Name = "Sunny Sands", Kind = "Beach", Position = Vector3.new(-630, 0, 882), Radius = 150, Tier = "low" },
	{ Name = "Volt Station", Kind = "Power", Position = Vector3.new(864, 0, -342), Radius = 150, Tier = "medium" },
	{ Name = "Gull Point", Kind = "Lighthouse", Position = Vector3.new(-1017, 0, -297), Radius = 90, Tier = "low" },
	{ Name = "Mirror Lake", Kind = "Lake", Position = Vector3.new(144, 2, 342), Radius = 120, Tier = "low" },
	-- A lone concrete bunker on a hilltop with gun lockers inside: always Epic guns, so it gets fought over.
	{ Name = "The Armory", Kind = "Armory", Position = Vector3.new(234, 22, -342), Radius = 55, Tier = "high" },
} :: { Place }

-- Roads join places, by name. Each road is a chain of stops.
-- A stop can also be a plain point (Vector3) to bend a road.
-- FREDO (2026-12-12): no roads or paths between places, on the island or on the map.
-- Set UseRoads to true to bring the old country roads back.
MapLayout.UseRoads = false
local ROADS = {
	{ "Fort Rook", "Old Town", "Mirror Lake", "Pinewood Camp" },
	{ "Gull Point", "Maple Grove", "Old Town", "Megamart", "Harbor" },
	{ "Maple Grove", "Haybrook Farm", "Sunny Sands" },
	{ "Megamart", "Volt Station" },
	{ "Mirror Lake", "Timber Yard", "Harbor" },
	{ "Old Town", Vector3.new(-270, 0, -270), "Grit Quarry" },
	{ "Fort Rook", Vector3.new(270, 0, -684), "Volt Station" },
	{ "Pinewood Camp", "Sunny Sands" },
} :: { { any } }
MapLayout.Roads = (if MapLayout.UseRoads then ROADS else {}) :: { { any } }

-- Big hills (on top of the gentle rolling ground). Signal Hill sits on the first one.
export type Hill = {
	Position: Vector3,
	Height: number,
	Radius: number,
}

MapLayout.Hills = {
	{ Position = Vector3.new(504, 0, -738), Height = 72, Radius = 330 },
	{ Position = Vector3.new(-225, 0, -504), Height = 38, Radius = 170 },
	{ Position = Vector3.new(702, 0, 558), Height = 42, Radius = 220 },
	{ Position = Vector3.new(-900, 0, 162), Height = 36, Radius = 200 },
	{ Position = Vector3.new(-378, 0, 378), Height = 26, Radius = 170 },
	{ Position = Vector3.new(234, 0, -342), Height = 24, Radius = 160 },
} :: { Hill }

-- The paper map (M key and minimap) is a grid of cells the server fills in when it builds
-- the island, stored in ReplicatedStorage.MapData as one letter per cell, row by row.
MapLayout.MapGridSize = 150
MapLayout.MapHalfWidth = 1500 -- studs from the center to the edge of the paper map

function MapLayout.findPlace(name: string): Place?
	for _, place in MapLayout.Places do
		if place.Name == name then
			return place
		end
	end
	return nil
end

return MapLayout
