--!strict
-- Hides "Pick up" prompts for items you can't really reach: on another floor, or behind a
-- wall, floor or roof (the server checks the same thing in Loot.canReach).

if workspace:GetAttribute("RushPlace") == "Hub" then
	return
end

local Players = game:GetService("Players")

local player = Players.LocalPlayer
local lootFolder = workspace:WaitForChild("Loot")
local RANGE = 16

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local function canReach(character: Model, head: BasePart, root: BasePart, part: BasePart): boolean
	local dy = part.Position.Y - (root.Position.Y - 3)
	if dy < -2.5 or dy > 7 then
		return false
	end
	params.FilterDescendantsInstances = { character, lootFolder }
	local to = part.Position + Vector3.new(0, 0.4, 0)
	local hit = workspace:Raycast(head.Position, to - head.Position, params)
	return hit == nil or (hit.Position - to).Magnitude < 2.2 or not hit.Instance.CanCollide
end

while true do
	task.wait(0.2)
	local character = player.Character
	local head = character and character:FindFirstChild("Head") :: BasePart?
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if character and head and root then
		for _, item in lootFolder:GetChildren() do
			if item:IsA("BasePart") then
				local prompt = item:FindFirstChildOfClass("ProximityPrompt")
				if prompt and (item.Position - root.Position).Magnitude < RANGE then
					prompt.Enabled = canReach(character, head, root, item)
				end
			end
		end
	end
end
