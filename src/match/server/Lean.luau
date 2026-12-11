--!strict
-- Shoulder peeking: hold Q to lean left, E to lean right while holding a gun (like the
-- tactical shooters FREDO likes). Your upper body and camera tip round the corner, and your
-- shots come from the leaned head position (if there's no wall in the way of it).
--
-- The character attribute "Lean" (-1 left, 0, 1 right) is set here; every player's screen
-- draws the lean (client/Lean.client.luau). Because that drawing only happens on screens,
-- Weapons also checks bullets against the leaned head and chest (Lean.hitOffsets).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Lean = {}

-- How far the head moves sideways at full lean, in studs.
Lean.HeadShift = 1.3

function Lean.get(character: Model): number
	local v = character:GetAttribute("Lean")
	return if type(v) == "number" then math.clamp(v, -1, 1) else 0
end

-- Where a leaning player's head and chest really are (the server's copy of the body
-- stays upright). Returns { { Position, Radius, IsHead } }, or an empty list if not leaning.
function Lean.hitOffsets(character: Model): { { Position: Vector3, Radius: number, IsHead: boolean } }
	local lean = Lean.get(character)
	local head = character:FindFirstChild("Head") :: BasePart?
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if lean == 0 or not (head and root) then
		return {}
	end
	local side = root.CFrame.RightVector * lean
	return {
		{ Position = head.Position + side * Lean.HeadShift - Vector3.new(0, 0.25, 0), Radius = 0.75, IsHead = true },
		{ Position = root.Position + Vector3.new(0, 1.2, 0) + side * Lean.HeadShift * 0.55, Radius = 1.0, IsHead = false },
	}
end

-- Where a leaning shooter's bullets start from.
function Lean.muzzleOrigin(character: Model, head: BasePart): Vector3
	local lean = Lean.get(character)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if lean == 0 or not root then
		return head.Position
	end
	local target = head.Position + root.CFrame.RightVector * lean * Lean.HeadShift - Vector3.new(0, 0.25, 0)
	-- Never through a wall: if something is in the way, shoot from the head as normal.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	if workspace:Raycast(head.Position, target - head.Position, params) then
		return head.Position
	end
	return target
end

function Lean.init()
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	local remote = folder:FindFirstChild("RushLean") :: RemoteEvent?
	if not remote then
		local created = Instance.new("RemoteEvent")
		created.Name = "RushLean"
		created.Parent = folder
		remote = created
	end
	(remote :: RemoteEvent).OnServerEvent:Connect(function(player, value)
		if type(value) ~= "number" or value ~= value then
			return
		end
		local character = player.Character
		if not character then
			return
		end
		local lean = math.clamp(math.round(value), -1, 1)
		if lean ~= 0 then
			local tool = character:FindFirstChildOfClass("Tool")
			if player:GetAttribute("Alive") ~= true or not (tool and tool:GetAttribute("Kind") == "Gun") then
				lean = 0
			end
		end
		character:SetAttribute("Lean", lean)
	end)
	-- Putting the gun away stands you straight.
	local function watch(character: Model)
		character.ChildRemoved:Connect(function(child)
			if child:IsA("Tool") then
				character:SetAttribute("Lean", 0)
			end
		end)
	end
	local function onPlayer(player: Player)
		if player.Character then
			watch(player.Character)
		end
		player.CharacterAdded:Connect(watch)
	end
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerAdded:Connect(onPlayer)
end

return Lean
