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

local importButton = toolbar:CreateButton("Get free models", "Load the free Creator Store models picked for RUSH into the ServerStorage model folders", "rbxasset://textures/StudioToolbox/AssetPreview/more.png")
importButton.ClickableWhenViewportHidden = true

local busy = false

-- Loads the FREE models listed in FreeModels into ServerStorage folders. Checks each one is
-- free first, deletes every script inside, and skips ones already loaded. Your own house
-- models move to PlaceModels > Old Town > Houses (not deleted).
local function importFreeModels()
	if busy then
		return
	end
	busy = true
	local InsertService = game:GetService("InsertService")
	local MarketplaceService = game:GetService("MarketplaceService")
	local ChangeHistoryService = game:GetService("ChangeHistoryService")
	local list = require(script.Parent.FreeModels:Clone())
	local recording = ChangeHistoryService:TryBeginRecording("RUSH free models")
	local added, skipped, failed = 0, 0, 0
	local function folderAt(path: string): Instance
		local at: Instance = ServerStorage
		for name in string.gmatch(path, "[^/]+") do
			local nextFolder = at:FindFirstChild(name)
			if not nextFolder then
				nextFolder = Instance.new("Folder")
				nextFolder.Name = name
				nextFolder.Parent = at
			end
			at = nextFolder
		end
		return at
	end
	-- FREDO's own abandoned houses are exactly Old Town's run-down look: they move from the
	-- shared HouseModels into PlaceModels > Old Town > Houses (nothing is deleted).
	local shared = ServerStorage:FindFirstChild("HouseModels")
	if shared then
		local oldTown = folderAt("PlaceModels/Old Town/Houses")
		for _, child in shared:GetChildren() do
			if child:GetAttribute("StoreAssetId") == nil then
				child.Parent = oldTown
				print(`[RUSH] Moved your house "{child.Name}" to PlaceModels > Old Town > Houses.`)
			end
		end
	end
	for folderName, ids in list do
		local folder = folderAt(folderName)
		local have = {}
		for _, child in folder:GetChildren() do
			local id = child:GetAttribute("StoreAssetId")
			if id then
				have[id] = true
			end
		end
		for _, id in ids do
			if have[id] then
				skipped += 1
				continue
			end
			local okInfo, info = pcall(function()
				return MarketplaceService:GetProductInfo(id, Enum.InfoType.Asset)
			end)
			local free = okInfo and info and info.IsPublicDomain == true and (info.PriceInRobux == nil or info.PriceInRobux == 0)
			if not free then
				warn(`[RUSH] Skipped {id}: not confirmed free.`)
				failed += 1
				continue
			end
			local okLoad, container = pcall(function()
				return InsertService:LoadAsset(id)
			end)
			if not okLoad or not container then
				warn(`[RUSH] Couldn't load {id} ({info.Name}): {container}`)
				failed += 1
				continue
			end
			local scripts = 0
			for _, d in container:GetDescendants() do
				if d:IsA("LuaSourceContainer") then
					d:Destroy()
					scripts += 1
				end
			end
			-- LoadAsset wraps the asset in a Model; keep one model per asset.
			local children = container:GetChildren()
			local result: Instance
			if #children == 1 and (children[1]:IsA("Model") or children[1]:IsA("BasePart")) then
				result = children[1]
				container:Destroy()
			else
				result = container
			end
			result.Name = info.Name
			result:SetAttribute("StoreAssetId", id)
			result:SetAttribute("StoreCreator", info.Creator and info.Creator.Name or "")
			result.Parent = folder
			added += 1
			print(`[RUSH] {folderName}: added "{info.Name}" ({id}), {scripts} scripts removed.`)
		end
	end
	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end
	busy = false
	print(`[RUSH] Free models: {added} added, {skipped} already there, {failed} skipped. Press Ctrl+S to keep them.`)
end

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
		if Kit.loadPlaceModels then
			Kit.loadPlaceModels(ServerStorage:FindFirstChild("PlaceModels"))
		end
		if Kit.loadShopTemplates then
			Kit.loadShopTemplates(ServerStorage:FindFirstChild("ShopModels"))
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
importButton.Click:Connect(function()
	importButton:SetActive(false)
	importFreeModels()
end)
hideButton.Click:Connect(function()
	hideButton:SetActive(false)
	hide()
	print("[RUSH] Island preview removed.")
end)
