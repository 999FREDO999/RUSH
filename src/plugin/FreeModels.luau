--!strict
-- FREE Creator Store models the RUSH plugin's "Get free models" button loads into
-- RUSH-Match's ServerStorage folders (the map generator uses those folders). Every id is
-- checked to be free (public domain, no Robux price) before it's loaded, and every script
-- inside is deleted. Never add paid assets here (FREDO's rule).
-- Picked 2026-12-12 from the toolbox by votes, triangle count and "realistic" style.

-- Keys are folder paths under ServerStorage. PlaceModels/<place>/Houses|Shops|Cars are used
-- only while that place is built; the plain folders are for everywhere else.
return {
	["PlaceModels/Maple Grove/Houses"] = { -- the posh suburb
		984809285, -- Two-Story Modern House
		334288459, -- Luxurious Suburban House
		753708995, -- Suburban House
	},
	["PlaceModels/Old Town/Shops"] = { -- run down: ruined apartment block on the high street
		447143432, -- ruined apartment
	},
	HouseModels = {
		14348531078, -- Terraced UK House
		3110593690, -- Suburban House Mesh
	},
	ShopModels = {
		409846889, -- The Grill
		4532555666, -- Building Shop
		16438425152, -- Shop Apartment Building
		14243660153, -- NYC corner apartment
		13723598058, -- apartment block
	},
	CarModels = {
		15775427321, -- Old Sedan
		125568145118683, -- Sedan Car
		4702788744, -- Sedan
		12381288134, -- Pickup
	},
	TreeModels = {
		5392132809, -- Realistic Pine
		113109119460825, -- PBR Red Cedar Pine
		73454171742334, -- Big Pine
		128707014921507, -- Realistic Oak
		11280793488, -- Oak
	},
	RockModels = {
		1192366796, -- Realistic Rock
		9217425479,
		8372081586,
	},
} :: { [string]: { number } }
