--!strict
-- Crouching: press C (or Ctrl, or B on a controller, or the Crouch button on a phone).
-- You move slower, sit lower (smaller target, harder to spot behind cover) and your
-- shots spread less. Jumping stands you back up.
--
-- The server bends the legs by changing the character's joints, so everyone sees it and
-- the hit boxes really are lower.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchConfig = require(ReplicatedStorage.Shared.MatchConfig)

local Crouch = {}

local CROUCH_SPEED = 9
local DROP = 1.0 -- how far the body sinks, in studs

-- Joint name -> how it changes when crouched (multiplied onto its normal C0).
local POSE: { [string]: CFrame } = {
	Root = CFrame.new(0, -DROP, 0),
	RightHip = CFrame.Angles(math.rad(70), 0, 0),
	LeftHip = CFrame.Angles(math.rad(70), 0, 0),
	RightKnee = CFrame.Angles(math.rad(-100), 0, 0),
	LeftKnee = CFrame.Angles(math.rad(-100), 0, 0),
	Waist = CFrame.Angles(math.rad(-12), 0, 0),
}

local function joints(character: Model): { Motor6D }
	local list = {}
	for _, d in character:GetDescendants() do
		if d:IsA("Motor6D") and POSE[d.Name] then
			table.insert(list, d)
		end
	end
	return list
end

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
	if humanoid.RigType == Enum.HumanoidRigType.R15 then
		for _, joint in joints(character) do
			local rest = joint:GetAttribute("CrouchRestC0") :: CFrame?
			if not rest then
				rest = joint.C0
				joint:SetAttribute("CrouchRestC0", rest)
			end
			joint.C0 = if on then (rest :: CFrame) * POSE[joint.Name] else rest :: CFrame
		end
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
