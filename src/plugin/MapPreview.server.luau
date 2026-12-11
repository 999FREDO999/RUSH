--!nocheck
-- RUSH Studio plugin: shows the match island while you EDIT (not only in Play), so you can
-- place your own builds in Workspace > MyBuilds at the right spot and height.
--
-- Toolbar "RUSH": "Show island" builds the same island the match builds (ground, places,
-- roads, trees) into a preview folder that is never saved and never copied into Play.
-- Its parts are locked, so clicking only picks your own things. "Hide island" removes it
-- and clears the preview ground. Open the RUSH-Match place for it to work.
-- Installed by Claude with: rojo build plugin.project.json --plugin RushMapPreview.rbxm

local RunService = game:GetService("RunService")
if RunService:IsRunning() then
	return -- only while editing
end

local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Selection = game:GetService("Selection")

local PREVIEW = "IslandPreview"

local toolbar = plugin:CreateToolbar("RUSH")
local showButton = toolbar:CreateButton("Show island", "Build the match island here so you can place things in Workspace > MyBuilds", "rbxasset://textures/StudioToolbox/AssetPreview/rotate.png")
local hideButton = toolbar:CreateButton("Hide island", "Remove the island preview", "rbxasset://textures/StudioToolbox/AssetPreview/close.png")
showButton.ClickableWhenViewportHidden = true
hideButton.ClickableWhenViewportHidden = true

local busy = false

local function hide()
	local old = workspace:FindFirstChild(PREVIEW)
	if old then
		old:Destroy()
	end
	workspace.Terrain:Clear()
end

local function show()
	if busy then
		return
	end
	local match = ServerScriptService:FindFirstChild("Match")
	local source = match and match:FindFirstChild("Map")
	if not source then
		warn("[RUSH] Open the RUSH-Match place (connected to Rojo) to preview the island.")
		return
	end
	busy = true
	hide()
	print("[RUSH] Building the island preview... (this takes a little while)")
	local started = os.clock()
	local ok, err = pcall(function()
		-- A fresh copy of the map code each time, so it always matches what Rojo synced.
		local code = source:Clone()
		local Kit = require(code.Kit)
		local IslandTerrain = require(code.IslandTerrain)
		local Places = require(code.Places)
		local Roads = require(code.Roads)
		local Wilds = require(code.Wilds)

		local root = Instance.new("Folder")
		root.Name = PREVIEW
		root.Archivable = false -- never saved, never copied into Play
		Kit.root = root
		Kit.spots = {}
		Kit.footprints = {}
		Kit.interiors = {}
		Kit.buildingRects = {}
		Kit.doorZones = {}
		table.clear(Kit.toSettle)
		Kit.loadTreeTemplates(ServerStorage:FindFirstChild("TreeModels"))
		if Kit.loadHouseTemplates then
			Kit.loadHouseTemplates(ServerStorage:FindFirstChild("HouseModels"))
		end
		if Kit.loadRockTemplates then
			Kit.loadRockTemplates(ServerStorage:FindFirstChild("RockModels"))
		end
		if Kit.loadCarTemplates then
			Kit.loadCarTemplates(ServerStorage:FindFirstChild("CarModels"))
		end
		-- Same as the match: the game keeps clear of your builds.
		local mine = workspace:FindFirstChild("MyBuilds")
		if mine then
			for _, child in mine:GetChildren() do
				if child:IsA("Model") and child.Name ~= "LootSpot" then
					local cf, size = child:GetBoundingBox()
					local _, yaw = cf:ToOrientation()
					Kit.addFootprint(CFrame.new(cf.Position) * CFrame.Angles(0, yaw, 0), size)
				elseif child:IsA("BasePart") and child.Name ~= "LootSpot" then
					local _, yaw = child.CFrame:ToOrientation()
					Kit.addFootprint(CFrame.new(child.Position) * CFrame.Angles(0, yaw, 0), child.Size)
				end
			end
		end

		IslandTerrain.build()
		Places.buildAll()
		Roads.build(root)
		Wilds.build(root)
		IslandTerrain.clearGrassUnder(Kit.footprints)
		IslandTerrain.clearInteriors(Kit.interiors)
		for _, d in root:GetDescendants() do
			if d:IsA("BasePart") then
				d.Locked = true -- clicks go to your own things, not the preview
			elseif d:IsA("ProximityPrompt") then
				d.Enabled = false
			end
		end
		root.Parent = workspace
		task.wait()
		Kit.settleAll()
		code:Destroy()
	end)
	busy = false
	if ok then
		print(`[RUSH] Island preview ready in {string.format("%.0f", os.clock() - started)} s. Put your builds in Workspace > MyBuilds.`)
		local mine = workspace:FindFirstChild("MyBuilds")
		if mine then
			Selection:Set({ mine })
		end
	else
		warn(`[RUSH] Island preview failed: {err}`)
	end
end

showButton.Click:Connect(function()
	showButton:SetActive(false)
	show()
end)
hideButton.Click:Connect(function()
	hideButton:SetActive(false)
	hide()
	print("[RUSH] Island preview removed.")
end)
