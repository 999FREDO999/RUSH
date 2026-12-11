--!strict
-- Looks you can pick in the lobby Locker. They only change how you look, never how you play.
-- Each outfit recolours the body and adds gear (helmets, vests, packs...) built from parts.
-- (Owning and saving them comes with the saving system in Phase 3. For now everything is free
-- to try, and your choice lasts until you leave the game.)

local Players = game:GetService("Players")

local Cosmetics = {}

-- A piece of gear built from parts and welded onto the character.
-- Kinds: Vest, Belt, Backpack, Helmet, Cap, Beanie, Visor, Scarf, KneePads, Gloves.
export type Gear = {
	Kind: string,
	Color: Color3,
	Material: Enum.Material?,
}

export type Outfit = {
	Id: string,
	Name: string,
	-- nil = keep your own Roblox avatar
	Head: Color3?,
	Torso: Color3?,
	Arms: Color3?,
	Legs: Color3?,
	Gear: { Gear }?,
}

export type BreakerSkin = {
	Id: string,
	Name: string,
	Color: Color3,
	Material: Enum.Material,
}

local SKIN = Color3.fromRGB(214, 172, 136)
local FABRIC = Enum.Material.Fabric
local METAL = Enum.Material.Metal
local PLASTIC = Enum.Material.SmoothPlastic

-- Muted, grounded colours to fit the art direction.
Cosmetics.Outfits = {
	{ Id = "Avatar", Name = "My Avatar" },
	{
		Id = "Rookie",
		Name = "Rookie",
		Head = SKIN,
		Torso = Color3.fromRGB(122, 116, 96),
		Arms = SKIN,
		Legs = Color3.fromRGB(58, 60, 66),
		Gear = {
			{ Kind = "Cap", Color = Color3.fromRGB(70, 76, 60), Material = FABRIC },
			{ Kind = "Belt", Color = Color3.fromRGB(64, 48, 36), Material = PLASTIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(46, 46, 50), Material = FABRIC },
		},
	},
	{
		Id = "Stormchaser",
		Name = "Stormchaser",
		Head = SKIN,
		Torso = Color3.fromRGB(58, 54, 74),
		Arms = Color3.fromRGB(46, 44, 58),
		Legs = Color3.fromRGB(34, 34, 42),
		Gear = {
			{ Kind = "Helmet", Color = Color3.fromRGB(70, 66, 88), Material = PLASTIC },
			{ Kind = "Visor", Color = Color3.fromRGB(120, 100, 170), Material = Enum.Material.Glass },
			{ Kind = "Vest", Color = Color3.fromRGB(40, 40, 50), Material = FABRIC },
			{ Kind = "Scarf", Color = Color3.fromRGB(96, 78, 130), Material = FABRIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(30, 30, 36), Material = FABRIC },
			{ Kind = "KneePads", Color = Color3.fromRGB(56, 54, 66), Material = PLASTIC },
		},
	},
	{
		Id = "Harbor",
		Name = "Harbor Hand",
		Head = SKIN,
		Torso = Color3.fromRGB(52, 68, 92),
		Arms = Color3.fromRGB(52, 68, 92),
		Legs = Color3.fromRGB(64, 66, 72),
		Gear = {
			{ Kind = "Beanie", Color = Color3.fromRGB(140, 60, 50), Material = FABRIC },
			{ Kind = "Backpack", Color = Color3.fromRGB(150, 136, 104), Material = FABRIC },
			{ Kind = "Belt", Color = Color3.fromRGB(40, 36, 32), Material = PLASTIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(170, 150, 90), Material = PLASTIC },
		},
	},
	{
		Id = "Quarry",
		Name = "Quarry Crew",
		Head = SKIN,
		Torso = Color3.fromRGB(88, 84, 78),
		Arms = Color3.fromRGB(88, 84, 78),
		Legs = Color3.fromRGB(70, 72, 80),
		Gear = {
			{ Kind = "Helmet", Color = Color3.fromRGB(196, 160, 60), Material = PLASTIC },
			{ Kind = "Vest", Color = Color3.fromRGB(196, 110, 50), Material = FABRIC },
			{ Kind = "Belt", Color = Color3.fromRGB(56, 44, 34), Material = PLASTIC },
			{ Kind = "KneePads", Color = Color3.fromRGB(46, 46, 50), Material = PLASTIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(150, 120, 80), Material = FABRIC },
		},
	},
	{
		Id = "Pinewood",
		Name = "Pinewood Ranger",
		Head = SKIN,
		Torso = Color3.fromRGB(74, 92, 64),
		Arms = Color3.fromRGB(74, 92, 64),
		Legs = Color3.fromRGB(96, 82, 62),
		Gear = {
			{ Kind = "Cap", Color = Color3.fromRGB(110, 96, 70), Material = FABRIC },
			{ Kind = "Scarf", Color = Color3.fromRGB(140, 120, 84), Material = FABRIC },
			{ Kind = "Backpack", Color = Color3.fromRGB(70, 80, 58), Material = FABRIC },
			{ Kind = "Belt", Color = Color3.fromRGB(64, 48, 36), Material = PLASTIC },
		},
	},
	{
		Id = "Midnight",
		Name = "Midnight",
		Head = Color3.fromRGB(150, 116, 92),
		Torso = Color3.fromRGB(26, 26, 30),
		Arms = Color3.fromRGB(26, 26, 30),
		Legs = Color3.fromRGB(22, 22, 26),
		Gear = {
			{ Kind = "Beanie", Color = Color3.fromRGB(34, 34, 40), Material = FABRIC },
			{ Kind = "Scarf", Color = Color3.fromRGB(40, 40, 46), Material = FABRIC },
			{ Kind = "Vest", Color = Color3.fromRGB(38, 40, 44), Material = FABRIC },
			{ Kind = "Gloves", Color = Color3.fromRGB(20, 20, 24), Material = FABRIC },
			{ Kind = "KneePads", Color = Color3.fromRGB(44, 44, 50), Material = PLASTIC },
		},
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

---------------------------------------------------------------------------
-- Gear: small parts welded onto the body. Sizes come from the body parts, so they fit
-- both R15 and R6 characters and any body scale.
---------------------------------------------------------------------------

local function bodyPart(character: Model, ...: string): BasePart?
	for _, name in { ... } do
		local part = character:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			return part
		end
	end
	return nil
end

local function addPart(folder: Model, attachTo: BasePart, size: Vector3, offset: CFrame, gear: Gear, round: boolean?): BasePart
	local part = Instance.new("Part")
	part.Name = gear.Kind
	part.Size = size
	part.Color = gear.Color
	part.Material = gear.Material or METAL
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
	part.CFrame = attachTo.CFrame * offset
	if round then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = attachTo
	weld.Part1 = part
	weld.Parent = part
	part.Parent = folder
	return part
end

-- In a body part's own space, -Z is the front.
local function buildGear(character: Model, folder: Model, gear: Gear)
	local isR15 = character:FindFirstChild("UpperTorso") ~= nil
	local torso = bodyPart(character, "UpperTorso", "Torso")
	local lower = bodyPart(character, "LowerTorso", "Torso")
	local head = bodyPart(character, "Head")
	local kind = gear.Kind
	local trim: Gear = { Kind = kind, Color = gear.Color:Lerp(Color3.new(0, 0, 0), 0.35), Material = gear.Material }

	if head and (kind == "Helmet" or kind == "Cap" or kind == "Beanie" or kind == "Visor") then
		local s = math.max(head.Size.Y, 1.15)
		if kind == "Helmet" then
			addPart(folder, head, Vector3.new(s * 1.14, s * 0.78, s * 1.18), CFrame.new(0, s * 0.3, 0.02), gear, true)
			addPart(folder, head, Vector3.new(s * 1.06, s * 0.08, s * 1.1), CFrame.new(0, s * 0.08, 0.02), trim, true)
		elseif kind == "Cap" then
			addPart(folder, head, Vector3.new(s * 1.08, s * 0.6, s * 1.1), CFrame.new(0, s * 0.36, 0.03), gear, true)
			addPart(folder, head, Vector3.new(s * 0.86, 0.06, s * 0.5), CFrame.new(0, s * 0.27, -s * 0.62) * CFrame.Angles(math.rad(-8), 0, 0), trim)
		elseif kind == "Beanie" then
			addPart(folder, head, Vector3.new(s * 1.1, s * 0.82, s * 1.12), CFrame.new(0, s * 0.3, 0.02), gear, true)
			addPart(folder, head, Vector3.new(s * 1.12, s * 0.16, s * 1.14), CFrame.new(0, s * 0.12, 0.02), trim, true)
		else -- Visor
			addPart(folder, head, Vector3.new(s * 0.92, s * 0.2, 0.1), CFrame.new(0, s * 0.14, -s * 0.52), gear)
		end
	elseif torso and kind == "Vest" then
		local t = torso.Size
		local height = if isR15 then t.Y * 0.86 else t.Y * 0.7
		local y = if isR15 then -t.Y * 0.02 else t.Y * 0.1
		addPart(folder, torso, Vector3.new(t.X * 1.06, height, t.Z * 1.22), CFrame.new(0, y, 0), gear)
		for _, side in { -1, 1 } do
			addPart(folder, torso, Vector3.new(t.X * 0.22, height * 0.26, t.Z * 0.22), CFrame.new(side * t.X * 0.24, y - height * 0.16, -t.Z * 0.7), trim)
			addPart(folder, torso, Vector3.new(t.X * 0.14, height * 0.98, t.Z * 1.26), CFrame.new(side * t.X * 0.36, y, 0), trim)
		end
	elseif torso and kind == "Backpack" then
		local t = torso.Size
		addPart(folder, torso, Vector3.new(t.X * 0.72, t.Y * (if isR15 then 0.9 else 0.7), t.Z * 0.6), CFrame.new(0, 0, t.Z * 0.78), gear)
		addPart(folder, torso, Vector3.new(t.X * 0.5, t.Y * 0.22, t.Z * 0.22), CFrame.new(0, -t.Y * 0.1, t.Z * 1.12), trim)
		for _, side in { -1, 1 } do
			addPart(folder, torso, Vector3.new(t.X * 0.1, t.Y * 0.95, t.Z * 1.12), CFrame.new(side * t.X * 0.26, 0, 0.02), trim)
		end
	elseif torso and kind == "Scarf" then
		local t = torso.Size
		local top = if isR15 then t.Y * 0.46 else t.Y * 0.48
		addPart(folder, torso, Vector3.new(t.X * 0.72, t.Y * 0.2, t.Z * 1.3), CFrame.new(0, top, 0), gear, true)
		addPart(folder, torso, Vector3.new(t.X * 0.16, t.Y * 0.4, 0.12), CFrame.new(t.X * 0.16, top - t.Y * 0.22, -t.Z * 0.56), gear)
	elseif lower and kind == "Belt" then
		local l = lower.Size
		local y = if isR15 then l.Y * 0.05 else -l.Y * 0.42
		local height = if isR15 then l.Y * 0.4 else l.Y * 0.12
		addPart(folder, lower, Vector3.new(l.X * 1.05, height, l.Z * 1.12), CFrame.new(0, y, 0), gear)
		addPart(folder, lower, Vector3.new(l.X * 0.16, height * 1.1, 0.1), CFrame.new(0, y, -l.Z * 0.58), { Kind = kind, Color = Color3.fromRGB(150, 140, 110), Material = METAL })
		addPart(folder, lower, Vector3.new(l.X * 0.22, height * 1.6, l.Z * 0.4), CFrame.new(l.X * 0.46, y - height * 0.2, 0), trim)
	elseif kind == "KneePads" then
		for _, side in { "Left", "Right" } do
			local leg = bodyPart(character, `{side}LowerLeg`, `{side} Leg`)
			if leg then
				local g = leg.Size
				local y = if isR15 then g.Y * 0.36 else 0
				addPart(folder, leg, Vector3.new(g.X * 0.9, math.min(g.Y * 0.3, 0.55), 0.22), CFrame.new(0, y, -g.Z * 0.55), gear)
			end
		end
	elseif kind == "Gloves" then
		for _, side in { "Left", "Right" } do
			local hand = bodyPart(character, `{side}Hand`)
			if hand then
				addPart(folder, hand, hand.Size * 1.15, CFrame.new(), gear)
			else
				local arm = bodyPart(character, `{side} Arm`)
				if arm then
					local a = arm.Size
					addPart(folder, arm, Vector3.new(a.X * 1.08, a.Y * 0.24, a.Z * 1.08), CFrame.new(0, -a.Y * 0.39, 0), gear)
				end
			end
		end
	end
end

local function applyGear(character: Model, outfit: Outfit)
	local old = character:FindFirstChild("RushGear")
	if old then
		old:Destroy()
	end
	if not outfit.Gear then
		return
	end
	local folder = Instance.new("Model")
	folder.Name = "RushGear"
	folder.Parent = character
	for _, gear in outfit.Gear :: { Gear } do
		buildGear(character, folder, gear)
	end
end

local function hasHeadwear(outfit: Outfit): boolean
	for _, gear in (outfit.Gear or {}) :: { Gear } do
		if gear.Kind == "Helmet" or gear.Kind == "Cap" or gear.Kind == "Beanie" then
			return true
		end
	end
	return false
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
			if hasHeadwear(outfit) then
				-- Hats would poke through helmets and caps; hair stays.
				description.HatAccessory = ""
			end
		end
		humanoid:ApplyDescription(description)
		local character = humanoid.Parent
		if character and character:IsA("Model") then
			applyGear(character, outfit)
		end
		return true
	end)
	if not ok then
		warn(`[RUSH] Couldn't apply outfit: {err}`)
	end
end

return Cosmetics
