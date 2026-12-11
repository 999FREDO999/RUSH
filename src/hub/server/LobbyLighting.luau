--!strict
-- The lobby's overall lighting and colour grade (server; everyone gets it).
-- Muted and grounded to match the art direction: a cool, slightly dark room so the
-- three-point lights on each stage (LobbyStage) do the work.
-- LightingStyle = Realistic and PrioritizeLightingQuality are set in default.project.json,
-- because scripts can't change them.

local Lighting = game:GetService("Lighting")

local LobbyLighting = {}

local function effect<T>(className: string, name: string, props: { [string]: any }): Instance
	local existing = Lighting:FindFirstChild(name)
	if existing and existing.ClassName ~= className then
		existing:Destroy()
		existing = nil
	end
	local instance = existing or Instance.new(className)
	instance.Name = name
	for key, value in props do
		(instance :: any)[key] = value
	end
	instance.Parent = Lighting
	return instance
end

function LobbyLighting.apply()
	Lighting.ClockTime = 14
	Lighting.Brightness = 1.4
	Lighting.Ambient = Color3.fromRGB(30, 32, 40)
	Lighting.OutdoorAmbient = Color3.fromRGB(70, 74, 86)
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 1
	Lighting.ExposureCompensation = 0.15
	Lighting.GlobalShadows = true
	pcall(function()
		(Lighting :: any).ShadowSoftness = 0.3
	end)

	effect("Atmosphere", "RushAtmosphere", {
		Density = 0.25,
		Offset = 0,
		Color = Color3.fromRGB(170, 176, 190),
		Decay = Color3.fromRGB(90, 96, 110),
		Glare = 0,
		Haze = 1,
	})
	-- A light grade: a touch more contrast and a little less colour (muted look).
	effect("ColorCorrectionEffect", "RushGrade", {
		Brightness = 0.02,
		Contrast = 0.12,
		Saturation = -0.12,
		TintColor = Color3.fromRGB(255, 250, 244),
	})
	-- Only the brightest things glow, and only a little.
	effect("BloomEffect", "RushBloom", {
		Intensity = 0.5,
		Size = 24,
		Threshold = 1.7,
	})
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if rays then
		rays.Enabled = false
	end
end

return LobbyLighting
