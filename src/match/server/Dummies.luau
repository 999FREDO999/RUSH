--!strict
-- Practice dummies for testing weapons on your own in Studio.
-- They stand still in Old Town, never count as players, and come back after being knocked down.
-- Turn them off with PracticeDummies = 0 in src/shared/MatchConfig.luau.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapLayout = require(ReplicatedStorage.Shared.MapLayout)
local MatchConfig = require(ReplicatedStorage.Shared.MatchConfig)

local Dummies = {}

local folder: Folder

local function spawnDummy(position: Vector3)
	local ok, dummy = pcall(function()
		return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	end)
	if not ok or not dummy then
		warn("[RUSH] Could not create a practice dummy:", dummy)
		return
	end
	dummy.Name = "Practice Dummy"
	dummy:SetAttribute("PracticeDummy", true)
	local humanoid = dummy:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayName = "Practice Dummy"
	humanoid.MaxHealth = 100
	humanoid.Health = 100
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOn
	dummy:PivotTo(CFrame.new(position + Vector3.new(0, 4, 0)))
	local root = dummy:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.Anchored = true
	end
	dummy.Parent = folder

	humanoid.Died:Connect(function()
		task.delay(4, function()
			dummy:Destroy()
			spawnDummy(position)
		end)
	end)
end

function Dummies.spawn()
	if MatchConfig.PracticeDummies <= 0 then
		return
	end
	folder = Instance.new("Folder")
	folder.Name = "PracticeDummies"
	folder.Parent = workspace

	local town = MapLayout.Places[1].Position
	for i = 1, MatchConfig.PracticeDummies do
		local angle = i / MatchConfig.PracticeDummies * math.pi * 2
		task.spawn(spawnDummy, town + Vector3.new(math.cos(angle) * 22, 0, math.sin(angle) * 22))
	end
end

return Dummies
