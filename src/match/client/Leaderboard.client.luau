--!strict
-- The match leaderboard: right side, under the minimap. Replaces Roblox's player list.
-- Shows everyone in the match with their eliminations and the XP they've earned so far.
-- XP comes from Shared.Progression (the same sum the server pays out at the end).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer
local matchState = ReplicatedStorage:WaitForChild("MatchState")

-- Progression arrives with the lobby/levels work; without it the XP column shows "-".
local Progression: any = nil
do
	local module = ReplicatedStorage:WaitForChild("Shared"):FindFirstChild("Progression")
	if module and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok then
			Progression = result
		end
	end
end

-- Hide Roblox's own player list (it sits top right, where the minimap goes now).
task.spawn(function()
	for _ = 1, 10 do
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
		end)
		if ok then
			return
		end
		task.wait(0.5)
	end
end)

local WHITE = Color3.new(1, 1, 1)
local MUTED = Color3.fromRGB(190, 190, 185)
local FONT = Enum.Font.GothamBold
local ROW = 20
local MAX_ROWS = 5 -- top 5 (FREDO); you take the last row if you are 5th or lower
local WIDTH = 230 -- same width as the minimap and the storm panel above it

local gui = Instance.new("ScreenGui")
gui.Name = "RushLeaderboard"
gui.ResetOnSpawn = false
gui.DisplayOrder = 3
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Name = "Leaderboard"
panel.Position = UDim2.fromOffset(8, 300)
panel.Size = UDim2.fromOffset(WIDTH, ROW * 2)
panel.BackgroundColor3 = Color3.fromRGB(20, 22, 26)
panel.BackgroundTransparency = 0.4
panel.Visible = false
panel.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 6)
corner.Parent = panel

local function label(parent: Instance, x: number, width: number, align: Enum.TextXAlignment, color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromOffset(x, 0)
	t.Size = UDim2.new(0, width, 1, 0)
	t.Font = FONT
	t.TextSize = 13
	t.TextColor3 = color
	t.TextXAlignment = align
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.Parent = parent
	return t
end

local function makeRow(index: number): Frame
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromOffset(0, (index - 1) * ROW + 2)
	row.Size = UDim2.new(1, 0, 0, ROW)
	row.Parent = panel
	local name = label(row, 8, 130, Enum.TextXAlignment.Left, WHITE)
	name.Name = "Name"
	local kills = label(row, 140, 40, Enum.TextXAlignment.Right, WHITE)
	kills.Name = "Kills"
	local xp = label(row, 182, 40, Enum.TextXAlignment.Right, WHITE)
	xp.Name = "XP"
	return row
end

local header = makeRow(1)
for _, child in header:GetChildren() do
	(child :: TextLabel).TextColor3 = MUTED
end
(header:FindFirstChild("Name") :: TextLabel).Text = "PLAYER"
(header:FindFirstChild("Kills") :: TextLabel).Text = "ELIMS"
(header:FindFirstChild("XP") :: TextLabel).Text = "XP"

local rows: { Frame } = {}
for i = 1, MAX_ROWS do
	rows[i] = makeRow(i + 1)
end

-- Right side, under the minimap (230 tall, 6 from the corner) and the storm panel (62 tall).
-- (Smaller on phones: HudScale.)
local HudScale = require(script.Parent.HudScale)
local function placePanel()
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Position = UDim2.new(1, -6, 0, HudScale.leaderboardTop())
end
HudScale.apply(panel, placePanel)

local function xpFor(p: Player, alive: number, state: string): number?
	if not Progression then
		return nil
	end
	local kills = (p:GetAttribute("Kills") :: number?) or 0
	local won = state == "Ended" and matchState:GetAttribute("WinnerName") == p.DisplayName
	local placement = (p:GetAttribute("Placement") :: number?) or math.max(alive, 1)
	local ok, xp = pcall(Progression.matchXP, placement, kills, won)
	return if ok then xp else nil
end

local function refresh()
	local state = (matchState:GetAttribute("State") :: string?) or "Waiting"
	local inMatch = state == "Drop" or state == "Live" or state == "Ended"
	panel.Visible = inMatch
	if not inMatch then
		return
	end
	placePanel()
	local alive = (matchState:GetAttribute("AliveCount") :: number?) or 0
	-- Everyone in the match: players, plus bots when testing (ReplicatedStorage.BotStats).
	type Entry = { Name: string, Kills: number, Alive: boolean, Player: Player? }
	local list: { Entry } = {}
	local mine: Entry? = nil
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InMatch") == true then
			local e: Entry = { Name = p.DisplayName, Kills = (p:GetAttribute("Kills") :: number?) or 0, Alive = p:GetAttribute("Alive") == true, Player = p }
			table.insert(list, e)
			if p == player then
				mine = e
			end
		end
	end
	local botStats = ReplicatedStorage:FindFirstChild("BotStats")
	if botStats then
		for _, v in botStats:GetChildren() do
			if v:IsA("IntValue") then
				table.insert(list, { Name = v.Name, Kills = v.Value, Alive = v:GetAttribute("Alive") == true, Player = nil })
			end
		end
	end
	table.sort(list, function(a, b)
		if a.Kills ~= b.Kills then
			return a.Kills > b.Kills
		end
		return a.Name < b.Name
	end)
	-- Always show yourself, even if you're not in the top rows.
	local shown: { Entry } = {}
	local ranks = {}
	for i = 1, math.min(#list, MAX_ROWS) do
		shown[i] = list[i]
		ranks[i] = i
	end
	local myRank = if mine then table.find(list, mine) else nil
	if mine and myRank and myRank > MAX_ROWS then
		shown[MAX_ROWS] = mine
		ranks[MAX_ROWS] = myRank
	end
	for i, row in rows do
		local e = shown[i]
		row.Visible = e ~= nil
		if e then
			local isMe = e == mine
			local color = if isMe then Color3.fromRGB(255, 215, 120) elseif e.Alive then WHITE else MUTED
			local name = row:FindFirstChild("Name") :: TextLabel
			local label = if e.Alive or state == "Ended" then e.Name else `{e.Name} (out)`
			name.Text = `{ranks[i]}. {label}`
			name.TextColor3 = color
			local kills = row:FindFirstChild("Kills") :: TextLabel
			kills.Text = tostring(e.Kills)
			kills.TextColor3 = color
			local xp = if e.Player then xpFor(e.Player, alive, state) else nil
			local xpLabel = row:FindFirstChild("XP") :: TextLabel
			xpLabel.Text = if xp then `+{xp}` else "-"
			xpLabel.TextColor3 = color
		end
	end
	panel.Size = UDim2.fromOffset(WIDTH, (#shown + 1) * ROW + 6)
end

while true do
	refresh()
	task.wait(0.5)
end
