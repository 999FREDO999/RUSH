--!strict
-- Shows the armour a player wears in a match on their character (FREDO): the helmet on
-- the head and the chest plate on the torso, in the camo picked in the Locker
-- (attributes EquippedHelmet / EquippedChest). The armour itself is found in the match
-- (HelmetLevel / ChestLevel, see Combat.luau); the level changes the shape a little.
--
-- The look is built here (slim pieces), painted in the Locker camo's main colour.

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

-- FREDO (2026-12-12): armour must be MINIMAL: thin and light on the body, barely there,
-- so the outfit still shows. What matters is the protection, not the look. So the match
-- builds its own slim pieces here (in the Locker camo colour), sized from the body itself
-- (shoulder width), which also works on custom rigs whose part sizes are odd.

-- Body measurements from the joints: shoulder width, torso height/depth, head size.
local function measure(character: Model): (number, number, number, number)
	local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")) :: BasePart?
	local head = character:FindFirstChild("Head") :: BasePart?
	local left = (character:FindFirstChild("LeftUpperArm") or character:FindFirstChild("Left Arm")) :: BasePart?
	local right = (character:FindFirstChild("RightUpperArm") or character:FindFirstChild("Right Arm")) :: BasePart?
	local width = 2
	if left and right then
		width = (right.Position - left.Position).Magnitude * 0.62
	elseif torso then
		width = torso.Size.X
	end
	if torso then
		width = math.min(width, torso.Size.X)
	end
	width = math.clamp(width, 1, 4)
	local headSize = width * 0.58
	if head then
		headSize = math.min(headSize, head.Size.X, head.Size.Z)
	end
	return width, width * 0.78, width * 0.5, math.max(headSize, 0.6)
end

local function camoColor(slot: string, camoId: string?): (Color3, Enum.Material)
	local ok, camo = pcall(function()
		return Cosmetics.find(slot, camoId)
	end)
	if ok and type(camo) == "table" and typeof(camo.Primary) == "Color3" then
		return camo.Primary, if typeof(camo.Material) == "EnumItem" then (camo.Material :: any) else Enum.Material.SmoothPlastic
	end
	return OLIVE, Enum.Material.SmoothPlastic
end

-- Hair and hats would poke through the helmet: hidden while it's on.
local function hideHeadwear(character: Model, hide: boolean)
	for _, acc in character:GetChildren() do
		if acc:IsA("Accessory") then
			local t = acc.AccessoryType
			if t == Enum.AccessoryType.Hat or t == Enum.AccessoryType.Hair then
				for _, d in acc:GetDescendants() do
					if d:IsA("BasePart") then
						if hide then
							if d:GetAttribute("RushShown") == nil then
								d:SetAttribute("RushShown", d.Transparency)
							end
							d.Transparency = 1
						elseif d:GetAttribute("RushShown") ~= nil then
							d.Transparency = d:GetAttribute("RushShown") :: number
							d:SetAttribute("RushShown", nil)
						end
					end
				end
			end
		end
	end
end

local function slimHelmet(character: Model, level: number, camoId: string?): Model?
	local head = character:FindFirstChild("Head") :: BasePart?
	if not head then
		return nil
	end
	local _, _, _, s = measure(character)
	local color, material = camoColor("Helmet", camoId)
	local m = Instance.new("Model")
	m.Name = "RushHelmet"
	local top = head.Size.Y / 2
	-- A thin cap hugging the top of the head, a hair wider than it; rim just above the brow.
	weldPart(m, head, Vector3.new(s * 1.06, s * 0.5, s * 1.08), CFrame.new(0, top - s * 0.22, 0.01), color, material, Enum.PartType.Ball)
	weldPart(m, head, Vector3.new(s * 1.07, 0.06, s * 1.09), CFrame.new(0, top - s * 0.42, 0.01), color:Lerp(Color3.new(0, 0, 0), 0.3), material)
	-- Level shown as a small strip on the front.
	weldPart(m, head, Vector3.new(s * 0.32, 0.06, 0.03), CFrame.new(0, top - s * 0.3, -s * 0.54), Items.Defs[Items.armorId("Helmet", level)].Color :: Color3, Enum.Material.SmoothPlastic)
	hideHeadwear(character, true)
	m.Parent = character
	return m
end

local function slimPlate(character: Model, level: number, camoId: string?): Model?
	local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")) :: BasePart?
	if not torso then
		return nil
	end
	local width, height, depth = measure(character)
	local color, material = camoColor("Chest", camoId)
	local m = Instance.new("Model")
	m.Name = "RushChestPlate"
	local thick = 0.08 + level * 0.02 -- thin; a touch thicker per level
	-- Centre the plates on the chest from the shoulders (works when the torso part is offset).
	local left = (character:FindFirstChild("LeftUpperArm") or character:FindFirstChild("Left Arm")) :: BasePart?
	local right = (character:FindFirstChild("RightUpperArm") or character:FindFirstChild("Right Arm")) :: BasePart?
	local centre = torso.CFrame
	if left and right then
		local mid = torso.CFrame:PointToObjectSpace((left.Position + right.Position) / 2)
		centre = torso.CFrame * CFrame.new(0, mid.Y - height * 0.22, 0)
	end
	local rel = torso.CFrame:ToObjectSpace(centre)
	local z = math.min(depth, torso.Size.Z) / 2
	local plate = Vector3.new(width * 0.62, height * 0.5, thick)
	weldPart(m, torso, plate, rel * CFrame.new(0, 0, -z - thick / 2), color, material)
	weldPart(m, torso, plate, rel * CFrame.new(0, 0, z + thick / 2), color, material)
	-- Thin straps over the shoulders.
	for _, side in { -1, 1 } do
		weldPart(m, torso, Vector3.new(width * 0.1, 0.05, z * 2 + thick * 2), rel * CFrame.new(side * width * 0.22, height * 0.27, 0), color:Lerp(Color3.new(0, 0, 0), 0.3), material)
	end
	weldPart(m, torso, Vector3.new(width * 0.2, 0.05, 0.03), rel * CFrame.new(0, height * 0.18, -z - thick - 0.015), Items.Defs[Items.armorId("Chest", level)].Color :: Color3, Enum.Material.SmoothPlastic)
	m.Parent = character
	return m
end

-- FREDO: players can hide their own armour (SETTINGS > Show my armour, also in the lobby
-- Locker). It's the "ShowArmor" field ("On"/"Off") of the saved settings JSON
-- (DataStore RushSettings_v1, player attribute "RushSettings"). Hidden armour still protects.
local HttpService = game:GetService("HttpService")
local function armourShown(player: Player): boolean
	local raw = player:GetAttribute("RushSettings")
	if type(raw) ~= "string" or raw == "" then
		return true
	end
	local ok, data = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	return not (ok and type(data) == "table" and data.ShowArmor == "Off")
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
	if slot == "Helmet" then
		hideHeadwear(character, false)
	end
	local level = (player:GetAttribute(slot .. "Level") :: number?) or 0
	if level <= 0 or not armourShown(player) then
		return nil
	end
	local camo = player:GetAttribute("Equipped" .. slot) :: string?
	return if slot == "Helmet" then slimHelmet(character, level, camo) else slimPlate(character, level, camo)
end

-- Keeps the character's armour looks in step with what they wear, until the character goes.
function ArmorLooks.watch(player: Player, character: Model)
	local worn: { [string]: Model? } = {}
	local shown: { [string]: number } = {}
	local visible = armourShown(player)
	local function refresh(slot: string)
		local level = (player:GetAttribute(slot .. "Level") :: number?) or 0
		local wantLook = level > 0 and visible
		if shown[slot] == level and (not wantLook or (worn[slot] and (worn[slot] :: Model).Parent)) and (wantLook or worn[slot] == nil) then
			return
		end
		shown[slot] = level
		worn[slot] = build(player, character, slot, worn[slot])
	end
	local connections = {}
	table.insert(connections, player:GetAttributeChangedSignal("RushSettings"):Connect(function()
		local now = armourShown(player)
		if now ~= visible then
			visible = now
			for _, slot in { "Helmet", "Chest" } do
				shown[slot] = -1
				refresh(slot)
			end
		end
	end))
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
