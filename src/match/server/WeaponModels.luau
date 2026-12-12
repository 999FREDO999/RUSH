--!strict
-- Gives every item a proper-looking model made of parts (no Creator Store assets):
-- slides, barrels, magazines, stocks, scopes, wooden pumps, and a stripe in the rarity colour.
--
-- The same model is used for the tool in your hand and for the item lying on the floor.
-- Guns point along their Handle's front (-Z), which is "forward" when held.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Items = require(ReplicatedStorage.Shared.Items)

local WeaponModels = {}

local M = Enum.Material

local GUNMETAL = Color3.fromRGB(46, 48, 52)
local STEEL = Color3.fromRGB(88, 92, 98)
local POLYMER = Color3.fromRGB(58, 56, 54)
local WOOD = Color3.fromRGB(112, 76, 50)
local TAN = Color3.fromRGB(150, 134, 104)

-- One piece of a model: offset from the Handle's center, size, look.
type Piece = {
	Offset: CFrame,
	Size: Vector3,
	Color: Color3?, -- nil = rarity colour
	Material: Enum.Material?,
	Shape: Enum.PartType?,
}

local function cyl(offset: CFrame, length: number, diameter: number, color: Color3?, material: Enum.Material?): Piece
	-- Cylinders lie along X; turn them to lie along Z (the gun's length).
	return {
		Offset = offset * CFrame.Angles(0, math.rad(90), 0),
		Size = Vector3.new(length, diameter, diameter),
		Color = color,
		Material = material,
		Shape = Enum.PartType.Cylinder,
	}
end

local function block(offset: CFrame, size: Vector3, color: Color3?, material: Enum.Material?): Piece
	return { Offset = offset, Size = size, Color = color, Material = material }
end

type Design = {
	Handle: Vector3, -- size of the Handle (the main body)
	HandleColor: Color3,
	HandleMaterial: Enum.Material,
	Pieces: { Piece },
}

local DESIGNS: { [string]: Design } = {
	-- Pistol: slide on top, angled grip, small sights, rarity stripe on the grip.
	Sparrow = {
		Handle = Vector3.new(0.32, 0.42, 1.5),
		HandleColor = GUNMETAL,
		HandleMaterial = M.Metal,
		Pieces = {
			block(CFrame.new(0, -0.32, 0.05), Vector3.new(0.3, 0.24, 1.3), POLYMER, M.SmoothPlastic), -- frame
			block(CFrame.new(0, -0.72, 0.5) * CFrame.Angles(math.rad(-14), 0, 0), Vector3.new(0.3, 0.85, 0.45), POLYMER, M.SmoothPlastic), -- grip
			block(CFrame.new(0, -0.72, 0.5) * CFrame.Angles(math.rad(-14), 0, 0), Vector3.new(0.32, 0.5, 0.2)), -- rarity grip panel
			cyl(CFrame.new(0, 0.02, -0.82), 0.16, 0.2, Color3.fromRGB(25, 25, 28), M.Metal), -- muzzle
			block(CFrame.new(0, -0.5, -0.08), Vector3.new(0.08, 0.26, 0.5), GUNMETAL, M.Metal), -- trigger guard
			block(CFrame.new(0, 0.26, -0.64), Vector3.new(0.08, 0.1, 0.08), Color3.fromRGB(240, 240, 240)), -- front sight
			block(CFrame.new(0, 0.26, 0.64), Vector3.new(0.22, 0.1, 0.08), GUNMETAL, M.Metal), -- rear sight
			block(CFrame.new(0.165, 0.06, 0.4), Vector3.new(0.02, 0.18, 0.5), STEEL, M.Metal), -- slide grooves
		},
	},

	-- Assault rifle: receiver, handguard, barrel, curved magazine, stock, small scope.
	Ranger = {
		Handle = Vector3.new(0.36, 0.5, 1.5),
		HandleColor = GUNMETAL,
		HandleMaterial = M.Metal,
		Pieces = {
			block(CFrame.new(0, 0, -1.25), Vector3.new(0.4, 0.42, 1.1), TAN, M.SmoothPlastic), -- handguard
			cyl(CFrame.new(0, 0.05, -2.2), 0.9, 0.14, Color3.fromRGB(30, 30, 33), M.Metal), -- barrel
			cyl(CFrame.new(0, 0.05, -2.62), 0.22, 0.2, Color3.fromRGB(25, 25, 28), M.Metal), -- muzzle brake
			block(CFrame.new(0, -0.58, -0.25) * CFrame.Angles(math.rad(12), 0, 0), Vector3.new(0.26, 0.8, 0.4), POLYMER, M.SmoothPlastic), -- magazine
			block(CFrame.new(0, -0.55, 0.5) * CFrame.Angles(math.rad(-16), 0, 0), Vector3.new(0.28, 0.7, 0.36), POLYMER, M.SmoothPlastic), -- grip
			block(CFrame.new(0, -0.05, 1.3), Vector3.new(0.3, 0.42, 1.1), TAN, M.SmoothPlastic), -- stock
			block(CFrame.new(0, -0.08, 1.88), Vector3.new(0.32, 0.6, 0.12), POLYMER, M.SmoothPlastic), -- butt pad
			block(CFrame.new(0, 0.29, 0), Vector3.new(0.18, 0.08, 1.4), STEEL, M.Metal), -- top rail
			cyl(CFrame.new(0, 0.48, 0.05), 0.8, 0.22, GUNMETAL, M.Metal), -- scope tube
			cyl(CFrame.new(0, 0.48, -0.38), 0.12, 0.3, GUNMETAL, M.Metal), -- scope front
			cyl(CFrame.new(0, 0.48, 0.48), 0.12, 0.28, GUNMETAL, M.Metal), -- scope back
			block(CFrame.new(0, 0.05, 1.3), Vector3.new(0.32, 0.12, 0.7)), -- rarity stripe on the stock
		},
	},

	-- Pump shotgun: long barrel, wooden pump under it, wooden stock.
	Thumper = {
		Handle = Vector3.new(0.4, 0.5, 1.2),
		HandleColor = GUNMETAL,
		HandleMaterial = M.Metal,
		Pieces = {
			cyl(CFrame.new(0, 0.1, -1.6), 2.1, 0.24, Color3.fromRGB(35, 35, 38), M.Metal), -- barrel
			cyl(CFrame.new(0, -0.14, -1.3), 1.5, 0.2, STEEL, M.Metal), -- magazine tube
			cyl(CFrame.new(0, -0.15, -1.25), 0.8, 0.34, WOOD, M.Wood), -- pump
			block(CFrame.new(0, -0.5, 0.45) * CFrame.Angles(math.rad(-18), 0, 0), Vector3.new(0.3, 0.6, 0.36), WOOD, M.Wood), -- grip
			block(CFrame.new(0, -0.2, 1.2) * CFrame.Angles(math.rad(-6), 0, 0), Vector3.new(0.34, 0.5, 1.3), WOOD, M.Wood), -- stock
			block(CFrame.new(0, -0.28, 1.88) * CFrame.Angles(math.rad(-6), 0, 0), Vector3.new(0.36, 0.68, 0.1), Color3.fromRGB(30, 30, 30), M.Rubber), -- recoil pad
			block(CFrame.new(0, 0.27, -2.55), Vector3.new(0.06, 0.08, 0.06), Color3.fromRGB(230, 200, 90), M.Metal), -- bead sight
			block(CFrame.new(0.205, 0, 0.1), Vector3.new(0.02, 0.22, 0.6)), -- rarity stripe on the receiver
			block(CFrame.new(-0.205, 0, 0.1), Vector3.new(0.02, 0.22, 0.6)),
		},
	},

	-- Melee: a heavy breaker bar with a hooked steel head and a taped grip.
	Breaker = {
		Handle = Vector3.new(0.3, 0.3, 2.6),
		HandleColor = Color3.fromRGB(70, 74, 80),
		HandleMaterial = M.Metal,
		Pieces = {
			block(CFrame.new(0, 0, 0.6), Vector3.new(0.36, 0.36, 1), Color3.fromRGB(40, 40, 40), M.Fabric), -- grip tape
			block(CFrame.new(0, 0.25, -1.4), Vector3.new(0.34, 0.8, 0.34), STEEL, M.Metal), -- head
			block(CFrame.new(0, 0.55, -1.2) * CFrame.Angles(math.rad(40), 0, 0), Vector3.new(0.3, 0.5, 0.3), STEEL, M.Metal), -- hook
			block(CFrame.new(0, -0.2, -1.45), Vector3.new(0.38, 0.2, 0.2), Color3.fromRGB(160, 50, 40), M.Metal), -- red band
		},
	},

	Bandage = {
		Handle = Vector3.new(0.7, 0.5, 0.7),
		HandleColor = Color3.fromRGB(230, 225, 215),
		HandleMaterial = M.Fabric,
		Pieces = {
			cyl(CFrame.new(0, 0, 0) * CFrame.Angles(0, math.rad(90), 0), 0.52, 0.72, Color3.fromRGB(230, 225, 215), M.Fabric),
			block(CFrame.new(0, 0, 0.38), Vector3.new(0.5, 0.48, 0.05), Color3.fromRGB(200, 70, 60)), -- red cross band
		},
	},

	ShieldCell = {
		Handle = Vector3.new(0.5, 1, 0.5),
		HandleColor = Color3.fromRGB(70, 80, 95),
		HandleMaterial = M.Metal,
		Pieces = {
			cyl(CFrame.new(0, 0, 0) * CFrame.Angles(math.rad(90), 0, 0), 0.7, 0.5, Color3.fromRGB(90, 160, 210), M.Glass),
			cyl(CFrame.new(0, 0.45, 0) * CFrame.Angles(math.rad(90), 0, 0), 0.15, 0.56, STEEL, M.Metal),
			cyl(CFrame.new(0, -0.45, 0) * CFrame.Angles(math.rad(90), 0, 0), 0.15, 0.56, STEEL, M.Metal),
		},
	},
}

-- Ammo boxes: a crate with bullet tips showing.
local function ammoDesign(color: Color3): Design
	return {
		Handle = Vector3.new(1.2, 0.6, 0.8),
		HandleColor = Color3.fromRGB(80, 90, 70),
		HandleMaterial = M.Metal,
		Pieces = {
			block(CFrame.new(0, 0.32, 0), Vector3.new(1.1, 0.06, 0.7), Color3.fromRGB(60, 66, 52), M.Metal),
			block(CFrame.new(0, 0.05, -0.41), Vector3.new(0.6, 0.25, 0.02), color),
			cyl(CFrame.new(-0.3, 0.45, 0) * CFrame.Angles(math.rad(90), 0, 0), 0.3, 0.14, Color3.fromRGB(200, 160, 80), M.Metal),
			cyl(CFrame.new(0, 0.45, 0) * CFrame.Angles(math.rad(90), 0, 0), 0.3, 0.14, Color3.fromRGB(200, 160, 80), M.Metal),
			cyl(CFrame.new(0.3, 0.45, 0) * CFrame.Angles(math.rad(90), 0, 0), 0.3, 0.14, Color3.fromRGB(200, 160, 80), M.Metal),
		},
	}
end

-- Armour on the floor: an olive helmet or a plate carrier, with a band in the level colour.
local OLIVE = Color3.fromRGB(86, 92, 70)
local function armorDesign(slot: string, color: Color3): Design
	if slot == "Helmet" then
		return {
			Handle = Vector3.new(1.3, 0.6, 1.45),
			HandleColor = OLIVE,
			HandleMaterial = M.Fabric,
			Pieces = {
				{ Offset = CFrame.new(0, 0.25, 0), Size = Vector3.new(1.35, 1.0, 1.5), Color = OLIVE, Material = M.Fabric, Shape = Enum.PartType.Ball },
				block(CFrame.new(0, -0.2, 0), Vector3.new(1.5, 0.08, 1.65), OLIVE:Lerp(Color3.new(0, 0, 0), 0.25), M.Fabric), -- rim
				block(CFrame.new(0, 0.05, -0.74), Vector3.new(0.9, 0.18, 0.05), color, M.SmoothPlastic), -- level band
				block(CFrame.new(0, 0.55, -0.55), Vector3.new(0.3, 0.2, 0.2), Color3.fromRGB(40, 40, 42), M.Metal), -- mount
			},
		}
	end
	return {
		Handle = Vector3.new(1.8, 2.0, 0.5),
		HandleColor = OLIVE,
		HandleMaterial = M.Fabric,
		Pieces = {
			block(CFrame.new(0, 0, -0.28), Vector3.new(1.5, 1.7, 0.12), OLIVE:Lerp(Color3.new(0, 0, 0), 0.2), M.Fabric), -- front plate
			block(CFrame.new(0, -0.35, -0.38), Vector3.new(1.4, 0.5, 0.15), OLIVE:Lerp(Color3.new(0, 0, 0), 0.35), M.Fabric), -- pouches
			block(CFrame.new(-0.55, 1.05, 0), Vector3.new(0.3, 0.12, 0.5), OLIVE, M.Fabric), -- shoulder straps
			block(CFrame.new(0.55, 1.05, 0), Vector3.new(0.3, 0.12, 0.5), OLIVE, M.Fabric),
			block(CFrame.new(0, 0.5, -0.36), Vector3.new(1.0, 0.16, 0.05), color, M.SmoothPlastic), -- level band
		},
	}
end

local function designFor(itemId: string): Design?
	local design = DESIGNS[itemId]
	if design then
		return design
	end
	local def = Items.Defs[itemId]
	if def and def.Kind == "Armor" then
		return armorDesign(def.Slot, def.Color or Color3.new(0.7, 0.7, 0.7))
	end
	if def and def.Kind == "Ammo" then
		return ammoDesign(def.Color or Color3.new(0.7, 0.7, 0.7))
	end
	return nil
end

local function addPieces(root: BasePart, design: Design, accent: Color3, anchored: boolean, scale: number)
	for _, piece in design.Pieces do
		local p = Instance.new("Part")
		p.Name = "Detail"
		p.Size = piece.Size * scale
		if piece.Shape then
			p.Shape = piece.Shape
		end
		p.Color = piece.Color or accent
		p.Material = piece.Material or M.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.Anchored = anchored
		local offset = piece.Offset
		p.CFrame = root.CFrame * (offset - offset.Position) + root.CFrame:VectorToWorldSpace(offset.Position * scale)
		if not anchored then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = p
			weld.Parent = p
		end
		p.Parent = root
	end
end

-- Turns a tool's Handle into the full model. Call before the tool is given to a player.
---------------------------------------------------------------------------
-- Optional free models (FREDO's choice): put a model named after the item id (Sparrow,
-- Ranger, Thumper, Breaker) in ServerStorage > GunModels and it's used instead of the
-- built-in look. Only the look changes; any scripts inside the model are removed, and
-- the game's own weapon code still does the shooting. shared/GunFacing works out which end
-- is the barrel and which side is up, so models built facing any way end up right; the
-- attributes Flip / UpsideDown on a model turn it by hand if it still gets one wrong.
---------------------------------------------------------------------------

local ServerStorage = game:GetService("ServerStorage")

-- Names that also count, so "Pistol", "AK rifle" or "Shotgun" work without renaming.
local ALIASES: { [string]: { string } } = {
	Sparrow = { "sparrow", "pistol", "handgun", "glock", "revolver", "usp", "deagle", "m1911", "1911" },
	Ranger = { "ranger", "rifle", "ar", "ak", "m4", "assault", "scar", "m16" },
	Thumper = { "thumper", "shotgun", "pump", "spas", "remington", "870" },
	Breaker = { "breaker", "melee", "axe", "pickaxe", "hammer", "crowbar", "bat" },
}

local function customFor(itemId: string): Instance?
	local folders = {}
	for _, root in { ServerStorage, game:GetService("ReplicatedStorage") } do
		local f = root:FindFirstChild("GunModels")
		if f then
			table.insert(folders, f)
		end
	end
	-- Exact name first (any depth), then a name containing one of the aliases.
	for _, folder in folders do
		for _, d in folder:GetDescendants() do
			if (d:IsA("Model") or d:IsA("Tool") or d:IsA("BasePart")) and string.lower(d.Name) == string.lower(itemId) then
				return d
			end
		end
	end
	for _, folder in folders do
		for _, d in folder:GetDescendants() do
			if d:IsA("Model") or d:IsA("Tool") or (d:IsA("BasePart") and not d:FindFirstAncestorOfClass("Model") and not d:FindFirstAncestorOfClass("Tool")) then
				local cleaned = string.gsub(string.lower(d.Name), "[^%a%d]", " ")
				local name = " " .. cleaned .. " "
				local aliases: { string } = ALIASES[itemId] or {}
				for _, alias in aliases do
					if string.find(name, " " .. alias, 1, true) then
						return d
					end
				end
			end
		end
	end
	return nil
end

local GunFacing = require(ReplicatedStorage.Shared.GunFacing)

-- How much longer than the built-in look each of FREDO's own models is made (the built-in
-- shotgun is short, so his Spas-12 looked tiny in the hand).
WeaponModels.CustomScale = { Thumper = 2.2 } :: { [string]: number }
local function customLength(itemId: string, size: Vector3, scale: number): number
	return math.max(size.X, size.Y, size.Z) * scale * 1.15 * (WeaponModels.CustomScale[itemId] or 1)
end

-- Fits the model onto `root`: GunFacing works out which end is the barrel and which side is
-- up (once per model), then it's scaled to `length` and turned so the barrel points along
-- root's front (-Z) with the top up.
local function attachCustom(root: BasePart, template: Instance, length: number, anchored: boolean, melee: boolean): boolean
	local model, frame, hold = GunFacing.fit(template, length, melee)
	if not (model and frame) then
		return false
	end
	-- In the hand, a Tool model is held where its maker set the grip (our hand holds the
	-- Handle's centre). On the floor it's centred.
	if hold and not anchored then
		frame = hold
	end
	local parts: { BasePart } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	if #parts == 0 then
		model:Destroy()
		return false
	end
	model:PivotTo(root.CFrame * frame:ToObjectSpace(model:GetPivot()))
	for _, p in parts do
		p.Anchored = anchored
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		if not anchored then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = p
			weld.Parent = p
		end
	end
	model.Name = "CustomLook"
	model.Parent = root
	root.Transparency = 1
	return true
end

function WeaponModels.dressHandle(handle: BasePart, itemId: string, rarityColor: Color3)
	local design = designFor(itemId)
	if not design then
		return
	end
	handle.Size = design.Handle
	handle.Color = design.HandleColor
	handle.Material = design.HandleMaterial
	local custom = customFor(itemId)
	if custom and attachCustom(handle, custom, customLength(itemId, design.Handle, 1), false, itemId == "Breaker") then
		return
	end
	addPieces(handle, design, rarityColor, false, 1)
end

-- Dresses a floor loot part: the part becomes the model's main body, the details sit on it,
-- and a soft light in the rarity colour shows how good it is from a distance.
function WeaponModels.dressFloorItem(part: BasePart, itemId: string, rarityColor: Color3, isGun: boolean)
	local design = designFor(itemId)
	if not design then
		return
	end
	local isAmmo = Items.Defs[itemId] ~= nil and Items.Defs[itemId].Kind == "Ammo"
	-- Ammo boxes are drawn big, so they are easy to spot on the floor.
	local scale = if isGun then 1.25 elseif isAmmo then 2 else 1.3
	part.Size = design.Handle * scale
	part.Color = design.HandleColor
	part.Material = design.HandleMaterial
	-- Lay guns on their side, like they were dropped.
	if isGun then
		part.CFrame = part.CFrame * CFrame.Angles(0, 0, math.rad(90))
	end
	local custom = customFor(itemId)
	if not (custom and attachCustom(part, custom, customLength(itemId, design.Handle, scale), true, itemId == "Breaker")) then
		addPieces(part, design, rarityColor, true, scale)
	end

	-- (Floor items used to carry a small light each. With hundreds of items on the island
	-- that made the game choppy, so only the glowing rarity disc is left.)
	part.CastShadow = false
	if isGun then
		-- A faint glowing disc under it, in the rarity colour.
		local disc = Instance.new("Part")
		disc.Name = "RarityGlow"
		disc.Shape = Enum.PartType.Cylinder
		disc.Size = Vector3.new(0.1, 3.2, 3.2)
		disc.CFrame = CFrame.new(part.Position - Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, 0, math.rad(90))
		disc.Color = rarityColor
		disc.Material = M.Neon
		disc.Transparency = 0.55
		disc.Anchored = true
		disc.CanCollide = false
		disc.CanQuery = false
		disc.CanTouch = false
		disc.Parent = part
	end
end

return WeaponModels
