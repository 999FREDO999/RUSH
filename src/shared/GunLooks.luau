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

-- Some free models carry a second, offset copy of every part (FREDO's H&K USP does: the
-- bench showed two pistols / a floating barrel). Finds pairs of identical parts that are all
-- shifted by the same amount and drops the copy that isn't lined up with the Handle.
local function signature(part: BasePart): string
	local mesh = if part:IsA("MeshPart") then part.MeshId else ""
	local size = part.Size
	return string.format("%s|%s|%.2f|%.2f|%.2f|%s", part.ClassName, part.Name, size.X, size.Y, size.Z, mesh)
end

local function removeDuplicateCopy(root: Instance)
	local groups: { [string]: { BasePart } } = {}
	local total = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			total += 1
			local key = signature(d)
			groups[key] = groups[key] or {}
			table.insert(groups[key], d)
		end
	end
	-- Count how often each shift between two identical parts turns up.
	local votes: { [string]: { Count: number, Shift: Vector3 } } = {}
	for _, list in groups do
		if #list == 2 then
			local shift = list[2].Position - list[1].Position
			if shift.Magnitude > 0.05 then
				local key = string.format("%.1f,%.1f,%.1f", shift.X, shift.Y, shift.Z)
				votes[key] = votes[key] or { Count = 0, Shift = shift }
				votes[key].Count += 1
			end
		end
	end
	local best: { Count: number, Shift: Vector3 }? = nil
	for _, vote in votes do
		if not best or vote.Count > best.Count then
			best = vote
		end
	end
	if not best or best.Count < 3 or best.Count * 2 < total * 0.6 then
		return
	end
	local shift = best.Shift
	local handle = root:FindFirstChild("Handle")
	local firstCopy: { BasePart } = {}
	local secondCopy: { BasePart } = {}
	for _, list in groups do
		if #list == 2 then
			local d = list[2].Position - list[1].Position
			if (d - shift).Magnitude < 0.08 then
				table.insert(firstCopy, list[1])
				table.insert(secondCopy, list[2])
			end
		end
	end
	-- Keep the copy that sits on the Handle (the part the hand holds).
	local drop = secondCopy
	if handle and handle:IsA("BasePart") then
		local function nearest(copy: { BasePart }): number
			local closest = math.huge
			for _, part in copy do
				if part ~= handle then
					closest = math.min(closest, (part.Position - handle.Position).Magnitude)
				end
			end
			return closest
		end
		if nearest(secondCopy) < nearest(firstCopy) then
			drop = firstCopy
		end
	end
	for _, part in drop do
		if part ~= handle then
			part:Destroy()
		end
	end
end

-- Cleaned copies of templates (kept, so the shape analysis is only done once per model).
local cleaned: { [Instance]: Instance } = {}
local function cleanTemplate(template: Instance): Instance
	local copy = cleaned[template]
	if copy then
		return copy
	end
	local ok, result = pcall(function()
		local clone = template:Clone()
		removeDuplicateCopy(clone)
		return clone
	end)
	local final: Instance = if ok and result then result :: Instance else template
	cleaned[template] = final
	return final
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
	local model, gunFrame = GunFacing.fit(cleanTemplate(template), length, itemId == "Breaker")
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
