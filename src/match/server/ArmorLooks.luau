--!strict
-- Shows the armour a player wears in a match on their character (FREDO): the helmet on
-- the head and the chest plate on the torso, in the camo picked in the Locker
-- (attributes EquippedHelmet / EquippedChest). The armour itself is found in the match
-- (HelmetLevel / ChestLevel, see Combat.luau); the level changes the shape a little.
--
-- The lobby's shared Cosmetics.wearHelmet / wearChestPlate(character, camoId, tier) build
-- the real look. Until those exist, a simple built-in helmet and plate are used.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics) :: any
local Items = require(ReplicatedStorage.Shared.Items)

local ArmorLooks = {}

local OLIVE = Color3.fromRGB(86, 92, 70)

local function weldPart(model: Model, to: BasePart, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?)
	local p = Instance.new("Part")
	p.Size = size
	p.Color = color
	p.Material = material
	if shape then
		p.Shape = shape
	end
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CFrame = to.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = to
	weld.Part1 = p
	weld.Parent = p
	p.Parent = model
end

local function fallbackHelmet(character: Model, level: number): Model?
	local head = character:FindFirstChild("Head") :: BasePart?
	if not head then
		return nil
	end
	local m = Instance.new("Model")
	m.Name = "RushHelmet"
	local s = head.Size
	weldPart(m, head, Vector3.new(s.X * 1.12, s.Y * 0.75, s.Z * 1.15), CFrame.new(0, s.Y * 0.28, 0.02), OLIVE, Enum.Material.Fabric, Enum.PartType.Ball)
	weldPart(m, head, Vector3.new(s.X * 1.2, 0.08, s.Z * 1.22), CFrame.new(0, s.Y * 0.1, 0.02), OLIVE:Lerp(Color3.new(0, 0, 0), 0.25), Enum.Material.Fabric)
	weldPart(m, head, Vector3.new(s.X * 0.6, 0.12, 0.05), CFrame.new(0, s.Y * 0.2, -s.Z * 0.58), Items.Defs[Items.armorId("Helmet", level)].Color :: Color3, Enum.Material.SmoothPlastic)
	m.Parent = character
	return m
end

local function fallbackPlate(character: Model, level: number): Model?
	local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")) :: BasePart?
	if not torso then
		return nil
	end
	local m = Instance.new("Model")
	m.Name = "RushChestPlate"
	local s = torso.Size
	local thick = 0.25 + level * 0.06
	weldPart(m, torso, Vector3.new(s.X * 0.92, s.Y * 0.8, thick), CFrame.new(0, s.Y * 0.05, -s.Z / 2 - thick / 2), OLIVE, Enum.Material.Fabric)
	weldPart(m, torso, Vector3.new(s.X * 0.92, s.Y * 0.8, thick), CFrame.new(0, s.Y * 0.05, s.Z / 2 + thick / 2), OLIVE, Enum.Material.Fabric)
	weldPart(m, torso, Vector3.new(s.X * 0.7, 0.14, 0.05), CFrame.new(0, s.Y * 0.25, -s.Z / 2 - thick - 0.03), Items.Defs[Items.armorId("Chest", level)].Color :: Color3, Enum.Material.SmoothPlastic)
	m.Parent = character
	return m
end

local function build(player: Player, character: Model, slot: string, current: Model?): Model?
	-- Take the old piece off with the lobby's remover when there is one (it also brings
	-- back outfit gear the armour was hiding).
	local remover = if slot == "Helmet" then Cosmetics.removeHelmet else Cosmetics.removeChestPlate
	if type(remover) == "function" then
		pcall(remover, character)
	end
	if current and current.Parent then
		current:Destroy()
	end
	local level = (player:GetAttribute(slot .. "Level") :: number?) or 0
	if level <= 0 then
		return nil
	end
	local camo = player:GetAttribute("Equipped" .. slot) :: string?
	local builder = if slot == "Helmet" then Cosmetics.wearHelmet else Cosmetics.wearChestPlate
	if type(builder) == "function" then
		local ok, model = pcall(builder, character, camo, level)
		if ok and typeof(model) == "Instance" then
			return model :: Model
		end
	end
	return if slot == "Helmet" then fallbackHelmet(character, level) else fallbackPlate(character, level)
end

-- Keeps the character's armour looks in step with what they wear, until the character goes.
function ArmorLooks.watch(player: Player, character: Model)
	local worn: { [string]: Model? } = {}
	local shown: { [string]: number } = {}
	local function refresh(slot: string)
		local level = (player:GetAttribute(slot .. "Level") :: number?) or 0
		if shown[slot] == level and (level == 0 or (worn[slot] and (worn[slot] :: Model).Parent)) then
			return
		end
		shown[slot] = level
		worn[slot] = build(player, character, slot, worn[slot])
	end
	local connections = {}
	for _, slot in { "Helmet", "Chest" } do
		refresh(slot)
		table.insert(connections, player:GetAttributeChangedSignal(slot .. "Level"):Connect(function()
			refresh(slot)
		end))
	end
	character.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			for _, c in connections do
				c:Disconnect()
			end
		end
	end)
end

return ArmorLooks
