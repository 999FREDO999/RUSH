--!strict
-- Loot in car boots: each game about 2 in 10 cars (CarTrunks.Chance) get a boot you can
-- search: hold E for 1.5 seconds, the boot swings open and 1-2 items drop behind the car.
-- Which cars is rolled fresh every game. The boot lid and its prompt are made in Kit.car.

local TweenService = game:GetService("TweenService")

local Loot = require(script.Parent.Loot)

local CarTrunks = {}

CarTrunks.Chance = 0.2

local rng = Random.new()
local SWING = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local prompts: { ProximityPrompt } = {}

local function closedCFrame(lid: BasePart): CFrame
	local closed = lid:GetAttribute("ClosedCFrame") :: CFrame?
	if not closed then
		-- First time: the car has already been settled onto the ground.
		closed = lid.CFrame
		lid:SetAttribute("ClosedCFrame", closed)
	end
	return closed :: CFrame
end

local function groundBehind(lid: BasePart, car: Instance): Vector3
	local closed = closedCFrame(lid)
	local spot = (closed * CFrame.new(0, 0, 5)).Position
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { car, Loot.Folder }
	local result = workspace:Raycast(spot + Vector3.new(0, 4, 0), Vector3.new(0, -14, 0), params)
	return if result then result.Position + Vector3.new(0, 1, 0) else spot
end

local function open(prompt: ProximityPrompt, player: Player)
	local lid = prompt.Parent
	if not (lid and lid:IsA("BasePart")) or lid:GetAttribute("Searched") then
		return
	end
	if player:GetAttribute("Alive") ~= true then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or (root.Position - lid.Position).Magnitude > 12 then
		return
	end
	lid:SetAttribute("Searched", true)
	prompt.Enabled = false
	local closed = closedCFrame(lid)
	local offset = (lid:GetAttribute("OpenOffset") :: CFrame?) or CFrame.new()
	TweenService:Create(lid, SWING, { CFrame = closed * offset }):Play()
	local car = lid.Parent or lid
	local base = groundBehind(lid, car)
	local spots = { { Position = base, Tier = "high" } }
	if rng:NextNumber() < 0.5 then
		table.insert(spots, { Position = base + Vector3.new(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2)), Tier = "medium" })
	end
	Loot.spawnFromSpots(spots)
end

-- Closes every boot and picks which cars have loot this game.
function CarTrunks.reset()
	local map = workspace:FindFirstChild("RushMap")
	if not map then
		return
	end
	table.clear(prompts)
	local count = 0
	for _, d in map:GetDescendants() do
		if d:IsA("ProximityPrompt") and d.Name == "TrunkPrompt" then
			local lid = d.Parent
			if lid and lid:IsA("BasePart") then
				lid.CFrame = closedCFrame(lid)
				lid:SetAttribute("Searched", nil)
				d.Enabled = rng:NextNumber() < CarTrunks.Chance
				if d.Enabled then
					count += 1
				end
				table.insert(prompts, d)
			end
		end
	end
	print(`[RUSH] {count} car boots have loot this game.`)
end

function CarTrunks.onTriggered(prompt: ProximityPrompt, player: Player)
	if prompt.Name == "TrunkPrompt" then
		open(prompt, player)
	end
end

return CarTrunks
