--!strict
-- Runs one round after another:
--   Waiting -> Warmup -> Drop -> Live -> Ended -> (back to Waiting)
--
-- Waiting: not enough players yet.
-- Warmup:  everyone stands on the warm-up island (the Breaker works, but damage doesn't count).
-- Drop:    the flyover crosses the island. Press Space (or Jump on a phone) to jump and glide down.
-- Live:    the storm runs. Last one standing wins.
-- Ended:   the winner screen shows, then a fresh round starts.
--
-- In the published game each match runs in its own private (reserved) server made by the
-- hub's queue. When it ends, everyone is sent back to the hub. In Studio, or in a server
-- that wasn't made by the queue, rounds simply repeat so you can keep testing.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Gunsmith = require(ReplicatedStorage.Shared.Gunsmith)
local MapLayout = require(ReplicatedStorage.Shared.MapLayout)
local MatchConfig = require(ReplicatedStorage.Shared.MatchConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local Progression = require(ReplicatedStorage.Shared.Progression)
local TeleportHelper = require(ReplicatedStorage.Shared.TeleportHelper)
local Combat = require(script.Parent.Combat)
local Loot = require(script.Parent.Loot)
local ArmorLooks = require(script.Parent.ArmorLooks)
local GunLockers = require(script.Parent.GunLockers)
local KillCam = require(script.Parent.KillCam)
local Storm = require(script.Parent.Storm)
local Bots = require(script.Parent.Bots)

local Match = {}

local announceRemote = Remotes.get("Announce")
local killFeedRemote = Remotes.get("KillFeed")
local resultRemote = Remotes.get("MatchResult")
local toastRemote = Remotes.get("Toast")
local dropJumpRemote = Remotes.get("DropJump")

-- Everyone's device reads the match's state from attributes on this folder.
local matchState = Instance.new("Folder")
matchState.Name = "MatchState"
matchState.Parent = ReplicatedStorage

local rng = Random.new()
local applyLoadout: (Player, Humanoid) -> ()

-- True when this server was made by the hub's queue for one match.
local IS_RESERVED = game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
-- True when players can be sent back to the hub from here.
local HUB_PLACE_ID = if IS_RESERVED then TeleportHelper.resolvePlaceId(Config.PlaceIds.Hub) else Config.PlaceIds.Hub
local HUB_AVAILABLE = IS_RESERVED and (TeleportHelper.canTeleport(HUB_PLACE_ID))
-- In a queued match the warm-up starts as soon as the first player arrives,
-- and the others load in during it.
local MIN_PLAYERS = if IS_RESERVED then 1 else MatchConfig.MinPlayers
local lootSpots: { { Position: Vector3, Tier: string } } = {}
local startingPlayers = 0
-- Players riding the airship (they walk around its deck; see client/Airship.client.luau).
local carrierRiders: { [Player]: boolean } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function getState(): string
	return (matchState:GetAttribute("State") :: string?) or "Waiting"
end

local function setState(state: string, seconds: number?)
	matchState:SetAttribute("State", state)
	matchState:SetAttribute("StateEndsAt", if seconds then now() + seconds else 0)
	print(`[RUSH] Match state: {state}`)
end

local function announce(text: string, seconds: number?)
	announceRemote:FireAllClients(text, seconds or 3)
end

local function alivePlayers(): { Player }
	local list = {}
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Alive") == true then
			table.insert(list, player)
		end
	end
	return list
end

-- Bots still standing count too, so placement and the alive counter include them.
local function aliveCount(): number
	return #alivePlayers() + Bots.aliveCount()
end

local function updateAliveCount()
	matchState:SetAttribute("AliveCount", aliveCount())
end

-- Players standing on the warm-up island, ready to drop.
local function readyPlayers(): { Player }
	local list = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			table.insert(list, player)
		end
	end
	return list
end

-- Coins a player earns for one match (amounts in Config.Economy), plus a bonus for
-- finishing near the top.
local function coinsFor(placement: number, kills: number, won: boolean): number
	local economy = Config.Economy
	local coins = economy.PlayCoins + kills * economy.EliminationCoins
	if won then
		coins += economy.WinCoins
	elseif placement <= 10 then
		coins += 25
	elseif placement <= 25 then
		coins += 10
	end
	return coins
end

-- Gunsmith mastery points earned this match: [player][gunId] = points.
local matchMastery: { [Player]: { [string]: number } } = {}
local function addMastery(player: Player, gunId: string?, points: number)
	if not gunId or not Gunsmith.isGun(gunId) then
		return
	end
	local mine = matchMastery[player] or {}
	mine[gunId] = (mine[gunId] or 0) + points
	matchMastery[player] = mine
end
Players.PlayerRemoving:Connect(function(player)
	matchMastery[player] = nil
end)

-- Saves the coins, XP and gun mastery straight away, so they're waiting in the lobby.
local function payOut(player: Player, coins: number, xp: number)
	if player:GetAttribute("Paid") == true then
		return
	end
	player:SetAttribute("Paid", true)
	local mastery = matchMastery[player]
	matchMastery[player] = nil
	task.spawn(function()
		if PlayerData.addRewardsAsync(player.UserId, coins, xp, mastery) then
			toastRemote:FireClient(player, `+{coins} coins and +{xp} XP saved`)
		end
	end)
end

local function rootPosition(player: Player): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if root then root.Position else nil
end

---------------------------------------------------------------------------
-- Winning and eliminations
---------------------------------------------------------------------------

-- Storm stages this player lived through (the stage running when they went out
-- doesn't count, unless they won).
local function stormStagesSurvived(won: boolean): number
	local stage = (matchState:GetAttribute("StormStage") :: number?) or 0
	return math.max(0, if won then stage else stage - 1)
end

-- Coins, XP and the XP breakdown for the end-of-match banner.
local function rewardsFor(placement: number, kills: number, won: boolean): (number, number, { any })
	local lines, xp = Progression.breakdown(placement, kills, won, stormStagesSurvived(won))
	return coinsFor(placement, kills, won), xp, lines
end

-- The last elimination made by a player (for the final kill replay).
local finalKill: { Killer: Player, Victim: Player }? = nil

-- botWinner: a bot's name when a bot outlasted every player (Studio testing).
local function endMatch(winner: Player?, botWinner: string?)
	if getState() == "Ended" then
		return
	end
	Storm.stop()
	setState("Ended", MatchConfig.ResultsSeconds)
	matchState:SetAttribute("WinnerName", if winner then winner.DisplayName else botWinner or "Nobody")

	if winner then
		local kills = (winner:GetAttribute("Kills") :: number?) or 0
		winner:SetAttribute("Placement", 1)
		-- Every gun type you're holding when you win earns mastery.
		local held: { [string]: boolean } = {}
		for _, container in { winner:FindFirstChildOfClass("Backpack"), winner.Character } :: { Instance? } do
			if container then
				for _, tool in container:GetChildren() do
					local gunId = tool:IsA("Tool") and tool:GetAttribute("ItemId")
					if type(gunId) == "string" and not held[gunId] then
						held[gunId] = true
						addMastery(winner, gunId, Gunsmith.MasteryForWin)
					end
				end
			end
		end
		local coins, xp, lines = rewardsFor(1, kills, true)
		resultRemote:FireClient(winner, {
			Placement = 1,
			Kills = kills,
			Won = true,
			WinnerName = winner.DisplayName,
			Of = startingPlayers + Bots.total(),
			Coins = coins,
			XP = xp,
			XPLines = lines,
		})
		payOut(winner, coins, xp)
		announce(`{winner.DisplayName} is the last one standing!`, 6)
		-- Final kill replay, if the winner got the last elimination.
		if finalKill and finalKill.Killer == winner then
			KillCam.play(winner, finalKill.Victim)
		end
	elseif botWinner then
		announce(`{botWinner} is the last one standing!`, 6)
	else
		announce("Match over", 4)
	end
end

local function checkForWinner()
	local state = getState()
	if state ~= "Drop" and state ~= "Live" then
		return
	end
	local alive = alivePlayers()
	-- With bots in, nobody wins until every bot is down too.
	local botsLeft = Bots.aliveCount()
	if #alive >= 1 and botsLeft > 0 then
		return
	end
	-- Every player is down but bots are still up: a bot wins (never the last player
	-- who went out, which used to show "last one standing" to someone already dead).
	if #alive == 0 and botsLeft > 0 then
		endMatch(nil, Bots.leaderName())
	elseif (startingPlayers >= 2 or Bots.active()) and #alive == 1 then
		endMatch(alive[1])
	elseif #alive == 0 then
		-- Testing alone, or everyone went down at once: nobody is left standing, so
		-- nobody gets the win screen (you've already seen your placement).
		endMatch(nil)
	end
end

local function eliminate(player: Player, position: Vector3?, how: string?)
	if player:GetAttribute("Alive") ~= true then
		return
	end
	local placement = aliveCount()
	player:SetAttribute("Alive", false)
	player:SetAttribute("Placement", placement)
	player:SetAttribute("OnCarrier", false)

	local killer, weapon = Combat.getKiller(player)
	local botKiller, botWeapon = Combat.getBotKiller(player)
	if not killer and botKiller then
		Bots.creditKill(botKiller)
	end
	finalKill = if killer then { Killer = killer, Victim = player } else nil
	if killer then
		killer:SetAttribute("Kills", ((killer:GetAttribute("Kills") :: number?) or 0) + 1)
		addMastery(killer, Gunsmith.gunFromName(weapon), Gunsmith.MasteryPerElimination)
		killFeedRemote:FireAllClients(`{killer.DisplayName} eliminated {player.DisplayName} ({weapon})`)
	elseif botKiller then
		killFeedRemote:FireAllClients(`{botKiller} eliminated {player.DisplayName} ({botWeapon})`)
	elseif how then
		killFeedRemote:FireAllClients(`{player.DisplayName} {how}`)
	else
		killFeedRemote:FireAllClients(`{player.DisplayName} was eliminated`)
	end

	if position then
		Loot.dropAll(player, position)
	end

	local kills = (player:GetAttribute("Kills") :: number?) or 0
	local coins, xp, lines = rewardsFor(placement, kills, false)
	resultRemote:FireClient(player, {
		Placement = placement,
		Kills = kills,
		Won = false,
		WinnerName = nil,
		Coins = coins,
		XP = xp,
		XPLines = lines,
		KilledBy = if killer then killer.DisplayName else botKiller,
		Of = startingPlayers + Bots.total(),
		Reason = if not killer and not botKiller and how and string.find(how, "storm") then "Lost to the storm" else nil,
	})
	payOut(player, coins, xp)

	updateAliveCount()
	checkForWinner()
end

---------------------------------------------------------------------------
-- Spawning
---------------------------------------------------------------------------

-- Shows the looks the player picked in the lobby Locker (they arrive with the teleport).
function applyLoadout(player: Player, humanoid: Humanoid)
	local backpack = player:FindFirstChildOfClass("Backpack")
	local breaker = backpack and backpack:FindFirstChild("Breaker")
	local handle = breaker and breaker:FindFirstChild("Handle")
	if handle and handle:IsA("BasePart") then
		local skin = Cosmetics.getBreakerSkin(player:GetAttribute("EquippedBreaker") :: string?)
		handle.Color = skin.Color
		handle.Material = skin.Material
	end
	local outfit = player:GetAttribute("EquippedOutfit") :: string?
	local pack = player:GetAttribute("EquippedBackpack") :: string?
	if (outfit and outfit ~= "Avatar") or (pack and pack ~= "None") then
		task.spawn(Cosmetics.applyOutfit, player, humanoid, outfit, pack)
	end
end

-- The Gunsmith build (as Gunsmith.encode text) this player has for one gun type.
local function buildFor(player: Player, gunId: string): string
	local raw = player:GetAttribute("GunBuilds")
	if type(raw) ~= "string" then
		return ""
	end
	local ok, builds = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if not ok or type(builds) ~= "table" or type(builds[gunId]) ~= "table" then
		return ""
	end
	return Gunsmith.encode(builds[gunId])
end

-- Paints every gun the player picks up with their gun skin, and fits their Gunsmith build.
local function watchGunSkins(player: Player, character: Model)
	local function onTool(child: Instance)
		if not (child:IsA("Tool") and child:GetAttribute("Kind") == "Gun") then
			return
		end
		if child:GetAttribute("Skin") == nil then
			local skin = player:GetAttribute("EquippedGunSkin") :: string?
			child:SetAttribute("Skin", skin or "Factory")
			Cosmetics.skinGun(child, skin)
		end
		-- The build follows whoever holds the gun, so a looted gun gets your attachments.
		if child:GetAttribute("BuildOwner") ~= player.UserId then
			child:SetAttribute("BuildOwner", player.UserId)
			child:SetAttribute("Build", buildFor(player, child:GetAttribute("ItemId") :: string))
			local def = Gunsmith.defFor(child)
			local mag = (child:GetAttribute("Mag") :: number?) or 0
			if def and mag > def.MagSize then
				-- A smaller mag: the extra bullets go back in your pockets.
				child:SetAttribute("Mag", def.MagSize)
				local key = `Ammo_{def.AmmoType}`
				player:SetAttribute(key, ((player:GetAttribute(key) :: number?) or 0) + (mag - def.MagSize))
			end
		end
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		backpack.ChildAdded:Connect(onTool)
		for _, child in backpack:GetChildren() do
			onTool(child)
		end
	end
	character.ChildAdded:Connect(onTool)
end

-- The looks the player picked in the Locker. Queued players bring them in the teleport;
-- otherwise (testing the Match place in Studio) they're read from the saved data.
local function readLoadout(player: Player)
	local ok, joinData = pcall(function()
		return player:GetJoinData()
	end)
	local data = if ok and joinData then (joinData :: any).TeleportData else nil
	local loadouts = type(data) == "table" and data.Loadouts
	local mine = type(loadouts) == "table" and loadouts[tostring(player.UserId)]
	if type(mine) ~= "table" then
		local saved = PlayerData.readAsync(player.UserId)
		mine = if saved then table.clone(saved.Equipped) :: any else nil
		if mine and saved then
			mine.Builds = HttpService:JSONEncode(saved.Builds)
		end
	end
	if type(mine) == "table" and type(mine.Builds) == "string" then
		player:SetAttribute("GunBuilds", mine.Builds)
	end
	if type(mine) == "table" then
		for _, category in Cosmetics.Categories do
			if type(mine[category]) == "string" and Cosmetics.find(category, mine[category]) then
				player:SetAttribute(`Equipped{category}`, mine[category])
			end
		end
	end
end

local function onCharacterAdded(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.MaxHealth = 100
	humanoid.Health = 100
	humanoid.WalkSpeed = MatchConfig.WalkSpeed
	player:SetAttribute("Shield", 0)
	for _, slot in { "Helmet", "Chest" } do
		player:SetAttribute(slot .. "Level", 0)
		player:SetAttribute(slot .. "HP", 0)
	end
	Loot.giveStarter(player)
	applyLoadout(player, humanoid)
	watchGunSkins(player, character)
	ArmorLooks.watch(player, character)

	humanoid.Died:Connect(function()
		local state = getState()
		if player:GetAttribute("Alive") == true and (state == "Drop" or state == "Live") then
			-- "was lost to the storm" is only shown when no player gets credit for the elimination.
			eliminate(player, rootPosition(player), "was lost to the storm")
			-- Clear the body away after a moment. Eliminated players spectate until the next round.
			task.delay(6, function()
				if player.Character == character then
					character:Destroy()
				end
			end)
		elseif player:GetAttribute("InMatch") ~= true or state == "Waiting" or state == "Warmup" then
			-- Died on the warm-up island (or while waiting for the next round): come back.
			task.delay(3, function()
				if player.Parent and player.Character == character then
					player:LoadCharacter()
				end
			end)
		end
	end)
end

local function sendToHub(players: { Player })
	if #players > 0 then
		task.spawn(TeleportHelper.teleport, HUB_PLACE_ID, players)
	end
end

local function onPlayerAdded(player: Player)
	-- Someone opened the Match place directly in the published game: send them to the hub.
	if not IS_RESERVED and not MatchConfig.IsStudio then
		task.spawn(TeleportHelper.teleport, TeleportHelper.resolvePlaceId(Config.PlaceIds.Hub), { player })
		return
	end
	-- Arrived after this match finished: straight back to the hub.
	if HUB_AVAILABLE and (getState() == "Ended" or getState() == "Returning") then
		sendToHub({ player })
		return
	end
	player:SetAttribute("Alive", false)
	player:SetAttribute("InMatch", false)
	player:SetAttribute("Kills", 0)
	player:SetAttribute("Paid", false)
	readLoadout(player)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	player:LoadCharacter()
	local state = getState()
	if state == "Drop" or state == "Live" then
		Remotes.get("Toast"):FireClient(player, "A match is in progress. You'll play in the next round.")
	end
end

local function onPlayerRemoving(player: Player)
	carrierRiders[player] = nil
	if player:GetAttribute("Alive") == true then
		eliminate(player, rootPosition(player), "left the match")
	end
	updateAliveCount()
	task.defer(checkForWinner)
end

---------------------------------------------------------------------------
-- The drop: a flyover crosses the island and players jump out when they want.
---------------------------------------------------------------------------

-- The glider over your head while you glide down: the one picked in the Locker
-- (EquippedGlider, built by the lobby's shared Cosmetics.buildGlider), or a plain one.
local function plainGlider(): Model
	local m = Instance.new("Model")
	m.Name = "Glider"
	local function piece(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material
		p.Parent = m
		return p
	end
	local root = piece(Vector3.new(0.4, 0.4, 0.4), CFrame.new(), Color3.fromRGB(40, 40, 42), Enum.Material.Metal)
	root.Name = "Root"
	root.Transparency = 1
	m.PrimaryPart = root
	local sail = Color3.fromRGB(70, 84, 64)
	for _, side in { -1, 1 } do
		piece(Vector3.new(6, 0.15, 3.2), CFrame.new(side * 3, 4.6 - 0.35, 0) * CFrame.Angles(0, 0, math.rad(side * -8)), sail, Enum.Material.Fabric)
		piece(Vector3.new(0.12, 4.4, 0.12), CFrame.new(side * 0.9, 2.3, 0) * CFrame.Angles(0, 0, math.rad(side * 12)), Color3.fromRGB(40, 40, 42), Enum.Material.Metal)
	end
	piece(Vector3.new(12.2, 0.2, 0.25), CFrame.new(0, 4.35, -1.55), Color3.fromRGB(40, 40, 42), Enum.Material.Metal)
	piece(Vector3.new(2.2, 0.12, 0.12), CFrame.new(0, 0.2, -0.3), Color3.fromRGB(40, 40, 42), Enum.Material.Metal) -- hand bar
	return m
end

local function attachGlider(player: Player, root: BasePart): Model?
	local model: Model? = nil
	local builder = (Cosmetics :: any).buildGlider
	if type(builder) == "function" then
		local ok, built = pcall(builder, player:GetAttribute("EquippedGlider"), player:GetAttribute("EquippedGliderCamo"))
		if ok and typeof(built) == "Instance" and built:IsA("Model") then
			model = built
		end
	end
	local glider = model or plainGlider()
	local base = (glider:FindFirstChild("Root") or glider.PrimaryPart) :: BasePart?
	if not base then
		glider:Destroy()
		return nil
	end
	glider.PrimaryPart = base
	-- Hands on the bar with arms raised (client GlidePose): lobby gliders put Root about 1.9
	-- above the upper torso (bar at Root + (0, 0.6, -0.45)); the plain one's bar is 0.2 up.
	local torso = (root.Parent and (root.Parent:FindFirstChild("UpperTorso") or root.Parent:FindFirstChild("Torso"))) :: BasePart?
	local torsoUp = if torso then root.CFrame:PointToObjectSpace(torso.Position).Y else 0.2
	local rootUp = if model then torsoUp + 1.9 else torsoUp + 2.3
	-- Characters with other proportions (FREDO's Mixamo rigs): put the bar where THEIR hands
	-- end up with arms raised, from the shoulder and the arm's length in the rig.
	local character = root.Parent
	local shoulder = torso and torso:FindFirstChild("RightShoulderRigAttachment") :: Attachment?
	local hand = character and character:FindFirstChild("RightHand") :: BasePart?
	local grip = hand and (hand:FindFirstChild("RightGripAttachment") or hand:FindFirstChild("RightWristRigAttachment")) :: Attachment?
	if shoulder and grip then
		local reach = (shoulder.WorldPosition - grip.WorldPosition).Magnitude
		local shoulderUp = root.CFrame:PointToObjectSpace(shoulder.WorldPosition).Y
		if reach > 0.8 and reach < 12 then
			-- On the standard R15 rig this gives the same spot as before (arms raised almost straight).
			local barUp = shoulderUp + reach
			rootUp = if model then barUp - 0.6 else barUp - 0.2
		end
	end
	glider:PivotTo(root.CFrame * if model then CFrame.new(0, rootUp, 0.45) else CFrame.new(0, rootUp, 0.3))
	for _, d in glider:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			if d ~= base then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = base
				weld.Part1 = d
				weld.Parent = d
			end
		end
	end
	local holder = Instance.new("WeldConstraint")
	holder.Part0 = root
	holder.Part1 = base
	holder.Parent = base
	glider.Name = "RushGlider"
	glider.Parent = root.Parent
	return glider
end

local function stopGlideWhenLanded(player: Player, character: Model, humanoid: Humanoid, root: BasePart, glide: LinearVelocity, attachment: Attachment)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, Loot.Folder }
	local started = os.clock()
	while glide.Parent and humanoid.Health > 0 and os.clock() - started < 40 do
		if workspace:Raycast(root.Position, Vector3.new(0, -9, 0), params) then
			break
		end
		task.wait(0.05)
	end
	glide:Destroy()
	attachment:Destroy()
	local glider = character:FindFirstChild("RushGlider")
	if glider then
		glider:Destroy()
	end
	if humanoid.Parent then
		humanoid.WalkSpeed = MatchConfig.WalkSpeed
	end
	player:SetAttribute("Gliding", false)
end

local function jumpOut(player: Player)
	if not carrierRiders[player] then
		return
	end
	carrierRiders[player] = nil
	player:SetAttribute("OnCarrier", false)
	player:SetAttribute("CarrierSlot", nil)

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (character and humanoid and root) then
		return
	end

	-- The rider's own client moves them just under the airship (it sees OnCarrier turn off).
	root.AssemblyLinearVelocity = Vector3.zero
	pcall(function()
		root:SetNetworkOwner(player)
	end)

	-- Gliding: fall at a steady speed, steer with normal movement controls.
	local attachment = Instance.new("Attachment")
	attachment.Name = "GlideAttachment"
	attachment.Parent = root
	local glide = Instance.new("LinearVelocity")
	glide.Name = "Glide"
	glide.Attachment0 = attachment
	glide.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
	glide.LineDirection = Vector3.yAxis
	glide.LineVelocity = -MatchConfig.GlideFallSpeed
	glide.MaxForce = 1e6
	glide.RelativeTo = Enum.ActuatorRelativeTo.World
	glide.Parent = root
	humanoid.WalkSpeed = MatchConfig.GlideSteerSpeed
	player:SetAttribute("Gliding", true)
	attachGlider(player, root)

	task.spawn(stopGlideWhenLanded, player, character, humanoid, root, glide, attachment)
end

local function makeCarrier(): Part
	-- The airship model lives in Map/Vehicle.luau; this is its invisible Base part.
	return require(script.Parent.Map.Vehicle).buildCarrier()
end

-- The airship's direction last round, so the next one comes from somewhere else.
local lastFlyoverAngle = -100

local function runDrop(participants: { Player })
	setState("Drop", MatchConfig.FlyoverSeconds)

	-- A random straight line across the island, from a clearly different direction each round.
	local angle = rng:NextNumber(0, math.pi * 2)
	for _ = 1, 10 do
		local diff = math.abs((angle - lastFlyoverAngle + math.pi) % (math.pi * 2) - math.pi)
		if diff > math.rad(70) then
			break
		end
		angle = rng:NextNumber(0, math.pi * 2)
	end
	lastFlyoverAngle = angle
	local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local side = Vector3.new(-dir.Z, 0, dir.X) * rng:NextNumber(-0.35, 0.35) * MapLayout.Radius
	local height = Vector3.new(0, MatchConfig.FlyoverHeight, 0)
	local startPos = MapLayout.Center + side - dir * MapLayout.Radius * 0.95 + height
	local endPos = MapLayout.Center + side + dir * MapLayout.Radius * 0.95 + height

	-- Each player's own screen flies the airship along this line (smooth, no lag) using the
	-- attributes below, and carries them with it while they walk around the deck.
	local carrier = makeCarrier()
	carrier.CFrame = CFrame.lookAt(startPos, endPos)
	local startTime = workspace:GetServerTimeNow()
	carrier:SetAttribute("StartPos", startPos)
	carrier:SetAttribute("EndPos", endPos)
	carrier:SetAttribute("StartTime", startTime)
	carrier:SetAttribute("Duration", MatchConfig.FlyoverSeconds)

	-- Give everyone a spot on the deck. They stay on board until they press Jump.
	for index, player in participants do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local row = (index - 1) // 4
			local col = (index - 1) % 4
			local slot = Vector3.new(-9 + col * 6, 7.5, -22 + (row % 8) * 6)
			root.CFrame = carrier.CFrame * CFrame.new(slot)
			root.AssemblyLinearVelocity = Vector3.zero
			carrierRiders[player] = true
			player:SetAttribute("CarrierSlot", slot)
			player:SetAttribute("OnCarrier", true)
		end
	end
	announce("Walk around the deck. Press Jump (Space) to drop!", 4)

	while true do
		local alpha = (workspace:GetServerTimeNow() - startTime) / MatchConfig.FlyoverSeconds
		if alpha >= 1 or getState() ~= "Drop" then
			break
		end
		RunService.Heartbeat:Wait()
	end

	-- Anyone still on board is dropped at the end of the line.
	for player in carrierRiders do
		jumpOut(player)
	end
	-- Give everyone's screen a moment to drop the last riders before the airship goes.
	task.delay(1, function()
		carrier:Destroy()
	end)
end

---------------------------------------------------------------------------
-- The round loop
---------------------------------------------------------------------------

local function waitForState(seconds: number, keepGoing: () -> boolean): boolean
	local deadline = os.clock() + seconds
	while os.clock() < deadline do
		if not keepGoing() then
			return false
		end
		task.wait(0.25)
	end
	return true
end

local function resetRound()
	Storm.stop()
	Bots.clear()
	Loot.clearAll()
	carrierRiders = {}
	finalKill = nil
	startingPlayers = 0
	matchState:SetAttribute("WinnerName", nil)
	matchState:SetAttribute("StartingPlayers", 0)
	for _, player in Players:GetPlayers() do
		player:SetAttribute("Alive", false)
		player:SetAttribute("InMatch", false)
		player:SetAttribute("OnCarrier", false)
		player:SetAttribute("CarrierSlot", nil)
		player:SetAttribute("Gliding", false)
		player:SetAttribute("Lockpicks", 0) -- found ones only last one match
		player:SetAttribute("LockpicksUsed", 0)
		player:SetAttribute("Placement", nil)
		player:SetAttribute("Kills", 0)
		player:SetAttribute("Paid", false)
		Combat.clearAttacker(player)
		task.spawn(function()
			player:LoadCharacter()
		end)
	end
	updateAliveCount()
end

local function roundLoop()
	while true do
		setState("Waiting")
		while #readyPlayers() < MIN_PLAYERS do
			task.wait(1)
		end

		setState("Warmup", MatchConfig.WarmupSeconds)
		Loot.clearAll()
		Loot.spawnFromSpots(lootSpots)
		GunLockers.reset() -- new random gun locker spots, Armory re-armed
		local warmedUp = waitForState(MatchConfig.WarmupSeconds, function()
			return #readyPlayers() >= MIN_PLAYERS
		end)

		if warmedUp then
			local participants = readyPlayers()
			while #participants > MatchConfig.MaxPlayers do
				table.remove(participants)
			end
			startingPlayers = #participants
			matchState:SetAttribute("StartingPlayers", startingPlayers)
			for _, player in participants do
				player:SetAttribute("Alive", true)
				player:SetAttribute("InMatch", true)
				player:SetAttribute("Kills", 0)
				player:SetAttribute("Paid", false)
				player:SetAttribute("Placement", nil)
				Combat.clearAttacker(player)
			end
			updateAliveCount()

			-- Bots (Studio testing) are already on the island when the airship sets off.
			Bots.spawn(lootSpots, function()
				updateAliveCount()
				checkForWinner()
			end)
			-- The storm plan starts now so the first safe circle shows on the map during the
			-- drop; its first wait is longer by the flyover time.
			Storm.start(startingPlayers, aliveCount, MatchConfig.FlyoverSeconds)
			runDrop(participants)

			if getState() == "Drop" then
				setState("Live")
				checkForWinner()
			end

			while getState() ~= "Ended" do
				task.wait(0.5)
			end
			task.wait(MatchConfig.ResultsSeconds)
			if HUB_AVAILABLE then
				setState("Returning")
				announce("Heading back to the hub...", 5)
				-- Keep trying for anyone whose teleport didn't go through.
				while true do
					sendToHub(Players:GetPlayers())
					task.wait(10)
				end
			end
			resetRound()
		end
	end
end

---------------------------------------------------------------------------

function Match.start(spots: { { Position: Vector3, Tier: string } })
	lootSpots = spots
	Storm.init(matchState, announce)
	matchState:SetAttribute("AliveCount", 0)
	matchState:SetAttribute("StartingPlayers", 0)
	matchState:SetAttribute("HubAvailable", HUB_AVAILABLE)

	Players.CharacterAutoLoads = false
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	-- Eliminated players can go back to the hub early (they keep what they earned).
	Remotes.get("ReturnToHub").OnServerEvent:Connect(function(player)
		if HUB_AVAILABLE and player:GetAttribute("Alive") ~= true then
			sendToHub({ player })
		end
	end)

	dropJumpRemote.OnServerEvent:Connect(function(player)
		if getState() == "Drop" then
			jumpOut(player)
		end
	end)

	task.spawn(roundLoop)
end

return Match
