--!strict
-- Works out which way one of FREDO's own weapon models faces, so it can be turned to face
-- forward no matter how it was built. Used by the match (WeaponModels) and the lobby
-- (GunLooks), so a model sits the same way in both.
--
-- How it decides, once per model (the answer is remembered):
--   1. The tightest box round the model gives its length (the longest side).
--   2. A copy is put far away for a moment and probed with rays, which gives the shape along
--      the length: a gun's barrel end is thin and its grip/stock end is big. (For melee it's
--      the other way round: the head is the big end.) Parts named Muzzle, Barrel, Flash,
--      FirePoint... win over the shape, and Stock/Butt count as the back.
--   3. Of the two short sides, the taller one is up and down. The barrel sits above the grip
--      and magazine, so the side the barrel end leans to is "up".
-- If FREDO still sees one the wrong way, two attributes on the model fix it by hand:
--   Flip = true (turns it front to back), UpsideDown = true (turns it over).

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GunFacing = {}

local NL = 32 -- slices along the length
local NC = 12 -- cells across each short side

local FRONT_WORDS = { "muzzle", "barrel", "flash", "firepoint", "firepart", "shootpart", "nozzle", "suppressor", "silencer" }
local BACK_WORDS = { "stock", "butt" }
local TOP_WORDS = { "aimpart", "sight", "scope", "iron", "rail" }
local BOTTOM_WORDS = { "mag", "trigger" }

type Info = {
	Rel: CFrame, -- the gun frame (front = -Z, up = +Y, at the box centre) relative to the model's pivot
	Hold: CFrame?, -- for Tools: where the hand holds it (Handle * Grip), relative to the pivot
	Length: number, -- the model's length (studs, unscaled)
	How: string,
}

local cache: { [Instance]: Info } = setmetatable({}, { __mode = "k" }) :: any

-- A copy of the template as a Model, scripts removed. Works for Models, Tools and lone parts.
function GunFacing.wrap(template: Instance): Model?
	local copy = template:Clone()
	for _, d in copy:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	if copy:IsA("Model") then
		return copy
	end
	if copy:IsA("BasePart") or copy:IsA("Tool") or copy:IsA("Folder") then
		local model = Instance.new("Model")
		model.Name = copy.Name
		if copy:IsA("BasePart") then
			copy.Parent = model
		else
			for _, child in copy:GetChildren() do
				child.Parent = model
			end
			copy:Destroy()
		end
		local first = model:FindFirstChildWhichIsA("BasePart", true)
		if not first then
			model:Destroy()
			return nil
		end
		model.WorldPivot = first.CFrame
		return model
	end
	copy:Destroy()
	return nil
end

local function partsOf(model: Model): { BasePart }
	local parts = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	return parts
end

-- The tightest box round the parts, trying the pivot's turn and the biggest parts' turns.
local function bestBox(parts: { BasePart }, pivot: CFrame): (CFrame, Vector3)
	-- Candidate turns: the world's axes, the pivot's, and every part's own (most guns are
	-- built from parts lined up with the gun, even if a few odd pieces are tilted).
	local turns = { CFrame.identity, pivot.Rotation }
	for _, p in parts do
		if #turns >= 80 then
			break
		end
		local r = p.CFrame.Rotation
		local seen = false
		for _, t in turns do
			if math.abs(t.XVector:Dot(r.XVector)) > 0.999 and math.abs(t.YVector:Dot(r.YVector)) > 0.999 then
				seen = true
				break
			end
		end
		if not seen then
			table.insert(turns, r)
		end
	end
	local bestFrame, bestSize, bestVolume = pivot, Vector3.one, math.huge
	for _, turn in turns do
		local lo = Vector3.new(math.huge, math.huge, math.huge)
		local hi = -lo
		for _, p in parts do
			local h = p.Size / 2
			for _, c in { Vector3.new(1, 1, 1), Vector3.new(1, 1, -1), Vector3.new(1, -1, 1), Vector3.new(1, -1, -1), Vector3.new(-1, 1, 1), Vector3.new(-1, 1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, -1, -1) } do
				local v = turn:PointToObjectSpace(p.CFrame:PointToWorldSpace(h * c))
				lo = lo:Min(v)
				hi = hi:Max(v)
			end
		end
		local size = hi - lo
		local volume = math.max(size.X, 0.01) * math.max(size.Y, 0.01) * math.max(size.Z, 0.01)
		if volume < bestVolume * 0.98 then
			bestVolume = volume
			bestSize = size
			bestFrame = turn + turn:PointToWorldSpace((lo + hi) / 2)
		end
	end
	return bestFrame, bestSize
end

local function sign(x: number): number
	return if x < 0 then -1 else 1
end

local function hasWord(name: string, words: { string }): boolean
	local lower = string.lower(name)
	for _, w in words do
		if string.find(lower, w, 1, true) then
			return true
		end
	end
	return false
end

local function analyse(template: Instance, melee: boolean): Info?
	local model = GunFacing.wrap(template)
	if not model then
		return nil
	end
	local parts = partsOf(model)
	if #parts == 0 then
		model:Destroy()
		return nil
	end
	-- Probe a copy far away from everything. It's removed again before the frame ends.
	local pivot = model:GetPivot()
	local away = CFrame.new(0, 30000, 0) * pivot.Rotation
	model:PivotTo(away)
	for _, p in parts do
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = true
	end
	model.Parent = Workspace

	local box, size = bestBox(parts, away)
	local axes = { box.XVector, box.YVector, box.ZVector }
	local sizes = { size.X, size.Y, size.Z }
	local li = 1
	for i = 2, 3 do
		if sizes[i] > sizes[li] then
			li = i
		end
	end
	local ai = if li == 1 then 2 else 1
	local bi = 6 - li - ai
	local L, A, B = axes[li], axes[ai], axes[bi]
	local sL, sA, sB = math.max(sizes[li], 0.01), math.max(sizes[ai], 0.01), math.max(sizes[bi], 0.01)
	local c = box.Position
	local cl, ca, cb = sL / NL, sA / NC, sB / NC

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { model }

	-- For each (slice, cell) cast across one short side from both ends: the gap between the
	-- two hits is solid. Gives the model's outline seen from two sides.
	local function across(l: number, other: Vector3, o: number, dir: Vector3, s: number): (number?, number?)
		local pad = 0.5 + s * 0.1
		local base = c + L * l + other * o
		local r1 = Workspace:Raycast(base + dir * (s / 2 + pad), -dir * (s + 2 * pad), params)
		local r2 = Workspace:Raycast(base - dir * (s / 2 + pad), dir * (s + 2 * pad), params)
		if not (r1 and r2) then
			return nil, nil
		end
		local hi = (r1.Position - c):Dot(dir)
		local lo = (r2.Position - c):Dot(dir)
		if hi < lo then
			return nil, nil
		end
		return lo, hi
	end
	local spanA: { [number]: { [number]: { number } } } = {} -- [i][k] = {lo, hi} along A
	local spanB: { [number]: { [number]: { number } } } = {} -- [i][j] = {lo, hi} along B
	local hits = 0
	for i = 1, NL do
		local l = -sL / 2 + (i - 0.5) * cl
		spanA[i], spanB[i] = {}, {}
		for k = 1, NC do
			local lo, hi = across(l, B, -sB / 2 + (k - 0.5) * cb, A, sA)
			if lo and hi then
				spanA[i][k] = { lo, hi }
				hits += 1
			end
		end
		for j = 1, NC do
			local lo, hi = across(l, A, -sA / 2 + (j - 0.5) * ca, B, sB)
			if lo and hi then
				spanB[i][j] = { lo, hi }
				hits += 1
			end
		end
	end

	-- Solid cells: inside both outlines (rays), or inside a part's box when the rays saw
	-- nothing useful (e.g. a single mesh with box collision).
	local function gridFromRays(): { [number]: { [number]: { [number]: boolean } } }
		local g = {}
		for i = 1, NL do
			g[i] = {}
			for j = 1, NC do
				g[i][j] = {}
				local a = -sA / 2 + (j - 0.5) * ca
				for k = 1, NC do
					local b = -sB / 2 + (k - 0.5) * cb
					local sa, sb = spanA[i][k], spanB[i][j]
					g[i][j][k] = sa ~= nil
						and sb ~= nil
						and a >= sa[1] - ca / 2
						and a <= sa[2] + ca / 2
						and b >= sb[1] - cb / 2
						and b <= sb[2] + cb / 2
				end
			end
		end
		return g
	end
	local function gridFromParts(): { [number]: { [number]: { [number]: boolean } } }
		local g = {}
		local half = Vector3.new(1, 1, 1) * (math.max(cl, ca, cb) / 2)
		for i = 1, NL do
			g[i] = {}
			local l = -sL / 2 + (i - 0.5) * cl
			for j = 1, NC do
				g[i][j] = {}
				local a = -sA / 2 + (j - 0.5) * ca
				for k = 1, NC do
					local b = -sB / 2 + (k - 0.5) * cb
					local point = c + L * l + A * a + B * b
					local solid = false
					for _, p in parts do
						local v = p.CFrame:PointToObjectSpace(point):Abs()
						local h = p.Size / 2 + half
						if v.X <= h.X and v.Y <= h.Y and v.Z <= h.Z then
							solid = true
							break
						end
					end
					g[i][j][k] = solid
				end
			end
		end
		return g
	end
	local function fill(g): number
		local n = 0
		for i = 1, NL do
			for j = 1, NC do
				for k = 1, NC do
					if g[i][j][k] then
						n += 1
					end
				end
			end
		end
		return n / (NL * NC * NC)
	end

	local how = "shape"
	local grid = gridFromRays()
	local f = fill(grid)
	if hits == 0 or f > 0.8 or f == 0 then
		local g2 = gridFromParts()
		local f2 = fill(g2)
		if f2 > 0 and (f == 0 or f2 < f) then
			grid, f = g2, f2
			how = "parts"
		end
	end

	-- Which short side is up and down: the one the solid cells spread further along.
	local jmin, jmax, kmin, kmax = math.huge, -math.huge, math.huge, -math.huge
	for i = 1, NL do
		for j = 1, NC do
			for k = 1, NC do
				if grid[i][j][k] then
					jmin, jmax = math.min(jmin, j), math.max(jmax, j)
					kmin, kmax = math.min(kmin, k), math.max(kmax, k)
				end
			end
		end
	end
	local extA = if jmax >= jmin then (jmax - jmin + 1) * ca else sA
	local extB = if kmax >= kmin then (kmax - kmin + 1) * cb else sB
	local vIsA = extA >= extB
	local V = if vIsA then A else B
	local extV = if vIsA then extA else extB

	-- Per slice: how much is solid, and where it sits up and down.
	local count, sumV = {}, {}
	local imin, imax = math.huge, -math.huge
	local total, totalV = 0, 0
	for i = 1, NL do
		count[i], sumV[i] = 0, 0
		for j = 1, NC do
			for k = 1, NC do
				if grid[i][j][k] then
					local v = if vIsA then -sA / 2 + (j - 0.5) * ca else -sB / 2 + (k - 0.5) * cb
					count[i] += 1
					sumV[i] += v
				end
			end
		end
		if count[i] > 0 then
			imin, imax = math.min(imin, i), math.max(imax, i)
			total += count[i]
			totalV += sumV[i]
		end
	end

	-- Which end is the front.
	local muzzle = -1 -- -1 = the -L end
	local frontKnown = false
	local nameSum = 0
	for _, d in model:GetDescendants() do
		local pos: Vector3? = nil
		if d:IsA("BasePart") then
			pos = d.Position
		elseif d:IsA("Attachment") then
			pos = d.WorldPosition
		end
		if pos then
			local along = (pos - c):Dot(L) / sL
			if hasWord(d.Name, FRONT_WORDS) then
				nameSum += along
			elseif hasWord(d.Name, BACK_WORDS) then
				nameSum -= along
			end
		end
	end
	if math.abs(nameSum) > 0.1 then
		muzzle = sign(nameSum)
		frontKnown = true
		how ..= "+names"
	end
	if total > 0 then
		local n = imax - imin + 1
		local q = math.max(1, math.floor(n * 0.25))
		local neg, pos = 0, 0
		for i = imin, imin + q - 1 do
			neg += count[i]
		end
		for i = imax - q + 1, imax do
			pos += count[i]
		end
		if not frontKnown and math.abs(neg - pos) > 0.1 * math.max(neg, pos) then
			-- Guns: the thin end is the barrel. Melee: the big end is the head.
			local negIsFront = if melee then neg > pos else neg < pos
			muzzle = if negIsFront then -1 else 1
			frontKnown = true
		end
	end

	-- Which way is up: the barrel end sits above the grip and magazine (for melee, the head
	-- leans to the side its blade or hook sticks out).
	local up = V * sign(V:Dot(pivot.UpVector)) -- if unsure, keep the model's own up
	if total > 0 then
		local n = imax - imin + 1
		local q = math.max(1, math.floor(n * 0.3))
		local fc, fv = 0, 0
		local from, to = if muzzle < 0 then imin else imax - q + 1, if muzzle < 0 then imin + q - 1 else imax
		for i = from, to do
			fc += count[i]
			fv += sumV[i]
		end
		if fc > 0 then
			local diff = fv / fc - totalV / total
			if math.abs(diff) > 0.04 * extV then
				up = V * sign(diff)
			end
		end
	end
	-- Names say which side is the top: sights and aim parts on top, magazine and trigger below.
	local upSum = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local side = (d.Position - c):Dot(V)
			if hasWord(d.Name, TOP_WORDS) then
				upSum += side
			elseif hasWord(d.Name, BOTTOM_WORDS) then
				upSum -= side
			end
		end
	end
	if math.abs(upSum) > 0.05 * extV then
		up = V * sign(upSum)
	end

	local front = L * muzzle
	local hold: CFrame? = nil
	-- A Tool says itself how it's meant to be held: its Grip, from the Handle. When that
	-- points along the gun's length, it wins (it's how the gun's maker set it up).
	local handle = model:FindFirstChild("Handle")
	if template:IsA("Tool") and handle and handle:IsA("BasePart") then
		local grip = handle.CFrame * template.Grip
		if math.abs(grip.LookVector:Dot(L)) > 0.8 then
			front = grip.LookVector
			up = grip.UpVector
			frontKnown = true
			how = "the Tool's grip"
			hold = grip
		end
	end
	if not frontKnown then
		how ..= " (front unsure)"
	end

	if template:GetAttribute("Flip") == true then
		front = -front
	end
	if template:GetAttribute("UpsideDown") == true then
		up = -up
	end
	local back = -front
	local right = up:Cross(back)
	local gunFrame = CFrame.fromMatrix(c, right, up, back)
	local rel = away:ToObjectSpace(gunFrame)
	local holdRel: CFrame? = nil
	if hold then
		-- Same turn as the gun frame (so Flip / UpsideDown still apply), at the grip point.
		holdRel = away:ToObjectSpace(gunFrame.Rotation + hold.Position)
	end
	model:Destroy()
	if RunService:IsStudio() then
		print(string.format("[RUSH] Gun model '%s': length %.2f studs, facing worked out from %s", template.Name, sL, how))
	end
	return { Rel = rel, Hold = holdRel, Length = sL, How = how }
end

-- A copy of `template`, `length` studs long along its barrel, plus the frame (in the copy's
-- current place) where front = -Z and up = +Y, centred on the model. To place it:
--   model:PivotTo(target * frame:ToObjectSpace(model:GetPivot()))
-- The third result (Tools only) is the same turn at the point the hand holds it.
function GunFacing.fit(template: Instance, length: number, melee: boolean?): (Model?, CFrame?, CFrame?)
	local info = cache[template]
	if not info then
		local ok, result = pcall(analyse, template, melee == true)
		if not ok then
			warn("[RUSH] Couldn't work out how gun model '" .. template.Name .. "' faces: " .. tostring(result))
		end
		if not (ok and result) then
			return nil, nil, nil
		end
		info = result
		cache[template] = info
	end
	local model = GunFacing.wrap(template)
	if not model then
		return nil, nil, nil
	end
	local k = length / math.max(info.Length, 0.01)
	model:ScaleTo(model:GetScale() * k)
	local rel = info.Rel
	local pivot = model:GetPivot()
	local frame = pivot * (rel.Rotation + rel.Position * k)
	local hold: CFrame? = nil
	if info.Hold then
		local h = info.Hold :: CFrame
		hold = pivot * (h.Rotation + h.Position * k)
	end
	return model, frame, hold
end

-- Forget what was worked out (e.g. after FREDO changes a model or its attributes in Studio).
function GunFacing.forget(template: Instance?)
	if template then
		cache[template] = nil
	else
		table.clear(cache)
	end
end

return GunFacing
