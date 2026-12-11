--!strict
-- Rides the airship during the drop.
--
-- The server builds the airship (workspace.Flyover) and puts the flight path on it as
-- attributes. This script flies it smoothly on your own screen, carries you along with it
-- while you walk around the deck, and turns off normal jumping so Jump only means "drop".
-- When the server says you've left (OnCarrier turns off), it moves you just under the hull.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

local riding = false
local lastShip: CFrame? = nil

local function shipCFrame(ship: BasePart): CFrame?
	local startPos = ship:GetAttribute("StartPos") :: Vector3?
	local endPos = ship:GetAttribute("EndPos") :: Vector3?
	local startTime = ship:GetAttribute("StartTime") :: number?
	local duration = ship:GetAttribute("Duration") :: number?
	if not (startPos and endPos and startTime and duration) then
		return nil
	end
	local alpha = math.clamp((workspace:GetServerTimeNow() - startTime) / duration, 0, 1)
	return CFrame.lookAt(startPos:Lerp(endPos, alpha), endPos)
end

local function parts(): (Humanoid?, BasePart?)
	local character = player.Character
	if not character then
		return nil, nil
	end
	return character:FindFirstChildOfClass("Humanoid"), character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function setJumping(enabled: boolean)
	local humanoid = parts()
	if humanoid then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, enabled)
	end
end

local function onCarrierChanged()
	local onBoard = player:GetAttribute("OnCarrier") == true
	if onBoard == riding then
		return
	end
	riding = onBoard
	if onBoard then
		-- Stand on your spot on the deck.
		setJumping(false)
		lastShip = nil
		local ship = workspace:FindFirstChild("Flyover") or workspace:WaitForChild("Flyover", 5)
		local _, root = parts()
		local slot = player:GetAttribute("CarrierSlot") :: Vector3?
		if ship and ship:IsA("BasePart") and root and slot then
			local cf = shipCFrame(ship)
			if cf then
				ship.CFrame = cf
				root.CFrame = cf * CFrame.new(slot)
				root.AssemblyLinearVelocity = Vector3.zero
				lastShip = cf
			end
		end
	else
		-- Dropped: appear just under the hull and start gliding (the server handles the glide).
		setJumping(true)
		local _, root = parts()
		if root and lastShip then
			local local_ = lastShip:PointToObjectSpace(root.Position)
			if math.abs(local_.X) < 20 and math.abs(local_.Z) < 40 and local_.Y > -2 and local_.Y < 25 then
				root.CFrame = root.CFrame - Vector3.new(0, local_.Y + 9, 0)
				root.AssemblyLinearVelocity = Vector3.zero
			end
		end
		lastShip = nil
	end
end

player:GetAttributeChangedSignal("OnCarrier"):Connect(onCarrierChanged)
player.CharacterAdded:Connect(function()
	riding = false
	lastShip = nil
	task.defer(onCarrierChanged)
end)

-- Every physics step: move the airship along its path and carry the rider with it.
RunService.PreSimulation:Connect(function()
	local ship = workspace:FindFirstChild("Flyover")
	if not (ship and ship:IsA("BasePart")) then
		return
	end
	local cf = shipCFrame(ship)
	if not cf then
		return
	end
	ship.CFrame = cf
	if riding then
		local _, root = parts()
		if root and lastShip then
			root.CFrame = (cf * lastShip:Inverse()) * root.CFrame
		end
		lastShip = cf
	end
end)

-- The toolbar (and the Breaker) only work once you've landed: not on the warm-up island,
-- not on the airship and not while gliding down.
local StarterGui = game:GetService("StarterGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local matchState = ReplicatedStorage:WaitForChild("MatchState")
local toolbarOn: boolean? = nil

local function updateToolbar()
	local state = (matchState:GetAttribute("State") :: string?) or "Waiting"
	local landed = player:GetAttribute("Alive") == true
		and (state == "Live" or state == "Drop" or state == "Ended")
		and player:GetAttribute("OnCarrier") ~= true
		and player:GetAttribute("Gliding") ~= true
	if landed == toolbarOn then
		return
	end
	local ok = pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, landed)
	end)
	if not ok then
		return -- Roblox's UI isn't ready yet; try again next time
	end
	toolbarOn = landed
	if not landed then
		local humanoid = parts()
		if humanoid then
			humanoid:UnequipTools()
		end
	end
end

for _, name in { "Alive", "OnCarrier", "Gliding" } do
	player:GetAttributeChangedSignal(name):Connect(updateToolbar)
end
matchState:GetAttributeChangedSignal("State"):Connect(updateToolbar)
player.CharacterAdded:Connect(function()
	toolbarOn = nil
	task.defer(updateToolbar)
end)
task.spawn(function()
	-- Also re-check now and then (covers equipping with a number key before the UI hides).
	while true do
		updateToolbar()
		if toolbarOn == false then
			local humanoid = parts()
			local character = player.Character
			if humanoid and character and character:FindFirstChildOfClass("Tool") then
				humanoid:UnequipTools()
			end
		end
		task.wait(0.25)
	end
end)
