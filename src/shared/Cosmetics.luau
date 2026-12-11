--!strict
-- Looks you can pick in the lobby Locker. They only change how you look, never how you play.
-- All of these are simple colour styles made for RUSH; real outfits come later with art.
-- (Owning and saving them comes with the saving system in Phase 3. For now everything is free
-- to try, and your choice lasts until you leave the game.)

local Players = game:GetService("Players")

local Cosmetics = {}

export type Outfit = {
	Id: string,
	Name: string,
	-- nil = keep your own Roblox avatar
	Head: Color3?,
	Torso: Color3?,
	Arms: Color3?,
	Legs: Color3?,
}

export type BreakerSkin = {
	Id: string,
	Name: string,
	Color: Color3,
	Material: Enum.Material,
}

Cosmetics.Outfits = {
	{ Id = "Avatar", Name = "My Avatar" },
	{
		Id = "Rookie",
		Name = "Rookie",
		Head = Color3.fromRGB(255, 205, 150),
		Torso = Color3.fromRGB(255, 190, 40),
		Arms = Color3.fromRGB(40, 40, 50),
		Legs = Color3.fromRGB(40, 40, 50),
	},
	{
		Id = "Stormchaser",
		Name = "Stormchaser",
		Head = Color3.fromRGB(230, 220, 255),
		Torso = Color3.fromRGB(150, 60, 230),
		Arms = Color3.fromRGB(90, 30, 160),
		Legs = Color3.fromRGB(30, 20, 50),
	},
	{
		Id = "Harbor",
		Name = "Harbor Hand",
		Head = Color3.fromRGB(240, 200, 170),
		Torso = Color3.fromRGB(60, 120, 200),
		Arms = Color3.fromRGB(240, 240, 240),
		Legs = Color3.fromRGB(40, 60, 110),
	},
	{
		Id = "Quarry",
		Name = "Quarry Crew",
		Head = Color3.fromRGB(200, 150, 110),
		Torso = Color3.fromRGB(255, 120, 30),
		Arms = Color3.fromRGB(255, 120, 30),
		Legs = Color3.fromRGB(110, 100, 90),
	},
	{
		Id = "Pinewood",
		Name = "Pinewood Ranger",
		Head = Color3.fromRGB(230, 190, 150),
		Torso = Color3.fromRGB(70, 120, 60),
		Arms = Color3.fromRGB(120, 90, 60),
		Legs = Color3.fromRGB(60, 80, 50),
	},
	{
		Id = "Midnight",
		Name = "Midnight",
		Head = Color3.fromRGB(60, 60, 70),
		Torso = Color3.fromRGB(20, 20, 25),
		Arms = Color3.fromRGB(20, 20, 25),
		Legs = Color3.fromRGB(20, 20, 25),
	},
} :: { Outfit }

Cosmetics.BreakerSkins = {
	{ Id = "Classic", Name = "Classic", Color = Color3.fromRGB(120, 85, 60), Material = Enum.Material.Wood },
	{ Id = "Steel", Name = "Steel", Color = Color3.fromRGB(170, 175, 185), Material = Enum.Material.Metal },
	{ Id = "Gold", Name = "Gold Rush", Color = Color3.fromRGB(255, 200, 50), Material = Enum.Material.Foil },
	{ Id = "Storm", Name = "Storm", Color = Color3.fromRGB(150, 60, 230), Material = Enum.Material.Neon },
	{ Id = "Ice", Name = "Ice", Color = Color3.fromRGB(160, 220, 255), Material = Enum.Material.Glass },
} :: { BreakerSkin }

function Cosmetics.getOutfit(id: string?): Outfit
	for _, outfit in Cosmetics.Outfits do
		if outfit.Id == id then
			return outfit
		end
	end
	return Cosmetics.Outfits[1]
end

function Cosmetics.getBreakerSkin(id: string?): BreakerSkin
	for _, skin in Cosmetics.BreakerSkins do
		if skin.Id == id then
			return skin
		end
	end
	return Cosmetics.BreakerSkins[1]
end

local avatarCache: { [number]: HumanoidDescription } = {}

-- Changes a character's look (server only). Outfits recolour the body and take off
-- clothing so the colours show; "My Avatar" puts your own avatar back.
function Cosmetics.applyOutfit(player: Player, humanoid: Humanoid, outfitId: string?)
	local outfit = Cosmetics.getOutfit(outfitId)
	local ok, err = pcall(function(): boolean
		local base = avatarCache[player.UserId]
		if not base then
			-- Test players in Studio have negative IDs; they borrow a default look.
			base = Players:GetHumanoidDescriptionFromUserId(math.max(player.UserId, 1))
			avatarCache[player.UserId] = base
		end
		local description = (base :: HumanoidDescription):Clone()
		if outfit.Head then
			description.HeadColor = outfit.Head :: Color3
			description.TorsoColor = outfit.Torso :: Color3
			description.LeftArmColor = outfit.Arms :: Color3
			description.RightArmColor = outfit.Arms :: Color3
			description.LeftLegColor = outfit.Legs :: Color3
			description.RightLegColor = outfit.Legs :: Color3
			description.Shirt = 0
			description.Pants = 0
			description.GraphicTShirt = 0
		end
		humanoid:ApplyDescription(description)
		return true
	end)
	if not ok then
		warn(`[RUSH] Couldn't apply outfit: {err}`)
	end
end

return Cosmetics
