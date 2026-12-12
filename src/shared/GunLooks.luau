--!strict
-- FREDO's own weapon models (free Creator Store models) for the lobby previews: the Locker,
-- the Store and the Gunsmith bench. They live in the repo as assets/GunModels/<ItemId>.rbxm
-- (Sparrow, Ranger, Thumper, Breaker), exported from RUSH-Match's ServerStorage > GunModels,
-- which stays the master copy. Rojo puts them in ReplicatedStorage > GunModels in the lobby.
--
-- Fitting is shared with the match (shared/GunFacing), so a gun looks the same in both
-- places: its barrel end and top are worked out from the model's shape, it's scaled to the
-- weapon's length and faces -Z. "Flip" / "UpsideDown" attributes on a model turn it by hand.
-- If a model is missing, callers fall back to the built-in looks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GunFacing = require(script.Parent.GunFacing)

local GunLooks = {}

-- Same lookup as the match (WeaponModels.customFor): the exact name at any depth first, then
-- a name containing one of these words, so "Pistol", "AK rifle" or "Shotgun" work too.
GunLooks.Aliases = {
	Sparrow = { "sparrow", "pistol", "handgun", "glock", "revolver", "usp", "deagle", "m1911", "1911" },
	Ranger = { "ranger", "rifle", "ar", "ak", "m4", "assault", "scar", "m16" },
	Thumper = { "thumper", "shotgun", "pump", "spas", "remington", "870" },
	Breaker = { "breaker", "melee", "axe", "pickaxe", "hammer", "crowbar", "bat" },
} :: { [string]: { string } }

function GunLooks.template(itemId: string): Instance?
	local folder = ReplicatedStorage:FindFirstChild("GunModels")
	if not folder then
		return nil
	end
	local wanted = string.lower(itemId)
	for _, d in folder:GetDescendants() do
		if (d:IsA("Model") or d:IsA("Tool") or d:IsA("BasePart")) and string.lower(d.Name) == wanted then
			return d
		end
	end
	local aliases: { string } = GunLooks.Aliases[itemId] or {}
	for _, d in folder:GetDescendants() do
		if d:IsA("Model") or d:IsA("Tool") or (d:IsA("BasePart") and not d:FindFirstAncestorOfClass("Model") and not d:FindFirstAncestorOfClass("Tool")) then
			local cleaned = string.gsub(string.lower(d.Name), "[^%a%d]", " ")
			local name = " " .. cleaned .. " "
			for _, alias in aliases do
				if string.find(name, " " .. alias, 1, true) then
					return d
				end
			end
		end
	end
	return nil
end

function GunLooks.has(itemId: string): boolean
	return GunLooks.template(itemId) ~= nil
end

-- A copy of the model, scripts removed, physics off, `length` studs long along its barrel and
-- placed along `frame`'s Z axis (front toward -Z, top toward +Y), centred on `frame`.
-- Parts are anchored; weld them yourself if they should follow something.
function GunLooks.place(itemId: string, length: number, frame: CFrame): Model?
	local template = GunLooks.template(itemId)
	if not template then
		return nil
	end
	-- Same fitting as the match (shared/GunFacing): barrel end and top side found from the
	-- model's shape, so it faces -Z with its top up whichever way it was built.
	local model, gunFrame = GunFacing.fit(template, length, itemId == "Breaker")
	if not (model and gunFrame) then
		return nil
	end
	model:PivotTo(frame * gunFrame:ToObjectSpace(model:GetPivot()))
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Massless = true
			p.CastShadow = false
		end
	end
	model.Name = "CustomLook"
	return model
end

-- Welds every part of a placed model to `to` and unanchors it, so it follows that part.
function GunLooks.weldTo(model: Model, to: BasePart)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = to
			weld.Part1 = d
			weld.Parent = d
			d.Anchored = false
		end
	end
end

return GunLooks
