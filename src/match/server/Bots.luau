--!strict
-- Bots: simple computer players so you can test a real fight on your own in Studio.
--
-- When the airship takes off, MatchConfig.Bots bots appear around the island (as if they
-- had already landed), spread out across the island. Each one carries a random gun and:
--   * wanders between houses, and heads inside the safe circle when the storm closes
--   * spots players (and other bots) it can see, waits a moment, then strafes and shoots
--   * misses more than a person would and hits softer (MatchConfig.BotAccuracy / BotDamage)
--   * reloads, backs off when it is badly hurt, jumps when it gets stuck
--   * takes storm damage, drops its gun and ammo when it goes down
-- Bots count as "alive" for the alive counter and placement, so you only win once
-- every bot is down. Kills on bots count in your kills and the kill feed.
-- Set MatchConfig.Bots to 0 to turn them off. Published games use 0 unless you change it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Items = require(ReplicatedStorage.Shared.Items)
local MatchConfig = require(ReplicatedStorage.Shared.MatchConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StormMath = require(ReplicatedStorage.Shared.StormMath)
local Breakables = require(script.Parent.Breakables)
local Combat = require(script.Parent.Combat)
local Loot = require(script.Parent.Loot)
local Hitboxes = require(script.Parent.Hitboxes)

local Bots = {}

local tracerRemote = Remotes.get("Tracer")
local killFeedRemote = Remotes.get("KillFeed")

local NAMES = {
	"Ashby", "Brook", "Cole", "Dune", "Ember", "Flint", "Grey", "Hollis", "Ivy", "Jory",
	"Kestrel", "Lark", "Moss", "Nash", "Orrin", "Pike", "Quill", "Reed", "Sable", "Thorne",
}
-- Muted skin and clothing tones (no bright colours).
local SKIN = {
	Color3.fromRGB(234, 192, 160), Color3.fromRGB(198, 150, 112), Color3.fromRGB(150, 104, 74),
	Color3.fromRGB(106, 72, 52), Color3.fromRGB(224, 180, 140),
}
local CLOTHES = {
	Color3.fromRGB(78, 86, 70), Color3.fromRGB(92, 84, 72), Color3.fromRGB(60, 66, 78),
	Color3.fromRGB(110, 100, 86), Color3.fromRGB(70, 70, 70), Color3.fromRGB(96, 72, 58),
}
-- Distance each gun likes to fight from.
local PREFERRED_RANGE: { [string]: number } = { Thumper = 18, Sparrow = 45, Ranger = 70 }

local SIGHT_RANGE = 170
local MIN_SPAWN_GAP = 150 -- studs from any player
local THINK_STEP = 0.1

local rng = Random.new()
local folder: Folder? = nil
local runId = 0
local onChanged: () -> () = function() end

type Bot = {
	Stats: IntValue, -- ReplicatedStorage.BotStats entry: Value = eliminations, attribute Alive
	Model: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Head: BasePart,
	Tool: Tool,
	GunId: string,
	Name: string,
}

local bots: { Bot } = {}

local function matchState(): Instance?
	return ReplicatedStorage:FindFirstChild("MatchState")
end

-- Bots act during the drop and the match itself.
local function isLive(): boolean
	local state = matchState()
	local name = state and state:GetAttribute("State")
	return name == "Drop" or name == "Live"
end

-- How many bots are still standing.
function Bots.aliveCount(): number
	local n = 0
	for _, bot in bots do
		if bot.Humanoid.Health > 0 then
			n += 1
		end
	end
	return n
end

-- True if this round had bots (so a solo player only wins once they are all down).
function Bots.active(): boolean
	return #bots > 0
end

-- How many bots this round started with.
function Bots.total(): number
	return #bots
end

-- The standing bot with the most eliminations (the winner if every player is out).
function Bots.leaderName(): string?
	local best: Bot? = nil
	for _, bot in bots do
		if bot.Humanoid.Health > 0 and (not best or bot.Stats.Value > best.Stats.Value) then
			best = bot
		end
	end
	return if best then best.Name else nil
end

-- Gives a bot an elimination (shown on everyone's leaderboard).
function Bots.creditKill(name: string)
	for _, bot in bots do
		if bot.Name == name then
			bot.Stats.Value += 1
			return
		end
	end
end

-- Bot names and eliminations for the leaderboard. Kept in ReplicatedStorage, because far-away
-- bot bodies may not be loaded on players' devices.
local statsFolder = Instance.new("Folder")
statsFolder.Name = "BotStats"
statsFolder.Parent = ReplicatedStorage

---------------------------------------------------------------------------
-- Who can a bot see?
---------------------------------------------------------------------------

type Target = { Model: Model, Humanoid: Humanoid, Root: BasePart, Head: BasePart }

local function targetFrom(model: Model?): Target?
	if not model then
		return nil
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	local head = model:FindFirstChild("Head")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") and head and head:IsA("BasePart") then
		return { Model = model, Humanoid = humanoid, Root = root, Head = head }
	end
	return nil
end

local function enemiesOf(me: Bot): { Target }
	local list = {}
	for _, player in Players:GetPlayers() do
		-- Only players who have landed (not still on the airship or gliding down).
		if player:GetAttribute("Alive") == true and player:GetAttribute("OnCarrier") ~= true and player:GetAttribute("Gliding") ~= true then
			local t = targetFrom(player.Character)
			if t then
				table.insert(list, t)
			end
		end
	end
	for _, other in bots do
		if other ~= me then
			local t = targetFrom(other.Model)
			if t then
				table.insert(list, t)
			end
		end
	end
	return list
end

local function sightParams(me: Bot): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { me.Model, Loot.Folder }
	return params
end

local function canSee(me: Bot, target: Target): boolean
	local from = me.Head.Position
	local to = target.Head.Position
	local result = workspace:Raycast(from, to - from, sightParams(me))
	return result == nil or result.Instance:IsDescendantOf(target.Model)
end

local function findTarget(me: Bot): Target?
	local best: Target? = nil
	local bestDist = SIGHT_RANGE
	for _, t in enemiesOf(me) do
		local dist = (t.Root.Position - me.Root.Position).Magnitude
		if dist < bestDist and canSee(me, t) then
			best, bestDist = t, dist
		end
	end
	return best
end

---------------------------------------------------------------------------
-- Shooting
---------------------------------------------------------------------------

local function applySpread(dir: Vector3, degrees: number): Vector3
	local frame = CFrame.lookAt(Vector3.zero, dir)
	local tilt = math.rad(degrees) * math.sqrt(rng:NextNumber())
	local roll = rng:NextNumber() * math.pi * 2
	return (frame * CFrame.Angles(0, 0, roll) * CFrame.Angles(tilt, 0, 0)).LookVector
end

local function shoot(me: Bot, target: Target)
	local def = Items.Defs[me.GunId]
	local rarity = Items.getRarity(me.Tool:GetAttribute("Rarity") :: number?)
	local origin = me.Head.Position
	-- Aim at the chest, sometimes the head.
	local aimPoint = if rng:NextNumber() < 0.2 then target.Head.Position else target.Root.Position + Vector3.new(0, 0.6, 0)
	-- Moving targets are harder to hit.
	local moving = target.Root.AssemblyLinearVelocity.Magnitude > 6
	local spread = def.Spread + MatchConfig.BotAccuracy + (if moving then 1.5 else 0)
	local direction = (aimPoint - origin).Unit
	-- Same standard hitboxes as players' shots (Hitboxes.luau).
	local targets = Hitboxes.targets(me.Model)
	local params = sightParams(me)
	local exclude = params.FilterDescendantsInstances
	for _, model in Hitboxes.models(targets) do
		table.insert(exclude, model)
	end
	params.FilterDescendantsInstances = exclude

	local hitPoints: { Vector3 } = {}
	local damageByHumanoid: { [Humanoid]: number } = {}
	for _ = 1, def.Pellets do
		local dir = applySpread(direction, spread)
		local result = Breakables.raycast(origin, dir * def.Range, params)
		local reach = if result then (result.Position - origin).Magnitude else def.Range
		local humanoid, hitAt, isHead = Hitboxes.cast(origin, dir, reach, targets)
		table.insert(hitPoints, if humanoid then origin + dir * hitAt elseif result then result.Position else origin + dir * def.Range)
		if humanoid then
			local amount = def.Damage * rarity.Damage * MatchConfig.BotDamage * Items.falloff(def, hitAt)
			if isHead then
				amount *= def.HeadMultiplier
			end
			damageByHumanoid[humanoid] = (damageByHumanoid[humanoid] or 0) + amount
		end
	end

	local handle = me.Tool:FindFirstChild("Handle") :: BasePart?
	tracerRemote:FireAllClients(if handle then handle.Position else origin, hitPoints, me.GunId)
	for humanoid, amount in damageByHumanoid do
		Combat.botDamage(humanoid, math.floor(amount + 0.5), me.Name, def.DisplayName)
	end
end

---------------------------------------------------------------------------
-- Moving
---------------------------------------------------------------------------

local spots: { { Position: Vector3, Tier: string } } = {}

local function stormCircle(): (Vector3?, number)
	local state = matchState()
	if not state then
		return nil, 0
	end
	local storm = StormMath.read(state)
	if not storm.Active then
		return nil, 0
	end
	-- Head for where the circle is going, not where it is now.
	return storm.ToCenter, storm.ToRadius
end

local function pickWaypoint(me: Bot): Vector3
	local center, radius = stormCircle()
	local here = me.Root.Position
	for _ = 1, 20 do
		local spot = spots[rng:NextInteger(1, math.max(#spots, 1))]
		-- Not inside locked houses (bots can't pick locks).
		if spot and spot.Tier ~= "vault" then
			local p = spot.Position
			local flat = Vector3.new(p.X - here.X, 0, p.Z - here.Z).Magnitude
			local safe = center == nil or not StormMath.isOutside(p, center, radius * 0.85)
			if flat > 25 and flat < 260 and safe then
				return p
			end
		end
	end
	if center then
		-- Nothing good nearby: walk toward the middle of the safe circle.
		local toward = Vector3.new(center.X - here.X, 0, center.Z - here.Z)
		if toward.Magnitude > 1 then
			return here + toward.Unit * math.min(toward.Magnitude, 200)
		end
	end
	local angle = rng:NextNumber(0, math.pi * 2)
	return here + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 80
end

-- Turns smoothly to face a point (an AlignOrientation, so the body doesn't jitter).
local function faceTowards(me: Bot, point: Vector3)
	local pos = me.Root.Position
	local flat = Vector3.new(point.X, pos.Y, point.Z)
	local align = me.Root:FindFirstChild("BotFace") :: AlignOrientation?
	if align and (flat - pos).Magnitude > 0.5 then
		align.CFrame = CFrame.lookAt(pos, flat)
		align.Enabled = true
	end
end

local function stopFacing(me: Bot)
	local align = me.Root:FindFirstChild("BotFace") :: AlignOrientation?
	if align then
		align.Enabled = false
	end
end

---------------------------------------------------------------------------
-- One bot's brain
---------------------------------------------------------------------------

local function think(me: Bot, myRun: number)
	local def = Items.Defs[me.GunId]
	local humanoid = me.Humanoid
	local waypoint = pickWaypoint(me)
	local waypointSince = os.clock()
	local stuckFor = 0
	local jumps = 0
	local target: Target? = nil
	local spottedAt = 0
	local reaction = 0
	local nextShot = 0
	local reloadUntil = 0
	local strafe = if rng:NextNumber() < 0.5 then 1 else -1
	local strafeSwap = 0
	local lastLook = 0
	local lastStorm = os.clock()

	humanoid:MoveTo(waypoint)

	while runId == myRun and humanoid.Health > 0 and me.Model.Parent do
		task.wait(THINK_STEP)
		if not isLive() then
			humanoid:Move(Vector3.zero)
			continue
		end
		local now = os.clock()

		-- Storm damage, once a second.
		if now - lastStorm >= 1 then
			lastStorm = now
			local state = matchState()
			if state then
				local storm = StormMath.read(state)
				if storm.Active then
					local center, radius = StormMath.current(storm, workspace:GetServerTimeNow())
					if StormMath.isOutside(me.Root.Position, center, radius) then
						local damage = storm.Damage
						me.Model:SetAttribute("LastBotAttacker", nil)
						me.Model:SetAttribute("LastAttackerId", nil)
						humanoid.Health = math.max(humanoid.Health - math.max(damage, 1), 0)
						if humanoid.Health <= 0 then
							break
						end
					end
				end
			end
		end

		-- Look around about 4 times a second.
		if now - lastLook >= 0.25 then
			lastLook = now
			local seen = findTarget(me)
			if seen and (not target or seen.Model ~= target.Model) then
				spottedAt = now
				reaction = rng:NextNumber(MatchConfig.BotReaction * 0.7, MatchConfig.BotReaction * 1.4)
			end
			target = seen
		end

		local mag = (me.Tool:GetAttribute("Mag") :: number?) or 0
		if reloadUntil > 0 and now >= reloadUntil then
			reloadUntil = 0
			me.Tool:SetAttribute("Mag", def.MagSize)
			me.Tool:SetAttribute("Reloading", false)
		end

		if target then
			humanoid.AutoRotate = false
			faceTowards(me, target.Root.Position)
			local toTarget = target.Root.Position - me.Root.Position
			local flat = Vector3.new(toTarget.X, 0, toTarget.Z)
			local dist = flat.Magnitude
			local hurt = humanoid.Health < 40
			local ideal = PREFERRED_RANGE[me.GunId] or 40
			if now >= strafeSwap then
				strafeSwap = now + rng:NextNumber(0.8, 2.2)
				strafe = -strafe
			end
			local forward = if dist > 0.1 then flat.Unit else me.Root.CFrame.LookVector
			local side = Vector3.new(-forward.Z, 0, forward.X) * strafe
			local push = 0
			if hurt or reloadUntil > 0 then
				push = -1 -- back off
			elseif dist > ideal * 1.3 then
				push = 1
			elseif dist < ideal * 0.6 then
				push = -0.6
			end
			local move = side + forward * push
			humanoid:Move(if move.Magnitude > 0.01 then move.Unit else Vector3.zero)

			if reloadUntil == 0 and now - spottedAt >= reaction and now >= nextShot then
				if mag <= 0 then
					reloadUntil = now + def.ReloadTime * 1.2
					me.Tool:SetAttribute("Reloading", true)
				else
					me.Tool:SetAttribute("Mag", mag - 1)
					shoot(me, target)
					local delay = def.FireDelay * (if def.Automatic then 1.7 else 1.5)
					-- Short pauses between bursts.
					if rng:NextNumber() < 0.12 then
						delay += rng:NextNumber(0.4, 0.9)
					end
					nextShot = now + delay
				end
			end
			waypointSince = now
		else
			humanoid.AutoRotate = true
			stopFacing(me)
			-- Top the magazine up when nobody is around.
			if reloadUntil == 0 and mag < def.MagSize then
				reloadUntil = now + def.ReloadTime * 1.2
				me.Tool:SetAttribute("Reloading", true)
			end
			local here = me.Root.Position
			local away = Vector3.new(waypoint.X - here.X, 0, waypoint.Z - here.Z).Magnitude
			if away < 6 or now - waypointSince > 14 then
				waypoint = pickWaypoint(me)
				waypointSince = now
				jumps = 0
			end
			humanoid:MoveTo(waypoint)

			-- Stuck on something? Jump, and give up on this waypoint after a few tries.
			local speed = Vector3.new(me.Root.AssemblyLinearVelocity.X, 0, me.Root.AssemblyLinearVelocity.Z).Magnitude
			if speed < 2 then
				stuckFor += THINK_STEP
				if stuckFor > 0.8 then
					stuckFor = 0
					humanoid.Jump = true
					jumps += 1
					if jumps >= 3 then
						waypoint = pickWaypoint(me)
						waypointSince = now
						jumps = 0
					end
				end
			else
				stuckFor = 0
			end
		end
	end
end

---------------------------------------------------------------------------
-- Spawning and going down
---------------------------------------------------------------------------

local function creditFor(me: Bot): (Player?, string?, string?)
	local model = me.Model
	local t = model:GetAttribute("LastAttackTime") :: number?
	if not t or os.clock() - t > MatchConfig.KillCreditSeconds then
		return nil, nil, nil
	end
	local weapon = model:GetAttribute("LastWeapon") :: string?
	local id = model:GetAttribute("LastAttackerId") :: number?
	if id then
		return Players:GetPlayerByUserId(id), nil, weapon
	end
	return nil, model:GetAttribute("LastBotAttacker") :: string?, weapon
end

local function onDied(me: Bot)
	local killer, botKiller, weapon = creditFor(me)
	if killer then
		killer:SetAttribute("Kills", ((killer:GetAttribute("Kills") :: number?) or 0) + 1)
		killFeedRemote:FireAllClients(`{killer.DisplayName} eliminated {me.Name} ({weapon or "?"})`)
	elseif botKiller then
		Bots.creditKill(botKiller)
		killFeedRemote:FireAllClients(`{botKiller} eliminated {me.Name} ({weapon or "?"})`)
	else
		killFeedRemote:FireAllClients(`{me.Name} was caught in the storm`)
	end

	-- Drop the gun and some ammo where they fell.
	local pos = me.Root.Position
	local def = Items.Defs[me.GunId]
	Loot.dropItem(me.GunId, pos + Vector3.new(1.5, 0, 0), {
		Rarity = (me.Tool:GetAttribute("Rarity") :: number?) or 1,
		Mag = (me.Tool:GetAttribute("Mag") :: number?) or def.MagSize,
	})
	local ammoId = Items.AmmoPickupFor[def.AmmoType]
	Loot.dropItem(ammoId, pos + Vector3.new(-1.5, 0, 1), { Amount = Items.Defs[ammoId].Amount })
	me.Tool:Destroy()
	me.Stats:SetAttribute("Alive", false)

	onChanged()
	task.delay(5, function()
		me.Model:Destroy()
	end)
end

local function spawnPoint(): Vector3?
	local center, radius = stormCircle()
	for _ = 1, 60 do
		local spot = spots[rng:NextInteger(1, math.max(#spots, 1))]
		-- Not inside locked houses (bots can't pick locks).
		if spot and spot.Tier ~= "vault" then
			local p = spot.Position
			local ok = center == nil or not StormMath.isOutside(p, center, radius * 0.9)
			if ok then
				for _, player in Players:GetPlayers() do
					local character = player.Character
					local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if root and (root.Position - p).Magnitude < MIN_SPAWN_GAP then
						ok = false
						break
					end
				end
				for _, other in bots do
					if (other.Root.Position - p).Magnitude < 60 then
						ok = false
						break
					end
				end
			end
			if ok then
				return p + Vector3.new(0, 3, 0)
			end
		end
	end
	return nil
end

local function spawnBot(index: number, myRun: number)
	local position = spawnPoint()
	if not position or not folder then
		return
	end
	local description = Instance.new("HumanoidDescription")
	local skin = SKIN[rng:NextInteger(1, #SKIN)]
	description.HeadColor = skin
	description.LeftArmColor = skin
	description.RightArmColor = skin
	description.TorsoColor = CLOTHES[rng:NextInteger(1, #CLOTHES)]
	local legs = CLOTHES[rng:NextInteger(1, #CLOTHES)]
	description.LeftLegColor = legs
	description.RightLegColor = legs
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model or runId ~= myRun then
		warn("[RUSH] Could not create a bot:", model)
		return
	end
	local name = `Bot {NAMES[(index - 1) % #NAMES + 1]}`
	model.Name = name
	model:SetAttribute("Bot", true)
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local head = model:FindFirstChild("Head") :: BasePart
	humanoid.DisplayName = name
	humanoid.MaxHealth = 100
	humanoid.Health = 100
	humanoid.WalkSpeed = 15
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.DisplayWhenDamaged
	model:PivotTo(CFrame.new(position) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
	model.Parent = folder
	root:SetNetworkOwner(nil)
	local faceAttachment = Instance.new("Attachment")
	faceAttachment.Name = "BotFaceAttachment"
	faceAttachment.Parent = root
	local align = Instance.new("AlignOrientation")
	align.Name = "BotFace"
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = faceAttachment
	align.Responsiveness = 25
	align.MaxTorque = 1e6
	align.Enabled = false
	align.Parent = root

	-- A random gun (same odds as floor loot).
	local gunId = Items.pickWeighted(Items.WeaponWeights, rng).Id
	local def = Items.Defs[gunId]
	local tool = Loot.makeTool(gunId, { Rarity = Items.rollRarity(rng, 0), Mag = def.MagSize })
	tool.Parent = model

	-- Some of them start with a bit of armour (level 1 or 2).
	for _, slot in { "Helmet", "Chest" } do
		local level = if rng:NextNumber() < 0.45 then rng:NextInteger(1, 2) else 0
		model:SetAttribute(slot .. "Level", level)
		model:SetAttribute(slot .. "HP", if level > 0 then Items.ArmorStats[slot][level].Durability else 0)
	end

	local stats = Instance.new("IntValue")
	stats.Name = name
	stats.Value = 0
	stats:SetAttribute("Alive", true)
	stats.Parent = statsFolder
	local bot: Bot = {
		Stats = stats,
		Model = model,
		Humanoid = humanoid,
		Root = root,
		Head = head,
		Tool = tool,
		GunId = gunId,
		Name = name,
	}
	table.insert(bots, bot)
	humanoid.Died:Once(function()
		onDied(bot)
	end)
	task.spawn(think, bot, myRun)
end

-- Spawns the bots for this match. changed() runs whenever one goes down.
function Bots.spawn(lootSpots: { { Position: Vector3, Tier: string } }, changed: () -> ())
	if MatchConfig.Bots <= 0 then
		return
	end
	Bots.clear()
	spots = lootSpots
	onChanged = changed
	local myRun = runId
	local newFolder = Instance.new("Folder")
	newFolder.Name = "Bots"
	newFolder.Parent = workspace
	folder = newFolder
	-- Making a body takes a moment, so do it alongside the drop instead of holding it up.
	task.spawn(function()
		for i = 1, MatchConfig.Bots do
			spawnBot(i, myRun)
		end
		print(`[RUSH] Spawned {#bots} bots.`)
		onChanged()
	end)
end

-- Removes every bot (called when a round resets).
function Bots.clear()
	runId += 1
	bots = {}
	statsFolder:ClearAllChildren()
	if folder then
		folder:Destroy()
		folder = nil
	end
end

return Bots
