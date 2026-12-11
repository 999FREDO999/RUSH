--!strict
-- Small hand animations for everyone's held items, played on every player's screen:
--   * Reloading a gun: tip it up and over, a jolt as the new magazine goes in, then back.
--   * Drinking a Shield Cell: lift it up to the mouth and tip it back.
--   * Using a Bandage: hold it close and wrap.
-- They move the tool in the hand (Tool.Grip), which works on every kind of avatar.
-- Driven by attributes the server already sets: tool "Reloading" / "ReloadEndsAt",
-- player "UsingItem" / "UseEndsAt".

if workspace:GetAttribute("RushPlace") == "Hub" then
	return
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

type Anim = { Tool: Tool, Rest: CFrame, Kind: string, Start: number, Ends: number, Weight: number }

local active: { [Tool]: Anim } = {}

local function rest(tool: Tool): CFrame
	local saved = tool:GetAttribute("RestGrip") :: CFrame?
	if saved then
		return saved
	end
	tool:SetAttribute("RestGrip", tool.Grip)
	return tool.Grip
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Where the item should be in the hand (hand space: -Z forward, +Y up, +Z back toward you).
local function pose(kind: string, t: number, elapsed: number): CFrame
	if kind == "Reload" then
		-- Tip the gun up and roll it, a jolt when the mag goes in (around 55%), then level out.
		local jolt = math.exp(-((t - 0.55) / 0.05) ^ 2)
		return CFrame.new(0, -0.15 - 0.2 * jolt, 0.35)
			* CFrame.Angles(math.rad(32 + 14 * jolt), 0, math.rad(35))
	elseif kind == "Shield" then
		-- Up to the mouth, tipped back, a little sip wobble.
		local sip = math.sin(elapsed * 9) * 4
		return CFrame.new(0, 1.1, 1.0) * CFrame.Angles(math.rad(65 + sip), 0, 0)
	elseif kind == "Heal" then
		-- Held close to the body, wrapping round and round.
		return CFrame.new(0, 0.3, 0.6) * CFrame.Angles(0, 0, math.rad(math.sin(elapsed * 10) * 30))
	end
	return CFrame.identity
end

local function start(tool: Tool, kind: string, ends: number?)
	local now = workspace:GetServerTimeNow()
	local existing = active[tool]
	if existing and existing.Kind == kind then
		existing.Ends = ends or existing.Ends
		return
	end
	active[tool] = {
		Tool = tool,
		Rest = rest(tool),
		Kind = kind,
		Start = now,
		Ends = ends or now + 2,
		Weight = if existing then existing.Weight else 0,
	}
end

local function stop(tool: Tool)
	local anim = active[tool]
	if anim then
		anim.Ends = math.min(anim.Ends, workspace:GetServerTimeNow())
	end
end

local function watchTool(player: Player, tool: Tool)
	local kind = tool:GetAttribute("Kind")
	if kind == "Gun" then
		local function check()
			if tool:GetAttribute("Reloading") == true then
				start(tool, "Reload", tool:GetAttribute("ReloadEndsAt") :: number?)
			else
				stop(tool)
			end
		end
		tool:GetAttributeChangedSignal("Reloading"):Connect(check)
		check()
	elseif kind == "Shield" or kind == "Heal" then
		local function check()
			local using = player:GetAttribute("UsingItem")
			local character = player.Character
			if using ~= nil and character and tool.Parent == character then
				start(tool, kind, player:GetAttribute("UseEndsAt") :: number?)
			else
				stop(tool)
			end
		end
		player:GetAttributeChangedSignal("UsingItem"):Connect(check)
		tool.AncestryChanged:Connect(check)
		check()
	end
end

local function watchCharacter(player: Player, character: Model)
	local function onChild(child: Instance)
		if child:IsA("Tool") and child:GetAttribute("AnimWatched") == nil then
			child:SetAttribute("AnimWatched", true)
			watchTool(player, child)
		end
	end
	for _, child in character:GetChildren() do
		onChild(child)
	end
	character.ChildAdded:Connect(onChild)
end

local function watchPlayer(player: Player)
	if player.Character then
		watchCharacter(player, player.Character)
	end
	player.CharacterAdded:Connect(function(character)
		watchCharacter(player, character)
	end)
end

for _, player in Players:GetPlayers() do
	watchPlayer(player)
end
Players.PlayerAdded:Connect(watchPlayer)

RunService.RenderStepped:Connect(function(dt: number)
	local now = workspace:GetServerTimeNow()
	for tool, anim in active do
		if tool.Parent == nil then
			active[tool] = nil
			continue
		end
		local running = now < anim.Ends
		-- Ease in over a quarter second, out over a fifth.
		anim.Weight = math.clamp(anim.Weight + (if running then dt / 0.25 else -dt / 0.2), 0, 1)
		local duration = math.max(anim.Ends - anim.Start, 0.1)
		local t = (now - anim.Start) / duration
		local target = pose(anim.Kind, t, now - anim.Start)
		local q = CFrame.identity:Lerp(target, smooth(anim.Weight))
		tool.Grip = anim.Rest * q:Inverse()
		if not running and anim.Weight <= 0 then
			tool.Grip = anim.Rest
			active[tool] = nil
		end
	end
end)
