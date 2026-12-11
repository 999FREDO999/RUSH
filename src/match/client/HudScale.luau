--!strict
-- One size for the top-right corner (minimap, storm panel, leaderboard) that shrinks on
-- small screens like phones, so the corner never covers half the view.
-- 1 on a normal PC screen, down to 0.6 on a small phone held sideways.

local HudScale = {}

local MINIMAP = 230
local STORM_PANEL = 62
local GAP = 6

function HudScale.get(): number
	local camera = workspace.CurrentCamera
	local height = camera and camera.ViewportSize.Y or 720
	return math.clamp(height / 760, 0.6, 1)
end

-- Where the storm panel starts (just under the minimap).
function HudScale.stormTop(): number
	return GAP + MINIMAP * HudScale.get() + GAP
end

-- Where the leaderboard starts (just under the storm panel).
function HudScale.leaderboardTop(): number
	return HudScale.stormTop() + STORM_PANEL * HudScale.get() + GAP
end

-- Adds a UIScale to a frame and keeps it (and its top position, via place) up to date.
function HudScale.apply(frame: GuiObject, place: (() -> ())?)
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	local function update()
		scale.Scale = HudScale.get()
		if place then
			place()
		end
	end
	update()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
end

return HudScale
