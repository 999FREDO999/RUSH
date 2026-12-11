--!strict
-- Works out where the storm circle is at any moment.
-- The server stores the storm's plan as attributes on ReplicatedStorage.MatchState,
-- and both the server (for damage) and every client (for the wall and minimap) use
-- this same math, so they always agree.

local StormMath = {}

export type StormState = {
	Active: boolean,
	Stage: number,
	Phase: string, -- "Waiting", "Shrinking" or "Closed"
	PhaseStart: number,
	PhaseEnd: number,
	FromCenter: Vector3,
	FromRadius: number,
	ToCenter: Vector3,
	ToRadius: number,
	Damage: number,
	SpedUp: boolean,
}

local function StormStateDefault(): StormState
	return {
		Active = false,
		Stage = 0,
		Phase = "Waiting",
		PhaseStart = 0,
		PhaseEnd = 0,
		FromCenter = Vector3.zero,
		FromRadius = 0,
		ToCenter = Vector3.zero,
		ToRadius = 0,
		Damage = 0,
		SpedUp = false,
	}
end

-- Reads the storm attributes from the MatchState folder.
function StormMath.read(folder: Instance): StormState
	local state = StormStateDefault()
	state.Active = folder:GetAttribute("StormActive") == true
	state.Stage = (folder:GetAttribute("StormStage") :: number?) or 0
	state.Phase = (folder:GetAttribute("StormPhase") :: string?) or "Waiting"
	state.PhaseStart = (folder:GetAttribute("StormPhaseStart") :: number?) or 0
	state.PhaseEnd = (folder:GetAttribute("StormPhaseEnd") :: number?) or 0
	state.FromCenter = (folder:GetAttribute("StormFromCenter") :: Vector3?) or Vector3.zero
	state.FromRadius = (folder:GetAttribute("StormFromRadius") :: number?) or 0
	state.ToCenter = (folder:GetAttribute("StormToCenter") :: Vector3?) or Vector3.zero
	state.ToRadius = (folder:GetAttribute("StormToRadius") :: number?) or 0
	state.Damage = (folder:GetAttribute("StormDamage") :: number?) or 0
	state.SpedUp = folder:GetAttribute("StormSpedUp") == true
	return state
end

-- Writes a storm state onto the MatchState folder (server only).
function StormMath.write(folder: Instance, state: StormState)
	folder:SetAttribute("StormActive", state.Active)
	folder:SetAttribute("StormStage", state.Stage)
	folder:SetAttribute("StormPhase", state.Phase)
	folder:SetAttribute("StormPhaseStart", state.PhaseStart)
	folder:SetAttribute("StormPhaseEnd", state.PhaseEnd)
	folder:SetAttribute("StormFromCenter", state.FromCenter)
	folder:SetAttribute("StormFromRadius", state.FromRadius)
	folder:SetAttribute("StormToCenter", state.ToCenter)
	folder:SetAttribute("StormToRadius", state.ToRadius)
	folder:SetAttribute("StormDamage", state.Damage)
	folder:SetAttribute("StormSpedUp", state.SpedUp)
end

StormMath.default = StormStateDefault

-- The safe circle right now: its center and radius.
function StormMath.current(state: StormState, now: number): (Vector3, number)
	if state.Phase == "Shrinking" then
		local duration = math.max(state.PhaseEnd - state.PhaseStart, 0.001)
		local alpha = math.clamp((now - state.PhaseStart) / duration, 0, 1)
		local center = state.FromCenter:Lerp(state.ToCenter, alpha)
		local radius = state.FromRadius + (state.ToRadius - state.FromRadius) * alpha
		return center, radius
	elseif state.Phase == "Closed" then
		return state.ToCenter, state.ToRadius
	end
	return state.FromCenter, state.FromRadius
end

-- True if a position is outside the safe circle (only flat distance counts, not height).
function StormMath.isOutside(position: Vector3, center: Vector3, radius: number): boolean
	local flat = Vector3.new(position.X - center.X, 0, position.Z - center.Z)
	return flat.Magnitude > radius
end

return StormMath
