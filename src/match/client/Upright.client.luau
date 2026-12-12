--!strict
-- Keeps your character on its feet (FREDO: custom characters landed on their back).
-- Falling-over states are turned off, and if the body still ends up tipped over (on landing
-- from the glider or at spawn) it's stood back up, facing the same way.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

local function watch(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not (humanoid and root) then
		return
	end
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	local tipped = 0.0
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function(dt)
		if not character.Parent or humanoid.Health <= 0 then
			connection:Disconnect()
			return
		end
		if humanoid.Sit or root.Anchored or player:GetAttribute("OnCarrier") == true then
			tipped = 0
			return
		end
		if root.CFrame.UpVector.Y < 0.6 then
			tipped += dt
			-- Give it a moment (it may be mid-tumble), then stand up.
			if tipped > 0.25 then
				tipped = 0
				local look = root.CFrame.LookVector
				local flat = Vector3.new(look.X, 0, look.Z)
				if flat.Magnitude < 0.1 then
					local up = root.CFrame.UpVector
					flat = Vector3.new(up.X, 0, up.Z)
				end
				if flat.Magnitude < 0.1 then
					flat = Vector3.new(0, 0, -1)
				end
				local position = root.Position + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
				root.AssemblyAngularVelocity = Vector3.zero
				root.CFrame = CFrame.lookAt(position, position + flat.Unit)
				humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
			end
		else
			tipped = 0
		end
	end)
end

player.CharacterAdded:Connect(watch)
if player.Character then
	task.spawn(watch, player.Character)
end
