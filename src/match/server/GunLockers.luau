--!strict
-- Gun lockers: steel lockers you hold E on for 3 seconds to open. Each one opens once per
-- match and gives one gun (plus ammo). You're out in the open while you open it.
--
--   Field lockers:  8 to 10 each match, in new random spots around the map every game
--                   (one per place at most, so they're spread out). Rare or Epic gun.
--   Armory lockers: 4 inside The Armory (Map/Places.luau, buildArmory). Always Epic.
--
-- The locker model is Kit.gunLocker in Map/Kit.luau. Guns come out as normal floor loot
-- (Loot.dropItem), so a player's saved Gunsmith build applies when they pick it up.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Items = require(ReplicatedStorage.Shared.Items)
local MapLayout = require(ReplicatedStorage.Shared.MapLayout)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Loot = require(script.Parent.Loot)
local Kit = require(script.Parent.Map.Kit)
local IslandTerrain = require(script.Parent.Map.IslandTerrain)

local GunLockers = {}

GunLockers.FieldMin = 8
GunLockers.FieldMax = 10
-- Chance a field locker's gun is Epic (otherwise Rare). Armory lockers are always Epic.
GunLockers.FieldEpicChance = 0.35

local RARE, EPIC = 3, 4
local SWING = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
-- Places that get no field locker.
local SKIP_KINDS = { Lake = true, Armory = true }

local rng = Random.new()
local started = false
local fieldFolder: Folder? = nil

local function toast(player: Player, text: string)
	Remotes.get("Toast"):FireClient(player, text)
end

local function findLocker(prompt: ProximityPrompt): (Model?, BasePart?)
	local door = prompt.Parent
	local locker = door and door.Parent
	if door and door:IsA("BasePart") and locker and locker:IsA("Model") and locker:GetAttribute("GunLocker") then
		return locker, door
	end
	return nil, nil
end

-- Moves the door (and the handle and vents parented to it) to the open or closed spot.
local function setDoor(door: BasePart, open: boolean, animate: boolean)
	local target = door:GetAttribute(if open then "OpenCFrame" else "ClosedCFrame") :: CFrame?
	if not target then
		return
	end
	for _, piece in door:GetChildren() do
		if piece:IsA("BasePart") then
			local offset = (piece:GetAttribute("DoorOffset") :: CFrame?) or door.CFrame:ToObjectSpace(piece.CFrame)
			piece:SetAttribute("DoorOffset", offset)
			if animate then
				TweenService:Create(piece, SWING, { CFrame = target * offset }):Play()
			else
				piece.CFrame = target * offset
			end
		end
	end
	if animate then
		TweenService:Create(door, SWING, { CFrame = target }):Play()
	else
		door.CFrame = target
	end
	door.CanCollide = not open
end

local function setLight(locker: Model, on: boolean)
	local light = locker:FindFirstChild("LockerLight")
	if light and light:IsA("BasePart") then
		light.Color = if on then Color3.fromRGB(255, 170, 60) else Color3.fromRGB(45, 45, 45)
	end
end

local function openLocker(player: Player, locker: Model, door: BasePart, prompt: ProximityPrompt)
	locker:SetAttribute("Opened", true)
	prompt.Enabled = false
	setDoor(door, true, true)
	setLight(locker, false)

	local kind = locker:GetAttribute("GunLocker")
	local rarity = if kind == "Armory" or rng:NextNumber() < GunLockers.FieldEpicChance then EPIC else RARE
	local weaponId = Items.pickWeighted(Items.WeaponWeights, rng).Id
	local def = Items.Defs[weaponId]
	local closed = door:GetAttribute("ClosedCFrame") :: CFrame
	-- In front of the locker (its front faces the door's -Z).
	local front = closed * CFrame.new(0.6, -1.5, -2.6)
	local gun = Loot.dropItem(weaponId, front.Position, { Rarity = rarity, Mag = def.MagSize })
	gun:SetAttribute("SpareAmmo", def.MagSize * Items.SpareMagsWithGun)
	local ammoId = Items.AmmoPickupFor[def.AmmoType]
	Loot.dropItem(ammoId, (front * CFrame.new(-1.8, 0, 0)).Position, { Amount = Items.Defs[ammoId].Amount })
	toast(player, `Opened the locker: {Items.getRarity(rarity).Name} {def.DisplayName}!`)
end

local function onTriggered(prompt: ProximityPrompt, player: Player)
	if prompt.Name ~= "LockerPrompt" then
		return
	end
	local locker, door = findLocker(prompt)
	if not (locker and door) or locker:GetAttribute("Opened") then
		return
	end
	if player:GetAttribute("Alive") ~= true then
		toast(player, "Lockers open during a match.")
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or (root.Position - door.Position).Magnitude > 14 then
		return
	end
	openLocker(player, locker, door, prompt)
end

-- Closes and re-arms every locker under a folder.
local function rearmAll(root: Instance)
	for _, d in root:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("GunLocker") then
			d:SetAttribute("Opened", false)
			setLight(d, true)
			local door = d:FindFirstChild("LockerDoor")
			if door and door:IsA("BasePart") then
				setDoor(door, false, false)
				local prompt = door:FindFirstChild("LockerPrompt")
				if prompt and prompt:IsA("ProximityPrompt") then
					prompt.Enabled = true
				end
			end
		end
	end
end

-- Looks for a free, flat, outdoor spot at ground level inside a place. Returns a CFrame
-- facing roughly toward the place's middle, or nil if none was found.
local function findSpot(place: any, params: RaycastParams): CFrame?
	for _ = 1, 40 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = place.Radius * rng:NextNumber(0.15, 0.75)
		local x = place.Position.X + math.cos(a) * r
		local z = place.Position.Z + math.sin(a) * r
		local ground = (IslandTerrain.height(x, z))
		local hit = workspace:Raycast(Vector3.new(x, ground + 120, z), Vector3.new(0, -200, 0), params)
		if hit and hit.Normal.Y > 0.9 and math.abs(hit.Position.Y - ground) < 3 and hit.Material ~= Enum.Material.Water then
			local yaw = math.atan2(x - place.Position.X, z - place.Position.Z) -- front (-Z) toward the middle
			local cf = CFrame.new(hit.Position) * CFrame.Angles(0, yaw, 0)
			-- Nothing in the way where the locker and the player opening it stand.
			local clear = workspace:GetPartBoundsInBox(cf * CFrame.new(0, 4.5, -1.5), Vector3.new(7, 7, 7), (function()
				local o = OverlapParams.new()
				o.FilterType = Enum.RaycastFilterType.Exclude
				o.FilterDescendantsInstances = { workspace.Terrain, Loot.Folder }
				return o
			end)())
			-- And open sky above, so it's never under a roof or a tree.
			local roof = workspace:Raycast(hit.Position + Vector3.new(0, 1, 0), Vector3.new(0, 60, 0), params)
			if #clear == 0 and not roof then
				return cf
			end
		end
	end
	return nil
end

-- Puts new field lockers in random places (different every game).
local function placeField()
	if fieldFolder then
		fieldFolder:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "GunLockers"
	fieldFolder = folder

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { Loot.Folder }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	params.FilterDescendantsInstances = ignore

	local places = {}
	for _, place in MapLayout.Places do
		if not SKIP_KINDS[place.Kind] then
			table.insert(places, place)
		end
	end
	for i = #places, 2, -1 do
		local j = rng:NextInteger(1, i)
		places[i], places[j] = places[j], places[i]
	end

	local want = rng:NextInteger(GunLockers.FieldMin, GunLockers.FieldMax)
	local placed = {}
	for _, place in places do
		if #placed >= want then
			break
		end
		local cf = findSpot(place, params)
		if cf then
			Kit.gunLocker(folder, cf, "Field")
			table.insert(placed, place.Name)
		end
	end
	folder.Parent = workspace
	print(`[RUSH] Gun lockers this game: {table.concat(placed, ", ")}.`)
end

-- Call at the start of each round: re-arms The Armory and puts field lockers in new spots.
function GunLockers.reset()
	local map = workspace:FindFirstChild("RushMap")
	if map then
		rearmAll(map)
	end
	placeField()
end

function GunLockers.init()
	if started then
		return
	end
	started = true
	ProximityPromptService.PromptTriggered:Connect(onTriggered)
end

return GunLockers
