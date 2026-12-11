--!strict
-- Mouse wheel: zooms the camera by default. In SETTINGS you can switch it to changing
-- toolbar slots instead (then zoom with I and O, Roblox's own zoom keys). While the toolbar
-- is locked (warm-up island, airship, gliding) the wheel always zooms.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")

local Settings = require(script.Parent.Settings)

local player = Players.LocalPlayer

-- Toolbar order: the order tools arrived in your backpack, like Roblox's hotbar.
local order: { Tool } = {}

local function track(child: Instance)
	if child:IsA("Tool") and not table.find(order, child) then
		table.insert(order, child)
		child.AncestryChanged:Connect(function()
			if not child:IsDescendantOf(game) then
				local i = table.find(order, child)
				if i then
					table.remove(order, i)
				end
			end
		end)
	end
end

local function watchBackpack()
	table.clear(order)
	local backpack = player:WaitForChild("Backpack")
	for _, child in backpack:GetChildren() do
		track(child)
	end
	backpack.ChildAdded:Connect(track)
end

local function toolbarActive(): boolean
	local ok, enabled = pcall(function()
		return StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.Backpack)
	end)
	return ok and enabled == true and player:GetAttribute("Alive") == true
end

local function onWheel(_name: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if state ~= Enum.UserInputState.Change or not toolbarActive() or Settings.get("Wheel") ~= "Items" then
		return Enum.ContextActionResult.Pass
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	-- Only tools you still have (in your backpack or hands).
	local tools = {}
	for _, tool in order do
		if tool.Parent == player:FindFirstChild("Backpack") or tool.Parent == character then
			table.insert(tools, tool)
		end
	end
	if not (humanoid and character) or #tools == 0 then
		return Enum.ContextActionResult.Sink
	end
	local current = character:FindFirstChildOfClass("Tool")
	local index = if current then table.find(tools, current) or 0 else 0
	local step = if input.Position.Z > 0 then -1 else 1 -- wheel up = previous slot
	local nextIndex = if index == 0 then (if step > 0 then 1 else #tools) else ((index - 1 + step) % #tools) + 1
	humanoid:EquipTool(tools[nextIndex])
	return Enum.ContextActionResult.Sink
end

player.CharacterAdded:Connect(function()
	task.defer(watchBackpack)
end)
if player.Character then
	task.spawn(watchBackpack)
end

ContextActionService:BindActionAtPriority("RushScrollSlots", onWheel, false, Enum.ContextActionPriority.High.Value, Enum.UserInputType.MouseWheel)
