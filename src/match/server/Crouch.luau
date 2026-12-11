--!strict
-- Crouching: press C (or Ctrl, or B on a controller, or the Crouch button on a phone).
-- You move slower, sit lower (smaller target, harder to spot behind cover) and your
-- shots spread less. Jumping stands you back up.
--
-- The server lowers the body (hip height), so the hit boxes really are lower; every
-- player's screen bends the legs (client/Crouch.client.luau).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchConfig = require(ReplicatedStorage.Shared.MatchConfig)

local Crouch = {}

local CROUCH_SPEED = 9
local DROP = 1.0 -- how far the body sinks, in studs

local function canCrouch(player: Player, humanoid: Humanoid): boolean
	if player:GetAttribute("Alive") ~= true or player:GetAttribute("OnCarrier") then
		return false
	end
	local state = ReplicatedStorage:FindFirstChild("MatchState")
	local s = state and state:GetAttribute("State")
	if s == "Drop" and humanoid.FloorMaterial == Enum.Material.Air then
		return false -- still gliding down
	end
	return humanoid.Health > 0
end

function Crouch.set(player: Player, on: boolean)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (character and humanoid) then
		return
	end
	if (character:GetAttribute("Crouching") == true) == on then
		return
	end
	if on and not canCrouch(player, humanoid) then
		return
	end
	character:SetAttribute("Crouching", on)
	-- The body really sits lower (so hit boxes drop too): a shorter hip height. The bent legs
	-- are drawn on every screen by client/Crouch.client.luau. (Changing joint C0s, the old
	-- way, does nothing on avatars that use Roblox's newer joints.)
	if humanoid.RigType == Enum.HumanoidRigType.R15 then
		local rest = humanoid:GetAttribute("StandHipHeight") :: number?
		if not rest then
			rest = humanoid.HipHeight
			humanoid:SetAttribute("StandHipHeight", rest)
		end
		humanoid.HipHeight = if on then math.max((rest :: number) - DROP, 0.6) else rest :: number
	end
	if on then
		humanoid.WalkSpeed = CROUCH_SPEED
	elseif humanoid.WalkSpeed == CROUCH_SPEED then
		humanoid.WalkSpeed = MatchConfig.WalkSpeed
	end
end

function Crouch.init()
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	local remote = folder:FindFirstChild("RushCrouch") :: RemoteEvent?
	if not remote then
		local created = Instance.new("RemoteEvent")
		created.Name = "RushCrouch"
		created.Parent = folder
		remote = created
	end
	(remote :: RemoteEvent).OnServerEvent:Connect(function(player, on)
		if typeof(on) == "boolean" then
			Crouch.set(player, on)
		end
	end)
	-- Stand up if you get knocked out of a match state that allows it (carrier, glide).
	Players.PlayerAdded:Connect(function(player)
		player:GetAttributeChangedSignal("OnCarrier"):Connect(function()
			if player:GetAttribute("OnCarrier") then
				Crouch.set(player, false)
			end
		end)
	end)
end

return Crouch
