--!strict
-- Floor loot and each player's inventory.
--
-- Floor loot is a small block with a "Pick up" prompt (press E, or tap it on a phone).
-- Weapons and heals become Tools in the player's backpack, shown in Roblox's normal
-- hotbar at the bottom of the screen (keys 1 to 6). Ammo goes into ammo pockets, which
-- are stored as attributes on the player ("Ammo_Light", "Ammo_Medium", "Ammo_Shells").

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Items = require(ReplicatedStorage.Shared.Items)
local WeaponModels = require(script.Parent.WeaponModels)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Combat = require(script.Parent.Combat)

local Loot = {}

export type ItemData = {
	Rarity: number?,
	Mag: number?, -- bullets in the gun's magazine
	Count: number?, -- heals in a stack
	Amount: number?, -- ammo in a pile
	Durability: number?, -- armour left on a helmet or chest plate
}

-- "vault" is the inside of a locked house: always loot, and much better rarity.
local TIER_SPAWN_CHANCE = { vault = 1, high = 0.93, medium = 0.85, low = 0.72 }
local TIER_RARITY_BONUS = { vault = 3, high = 0.8, medium = 0.3, low = 0 }
local PICKUP_DISTANCE = 14

local rng = Random.new()
local toastRemote = Remotes.get("Toast")

local lootFolder = Instance.new("Folder")
lootFolder.Name = "Loot"
lootFolder.Parent = workspace

Loot.Folder = lootFolder

local function toast(player: Player, text: string)
	toastRemote:FireClient(player, text)
end

local function itemColor(def: any, rarity: number): Color3
	if def.Kind == "Gun" then
		return Items.getRarity(rarity).Color
	end
	return def.Color or Color3.new(0.8, 0.8, 0.8)
end

local function itemLabel(itemId: string, data: ItemData): string
	local def = Items.Defs[itemId]
	if def.Kind == "Gun" then
		return `{Items.getRarity(data.Rarity).Name} {def.DisplayName}`
	elseif def.Kind == "Ammo" then
		return `{def.DisplayName} x{data.Amount or def.Amount}`
	elseif def.Kind == "Heal" or def.Kind == "Shield" then
		return `{def.DisplayName} x{data.Count or def.PickupCount}`
	elseif def.Kind == "Armor" then
		local full = Items.ArmorStats[def.Slot][def.Level].Durability
		local left = data.Durability or full
		return if left < full then `{def.DisplayName} ({math.ceil(left)}/{full})` else def.DisplayName
	end
	return def.DisplayName
end

---------------------------------------------------------------------------
-- Tools (items you carry)
---------------------------------------------------------------------------

local function toolName(itemId: string, count: number?): string
	local def = Items.Defs[itemId]
	if def.Kind == "Heal" or def.Kind == "Shield" then
		return `{def.DisplayName} x{count or 1}`
	end
	return def.DisplayName
end

function Loot.makeTool(itemId: string, data: ItemData): Tool
	local def = Items.Defs[itemId]
	local rarity = data.Rarity or 1

	local tool = Instance.new("Tool")
	tool.Name = toolName(itemId, data.Count)
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.ToolTip = if def.Kind == "Gun" then `{Items.getRarity(rarity).Name} {def.DisplayName}` else def.DisplayName
	tool:SetAttribute("ItemId", itemId)
	tool:SetAttribute("Kind", def.Kind)
	tool:SetAttribute("Rarity", rarity)
	if def.Kind == "Gun" then
		tool:SetAttribute("Mag", data.Mag or def.MagSize)
		tool:SetAttribute("Reloading", false)
	elseif def.Kind == "Heal" or def.Kind == "Shield" then
		tool:SetAttribute("Count", data.Count or def.PickupCount)
	end

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = def.Size
	handle.Color = itemColor(def, rarity)
	handle.Material = Enum.Material.SmoothPlastic
	handle.CanCollide = false
	handle.Massless = true
	WeaponModels.dressHandle(handle, itemId, Items.getRarity(rarity).Color)
	handle.Parent = tool
	if itemId == "Breaker" then
		-- Held upright like an axe: the handle goes up out of your fist with the head on top
		-- and the blade facing forward. Your hand holds the taped end.
		-- (The model's head is at its -Z end; see WeaponModels.)
		tool.Grip = CFrame.new(0, 0, 0.8) * CFrame.Angles(-math.pi / 2, 0, 0) * CFrame.Angles(0, math.pi, 0)
		tool:SetAttribute("RestGrip", tool.Grip)
	end
	return tool
end

-- Changes how many heals are in a stack, and removes the tool when it reaches 0.
function Loot.setStackCount(tool: Tool, count: number)
	if count <= 0 then
		tool:Destroy()
		return
	end
	tool:SetAttribute("Count", count)
	tool.Name = toolName(tool:GetAttribute("ItemId") :: string, count)
end

-- Every tool a player carries (in the backpack or in their hand).
function Loot.getTools(player: Player): { Tool }
	local tools = {}
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		for _, child in backpack:GetChildren() do
			if child:IsA("Tool") then
				table.insert(tools, child)
			end
		end
	end
	local character = player.Character
	if character then
		for _, child in character:GetChildren() do
			if child:IsA("Tool") then
				table.insert(tools, child)
			end
		end
	end
	return tools
end

function Loot.slotsUsed(player: Player): number
	local used = 0
	for _, tool in Loot.getTools(player) do
		if tool:GetAttribute("Kind") ~= "Melee" then
			used += 1
		end
	end
	return used
end

function Loot.giveStarter(player: Player)
	local backpack = player:WaitForChild("Backpack", 10)
	if not backpack then
		return
	end
	local breaker = Loot.makeTool("Breaker", {})
	breaker.Parent = backpack
	for _, ammoType in Items.AmmoTypes do
		player:SetAttribute(`Ammo_{ammoType}`, 0)
	end
end

local function addAmmo(player: Player, ammoType: string, amount: number): number
	local key = `Ammo_{ammoType}`
	local current = (player:GetAttribute(key) :: number?) or 0
	local max = Items.AmmoMax[ammoType]
	local added = math.clamp(amount, 0, max - current)
	player:SetAttribute(key, current + added)
	return added
end

---------------------------------------------------------------------------
-- Floor loot
---------------------------------------------------------------------------

local pickUp: (Player, BasePart) -> ()

function Loot.spawnItem(itemId: string, position: Vector3, data: ItemData): BasePart
	local def = Items.Defs[itemId]
	local rarity = data.Rarity or 1

	local part = Instance.new("Part")
	part.Name = itemId
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.Size = def.Size * (if def.Kind == "Gun" then 1.4 else 1.2)
	part.Color = itemColor(def, rarity)
	part.Material = if def.Kind == "Gun" then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.CFrame = CFrame.new(position) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	WeaponModels.dressFloorItem(part, itemId, Items.getRarity(rarity).Color, def.Kind == "Gun")
	part:SetAttribute("ItemId", itemId)
	part:SetAttribute("Rarity", rarity)
	if data.Mag then
		part:SetAttribute("Mag", data.Mag)
	end
	if data.Count then
		part:SetAttribute("Count", data.Count)
	end
	if data.Amount then
		part:SetAttribute("Amount", data.Amount)
	end
	if data.Durability then
		part:SetAttribute("Durability", data.Durability)
	end

	local label = itemLabel(itemId, data)

	local gui = Instance.new("BillboardGui")
	-- Sized in studs (not pixels), so the label stays small and never pokes through
	-- walls from inside a house; only shown when you're fairly close.
	gui.Size = UDim2.fromScale(2.6, 0.42)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 1.3, 0)
	gui.MaxDistance = 30
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.Parent = part
	local text = Instance.new("TextLabel")
	text.Name = "Label"
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBold
	text.TextScaled = true
	text.Text = label
	text.TextColor3 = if def.Kind == "Gun" then Items.getRarity(rarity).Color else Color3.new(1, 1, 1)
	text.TextStrokeTransparency = 0.2
	text.Parent = gui

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Pick up"
	prompt.ObjectText = label
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = part
	prompt.Triggered:Connect(function(player)
		pickUp(player, part)
	end)

	part.Parent = lootFolder
	return part
end

-- Updates a loot block's label after part of it was picked up.
local function refreshLabel(part: BasePart)
	local itemId = part:GetAttribute("ItemId") :: string
	local data: ItemData = {
		Rarity = part:GetAttribute("Rarity") :: number?,
		Count = part:GetAttribute("Count") :: number?,
		Amount = part:GetAttribute("Amount") :: number?,
	}
	local label = itemLabel(itemId, data)
	local prompt = part:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.ObjectText = label
	end
	local gui = part:FindFirstChildOfClass("BillboardGui")
	local text = gui and gui:FindFirstChild("Label")
	if text and text:IsA("TextLabel") then
		text.Text = label
	end
end

-- Finds the ground under a point, so dropped items don't float or sink.
local function groundBelow(position: Vector3): Vector3
	local params = RaycastParams.new()
	local ignore: { Instance } = { lootFolder }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.FilterType = Enum.RaycastFilterType.Exclude
	local result = workspace:Raycast(position + Vector3.new(0, 4, 0), Vector3.new(0, -60, 0), params)
	if result then
		return result.Position + Vector3.new(0, 1, 0)
	end
	return position
end

-- True if a character can actually reach an item: roughly the same floor, and nothing solid
-- (wall, floor, roof) between their head and it. Used by the server, and by the client to hide
-- "Pick up" prompts you can't use (client/LootSight.client.luau).
function Loot.canReach(character: Model, part: BasePart): boolean
	local head = character:FindFirstChild("Head") :: BasePart?
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (head and root) then
		return false
	end
	-- Feet are about 3 below the root; items lie on the floor or on furniture up to ~5 high.
	local dy = part.Position.Y - (root.Position.Y - 3)
	if dy < -2.5 or dy > 7 then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, lootFolder }
	local from = head.Position
	local to = part.Position + Vector3.new(0, 0.4, 0)
	local hit = workspace:Raycast(from, to - from, params)
	if not hit then
		return true
	end
	-- Furniture the item sits on/in, or something very close to it, is fine.
	return (hit.Position - to).Magnitude < 2.2 or not hit.Instance.CanCollide
end

function Loot.dropItem(itemId: string, position: Vector3, data: ItemData): BasePart
	return Loot.spawnItem(itemId, groundBelow(position), data)
end

-- Spawns one random item (or nothing) at each loot spot.
function Loot.spawnFromSpots(spots: { { Position: Vector3, Tier: string } })
	local count = 0
	for _, spot in spots do
		local chance = TIER_SPAWN_CHANCE[spot.Tier] or 0.7
		if rng:NextNumber() <= chance then
			local category = Items.pickWeighted(Items.LootCategories, rng).Kind
			local bonus = TIER_RARITY_BONUS[spot.Tier] or 0
			if category == "Weapon" then
				local weaponId = Items.pickWeighted(Items.WeaponWeights, rng).Id
				local def = Items.Defs[weaponId]
				local gun = Loot.spawnItem(weaponId, spot.Position, { Rarity = Items.rollRarity(rng, bonus), Mag = def.MagSize })
				-- Fresh guns hand over spare ammo when first picked up (see pickUp).
				gun:SetAttribute("SpareAmmo", def.MagSize * Items.SpareMagsWithGun)
				-- And a weapon always comes with a pile of matching ammo next to it.
				local ammoId = Items.AmmoPickupFor[def.AmmoType]
				Loot.spawnItem(ammoId, spot.Position + Vector3.new(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2)), { Amount = Items.Defs[ammoId].Amount })
				count += 2
			elseif category == "Ammo" then
				local ammoType = Items.AmmoTypes[rng:NextInteger(1, #Items.AmmoTypes)]
				local ammoId = Items.AmmoPickupFor[ammoType]
				Loot.spawnItem(ammoId, spot.Position, { Amount = Items.Defs[ammoId].Amount })
				count += 1
			elseif category == "Armor" then
				local slot = if rng:NextNumber() < 0.5 then "Helmet" else "Chest"
				local weights = Items.ArmorLevelWeights[spot.Tier] or Items.ArmorLevelWeights.medium
				local roll = rng:NextNumber() * (weights[1] + weights[2] + weights[3])
				local level = if roll < weights[1] then 1 elseif roll < weights[1] + weights[2] then 2 else 3
				Loot.spawnItem(Items.armorId(slot, level), spot.Position, {})
				count += 1
			elseif category == "Bandage" or category == "ShieldCell" then
				Loot.spawnItem(category, spot.Position, { Count = Items.Defs[category].PickupCount })
				count += 1
			end
		end
		if rng:NextNumber() < (Items.LockpickChance[spot.Tier] or 0) then
			Loot.spawnItem("Lockpick", spot.Position + Vector3.new(rng:NextNumber(-1.5, 1.5), 0, rng:NextNumber(-1.5, 1.5)), {})
			count += 1
		end
	end
	-- Only 2 or 3 Legendary guns in the whole match, at random good spots (never the same
	-- place twice in one game, and spread out so one house doesn't hold them all).
	local good = {}
	for _, spot in spots do
		if spot.Tier == "high" or spot.Tier == "vault" or spot.Tier == "medium" then
			table.insert(good, spot)
		end
	end
	local wanted = rng:NextInteger(Items.LegendaryPerGame.Min, Items.LegendaryPerGame.Max)
	local placed: { Vector3 } = {}
	for _ = 1, 200 do
		if #placed >= wanted or #good == 0 then
			break
		end
		local spot = good[rng:NextInteger(1, #good)]
		local far = true
		for _, p in placed do
			if (p - spot.Position).Magnitude < 400 then
				far = false
			end
		end
		if far then
			table.insert(placed, spot.Position)
			local weaponId = Items.pickWeighted(Items.WeaponWeights, rng).Id
			local def = Items.Defs[weaponId]
			local gun = Loot.spawnItem(weaponId, spot.Position + Vector3.new(0.8, 0, 0.8), { Rarity = Items.Legendary, Mag = def.MagSize })
			gun:SetAttribute("SpareAmmo", def.MagSize * Items.SpareMagsWithGun)
			-- A soft gold glow so it stands out once you're in the room.
			local glow = Instance.new("PointLight")
			glow.Color = Items.getRarity(Items.Legendary).Color
			glow.Range = 7
			glow.Brightness = 1.2
			glow.Shadows = false
			glow.Parent = gun
			count += 1
		end
	end
	print(`[RUSH] Spawned {count} loot items ({#placed} Legendary).`)
end

function Loot.clearAll()
	lootFolder:ClearAllChildren()
end

-- Drops everything a player carries (when they are eliminated or leave).
function Loot.dropAll(player: Player, position: Vector3)
	local function scatter(): Vector3
		local angle = rng:NextNumber(0, math.pi * 2)
		local dist = rng:NextNumber(1.5, 5)
		return position + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
	end

	for _, tool in Loot.getTools(player) do
		local itemId = tool:GetAttribute("ItemId") :: string?
		local kind = tool:GetAttribute("Kind")
		if itemId and kind ~= "Melee" then
			Loot.dropItem(itemId, scatter(), {
				Rarity = tool:GetAttribute("Rarity") :: number?,
				Mag = tool:GetAttribute("Mag") :: number?,
				Count = tool:GetAttribute("Count") :: number?,
			})
		end
		tool:Destroy()
	end
	-- Armour you were wearing drops with what's left of it.
	for _, slot in { "Helmet", "Chest" } do
		local level = (player:GetAttribute(slot .. "Level") :: number?) or 0
		local hp = (player:GetAttribute(slot .. "HP") :: number?) or 0
		if level > 0 and hp > 0 then
			Loot.dropItem(Items.armorId(slot, level), scatter(), { Durability = hp })
		end
		Combat.setArmor(player, slot, 0)
	end
	for _, ammoType in Items.AmmoTypes do
		local key = `Ammo_{ammoType}`
		local amount = (player:GetAttribute(key) :: number?) or 0
		if amount > 0 then
			Loot.dropItem(Items.AmmoPickupFor[ammoType], scatter(), { Amount = amount })
		end
		player:SetAttribute(key, 0)
	end
	-- Found lockpicks drop too (bought ones stay saved on your account).
	for _ = 1, (player:GetAttribute("Lockpicks") :: number?) or 0 do
		Loot.dropItem("Lockpick", scatter(), {})
	end
	player:SetAttribute("Lockpicks", 0)
end

---------------------------------------------------------------------------
-- Picking things up
---------------------------------------------------------------------------

function pickUp(player: Player, part: BasePart)
	if part.Parent ~= lootFolder then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (character and humanoid and root) or humanoid.Health <= 0 then
		return
	end
	if player:GetAttribute("Alive") ~= true then
		return
	end
	if (root.Position - part.Position).Magnitude > PICKUP_DISTANCE then
		return
	end
	-- No picking things up through floors, roofs or walls (FREDO could loot a house from its roof).
	if not Loot.canReach(character, part) then
		return
	end

	local itemId = part:GetAttribute("ItemId") :: string
	local def = Items.Defs[itemId]
	if not def then
		return
	end

	if def.Kind == "Ammo" then
		local amount = (part:GetAttribute("Amount") :: number?) or def.Amount
		local added = addAmmo(player, def.AmmoType, amount)
		if added <= 0 then
			toast(player, `Your {def.AmmoType} ammo is full`)
		elseif added >= amount then
			part:Destroy()
		else
			part:SetAttribute("Amount", amount - added)
			refreshLabel(part)
		end
		return
	end

	-- Armour is worn straight away (no slot). Whatever you wore in that slot is dropped.
	if def.Kind == "Armor" then
		local slot = def.Slot
		local full = Items.ArmorStats[slot][def.Level].Durability
		local newHp = (part:GetAttribute("Durability") :: number?) or full
		local oldLevel = (player:GetAttribute(slot .. "Level") :: number?) or 0
		local oldHp = (player:GetAttribute(slot .. "HP") :: number?) or 0
		part:Destroy()
		if oldLevel > 0 and oldHp > 0 then
			Loot.dropItem(Items.armorId(slot, oldLevel), root.Position + root.CFrame.LookVector * 2, { Durability = oldHp })
		end
		Combat.setArmor(player, slot, def.Level, newHp)
		toast(player, `Equipped {def.DisplayName}`)
		return
	end

	if def.Kind == "Lockpick" then
		local have = (player:GetAttribute("Lockpicks") :: number?) or 0
		if have >= Items.MaxFoundLockpicks then
			toast(player, "You can't carry more lockpicks")
			return
		end
		player:SetAttribute("Lockpicks", have + 1)
		part:Destroy()
		toast(player, `Found a lockpick! Use it on a locked door ({have + 1})`)
		return
	end

	if def.Kind == "Heal" or def.Kind == "Shield" then
		local count = (part:GetAttribute("Count") :: number?) or def.PickupCount
		-- Add to a stack you already have first.
		for _, tool in Loot.getTools(player) do
			if tool:GetAttribute("ItemId") == itemId then
				local current = (tool:GetAttribute("Count") :: number?) or 0
				local added = math.clamp(count, 0, def.MaxStack - current)
				if added <= 0 then
					toast(player, `You can't carry more {def.DisplayName}s`)
					return
				end
				Loot.setStackCount(tool, current + added)
				if added >= count then
					part:Destroy()
				else
					part:SetAttribute("Count", count - added)
					refreshLabel(part)
				end
				return
			end
		end
	end

	-- Needs a free slot (weapons, or a heal you don't have yet).
	local equipped = character:FindFirstChildOfClass("Tool")
	if Loot.slotsUsed(player) >= Items.MaxSlots then
		if equipped and equipped:GetAttribute("Kind") ~= "Melee" then
			-- Swap: drop what you are holding and take the new item.
			local oldId = equipped:GetAttribute("ItemId") :: string
			Loot.dropItem(oldId, part.Position, {
				Rarity = equipped:GetAttribute("Rarity") :: number?,
				Mag = equipped:GetAttribute("Mag") :: number?,
				Count = equipped:GetAttribute("Count") :: number?,
			})
			equipped:Destroy()
		else
			toast(player, "Inventory full. Hold the item you want to swap, then pick up.")
			return
		end
	end

	local tool = Loot.makeTool(itemId, {
		Rarity = part:GetAttribute("Rarity") :: number?,
		Mag = part:GetAttribute("Mag") :: number?,
		Count = part:GetAttribute("Count") :: number?,
	})
	local spare = (part:GetAttribute("SpareAmmo") :: number?) or 0
	if def.Kind == "Gun" and spare > 0 then
		local added = addAmmo(player, def.AmmoType, spare)
		if added > 0 then
			toast(player, `+{added} {def.AmmoType} ammo`)
		end
	end
	part:Destroy()
	local backpack = player:FindFirstChildOfClass("Backpack")
	tool.Parent = backpack
	-- If your hands were empty (or you just swapped), hold the new item.
	if character:FindFirstChildOfClass("Tool") == nil then
		humanoid:EquipTool(tool)
	end
end

return Loot
