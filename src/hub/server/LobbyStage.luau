--!strict
-- The lobby: every player gets their own little stage, high in the sky and far from
-- everyone else's, where their character stands while they use the menu.
-- Each player's camera only looks at their own stage (see the Lobby client script).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)

local LobbyStage = {}

local STAGE_SPACING = 400
local STAGE_HEIGHT = 300
local PODIUM_TOP = 1.5

-- Calm, dark colours so the character and menu stand out.
local FLOOR = Color3.fromRGB(34, 36, 42)
local PANEL = Color3.fromRGB(44, 47, 56)
local STEEL = Color3.fromRGB(70, 74, 84)
local ACCENT = Color3.fromRGB(150, 120, 60) -- dim gold, only as thin trim
local STRIP = Color3.fromRGB(95, 100, 115) -- soft light strips

local folder: Folder
local stages: { [number]: Vector3 } = {}
local slotOf: { [Player]: number } = {}

local function box(parent: Instance, cframe: CFrame, size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = material or Enum.Material.SmoothPlastic
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Parent = parent
	return p
end

local function cylinder(parent: Instance, position: Vector3, height: number, diameter: number, color: Color3, material: Enum.Material?): Part
	local p = box(parent, CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(height, diameter, diameter), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- Builds one stage. The character stands at `origin` facing -Z, toward the camera.
local function buildStage(slot: number): Vector3
	local origin = Vector3.new(slot * STAGE_SPACING, STAGE_HEIGHT, 0)
	local stage = Instance.new("Model")
	stage.Name = `Stage{slot}`
	stage.Parent = folder

	box(stage, CFrame.new(origin - Vector3.new(0, 0.5, 0)), Vector3.new(140, 1, 140), FLOOR, Enum.Material.Concrete)

	-- Podium with a thin trim.
	cylinder(stage, origin + Vector3.new(0, PODIUM_TOP / 2, 0), PODIUM_TOP, 12, STEEL, Enum.Material.Metal)
	cylinder(stage, origin + Vector3.new(0, 0.15, 0), 0.3, 12.6, ACCENT, Enum.Material.Metal)

	-- Curved backdrop behind the character, with soft light strips.
	for i = -5, 5 do
		local angle = math.rad(i * 13)
		local pos = origin + Vector3.new(math.sin(angle) * 34, 14, math.cos(angle) * 34)
		local panel = box(stage, CFrame.lookAt(pos, Vector3.new(origin.X, pos.Y, origin.Z)), Vector3.new(8, 30, 1), PANEL, Enum.Material.SmoothPlastic)
		if i % 2 == 0 then
			local strip = box(stage, panel.CFrame * CFrame.new(0, 0, -0.6), Vector3.new(0.25, 30, 0.2), STRIP, Enum.Material.Neon)
			strip.Transparency = 0.4
		end
	end

	-- Soft lights: a warm key light from the front and a cool rim light behind.
	local function light(position: Vector3, color: Color3, brightness: number, range: number)
		local holder = box(stage, CFrame.new(position), Vector3.new(1, 1, 1), Color3.new(1, 1, 1))
		holder.Transparency = 1
		holder.CanCollide = false
		local pointLight = Instance.new("PointLight")
		pointLight.Color = color
		pointLight.Brightness = brightness
		pointLight.Range = range
		pointLight.Parent = holder
	end
	light(origin + Vector3.new(-4, 9, -9), Color3.fromRGB(255, 236, 210), 1.2, 22)
	light(origin + Vector3.new(0, 7, 8), Color3.fromRGB(170, 190, 255), 0.8, 16)

	return origin
end

local function freeSlot(): number
	local used: { [number]: boolean } = {}
	for _, slot in slotOf do
		used[slot] = true
	end
	local slot = 1
	while used[slot] do
		slot += 1
	end
	return slot
end

local function giveBreaker(player: Player, character: Model)
	local old = character:FindFirstChild("LobbyBreaker") or (player:FindFirstChildOfClass("Backpack") and (player:FindFirstChildOfClass("Backpack") :: Backpack):FindFirstChild("LobbyBreaker"))
	if old then
		old:Destroy()
	end
	local skin = Cosmetics.getBreakerSkin(player:GetAttribute("EquippedBreaker") :: string?)
	local tool = Instance.new("Tool")
	tool.Name = "LobbyBreaker"
	tool.CanBeDropped = false
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.4, 0.4, 3)
	handle.Color = skin.Color
	handle.Material = skin.Material
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool
	tool.Parent = character
end

-- Puts a character on its player's stage and holds it still.
function LobbyStage.place(player: Player, character: Model)
	local slot = slotOf[player]
	if not slot then
		slot = freeSlot()
		slotOf[player] = slot
	end
	local origin = stages[slot]
	if not origin then
		origin = buildStage(slot)
		stages[slot] = origin
	end
	player:SetAttribute("StagePosition", origin)

	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0
	humanoid.UseJumpPower = true
	local height = origin.Y + PODIUM_TOP + humanoid.HipHeight + root.Size.Y / 2
	character:PivotTo(CFrame.lookAt(Vector3.new(origin.X, height, origin.Z), Vector3.new(origin.X, height, origin.Z - 10)))
	root.Anchored = true

	task.spawn(function()
		Cosmetics.applyOutfit(player, humanoid, player:GetAttribute("EquippedOutfit") :: string?)
		if character.Parent then
			giveBreaker(player, character)
		end
	end)
end

-- Changes one Locker choice and shows it on the stage.
function LobbyStage.equip(player: Player, slotName: any, id: any)
	if type(id) ~= "string" then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if slotName == "Outfit" and Cosmetics.getOutfit(id).Id == id then
		player:SetAttribute("EquippedOutfit", id)
		if humanoid then
			Cosmetics.applyOutfit(player, humanoid, id)
			if character then
				giveBreaker(player, character)
			end
		end
	elseif slotName == "Breaker" and Cosmetics.getBreakerSkin(id).Id == id then
		player:SetAttribute("EquippedBreaker", id)
		if character then
			giveBreaker(player, character)
		end
	end
end

function LobbyStage.init()
	for _, name in { "Baseplate", "SpawnLocation" } do
		local thing = workspace:FindFirstChild(name)
		if thing and thing:IsA("BasePart") then
			thing:Destroy()
			print(`[RUSH] Removed the template {name}; the lobby builds its own.`)
		end
	end
	local old = workspace:FindFirstChild("RushLobby")
	if old then
		old:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = "RushLobby"
	folder.Parent = workspace

	-- Characters spawn here for a moment before being moved to their stage.
	local spawnFloor = Vector3.new(0, STAGE_HEIGHT, -600)
	box(folder, CFrame.new(spawnFloor - Vector3.new(0, 1, 0)), Vector3.new(30, 1, 30), FLOOR)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Transparency = 1
	spawn.CanCollide = true
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = CFrame.new(spawnFloor)
	spawn.Parent = folder

	local function onPlayer(player: Player)
		player:SetAttribute("EquippedOutfit", player:GetAttribute("EquippedOutfit") or "Avatar")
		player:SetAttribute("EquippedBreaker", player:GetAttribute("EquippedBreaker") or "Classic")
		player.CharacterAdded:Connect(function(character)
			LobbyStage.place(player, character)
		end)
		if player.Character then
			LobbyStage.place(player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		slotOf[player] = nil
	end)
	print("[RUSH] Lobby ready.")
end

return LobbyStage
