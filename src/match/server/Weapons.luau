--!strict
-- Shooting, melee, reloading and using heals.
--
-- The player's device only says "I fired toward this point". The server checks the
-- weapon, the ammo and the fire rate, does the bullet raycast itself, and deals damage.
-- (Design doc, "Cheat safety".)

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Items = require(ReplicatedStorage.Shared.Items)
local Gunsmith = require(ReplicatedStorage.Shared.Gunsmith)
local MatchConfig = require(ReplicatedStorage.Shared.MatchConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Combat = require(script.Parent.Combat)
local Loot = require(script.Parent.Loot)
local Breakables = require(script.Parent.Breakables)
local Doors = require(script.Parent.Doors)
local Lean = require(script.Parent.Lean)
local KillCam = require(script.Parent.KillCam)

local Weapons = {}

local fireRemote = Remotes.get("Fire")
local reloadRemote = Remotes.get("Reload")
local tracerRemote = Remotes.get("Tracer")
local hitRemote = Remotes.get("HitMarker")
local toastRemote = Remotes.get("Toast")

local rng = Random.new()
local lastFire: { [Player]: number } = {}
local usingItem: { [Player]: boolean } = {}

-- Small allowance for network timing, so honest players never get shots dropped.
local FIRE_RATE_TOLERANCE = 0.8

local function isValidVector(v: any): boolean
	if typeof(v) ~= "Vector3" then
		return false
	end
	local vec = v :: Vector3
	-- NaN is the only value that is not equal to itself.
	return vec.X == vec.X and vec.Y == vec.Y and vec.Z == vec.Z and vec.Magnitude < 1e6
end

-- Returns a direction randomly tilted up to `degrees` away from dir.
local function applySpread(dir: Vector3, degrees: number): Vector3
	if degrees <= 0 then
		return dir
	end
	local frame = CFrame.lookAt(Vector3.zero, dir)
	local tilt = math.rad(degrees) * math.sqrt(rng:NextNumber())
	local roll = rng:NextNumber() * math.pi * 2
	return (frame * CFrame.Angles(0, 0, roll) * CFrame.Angles(tilt, 0, 0)).LookVector
end

local function rayParams(character: Model): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, Loot.Folder }
	return params
end

local function humanoidFromHit(instance: Instance): Humanoid?
	local model = instance:FindFirstAncestorOfClass("Model")
	while model do
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid then
			return humanoid
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return nil
end

---------------------------------------------------------------------------
-- Reloading
---------------------------------------------------------------------------

local function startReload(player: Player, tool: Tool)
	local def = Gunsmith.defFor(tool)
	if not def or def.Kind ~= "Gun" then
		return
	end
	if tool:GetAttribute("Reloading") then
		return
	end
	local mag = (tool:GetAttribute("Mag") :: number?) or 0
	if mag >= def.MagSize then
		return
	end
	local key = `Ammo_{def.AmmoType}`
	if ((player:GetAttribute(key) :: number?) or 0) <= 0 then
		toastRemote:FireClient(player, `No {def.AmmoType} ammo`)
		return
	end

	local reloadTime = def.ReloadTime * Items.getRarity(tool:GetAttribute("Rarity") :: number?).Reload
	local token = ((tool:GetAttribute("ReloadId") :: number?) or 0) + 1
	tool:SetAttribute("ReloadId", token)
	tool:SetAttribute("Reloading", true)
	tool:SetAttribute("ReloadEndsAt", workspace:GetServerTimeNow() + reloadTime)

	-- Switching to another item cancels the reload.
	tool.Unequipped:Once(function()
		if tool:GetAttribute("ReloadId") == token then
			tool:SetAttribute("Reloading", false)
		end
	end)

	task.delay(reloadTime, function()
		if tool.Parent == nil or tool:GetAttribute("ReloadId") ~= token or not tool:GetAttribute("Reloading") then
			return
		end
		tool:SetAttribute("Reloading", false)
		local currentMag = (tool:GetAttribute("Mag") :: number?) or 0
		local reserve = (player:GetAttribute(key) :: number?) or 0
		local taken = math.min(def.MagSize - currentMag, reserve)
		tool:SetAttribute("Mag", currentMag + taken)
		player:SetAttribute(key, reserve - taken)
	end)
end

---------------------------------------------------------------------------
-- Firing
---------------------------------------------------------------------------

local function fireGun(player: Player, character: Model, head: BasePart, tool: Tool, def: any, target: Vector3)
	if tool:GetAttribute("Reloading") then
		return
	end
	local mag = (tool:GetAttribute("Mag") :: number?) or 0
	if mag <= 0 then
		startReload(player, tool)
		return
	end
	tool:SetAttribute("Mag", mag - 1)

	-- Leaning round a corner moves where your shots come from.
	local origin = Lean.muzzleOrigin(character, head)
	local aim = target - origin
	if aim.Magnitude < 0.5 then
		aim = head.CFrame.LookVector
	end
	local direction = aim.Unit
	local params = rayParams(character)
	local rarity = Items.getRarity(tool:GetAttribute("Rarity") :: number?)

	local hitPoints: { Vector3 } = {}
	local damageByHumanoid: { [Humanoid]: number } = {}
	local headDamage: { [Humanoid]: number } = {} -- the part of it that hit heads (helmet)
	local headshot = false
	-- Other players who are leaning: their real (leaned) head and chest, which the
	-- server's upright copy of their body doesn't cover.
	local leaners = {}
	for _, other in Players:GetPlayers() do
		local oc = other.Character
		if oc and oc ~= character and Lean.get(oc) ~= 0 then
			local h = oc:FindFirstChildOfClass("Humanoid")
			if h and h.Health > 0 then
				table.insert(leaners, { Humanoid = h, Spots = Lean.hitOffsets(oc) })
			end
		end
	end

	for _ = 1, def.Pellets do
		-- Crouching steadies your aim.
		local spread = if character:GetAttribute("Crouching") then def.Spread * 0.65 else def.Spread
		-- Aiming down sights tightens it a lot (see client/ShoulderCam).
		if character:GetAttribute("Aiming") then
			spread *= 0.4
		end
		local pelletDir = applySpread(direction, spread)
		local result = Breakables.raycast(origin, pelletDir * def.Range, params)
		local reach = if result then (result.Position - origin).Magnitude else def.Range
		-- A leaning player's head or chest in front of whatever the ray hit?
		local leanHit: Humanoid? = nil
		local leanHead = false
		for _, leaner in leaners do
			for _, spot in leaner.Spots do
				local t = (spot.Position - origin):Dot(pelletDir)
				if t > 0 and t < reach and (spot.Position - (origin + pelletDir * t)).Magnitude < spot.Radius then
					reach = t
					leanHit = leaner.Humanoid
					leanHead = spot.IsHead
				end
			end
		end
		if leanHit then
			table.insert(hitPoints, origin + pelletDir * reach)
			local amount = def.Damage * rarity.Damage * Items.falloff(def, reach)
			if leanHead then
				amount *= def.HeadMultiplier
				headshot = true
				headDamage[leanHit] = (headDamage[leanHit] or 0) + amount
			end
			damageByHumanoid[leanHit] = (damageByHumanoid[leanHit] or 0) + amount
			continue
		end
		table.insert(hitPoints, if result then result.Position else origin + pelletDir * def.Range)
		if result then
			local humanoid = humanoidFromHit(result.Instance)
			if humanoid then
				local amount = def.Damage * rarity.Damage * Items.falloff(def, (result.Position - origin).Magnitude)
				if result.Instance.Name == "Head" then
					amount *= def.HeadMultiplier
					headshot = true
					headDamage[humanoid] = (headDamage[humanoid] or 0) + amount
				end
				damageByHumanoid[humanoid] = (damageByHumanoid[humanoid] or 0) + amount
			end
		end
	end

	local handle = tool:FindFirstChild("Handle") :: BasePart?
	tracerRemote:FireAllClients(if handle then handle.Position else origin, hitPoints, tool:GetAttribute("ItemId"))
	KillCam.recordShot(player, if handle then handle.Position else origin, hitPoints)

	-- Head pellets go against the helmet, the rest against the chest plate.
	local total, eliminated, armor, broke = 0, false, false, false
	for humanoid, amount in damageByHumanoid do
		local headPart = headDamage[humanoid] or 0
		for _, part in { { Amount = headPart, Head = true }, { Amount = amount - headPart, Head = false } } do
			local rounded = math.floor(part.Amount + 0.5)
			if rounded > 0 and humanoid.Health > 0 then
				local result = Combat.damage(humanoid, rounded, player, def.DisplayName, false, part.Head)
				total += result.Dealt
				eliminated = eliminated or result.Eliminated
				armor = armor or result.Armor == true
				broke = broke or result.ArmorBroke == true
			end
		end
	end
	if total > 0 then
		hitRemote:FireClient(player, math.floor(total + 0.5), headshot, eliminated, armor, broke)
	end

	if mag - 1 <= 0 then
		startReload(player, tool)
	end
end

-- Built-in Roblox sounds (no uploads needed).
local SWING_SOUND = "rbxasset://sounds/swordslash.wav"
local HIT_SOUND = "rbxasset://sounds/swordlunge.wav"

local function playSound(parent: Instance, id: string, speed: number, volume: number)
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.PlaybackSpeed = speed
	sound.Volume = volume
	sound.RollOffMaxDistance = 80
	sound.Parent = parent
	sound:Play()
	Debris:AddItem(sound, 2)
end

-- One of a sound set's ids, picked at random.
local function fistSound(set: { Ids: { number } }): string
	return Sounds.asset(set.Ids[math.random(1, #set.Ids)])
end

-- A quick flash where a melee hit lands, so you can see it connected.
local function impactFlash(position: Vector3)
	local flash = Instance.new("Part")
	flash.Shape = Enum.PartType.Ball
	flash.Anchored = true
	flash.CanCollide = false
	flash.CanQuery = false
	flash.CanTouch = false
	flash.CastShadow = false
	flash.Material = Enum.Material.Neon
	flash.Color = Color3.fromRGB(255, 235, 190)
	flash.Size = Vector3.new(0.8, 0.8, 0.8)
	flash.CFrame = CFrame.new(position)
	flash.Parent = workspace
	TweenService:Create(flash, TweenInfo.new(0.18), { Size = Vector3.new(2.6, 2.6, 2.6), Transparency = 1 }):Play()
	Debris:AddItem(flash, 0.25)
end

local function swingMelee(player: Player, character: Model, head: BasePart, root: BasePart, def: any, target: Vector3)
	-- Everyone sees the swing: each player's device animates the arm when this changes.
	character:SetAttribute("SwingKind", def.DisplayName)
	character:SetAttribute("Swing", ((character:GetAttribute("Swing") :: number?) or 0) + 1)
	local fists = def.DisplayName == "Fists"
	if fists then
		playSound(root, fistSound(Sounds.FistSwing), Sounds.FistSwing.Pitch, Sounds.FistSwing.Volume)
	else
		playSound(root, SWING_SOUND, 1, 0.5)
	end

	local params = rayParams(character)
	local origin = head.Position
	local toward = target - origin
	local directions = { root.CFrame.LookVector, (root.CFrame.LookVector - Vector3.new(0, 0.5, 0)).Unit }
	if toward.Magnitude > 0.5 then
		table.insert(directions, 1, toward.Unit)
	end
	for _, dir in directions do
		local result = workspace:Raycast(origin, dir * def.Range, params)
		if result and result.Instance:IsA("BasePart") and Doors.bash(result.Instance, player, def.DisplayName) then
			playSound(result.Instance, HIT_SOUND, 0.7, 0.4)
			return
		end
		if result and Breakables.isBreakable(result.Instance) then
			Breakables.hit(result.Instance :: BasePart, result.Position, dir, if fists then "Fists" else "Melee")
			return
		end
		local humanoid = result and humanoidFromHit(result.Instance)
		if result and humanoid then
			local hit = Combat.damage(humanoid, def.Damage, player, def.DisplayName)
			impactFlash(result.Position)
			if fists then
				playSound(result.Instance, fistSound(Sounds.FistHit), Sounds.FistHit.Pitch, Sounds.FistHit.Volume)
			else
				playSound(result.Instance, HIT_SOUND, 0.8, 0.7)
			end
			if hit.Dealt > 0 then
				hitRemote:FireClient(player, hit.Dealt, false, hit.Eliminated, hit.Armor == true, hit.ArmorBroke == true)
			end
			return
		end
	end
end

---------------------------------------------------------------------------
-- Heals and shields: hold still for a moment, then it applies.
---------------------------------------------------------------------------

local function useHeal(player: Player, humanoid: Humanoid, tool: Tool, def: any)
	if usingItem[player] then
		return
	end
	if player:GetAttribute("Alive") ~= true then
		return
	end
	if def.Kind == "Heal" and humanoid.Health >= def.Cap then
		toastRemote:FireClient(player, `Bandages can't heal you above {def.Cap}`)
		return
	end
	if def.Kind == "Shield" and ((player:GetAttribute("Shield") :: number?) or 0) >= def.Cap then
		toastRemote:FireClient(player, "Your shield is full")
		return
	end

	usingItem[player] = true
	player:SetAttribute("UsingItem", def.DisplayName)
	player:SetAttribute("UseEndsAt", workspace:GetServerTimeNow() + def.UseTime)

	local finished = true
	local started = os.clock()
	while os.clock() - started < def.UseTime do
		task.wait(0.1)
		if tool.Parent ~= player.Character or humanoid.Health <= 0 or player:GetAttribute("Alive") ~= true then
			finished = false
			break
		end
	end

	usingItem[player] = nil
	player:SetAttribute("UsingItem", nil)
	player:SetAttribute("UseEndsAt", nil)
	if not finished then
		return
	end

	if def.Kind == "Heal" then
		humanoid.Health = math.min(humanoid.Health + def.Amount, def.Cap)
	else
		local shield = (player:GetAttribute("Shield") :: number?) or 0
		player:SetAttribute("Shield", math.min(shield + def.Amount, def.Cap, MatchConfig.MaxShield))
	end
	Loot.setStackCount(tool, ((tool:GetAttribute("Count") :: number?) or 1) - 1)
end

---------------------------------------------------------------------------

local function onFire(player: Player, target: any)
	if not isValidVector(target) then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head") :: BasePart?
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (character and humanoid and head and root) or humanoid.Health <= 0 then
		return
	end
	if player:GetAttribute("OnCarrier") then
		return
	end
	-- During a match, only players still in it can use weapons (not people waiting for the next round).
	local matchState = ReplicatedStorage:FindFirstChild("MatchState")
	local state = matchState and matchState:GetAttribute("State")
	if (state == "Drop" or state == "Live") and player:GetAttribute("Alive") ~= true then
		return
	end
	local tool = character:FindFirstChildOfClass("Tool")
	-- Nothing selected: you punch.
	local def = if tool then Gunsmith.defFor(tool) else Items.Defs.Fists
	if not def then
		return
	end

	if tool and (def.Kind == "Heal" or def.Kind == "Shield") then
		task.spawn(useHeal, player, humanoid, tool, def)
		return
	end

	local now = os.clock()
	if now - (lastFire[player] or 0) < def.FireDelay * FIRE_RATE_TOLERANCE then
		return
	end
	lastFire[player] = now

	if def.Kind == "Gun" and tool then
		fireGun(player, character, head, tool, def, target)
	elseif def.Kind == "Melee" then
		swingMelee(player, character, head, root, def, target)
	end
end

function Weapons.init()
	-- Crouching lives in its own file; it is started here so Main doesn't need to change.
	require(script.Parent.Crouch).init()
	Lean.init()
	KillCam.init()
	-- Saved camera/key settings (client/Settings.luau).
	require(script.Parent.PlayerSettings).init()
	-- Aiming down sights (client/ShoulderCam): only counts while holding a gun.
	local aimRemote = Instance.new("RemoteEvent")
	aimRemote.Name = "RushAim"
	aimRemote.Parent = ReplicatedStorage:WaitForChild("Remotes")
	aimRemote.OnServerEvent:Connect(function(player, value)
		local character = player.Character
		if not character then
			return
		end
		local tool = character:FindFirstChildOfClass("Tool")
		local aiming = value == true and tool ~= nil and tool:GetAttribute("Kind") == "Gun"
		character:SetAttribute("Aiming", if aiming then true else nil)
	end)
	fireRemote.OnServerEvent:Connect(onFire)
	reloadRemote.OnServerEvent:Connect(function(player)
		local character = player.Character
		local tool = character and character:FindFirstChildOfClass("Tool")
		if tool then
			startReload(player, tool)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastFire[player] = nil
		usingItem[player] = nil
	end)
end

return Weapons
