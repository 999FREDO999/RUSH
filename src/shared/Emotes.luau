--!strict
-- Emotes, animated in code (no uploaded animations needed). Each emote is a list of poses;
-- a pose turns body joints by some degrees, and the emote eases from pose to pose.
-- Works on R15 and R6 characters (R6 skips elbows, knees and the waist).
--
-- Joint angles are in degrees, in the torso's space:
--   X = forward/back (arms: + raises forward), Y = twist, Z = sideways (right arm: + raises out to the side,
--   left arm: - raises out to the side).

local RunService = game:GetService("RunService")

local Emotes = {}

export type Pose = { [string]: Vector3 }
export type Emote = {
	Id: string,
	Name: string,
	Rarity: string?, -- Store emotes; nil = everyone has it
	Beat: number, -- seconds per pose
	Loops: number, -- how many times the poses repeat
	Poses: { Pose },
	Bounce: number?, -- studs the whole body bobs up and down on each beat
	Spin: number?, -- full turns over the whole emote
}

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

Emotes.List = {
	{
		Id = "Wave",
		Name = "Wave",
		Beat = 0.28,
		Loops = 3,
		Poses = {
			{ RightShoulder = v(0, 0, 150), RightElbow = v(0, 0, 25), Neck = v(0, -10, 0) },
			{ RightShoulder = v(0, 0, 150), RightElbow = v(0, 0, -25), Neck = v(0, -10, 0) },
		},
	},
	{
		Id = "Salute",
		Name = "Salute",
		Beat = 0.6,
		Loops = 2,
		Poses = {
			{ RightShoulder = v(70, 0, 55), RightElbow = v(120, 0, 0), Neck = v(5, 0, 0) },
			{ RightShoulder = v(70, 0, 55), RightElbow = v(125, 0, 0), Neck = v(5, 0, 0) },
		},
	},
	-- Store emotes
	{
		Id = "Clap",
		Name = "Slow Clap",
		Rarity = "Uncommon",
		Beat = 0.35,
		Loops = 4,
		Poses = {
			{ RightShoulder = v(60, 0, 20), LeftShoulder = v(60, 0, -20), RightElbow = v(40, 0, 0), LeftElbow = v(40, 0, 0) },
			{ RightShoulder = v(60, 0, -8), LeftShoulder = v(60, 0, 8), RightElbow = v(40, 0, 0), LeftElbow = v(40, 0, 0) },
		},
	},
	{
		Id = "Shrug",
		Name = "Shrug",
		Rarity = "Uncommon",
		Beat = 0.45,
		Loops = 2,
		Poses = {
			{ RightShoulder = v(10, 0, 35), LeftShoulder = v(10, 0, -35), RightElbow = v(70, 0, 0), LeftElbow = v(70, 0, 0), Neck = v(0, 0, 15) },
			{ RightShoulder = v(0, 0, 10), LeftShoulder = v(0, 0, -10), Neck = v(0, 0, -5) },
		},
	},
	{
		Id = "Flex",
		Name = "Flex",
		Rarity = "Rare",
		Beat = 0.5,
		Loops = 2,
		Poses = {
			{ RightShoulder = v(0, 0, 90), LeftShoulder = v(0, 0, -90), RightElbow = v(110, 0, 0), LeftElbow = v(110, 0, 0), Waist = v(0, 15, 0) },
			{ RightShoulder = v(0, 0, 95), LeftShoulder = v(0, 0, -95), RightElbow = v(125, 0, 0), LeftElbow = v(125, 0, 0), Waist = v(0, -15, 0) },
		},
	},
	{
		Id = "Stomp",
		Name = "Boot Stomp",
		Rarity = "Rare",
		Beat = 0.3,
		Loops = 4,
		Bounce = 0.25,
		Poses = {
			{ RightHip = v(45, 0, 0), RightKnee = v(-60, 0, 0), RightShoulder = v(-25, 0, 10), LeftShoulder = v(25, 0, -10) },
			{ LeftHip = v(45, 0, 0), LeftKnee = v(-60, 0, 0), RightShoulder = v(25, 0, 10), LeftShoulder = v(-25, 0, -10) },
		},
	},
	{
		Id = "Signal",
		Name = "Signal Man",
		Rarity = "Epic",
		Beat = 0.32,
		Loops = 3,
		Poses = {
			{ RightShoulder = v(0, 0, 170), LeftShoulder = v(0, 0, -20) },
			{ RightShoulder = v(0, 0, 90), LeftShoulder = v(0, 0, -90) },
			{ RightShoulder = v(0, 0, 20), LeftShoulder = v(0, 0, -170) },
			{ RightShoulder = v(0, 0, 90), LeftShoulder = v(0, 0, -90) },
		},
	},
	{
		Id = "Drill",
		Name = "Storm Drill",
		Rarity = "Epic",
		Beat = 0.25,
		Loops = 4,
		Bounce = 0.35,
		Poses = {
			{ RightShoulder = v(160, 0, 0), LeftShoulder = v(0, 0, -15), RightHip = v(20, 0, 0), Waist = v(0, 20, 0) },
			{ LeftShoulder = v(160, 0, 0), RightShoulder = v(0, 0, 15), LeftHip = v(20, 0, 0), Waist = v(0, -20, 0) },
		},
	},
	{
		Id = "LastStanding",
		Name = "Last One Standing",
		Rarity = "Legendary",
		Beat = 0.4,
		Loops = 2,
		Spin = 1,
		Bounce = 0.4,
		Poses = {
			{ RightShoulder = v(0, 0, 165), RightElbow = v(0, 0, 0), LeftShoulder = v(0, 0, -30), Neck = v(20, 0, 0) },
			{ RightShoulder = v(20, 0, 150), RightElbow = v(90, 0, 0), LeftShoulder = v(30, 0, -20), Neck = v(-5, 0, 0) },
			{ RightShoulder = v(0, 0, 165), LeftShoulder = v(0, 0, -165), Neck = v(25, 0, 0) },
			{ RightShoulder = v(0, 0, 120), LeftShoulder = v(0, 0, -120), Neck = v(0, 0, 0) },
		},
	},
} :: { Emote }

function Emotes.find(id: any): Emote?
	for _, emote in Emotes.List do
		if emote.Id == id then
			return emote
		end
	end
	return nil
end

-- Joint name -> where to find the Motor6D: R15 { part, motor }, R6 { part, motor }.
local JOINTS: { [string]: { string } } = {
	RightShoulder = { "RightUpperArm", "RightShoulder", "Torso", "Right Shoulder" },
	LeftShoulder = { "LeftUpperArm", "LeftShoulder", "Torso", "Left Shoulder" },
	RightElbow = { "RightLowerArm", "RightElbow" },
	LeftElbow = { "LeftLowerArm", "LeftElbow" },
	Neck = { "Head", "Neck", "Torso", "Neck" },
	Waist = { "UpperTorso", "Waist" },
	RightHip = { "RightUpperLeg", "RightHip", "Torso", "Right Hip" },
	LeftHip = { "LeftUpperLeg", "LeftHip", "Torso", "Left Hip" },
	RightKnee = { "RightLowerLeg", "RightKnee" },
	LeftKnee = { "LeftLowerLeg", "LeftKnee" },
}
-- On R6 the arm and leg joints sit sideways, so their turns are worked out in torso space.

-- A joint is a Motor6D (classic rigs) or an AnimationConstraint (Roblox's newer avatar
-- joints). Both have an "offset from the first part" we can turn: Motor6D.C0, or the
-- constraint's Attachment0.CFrame.
type Joint = Instance
local function getOffset(joint: Joint): CFrame
	if joint:IsA("Motor6D") then
		return joint.C0
	end
	local attachment = (joint :: any).Attachment0 :: Attachment?
	return if attachment then attachment.CFrame else CFrame.identity
end
local function setOffset(joint: Joint, value: CFrame)
	if joint:IsA("Motor6D") then
		joint.C0 = value
	else
		local attachment = (joint :: any).Attachment0 :: Attachment?
		if attachment then
			attachment.CFrame = value
		end
	end
end

local function findMotor(character: Model, joint: string): Joint?
	local spec = JOINTS[joint]
	if not spec then
		return nil
	end
	local function look(partName: string?, motorName: string?): Joint?
		if not partName or not motorName then
			return nil
		end
		local holder = character:FindFirstChild(partName)
		if not holder then
			return nil
		end
		for _, child in holder:GetChildren() do
			if child.Name == motorName and (child:IsA("Motor6D") or child:IsA("AnimationConstraint")) then
				return child
			end
		end
		return nil
	end
	return look(spec[1], spec[2]) or look(spec[3], spec[4])
end

local function ease(t: number): number
	return 0.5 - math.cos(t * math.pi) / 2
end

local function poseAngles(pose: Pose, joint: string): Vector3
	return pose[joint] or Vector3.zero
end

local playing: { [Model]: () -> () } = {}

-- Plays an emote on a character (on this device only). Returns a function that stops it.
-- Playing another emote on the same character stops the first one.
function Emotes.play(character: Model, id: string, onDone: (() -> ())?): () -> ()
	local emote = Emotes.find(id)
	if playing[character] then
		playing[character]()
	end
	if not emote then
		return function() end
	end
	Emotes.hold(character, {}, 0)
	local motors: { [string]: { Motor: Joint, Base: CFrame } } = {}
	for joint in JOINTS do
		local motor = findMotor(character, joint)
		if motor then
			motors[joint] = { Motor = motor, Base = getOffset(motor) }
		end
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local lower = character:FindFirstChild("LowerTorso")
	local rootMotor: Joint? = nil
	for _, candidate in { root and root:FindFirstChild("RootJoint"), lower and lower:FindFirstChild("Root") } :: { Instance? } do
		if candidate and (candidate:IsA("Motor6D") or candidate:IsA("AnimationConstraint")) then
			rootMotor = candidate
		end
	end
	local rootBase = if rootMotor then getOffset(rootMotor) else CFrame.identity

	local poses = emote.Poses
	local total = emote.Beat * #poses * emote.Loops
	local started = os.clock()
	local connection: RBXScriptConnection? = nil
	local stopped = false
	local function stop()
		if stopped then
			return
		end
		stopped = true
		if connection then
			connection:Disconnect()
		end
		for _, entry in motors do
			setOffset(entry.Motor, entry.Base)
		end
		if rootMotor then
			setOffset(rootMotor, rootBase)
		end
		if playing[character] == stop then
			playing[character] = nil
		end
	end
	playing[character] = stop

	connection = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - started
		if elapsed >= total + 0.25 or not character.Parent then
			stop()
			if onDone then
				onDone()
			end
			return
		end
		-- In and out of the emote smoothly (first and last quarter second).
		local weight = math.clamp(math.min(elapsed, total + 0.25 - elapsed) / 0.25, 0, 1)
		local beat = elapsed / emote.Beat
		local index = math.floor(beat) % #poses + 1
		local nextIndex = index % #poses + 1
		local t = ease(beat % 1)
		for joint, entry in motors do
			local a = poseAngles(poses[index], joint):Lerp(poseAngles(poses[nextIndex], joint), t) * weight
			local base = entry.Base
			local turn = CFrame.Angles(math.rad(a.X), math.rad(a.Y), math.rad(a.Z))
			-- Turn in the torso's space, around the joint.
			setOffset(entry.Motor, CFrame.new(base.Position) * turn * base.Rotation)
		end
		if rootMotor then
			local bob = (emote.Bounce or 0) * math.abs(math.sin(beat * math.pi)) * weight
			local spin = (emote.Spin or 0) * 2 * math.pi * math.clamp(elapsed / total, 0, 1)
			setOffset(rootMotor, rootBase * CFrame.new(0, bob, 0) * CFrame.Angles(0, spin, 0))
		end
	end)
	return stop
end

-- Holds a still pose, blended in by weight (0 = normal, 1 = the full pose). Used to show
-- off the melee in the Locker. Does nothing while an emote is playing.
local held: { [Model]: { [Joint]: CFrame } } = {}
function Emotes.hold(character: Model, pose: Pose, weight: number)
	if playing[character] then
		return
	end
	local bases: { [Joint]: CFrame }? = held[character]
	if weight <= 0.001 then
		if bases then
			for motor, base in bases do
				setOffset(motor, base)
			end
			held[character] = nil
		end
		return
	end
	local store: { [Joint]: CFrame } = bases or {}
	held[character] = store
	for joint, angles in pose do
		local motor = findMotor(character, joint)
		if motor then
			local base = store[motor]
			if not base then
				base = getOffset(motor)
				store[motor] = base
			end
			local a = angles * weight
			setOffset(motor, CFrame.new(base.Position) * CFrame.Angles(math.rad(a.X), math.rad(a.Y), math.rad(a.Z)) * base.Rotation)
		end
	end
end

function Emotes.stop(character: Model)
	if playing[character] then
		playing[character]()
	end
end

function Emotes.isPlaying(character: Model): boolean
	return playing[character] ~= nil
end

return Emotes
