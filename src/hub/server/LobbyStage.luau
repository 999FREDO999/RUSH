--!strict
-- The lobby: every player gets their own little stage, high in the sky and far from
-- everyone else's, where their character stands while they use the menu.
-- Each player's camera only looks at their own stage (see the Lobby client script).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local LobbyStage = {}

local STAGE_SPACING = 400
local STAGE_HEIGHT = 300
local PODIUM_TOP = 1.5 -- top of the two podium steps

-- Calm, dark colours so the character and menu stand out.
local FLOOR = Color3.fromRGB(34, 36, 42)
local PANEL = Color3.fromRGB(44, 47, 56)
local STEEL = Color3.fromRGB(70, 74, 84)
local GLOW = Color3.fromRGB(235, 238, 245) -- white glowing trims
local GLOW_TRANSPARENCY = 0.45 -- dims the neon a little without changing its colour

local folder: Folder
local stages: { [number]: Vector3 } = {}
local slotOf: { [Player]: number } = {}
-- Store items being tried on (not owned yet): Category = Id. Only shown on your own stage.
local previews: { [Player]: { [string]: string } } = {}

-- The outfit and backpack to show: a Store try-on if there is one, otherwise your picks.
local function looks(player: Player): (string?, string?)
	local preview: { [string]: string } = previews[player] or {}
	return preview.Outfit or player:GetAttribute("EquippedOutfit") :: string?, preview.Backpack or player:GetAttribute("EquippedBackpack") :: string?
end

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

-- Four podiums in a shallow arc, left to right as the camera sees them. Yours is the
-- second one; the others are for teammates once Duos, Trios and Squads arrive.
-- (The camera looks along +Z, so +X is the left of the screen.)
local PODIUMS = {
	Vector3.new(9.75, 0, 1.2),
	Vector3.new(3.25, 0, 0),
	Vector3.new(-3.25, 0, 0),
	Vector3.new(-9.75, 0, 1.2),
}
local OWN_PODIUM = 2

-- Builds one stage. The character stands on its podium facing -Z, toward the camera.
-- A round room: soft disc floor, four small stepped podiums and a smooth wall all the
-- way round, tall enough that no sky shows behind the characters.
local function buildStage(slot: number): Vector3
	local origin = Vector3.new(slot * STAGE_SPACING, STAGE_HEIGHT, 0)
	local stage = Instance.new("Model")
	stage.Name = `Stage{slot}`
	stage.Parent = folder

	local radius = 30
	local wallHeight = 34

	-- Round floor.
	cylinder(stage, origin - Vector3.new(0, 0.5, 0), 1, radius * 2 + 2, FLOOR, Enum.Material.SmoothPlastic)

	-- Small podiums in two soft steps, each with a glowing trim.
	for _, offset in PODIUMS do
		local at = origin + offset
		cylinder(stage, at + Vector3.new(0, 0.4, 0), 0.8, 6.2, PANEL, Enum.Material.SmoothPlastic)
		cylinder(stage, at + Vector3.new(0, 1.1, 0), 0.8, 5.3, STEEL, Enum.Material.SmoothPlastic)
		local trim = cylinder(stage, at + Vector3.new(0, 0.82, 0), 0.06, 6.3, GLOW, Enum.Material.Neon)
		trim.Transparency = GLOW_TRANSPARENCY
	end

	-- Glowing ring where the floor meets the wall: one smooth neon disc with the floor
	-- laid over it, so only a thin unbroken edge shows.
	-- It sits a little in front of the wall so the wall panels can't chop it into dashes.
	-- A wide, soft band (not a thin bright line, which shimmers).
	local ring = cylinder(stage, origin + Vector3.new(0, 0.08, 0), 0.16, radius * 2 - 2, Color3.fromRGB(150, 154, 164), Enum.Material.SmoothPlastic)
	ring.CastShadow = false
	cylinder(stage, origin + Vector3.new(0, 0.1, 0), 0.2, radius * 2 - 4, FLOOR, Enum.Material.SmoothPlastic)

	-- The wall: 120 thin panels make a smooth circle. Every tenth has a softly glowing strip.
	local count = 120
	local panelWidth = 2 * radius * math.sin(math.pi / count) + 0.15
	for i = 0, count - 1 do
		local angle = (i / count) * math.pi * 2
		local base = origin + Vector3.new(math.sin(angle) * radius, 0, math.cos(angle) * radius)
		local facing = CFrame.lookAt(base, Vector3.new(origin.X, base.Y, origin.Z))
		local panel = box(stage, facing * CFrame.new(0, wallHeight / 2, 0), Vector3.new(panelWidth, wallHeight, 0.6), PANEL, Enum.Material.SmoothPlastic)
		panel.CastShadow = false
		if i % 10 == 0 then
			-- Wide enough not to flicker into dashes at a distance.
			-- Wide, and soft-white plastic rather than neon: thin glowing lines shimmer.
			local strip = box(stage, facing * CFrame.new(0, wallHeight / 2, -0.5), Vector3.new(0.7, wallHeight, 0.15), Color3.fromRGB(196, 200, 210), Enum.Material.SmoothPlastic)
			strip.CastShadow = false
		end
	end

	-- Lighting, set up like a photo studio (three-point lighting) around your podium:
	--   key  = the main light, warm, high and to one side in front, casting soft shadows
	--   fill = a dim, cooler light from the other side so the shadow side isn't black
	--   rim  = a cool light from behind and above that outlines the character against the wall
	-- plus a gentle wash over the teammates' podiums.
	local function holder(position: Vector3, aim: Vector3): Part
		local part = box(stage, CFrame.lookAt(position, aim), Vector3.new(0.5, 0.5, 0.5), Color3.new(1, 1, 1))
		part.Transparency = 1
		part.CanCollide = false
		part.CanQuery = false
		part.CastShadow = false
		return part
	end
	local function spot(position: Vector3, aim: Vector3, color: Color3, brightness: number, range: number, angle: number, shadows: boolean)
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Front
		light.Color = color
		light.Brightness = brightness
		light.Range = range
		light.Angle = angle
		light.Shadows = shadows
		light.Parent = holder(position, aim)
	end
	local function point(position: Vector3, color: Color3, brightness: number, range: number)
		local light = Instance.new("PointLight")
		light.Color = color
		light.Brightness = brightness
		light.Range = range
		light.Shadows = false
		light.Parent = holder(position, position + Vector3.new(0, 0, 1))
	end
	local you = origin + PODIUMS[OWN_PODIUM]
	local chest = you + Vector3.new(0, 4.5, 0)
	-- (The camera looks along +Z from -Z, so -Z is in front of the character and +X is screen-left.)
	spot(you + Vector3.new(6, 11, -9), chest, Color3.fromRGB(255, 232, 204), 3.2, 28, 45, true) -- key
	point(you + Vector3.new(-7, 5, -8), Color3.fromRGB(196, 208, 230), 0.55, 18) -- fill
	spot(you + Vector3.new(-2, 11, 6), chest + Vector3.new(0, 1, 0), Color3.fromRGB(170, 192, 255), 4, 20, 55, false) -- rim
	spot(you + Vector3.new(2, 10, 6), chest + Vector3.new(0, 1, 0), Color3.fromRGB(170, 192, 255), 2.5, 20, 55, false) -- second rim, other shoulder
	-- Wash over the whole stage, and a faint glow on the wall behind for depth.
	point(origin + Vector3.new(0, 12, -12), Color3.fromRGB(255, 240, 222), 0.7, 32)
	point(origin + Vector3.new(0, 6, 22), Color3.fromRGB(120, 140, 190), 1.2, 26)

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
	local spot = origin + PODIUMS[OWN_PODIUM]

	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0
	humanoid.UseJumpPower = true
	local height = origin.Y + PODIUM_TOP + humanoid.HipHeight + root.Size.Y / 2
	character:PivotTo(CFrame.lookAt(Vector3.new(spot.X, height, spot.Z), Vector3.new(spot.X, height, spot.Z - 10)))
	root.Anchored = true

	task.spawn(function()
		local outfit, backpack = looks(player)
		Cosmetics.applyOutfit(player, humanoid, outfit, backpack)
	end)
end

-- Re-dresses the character on the stage (after an outfit or backpack change).
local function redress(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		local outfit, backpack = looks(player)
		Cosmetics.applyOutfit(player, humanoid, outfit, backpack)
	end
end

-- loadPlayer runs before a player's character is placed, so their saved look is ready.
function LobbyStage.init(loadPlayer: (Player) -> ())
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
		loadPlayer(player)
		player:GetAttributeChangedSignal("EquippedOutfit"):Connect(function()
			redress(player)
		end)
		player:GetAttributeChangedSignal("EquippedBackpack"):Connect(function()
			redress(player)
		end)
		player.CharacterAdded:Connect(function(character)
			LobbyStage.place(player, character)
		end)
		if player.Character then
			LobbyStage.place(player, player.Character)
		end
	end
	-- Store try-ons. Any outfit or backpack can be tried; only buying makes it yours.
	Remotes.get("PreviewLook").OnServerEvent:Connect(function(player, category: any, id: any)
		if category == nil then
			if previews[player] then
				previews[player] = nil
				redress(player)
			end
			return
		end
		if (category ~= "Outfit" and category ~= "Backpack") or type(id) ~= "string" or not Cosmetics.find(category, id) then
			return
		end
		local preview = previews[player] or {}
		if preview[category] == id then
			return
		end
		preview[category] = id
		previews[player] = preview
		redress(player)
	end)

	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		slotOf[player] = nil
		previews[player] = nil
	end)
	print("[RUSH] Lobby ready.")
end

return LobbyStage
