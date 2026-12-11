--!strict
-- FREDO's own weapon models (free Creator Store models) for the lobby previews: the Locker,
-- the Store and the Gunsmith bench. They live in the repo as assets/GunModels/<ItemId>.rbxm
-- (Sparrow, Ranger, Thumper, Breaker), exported from RUSH-Match's ServerStorage > GunModels,
-- which stays the master copy. Rojo puts them in ReplicatedStorage > GunModels in the lobby.
--
-- Fitting follows the match's rule (WeaponModels.attachCustom), so a gun looks the same in
-- both places: the model's longest side runs along the weapon (Z, muzzle or head toward -Z),
-- it's scaled to the weapon's length, and a "Flip" attribute on the model turns it around.
-- If a model is missing, callers fall back to the built-in looks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GunLooks = {}

function GunLooks.template(itemId: string): Instance?
	local folder = ReplicatedStorage:FindFirstChild("GunModels")
	return folder and folder:FindFirstChild(itemId)
end

function GunLooks.has(itemId: string): boolean
	return GunLooks.template(itemId) ~= nil
end

-- A copy of the model, scripts removed, physics off, its longest side `length` studs long and
-- placed so that side runs along `frame`'s Z axis (front toward -Z), centred on `frame`.
-- Parts are anchored; weld them yourself if they should follow something.
function GunLooks.place(itemId: string, length: number, frame: CFrame): Model?
	local template = GunLooks.template(itemId)
	if not template then
		return nil
	end
	local copy = template:Clone()
	for _, d in copy:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	local model: Model
	if copy:IsA("Model") then
		model = copy
	elseif copy:IsA("BasePart") then
		model = Instance.new("Model")
		copy.Parent = model
	else
		copy:Destroy()
		return nil
	end
	local parts: { BasePart } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	if #parts == 0 then
		model:Destroy()
		return nil
	end
	local _, size = model:GetBoundingBox()
	local longest = math.max(size.X, size.Y, size.Z)
	if longest < 0.01 then
		model:Destroy()
		return nil
	end
	model:ScaleTo(model:GetScale() * length / longest)
	local box, scaled = model:GetBoundingBox()
	local turn = if scaled.X >= scaled.Y and scaled.X >= scaled.Z then CFrame.Angles(0, math.rad(90), 0)
		elseif scaled.Y >= scaled.Z then CFrame.Angles(math.rad(90), 0, 0)
		else CFrame.identity
	if template:GetAttribute("Flip") == true then
		turn = CFrame.Angles(0, math.pi, 0) * turn
	end
	local offset = box:ToObjectSpace(model:GetPivot())
	model:PivotTo(frame * turn * offset)
	for _, p in parts do
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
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
