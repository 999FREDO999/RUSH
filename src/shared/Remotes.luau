--!strict
-- The messages the server and players' devices send each other.
-- The server creates them; clients wait for them to appear.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NAMES = {
	-- Client -> server
	"Fire", -- (targetPosition: Vector3) the equipped weapon fires toward this point
	"Reload", -- () reload the equipped gun
	"DropJump", -- () jump out of the flyover
	"ReturnToHub", -- () leave the match early and go back to the hub
	"QueueJoin", -- () join the matchmaking queue (hub)
	"QueueLeave", -- () leave the matchmaking queue (hub)
	"Equip", -- (category: "Outfit" | "Backpack" | "GunSkin" | "Breaker", id: string) pick a look in the Locker
	"Buy", -- (category: string, id: string, withPoints: boolean?) buy a Store item
	"BuyCoins", -- (pack: number) buy coins with Robux (Config.Economy.CoinPacks)
	"PreviewLook", -- (category: "Outfit" | "Backpack" | nil, id: string?) try on a Store item on your stage; nil stops
	"Favourite", -- (category: string, id: string) star or unstar an owned item in the Locker
	"BuyLockpick", -- (withPoints: boolean) buy one lockpick with coins, or with Rush Points
	"BuyPoints", -- (pack: number) buy Rush Points with Robux (Config.Economy.PointPacks)
	"SetAttachment", -- (gun: string, slot: string, id: string?) Gunsmith: fit an unlocked attachment, nil = stock
	"BuyAttachment", -- (gun: string, id: string) Gunsmith: unlock an attachment early with coins
	"BuyAttachments", -- (gun: string, ids: { string }) Gunsmith: buy every previewed attachment at once
	"BuySet", -- (setId: string, withRobux: boolean?) buy every piece of this week's set you don't own, at the set price
	"SetEmoteSlot", -- (slot: number 1-6, id: string?) Locker: put an owned emote in one of your six emote slots

	-- Server -> client
	"Tracer", -- (from: Vector3, hits: {Vector3}) draw bullet lines
	"HitMarker", -- (damage: number, headshot: boolean, eliminated: boolean)
	"KillFeed", -- (text: string)
	"Announce", -- (text: string, seconds: number?) big message in the middle of the screen
	"Toast", -- (text: string) small message for one player
	"MatchResult", -- (result: {Placement, Kills, Won, WinnerName, Coins, XP})
}

local Remotes = {}

local folder: Folder
if RunService:IsServer() then
	local existing = ReplicatedStorage:FindFirstChild("Remotes")
	if existing then
		folder = existing :: Folder
	else
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	end
	for _, name in NAMES do
		if not folder:FindFirstChild(name) then
			local remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
	end
else
	folder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
end

function Remotes.get(name: string): RemoteEvent
	if RunService:IsServer() then
		return folder:FindFirstChild(name) :: RemoteEvent
	end
	return folder:WaitForChild(name) :: RemoteEvent
end

return Remotes
