--!strict
-- Final kill replay: when the last elimination wins the match, every player watches the
-- last few seconds again from behind the winner (client/KillCam.client.luau).
--
-- While a match is on, this keeps the last REPLAY_SECONDS of every player's position and
-- every shot fired, so there's something to replay when the winning kill happens.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local KillCam = {}

local REPLAY_SECONDS = 6
local STEP = 1 / 15

type Frame = { T: number, CFrame: CFrame }
type Shot = { T: number, From: Vector3, To: { Vector3 } }

local frames: { [Player]: { Frame } } = {}
local shots: { [Player]: { Shot } } = {}
local remote: RemoteEvent? = nil
local started = false

local function recording(): boolean
	local state = ReplicatedStorage:FindFirstChild("MatchState")
	local s = state and state:GetAttribute("State")
	return s == "Drop" or s == "Live"
end

local function trim<T>(list: { T & { T: number } }, now: number)
	while #list > 0 and now - list[1].T > REPLAY_SECONDS + 1 do
		table.remove(list, 1)
	end
end

-- Called by Weapons for every shot.
function KillCam.recordShot(player: Player, from: Vector3, hitPoints: { Vector3 })
	if not recording() then
		return
	end
	local list = shots[player]
	if not list then
		list = {}
		shots[player] = list
	end
	table.insert(list, { T = os.clock(), From = from, To = hitPoints })
	trim(list :: any, os.clock())
end

-- Plays the replay of killer eliminating victim for everyone.
function KillCam.play(killer: Player, victim: Player)
	if not remote then
		return
	end
	local now = os.clock()
	local function pack(list: { any }?): { any }
		local out = {}
		local source: { any } = list or {}
		for _, item in source do
			if now - item.T <= REPLAY_SECONDS then
				local copy = table.clone(item)
				copy.T = REPLAY_SECONDS - (now - item.T) -- seconds from the start of the replay
				table.insert(out, copy)
			end
		end
		return out
	end
	local killerFrames = pack(frames[killer])
	local victimFrames = pack(frames[victim])
	if #killerFrames < 5 or #victimFrames < 2 then
		return
	end
	(remote :: RemoteEvent):FireAllClients({
		Killer = killer,
		Victim = victim,
		Length = REPLAY_SECONDS,
		KillerFrames = killerFrames,
		VictimFrames = victimFrames,
		Shots = pack(shots[killer]),
	})
end

function KillCam.init()
	if started then
		return
	end
	started = true
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	local created = Instance.new("RemoteEvent")
	created.Name = "RushKillCam"
	created.Parent = folder
	remote = created

	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < STEP then
			return
		end
		acc = 0
		if not recording() then
			if next(frames) then
				table.clear(frames)
				table.clear(shots)
			end
			return
		end
		local now = os.clock()
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and player:GetAttribute("Alive") == true then
				local list = frames[player]
				if not list then
					list = {}
					frames[player] = list
				end
				table.insert(list, { T = now, CFrame = root.CFrame })
				trim(list :: any, now)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		frames[player] = nil
		shots[player] = nil
	end)
end

return KillCam
