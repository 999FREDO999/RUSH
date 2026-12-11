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
-- In this prototype the whole loop stays inside the Match place. Sending players back to
-- the hub comes in Phase 2.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MapLayout = require(ReplicatedStorage.Shared.MapLayout)
local MatchConfig = require(ReplicatedStorage.Shared.MatchConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Combat = require(script.Parent.Combat)
local Loot = require(script.Parent.Loot)
local Storm = require(script.Parent.Storm)

local Match = {}

local announceRemote = Remotes.get("Announce")
local killFeedRemote = Remotes.get("KillFeed")
local resultRemote = Remotes.get("MatchResult")
local dropJumpRemote = Remotes.get("DropJump")

-- Everyone's device reads the match's state from attributes on this folder.
local matchState = Instance.new("Folder")
matchState.Name = "MatchState"
matchState.Parent = ReplicatedStorage

local rng = Random.new()
local lootSpots: { { Position: Vector3, Tier: string } } = {}
local startingPlayers = 0
local lastEliminated: Player? = nil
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

local function aliveCount(): number
	return #alivePlayers()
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

-- Coins a player would earn (design doc, "Earning"). Saving coins comes in Phase 3,
-- so for now this number is only shown on the results screen.
local function coinsFor(placement: number, kills: number, won: boolean): number
	local coins = 5 + kills * 3
	if won then
		coins += 100
	elseif placement <= 10 then
		coins += 25
	elseif placement <= 25 then
		coins += 10
	end
	return coins
end

local function rootPosition(player: Player): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if root then root.Position else nil
end

---------------------------------------------------------------------------
-- Winning and eliminations
---------------------------------------------------------------------------

local function endMatch(winner: Player?)
	if getState() == "Ended" then
		return
	end
	Storm.stop()
	setState("Ended", MatchConfig.ResultsSeconds)
	matchState:SetAttribute("WinnerName", if winner then winner.DisplayName else "Nobody")

	if winner then
		local kills = (winner:GetAttribute("Kills") :: number?) or 0
		winner:SetAttribute("Placement", 1)
		resultRemote:FireClient(winner, {
			Placement = 1,
			Kills = kills,
			Won = true,
			WinnerName = winner.DisplayName,
			Coins = coinsFor(1, kills, true),
		})
		announce(`{winner.DisplayName} is the last one standing!`, 6)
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
	if startingPlayers >= 2 and #alive <= 1 then
		endMatch(alive[1] or lastEliminated)
	elseif #alive == 0 then
		-- Testing alone (or everyone went down at once): the last one out wins.
		endMatch(lastEliminated)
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
	lastEliminated = player

	local killer, weapon = Combat.getKiller(player)
	if killer then
		killer:SetAttribute("Kills", ((killer:GetAttribute("Kills") :: number?) or 0) + 1)
		killFeedRemote:FireAllClients(`{killer.DisplayName} eliminated {player.DisplayName} ({weapon})`)
	elseif how then
		killFeedRemote:FireAllClients(`{player.DisplayName} {how}`)
	else
		killFeedRemote:FireAllClients(`{player.DisplayName} was eliminated`)
	end

	if position then
		Loot.dropAll(player, position)
	end

	local kills = (player:GetAttribute("Kills") :: number?) or 0
	resultRemote:FireClient(player, {
		Placement = placement,
		Kills = kills,
		Won = false,
		WinnerName = nil,
		Coins = coinsFor(placement, kills, false),
		KilledBy = if killer then killer.DisplayName else nil,
	})

	updateAliveCount()
	checkForWinner()
end

---------------------------------------------------------------------------
-- Spawning
---------------------------------------------------------------------------

local function onCharacterAdded(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.MaxHealth = 100
	humanoid.Health = 100
	humanoid.WalkSpeed = MatchConfig.WalkSpeed
	player:SetAttribute("Shield", 0)
	Loot.giveStarter(player)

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

local function onPlayerAdded(player: Player)
	player:SetAttribute("Alive", false)
	player:SetAttribute("InMatch", false)
	player:SetAttribute("Kills", 0)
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
	Loot.clearAll()
	carrierRiders = {}
	lastEliminated = nil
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
		while #readyPlayers() < MatchConfig.MinPlayers do
			task.wait(1)
		end

		setState("Warmup", MatchConfig.WarmupSeconds)
		Loot.clearAll()
		Loot.spawnFromSpots(lootSpots)
		local warmedUp = waitForState(MatchConfig.WarmupSeconds, function()
			return #readyPlayers() >= MatchConfig.MinPlayers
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
				player:SetAttribute("Placement", nil)
				Combat.clearAttacker(player)
			end
			updateAliveCount()

			runDrop(participants)

			if getState() == "Drop" then
				setState("Live")
				Storm.start(startingPlayers, aliveCount)
				checkForWinner()
			end

			while getState() ~= "Ended" do
				task.wait(0.5)
			end
			task.wait(MatchConfig.ResultsSeconds)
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

	Players.CharacterAutoLoads = false
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	dropJumpRemote.OnServerEvent:Connect(function(player)
		if getState() == "Drop" then
			jumpOut(player)
		end
	end)

	task.spawn(roundLoop)
end

return Match
