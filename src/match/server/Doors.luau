--!strict
-- Front doors: walk up and press E (or tap the prompt) to open or close them.
-- The doors themselves are built by Kit.door in Map/Kit.luau.

local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")

local Doors = {}

local SWING = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local started = false

local function toggle(door: BasePart, prompt: ProximityPrompt)
	local open = door:GetAttribute("Open") ~= true
	local target = door:GetAttribute(if open then "OpenCFrame" else "ClosedCFrame") :: CFrame?
	if not target then
		return
	end
	door:SetAttribute("Open", open)
	prompt.ActionText = if open then "Close" else "Open"
	-- An open door never traps anyone; a closed one blocks the way (and bullets).
	door.CanCollide = not open
	TweenService:Create(door, SWING, { CFrame = target }):Play()
end

function Doors.init()
	if started then
		return
	end
	started = true
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, _player: Player)
		if prompt.Name ~= "DoorPrompt" then
			return
		end
		local door = prompt.Parent
		if door and door:IsA("BasePart") and door.Name == "Door" then
			toggle(door, prompt)
		end
	end)
end

return Doors
