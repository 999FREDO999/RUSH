--!strict
-- The Locker and Store on the server: loads each player's saved data, equips looks,
-- sells Store items for coins or Rush Points, and sells Rush Points and coins for Robux
-- (Developer Products).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Gunsmith = require(ReplicatedStorage.Shared.Gunsmith)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local Shop = {}

local toastRemote = Remotes.get("Toast")
local dirty: { [Player]: boolean } = {}
local busy: { [Player]: boolean } = {}

local function toast(player: Player, message: string)
	toastRemote:FireClient(player, message)
end

local function changed(player: Player)
	PlayerData.publish(player)
	dirty[player] = true
end

local function equip(player: Player, category: any, id: any)
	local data = PlayerData.get(player)
	if not data or type(category) ~= "string" or type(id) ~= "string" then
		return
	end
	if not Cosmetics.owns(data.Owned, category, id) then
		return
	end
	data.Equipped[category] = id
	changed(player)
end

-- Puts an owned emote in one of the six emote slots (nil or "" empties it). An emote can
-- only sit in one slot, so it moves out of any other.
local function setEmoteSlot(player: Player, slot: any, id: any)
	local data = PlayerData.get(player)
	if not data or type(slot) ~= "number" or slot ~= math.floor(slot) or slot < 1 or slot > #data.EmoteSlots then
		return
	end
	if id == nil then
		id = ""
	end
	if type(id) ~= "string" or (id ~= "" and not Cosmetics.owns(data.Owned, "Emote", id)) then
		return
	end
	for i, other in data.EmoteSlots do
		if other == id and id ~= "" then
			data.EmoteSlots[i] = ""
		end
	end
	data.EmoteSlots[slot] = id
	if slot == 1 and id ~= "" then
		data.Equipped.Emote = id
	end
	changed(player)
end

-- withPoints: pay with Rush Points (items priced in both, like Legendary ones, let the
-- player choose; items with only one price use that one).
local function buy(player: Player, category: any, id: any, withPoints: any)
	local data = PlayerData.get(player)
	if not data or busy[player] or type(category) ~= "string" or type(id) ~= "string" then
		return
	end
	local item = Cosmetics.find(category, id)
	if not item or not (item.Price or item.PricePoints) then
		return
	end
	if Cosmetics.owns(data.Owned, category, id) then
		toast(player, "You already own that.")
		return
	end
	if not Cosmetics.inShop(workspace:GetServerTimeNow(), category, id) then
		toast(player, "That item has left the Store.")
		return
	end
	local payPoints = item.PricePoints ~= nil and (withPoints == true or item.Price == nil)
	if payPoints then
		if data.Points < item.PricePoints then
			toast(player, `You need {item.PricePoints - data.Points} more Rush Points.`)
			return
		end
		data.Points -= item.PricePoints
	else
		if data.Coins < item.Price then
			toast(player, `You need {item.Price - data.Coins} more coins. Earn them in matches, or buy them in the Store.`)
			return
		end
		data.Coins -= item.Price
	end
	data.Owned[`{category}:{id}`] = true
	data.Equipped[category] = id
	changed(player)
	toast(player, `{item.Name} is yours, and it's equipped.`)
	busy[player] = true
	PlayerData.save(player)
	dirty[player] = nil
	busy[player] = nil
end

-- Feature of the Week: buys every piece of this week's set you don't own yet, for the set price.
local function buySet(player: Player, setId: any)
	local data = PlayerData.get(player)
	if not data or busy[player] or type(setId) ~= "string" then
		return
	end
	local set = Cosmetics.weeklySet(workspace:GetServerTimeNow())
	if not set or set.Id ~= setId then
		toast(player, "That set has left the Store.")
		return
	end
	local price = Cosmetics.setPrice(set, data.Owned)
	if not price then
		toast(player, "You already own the whole set.")
		return
	end
	if data.Coins < price then
		toast(player, `You need {price - data.Coins} more coins. Earn them in matches, or buy them in the Store.`)
		return
	end
	data.Coins -= price
	for _, piece in Cosmetics.setItems(set) do
		if piece.Item.Price and not Cosmetics.owns(data.Owned, piece.Category, piece.Id) then
			data.Owned[`{piece.Category}:{piece.Id}`] = true
			if piece.Category ~= "Emote" then
				data.Equipped[piece.Category] = piece.Id
			end
		end
	end
	changed(player)
	toast(player, `The {set.Name} set is yours, and it's equipped.`)
	busy[player] = true
	PlayerData.save(player)
	dirty[player] = nil
	busy[player] = nil
end

-- Stars or unstars an item you own (Locker favourites).
local function favourite(player: Player, category: any, id: any)
	local data = PlayerData.get(player)
	if not data or type(category) ~= "string" or type(id) ~= "string" then
		return
	end
	if not Cosmetics.find(category, id) or not Cosmetics.owns(data.Owned, category, id) then
		return
	end
	local itemKey = `{category}:{id}`
	if data.Favourites[itemKey] then
		data.Favourites[itemKey] = nil
	else
		data.Favourites[itemKey] = true
	end
	changed(player)
end

-- Gunsmith: puts an unlocked attachment on a gun (id nil = back to stock for that slot).
local function setAttachment(player: Player, gunId: any, slot: any, id: any)
	local data = PlayerData.get(player)
	if not data or not Gunsmith.isGun(gunId) or type(slot) ~= "string" or not table.find(Gunsmith.Slots, slot) then
		return
	end
	local build: { [string]: string } = data.Builds[gunId] or {}
	if id == nil then
		build[slot] = nil
	else
		local attachment = Gunsmith.find(id)
		if not attachment or attachment.Slot ~= slot or not Gunsmith.unlocked(data.GunUnlocks, data.Mastery, gunId, id) then
			return
		end
		build[slot] = id
	end
	data.Builds[gunId] = build
	changed(player)
end

-- Gunsmith: unlocks an attachment for one gun early, with coins.
local function buyAttachment(player: Player, gunId: any, id: any)
	local data = PlayerData.get(player)
	if not data or busy[player] or not Gunsmith.isGun(gunId) then
		return
	end
	local attachment = Gunsmith.find(id)
	if not attachment then
		return
	end
	if Gunsmith.unlocked(data.GunUnlocks, data.Mastery, gunId, attachment.Id) then
		toast(player, "You already have that.")
		return
	end
	if data.Coins < attachment.Coins then
		toast(player, `You need {attachment.Coins - data.Coins} more coins.`)
		return
	end
	data.Coins -= attachment.Coins
	data.GunUnlocks[`{gunId}:{attachment.Id}`] = true
	local build: { [string]: string } = data.Builds[gunId] or {}
	build[attachment.Slot] = attachment.Id
	data.Builds[gunId] = build
	changed(player)
	toast(player, `{attachment.Name} unlocked and fitted.`)
	busy[player] = true
	PlayerData.save(player)
	dirty[player] = nil
	busy[player] = nil
end

-- Gunsmith: buys every attachment the player previewed on one gun at once (one per slot),
-- for their total price, and fits them all. All or nothing.
local function buyAttachments(player: Player, gunId: any, ids: any)
	local data = PlayerData.get(player)
	if not data or busy[player] or not Gunsmith.isGun(gunId) or type(ids) ~= "table" or #ids > #Gunsmith.Slots then
		return
	end
	local toBuy = {}
	local slots: { [string]: boolean } = {}
	local total = 0
	for _, id in ids do
		local attachment = Gunsmith.find(id)
		if not attachment or slots[attachment.Slot] then
			return
		end
		slots[attachment.Slot] = true
		if not Gunsmith.unlocked(data.GunUnlocks, data.Mastery, gunId, attachment.Id) then
			table.insert(toBuy, attachment)
			total += attachment.Coins
		end
	end
	if #toBuy == 0 then
		return
	end
	if data.Coins < total then
		toast(player, `You need {total - data.Coins} more coins.`)
		return
	end
	data.Coins -= total
	local build: { [string]: string } = data.Builds[gunId] or {}
	for _, attachment in toBuy do
		data.GunUnlocks[`{gunId}:{attachment.Id}`] = true
		build[attachment.Slot] = attachment.Id
	end
	data.Builds[gunId] = build
	changed(player)
	toast(player, if #toBuy == 1 then `{toBuy[1].Name} unlocked and fitted.` else `{#toBuy} attachments unlocked and fitted.`)
	busy[player] = true
	PlayerData.save(player)
	dirty[player] = nil
	busy[player] = nil
end

-- Buys one lockpick with coins, or with Rush Points.
local function buyLockpick(player: Player, withPoints: any)
	local data = PlayerData.get(player)
	if not data or busy[player] then
		return
	end
	local deal = Config.Economy.Lockpick
	if data.Lockpicks >= deal.MaxOwned then
		toast(player, `You can carry up to {deal.MaxOwned} lockpicks. Use some in a match first.`)
		return
	end
	if withPoints == true then
		if data.Points < deal.Points then
			toast(player, `You need {deal.Points - data.Points} more Rush Points.`)
			return
		end
		data.Points -= deal.Points
	else
		if data.Coins < deal.Coins then
			toast(player, `You need {deal.Coins - data.Coins} more coins.`)
			return
		end
		data.Coins -= deal.Coins
	end
	data.Lockpicks += 1
	changed(player)
	toast(player, `+1 lockpick. You have {data.Lockpicks}.`)
	busy[player] = true
	PlayerData.save(player)
	dirty[player] = nil
	busy[player] = nil
end

-- Opens Roblox's purchase window for a Robux pack (Rush Points or coins).
local function promptPack(player: Player, pack: any)
	if not pack then
		return
	end
	if pack.ProductId == 0 then
		toast(player, "Robux packs go on sale once the game is published and the packs are set up.")
		return
	end
	MarketplaceService:PromptProductPurchase(player, pack.ProductId)
end

local function buyCoins(player: Player, packIndex: any)
	promptPack(player, if type(packIndex) == "number" then Config.Economy.CoinPacks[packIndex] else nil)
end

local function buyPoints(player: Player, packIndex: any)
	promptPack(player, if type(packIndex) == "number" then Config.Economy.PointPacks[packIndex] else nil)
end

-- Feature of the Week for Robux: one Developer Product that always gives the current week's set.
local function buySetRobux(player: Player, setId: any)
	local set = Cosmetics.weeklySet(workspace:GetServerTimeNow())
	if not set or set.Id ~= setId then
		toast(player, "That set has left the Store.")
		return
	end
	local data = PlayerData.get(player)
	if data and not Cosmetics.setPrice(set, data.Owned) then
		toast(player, "You already own the whole set.")
		return
	end
	promptPack(player, Config.Economy.WeeklySetPack)
end

-- Gives this week's set (Robux purchase). True if there was anything to give.
local function grantSet(player: Player, data: any): boolean
	local set = Cosmetics.weeklySet(workspace:GetServerTimeNow())
	if not set then
		return false
	end
	for _, piece in Cosmetics.setItems(set) do
		data.Owned[`{piece.Category}:{piece.Id}`] = true
		if piece.Category ~= "Emote" then
			data.Equipped[piece.Category] = piece.Id
		end
	end
	return true
end

-- Finds what a Developer Product gives: (rush points, coins).
local function packFor(productId: number): (number, number)
	for _, pack in Config.Economy.PointPacks do
		if pack.ProductId ~= 0 and pack.ProductId == productId then
			return pack.Points, 0
		end
	end
	for _, pack in Config.Economy.CoinPacks do
		if pack.ProductId ~= 0 and pack.ProductId == productId then
			return 0, pack.Coins
		end
	end
	return 0, 0
end

-- Gives Rush Points or coins after a Robux purchase. Roblox keeps asking until we say it's
-- granted, and the receipt is saved so the same purchase never counts twice.
local function processReceipt(receipt: any): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local data = player and PlayerData.get(player)
	if not player or not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local receiptId = tostring(receipt.PurchaseId)
	if data.Receipts[receiptId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local setPack = Config.Economy.WeeklySetPack
	if setPack.ProductId ~= 0 and receipt.ProductId == setPack.ProductId then
		if not grantSet(player, data) then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		data.Receipts[receiptId] = true
		PlayerData.publish(player)
		if PlayerData.save(player) then
			dirty[player] = nil
			toast(player, "This week's set is yours. Thank you!")
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		data.Receipts[receiptId] = nil
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local points, coins = packFor(receipt.ProductId)
	if points == 0 and coins == 0 then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	data.Points += points
	data.Coins += coins
	data.Receipts[receiptId] = true
	PlayerData.publish(player)
	if PlayerData.save(player) then
		dirty[player] = nil
		toast(player, if points > 0 then `+{points} Rush Points. Thank you!` else `+{coins} coins. Thank you!`)
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	-- Not saved: undo, and Roblox will try again later.
	data.Points -= points
	data.Coins -= coins
	data.Receipts[receiptId] = nil
	PlayerData.publish(player)
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

-- Loads a player's data. The lobby stage waits for this before dressing the character.
function Shop.loadPlayer(player: Player)
	PlayerData.load(player)
end

function Shop.init()
	Remotes.get("Equip").OnServerEvent:Connect(equip)
	Remotes.get("SetEmoteSlot").OnServerEvent:Connect(setEmoteSlot)
	Remotes.get("Buy").OnServerEvent:Connect(buy)
	Remotes.get("BuySet").OnServerEvent:Connect(function(player, setId: any, withRobux: any)
		if withRobux == true then
			buySetRobux(player, setId)
		else
			buySet(player, setId)
		end
	end)
	Remotes.get("BuyCoins").OnServerEvent:Connect(buyCoins)
	Remotes.get("BuyPoints").OnServerEvent:Connect(buyPoints)
	Remotes.get("BuyLockpick").OnServerEvent:Connect(buyLockpick)
	Remotes.get("Favourite").OnServerEvent:Connect(favourite)
	Remotes.get("SetAttachment").OnServerEvent:Connect(setAttachment)
	Remotes.get("BuyAttachment").OnServerEvent:Connect(buyAttachment)
	Remotes.get("BuyAttachments").OnServerEvent:Connect(buyAttachments)
	MarketplaceService.ProcessReceipt = processReceipt

	Players.PlayerRemoving:Connect(function(player)
		PlayerData.save(player)
		PlayerData.release(player)
		dirty[player] = nil
		busy[player] = nil
	end)
	game:BindToClose(function()
		for _, player in Players:GetPlayers() do
			task.spawn(PlayerData.save, player)
		end
		task.wait(3)
	end)
	-- Save changed players every minute, so a crash loses little.
	task.spawn(function()
		while true do
			task.wait(60)
			for player in dirty do
				dirty[player] = nil
				task.spawn(PlayerData.save, player)
			end
		end
	end)
end

return Shop
