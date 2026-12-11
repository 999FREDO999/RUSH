--!strict
-- Gun lockers: steel lockers you hold E on for 3 seconds to open. Each one opens once per
-- match and gives one gun (plus ammo). You're out in the open while you open it.
--
--   Hidden lockers: 8 to 10 each match, tucked inside buildings (against a ground-floor
--                   wall, away from the door) in new random spots every game, at most one
--                   per place so they're spread out. Rare or Epic gun.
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
local CarTrunks = require(script.Parent.CarTrunks)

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

-- Looks for a hidden spot inside a building in this place: against the back wall of the
-- ground floor (away from the front door), with room in front to stand and open it.
-- Returns a CFrame (front facing into the room), or nil if none was found.
local function findSpot(place: any, overlap: OverlapParams): CFrame?
	local candidates = {}
	for _, room in Kit.interiors do
		local p = room.CFrame.Position
		local dx, dz = p.X - place.Position.X, p.Z - place.Position.Z
		-- Rooms big enough for a locker, inside this place (The Armory has its own).
		if dx * dx + dz * dz < (place.Radius * 1.1) ^ 2 and room.Size.X >= 10 and room.Size.Z >= 9 and room.Size.X < 44 then
			table.insert(candidates, room)
		end
	end
	for i = #candidates, 2, -1 do
		local j = rng:NextInteger(1, i)
		candidates[i], candidates[j] = candidates[j], candidates[i]
	end
	for _, room in candidates do
		local floor = room.CFrame * CFrame.new(0, -room.Size.Y / 2 + 1, 0)
		-- Try the back wall, then the side walls, at a few spots along each.
		local walls = {
			{ Along = room.Size.X, Out = room.Size.Z / 2, Yaw = 0 },
			{ Along = room.Size.Z, Out = room.Size.X / 2, Yaw = 90 },
			{ Along = room.Size.Z, Out = room.Size.X / 2, Yaw = -90 },
		}
		for _, wall in walls do
			for _ = 1, 4 do
				local along = rng:NextNumber(-wall.Along / 2 + 3, wall.Along / 2 - 3)
				-- Facing into the room; its back 2.1 studs in from the wall line.
				local cf = floor * CFrame.Angles(0, math.rad(wall.Yaw), 0) * CFrame.new(along, 0, wall.Out - 2.1)
				-- Room for the locker and for you standing in front of it.
				local hits = workspace:GetPartBoundsInBox(cf * CFrame.new(0, 3.8, -1.2), Vector3.new(4.4, 6.4, 4.6), overlap)
				if #hits == 0 then
					return cf
				end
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

	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { workspace.Terrain, Loot.Folder }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	overlap.FilterDescendantsInstances = ignore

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
		local cf = findSpot(place, overlap)
		if cf then
			Kit.gunLocker(folder, cf, "Hidden")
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
	-- Car boots with loot are rolled at the same time (CarTrunks.luau).
	CarTrunks.reset()
end

function GunLockers.init()
	if started then
		return
	end
	started = true
	ProximityPromptService.PromptTriggered:Connect(onTriggered)
	ProximityPromptService.PromptTriggered:Connect(CarTrunks.onTriggered)
end

return GunLockers
