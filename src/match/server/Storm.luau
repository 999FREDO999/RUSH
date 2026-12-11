--!strict
-- The 7-stage dynamic storm from the design doc.
--
-- Each stage: wait, then shrink to a smaller circle that sits fully inside the last one.
-- When a stage starts, if fewer players are alive than that stage's number (scaled to the
-- match size), the stage's wait and shrink times are cut by a third.
-- Players outside the circle lose health every second, more in each later stage.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapLayout = require(ReplicatedStorage.Shared.MapLayout)
local MatchConfig = require(ReplicatedStorage.Shared.MatchConfig)
local StormMath = require(ReplicatedStorage.Shared.StormMath)
local Combat = require(script.Parent.Combat)

local Storm = {}

local rng = Random.new()
local matchState: Folder
local runId = 0
local announce: (string, number?) -> () = function() end

local function now(): number
	return workspace:GetServerTimeNow()
end

-- Picks where the next circle goes: fully inside the current one, and on the island.
local function pickNextCenter(fromCenter: Vector3, fromRadius: number, toRadius: number): Vector3
	local maxShift = math.max(fromRadius - toRadius, 0)
	for _ = 1, 40 do
		local angle = rng:NextNumber(0, math.pi * 2)
		local dist = math.sqrt(rng:NextNumber()) * maxShift
		local candidate = fromCenter + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
		local fromIsland = Vector3.new(candidate.X - MapLayout.Center.X, 0, candidate.Z - MapLayout.Center.Z).Magnitude
		if fromIsland <= MapLayout.Radius * 0.8 then
			return candidate
		end
	end
	return fromCenter
end

local function formatTime(seconds: number): string
	seconds = math.max(0, math.floor(seconds + 0.5))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

-- Waits until a server time, or returns false if the storm was stopped meanwhile.
local function waitUntil(time: number, myRun: number): boolean
	while now() < time do
		if runId ~= myRun then
			return false
		end
		task.wait(0.2)
	end
	return runId == myRun
end

-- Damage per second right now. While a circle is shrinking, the damage climbs smoothly
-- from this stage's value to the next stage's, so it keeps getting nastier as the game goes on.
local function currentDamage(state: StormMath.StormState, time: number): number
	local damage = state.Damage
	local nextStage = MatchConfig.StormStages[state.Stage + 1]
	if state.Phase == "Shrinking" and nextStage and state.PhaseEnd > state.PhaseStart then
		local progress = math.clamp((time - state.PhaseStart) / (state.PhaseEnd - state.PhaseStart), 0, 1)
		damage += (nextStage.Damage - damage) * progress
	elseif state.Phase == "Closed" then
		damage = MatchConfig.StormClosedDamage
	end
	return math.floor(damage + 0.5)
end

local function damageLoop(myRun: number)
	while runId == myRun do
		task.wait(1)
		if runId ~= myRun then
			break
		end
		local state = StormMath.read(matchState)
		local center, radius = StormMath.current(state, now())
		local damage = currentDamage(state, now())
		for _, player in Players:GetPlayers() do
			if player:GetAttribute("Alive") == true then
				local character = player.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if humanoid and root and StormMath.isOutside(root.Position, center, radius) then
					Combat.damage(humanoid, damage, nil, "Storm", true)
				end
			end
		end
	end
end

local function stormLoop(myRun: number, startingPlayers: number, getAliveCount: () -> number, firstExtraWait: number)
	local scale = startingPlayers / MatchConfig.StormReferencePlayers
	local state = StormMath.default()
	state.Active = true
	state.FromCenter = MapLayout.Center
	state.FromRadius = MapLayout.Radius * 1.08 -- the first circle covers the whole island
	state.ToCenter = state.FromCenter
	state.ToRadius = state.FromRadius

	for index, stage in MatchConfig.StormStages do
		if runId ~= myRun then
			return
		end

		local factor = 1 / MatchConfig.StormSpeed
		local alive = getAliveCount()
		local spedUp = alive < stage.SpeedUpBelow * scale
		if spedUp then
			factor *= MatchConfig.StormSpeedUpFactor
		end
		local waitTime = stage.Wait * factor + (if index == 1 then firstExtraWait else 0)
		local shrinkTime = stage.Shrink * factor

		local toRadius = MapLayout.Radius * stage.Size
		state.Stage = index
		state.Phase = "Waiting"
		state.PhaseStart = now()
		state.PhaseEnd = state.PhaseStart + waitTime
		state.ToRadius = toRadius
		state.ToCenter = pickNextCenter(state.FromCenter, state.FromRadius, toRadius)
		-- Up to stage 4 a player on foot can always outrun the storm's edge (FREDO): stretch
		-- the shrink if the edge would move faster than MatchConfig.StormMaxEdgeSpeed.
		if index <= MatchConfig.StormOutrunStages then
			local shift = Vector3.new(state.ToCenter.X - state.FromCenter.X, 0, state.ToCenter.Z - state.FromCenter.Z).Magnitude
			local edgeTravel = (state.FromRadius - toRadius) + shift
			shrinkTime = math.max(shrinkTime, edgeTravel / MatchConfig.StormMaxEdgeSpeed)
		end
		state.Damage = stage.Damage
		state.SpedUp = spedUp
		StormMath.write(matchState, state)

		if spedUp then
			announce(`Storm is speeding up! Stage {index} moves in {formatTime(waitTime)}`, 4)
		else
			announce(`Storm stage {index}: it moves in {formatTime(waitTime)}`, 4)
		end
		if not waitUntil(state.PhaseEnd, myRun) then
			return
		end

		state.Phase = "Shrinking"
		state.PhaseStart = now()
		state.PhaseEnd = state.PhaseStart + shrinkTime
		StormMath.write(matchState, state)
		announce("The storm is closing in!", 3)
		if not waitUntil(state.PhaseEnd, myRun) then
			return
		end

		state.FromCenter = state.ToCenter
		state.FromRadius = state.ToRadius
	end

	state.Phase = "Closed"
	state.PhaseStart = now()
	state.PhaseEnd = state.PhaseStart
	StormMath.write(matchState, state)
	announce("The storm has fully closed!", 4)
end

function Storm.init(folder: Folder, announceFn: (string, number?) -> ())
	matchState = folder
	announce = announceFn
	Storm.stop()
end

-- firstExtraWait: extra seconds before the first circle moves (the storm starts as the
-- airship sets off, so everyone can see the first safe circle on the map during the drop).
function Storm.start(startingPlayers: number, getAliveCount: () -> number, firstExtraWait: number?)
	runId += 1
	local myRun = runId
	task.spawn(stormLoop, myRun, startingPlayers, getAliveCount, firstExtraWait or 0)
	task.spawn(damageLoop, myRun)
end

function Storm.stop()
	runId += 1
	local state = StormMath.default()
	state.FromCenter = MapLayout.Center
	state.FromRadius = MapLayout.Radius * 1.08
	state.ToCenter = state.FromCenter
	state.ToRadius = state.FromRadius
	StormMath.write(matchState, state)
end

return Storm
