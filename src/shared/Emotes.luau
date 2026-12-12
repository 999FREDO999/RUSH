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
	UsesBreaker: boolean?, -- true = the Breaker stays in hand while it plays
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
	RightWrist = { "RightHand", "RightWrist" },
	LeftWrist = { "LeftHand", "LeftWrist" },
	Neck = { "Head", "Neck", "Torso", "Neck" },
	Waist = { "UpperTorso", "Waist" },
	RightHip = { "RightUpperLeg", "RightHip", "Torso", "Right Hip" },
	LeftHip = { "LeftUpperLeg", "LeftHip", "Torso", "Left Hip" },
	RightKnee = { "RightLowerLeg", "RightKnee" },
	LeftKnee = { "LeftLowerLeg", "LeftKnee" },
}
-- On R6 the arm and leg joints sit sideways, so their turns are worked out in torso space.

-- A joint is a Motor6D (classic rigs) or an AnimationConstraint (Roblox's newer avatar
-- joints). Both have a Transform that the Animator sets every frame. Right after the
-- Animator (PreSimulation), we turn that Transform a little more, so emotes sit on top of
-- the normal idle animation and nothing about the rig itself is ever changed. When an
-- emote stops, the next frame's animation simply takes over again.
type Joint = Instance

-- The joint's fixed offset from its first part (only its rotation is used).
local function jointFrame(joint: Joint): CFrame
	if joint:IsA("Motor6D") then
		return joint.C0
	end
	local attachment = (joint :: any).Attachment0 :: Attachment?
	return if attachment then attachment.CFrame else CFrame.identity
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
	local found = look(spec[1], spec[2]) or look(spec[3], spec[4])
	if found then
		return found
	end
	-- Re-rigged skins (Mixamo characters) can name their joints differently: fall back to
	-- any joint that moves the right body part, or that has the name without spaces/case.
	local part = character:FindFirstChild(spec[1])
	local wantName = string.lower((string.gsub(spec[2], "%s", "")))
	for _, item in character:GetDescendants() do
		if item:IsA("Motor6D") then
			if (part and item.Part1 == part) or string.lower((string.gsub(item.Name, "[%s_]", ""))) == wantName then
				return item
			end
		elseif item:IsA("AnimationConstraint") then
			local attachment = item.Attachment1
			if (part and attachment and attachment.Parent == part) or string.lower((string.gsub(item.Name, "[%s_]", ""))) == wantName then
				return item
			end
		end
	end
	return nil
end

local function findRoot(character: Model): Joint?
	local root = character:FindFirstChild("HumanoidRootPart")
	local lower = character:FindFirstChild("LowerTorso")
	for _, candidate in { lower and lower:FindFirstChild("Root"), root and root:FindFirstChild("RootJoint") } :: { Instance? } do
		if candidate and (candidate:IsA("Motor6D") or candidate:IsA("AnimationConstraint")) then
			return candidate
		end
	end
	return nil
end

local function ease(t: number): number
	return 0.5 - math.cos(t * math.pi) / 2
end

local function poseAngles(pose: Pose, joint: string): Vector3
	return pose[joint] or Vector3.zero
end

type Active = {
	Emote: Emote?,
	Started: number,
	OnDone: (() -> ())?,
	HoldPose: Pose?,
	HoldWeight: number,
	HoldAbsolute: boolean?,
	Joints: { [string]: Joint },
	Root: Joint?,
}
local active: { [Model]: Active } = {}

local function state(character: Model): Active
	local entry = active[character]
	if entry then
		-- A skin swap rebuilds the joints: find them again if ours were removed.
		local stale = next(entry.Joints) == nil
		for _, joint in entry.Joints do
			if not joint:IsDescendantOf(character) then
				stale = true
				break
			end
		end
		if stale then
			local keep = entry
			active[character] = nil
			local fresh = state(character)
			fresh.Emote, fresh.Started, fresh.OnDone = keep.Emote, keep.Started, keep.OnDone
			fresh.HoldPose, fresh.HoldWeight, fresh.HoldAbsolute = keep.HoldPose, keep.HoldWeight, keep.HoldAbsolute
			return fresh
		end
	end
	if not entry then
		local joints = {}
		for name in JOINTS do
			local joint = findMotor(character, name)
			if joint then
				joints[name] = joint
			end
		end
		entry = { Emote = nil, Started = 0, HoldWeight = 0, Joints = joints, Root = findRoot(character) }
		active[character] = entry
	end
	return entry :: Active
end

-- What we added to each joint last frame. If no animation has reset the joint since, our
-- extra turn is taken off first, so it never piles up.
local written: { [Instance]: { Result: CFrame, Extra: CFrame } } = {}

local function getTransform(joint: Joint): CFrame
	return (joint :: any).Transform
end
local function setTransform(joint: Joint, value: CFrame)
	(joint :: any).Transform = value
end

local function cleanBase(joint: Joint): CFrame
	local current = getTransform(joint)
	local last = written[joint]
	if last and current:FuzzyEq(last.Result, 1e-5) then
		return last.Extra:Inverse() * current
	end
	return current
end

local function applyExtra(joint: Joint, extra: CFrame, touched: { [Instance]: boolean })
	local result = extra * cleanBase(joint)
	setTransform(joint, result)
	written[joint] = { Result = result, Extra = extra }
	touched[joint] = true
end

-- Adds a turn (degrees, in the torso's space) on top of what the animation set this frame.
local function turnJoint(joint: Joint, angles: Vector3, touched: { [Instance]: boolean })
	local frame = jointFrame(joint).Rotation
	local turn = CFrame.Angles(math.rad(angles.X), math.rad(angles.Y), math.rad(angles.Z))
	applyExtra(joint, frame:Inverse() * turn * frame, touched)
end

-- Sets the joint to exactly this pose (ignoring what the animation did), blended by weight.
-- Used where Roblox's own animation would fight the pose (like the falling animation while
-- hanging from a glider).
local function setJoint(joint: Joint, angles: Vector3, weight: number, touched: { [Instance]: boolean })
	local frame = jointFrame(joint).Rotation
	local turn = CFrame.Angles(math.rad(angles.X), math.rad(angles.Y), math.rad(angles.Z))
	local target = frame:Inverse() * turn * frame
	local base = cleanBase(joint)
	local wanted = base:Lerp(target, weight)
	applyExtra(joint, wanted * base:Inverse(), touched)
end

local function step()
	local now = os.clock()
	local touched: { [Instance]: boolean } = {}
	for character, entry in active do
		if not character.Parent then
			active[character] = nil
			continue
		end
		local emote = entry.Emote
		local angles: { [string]: Vector3 } = {}
		local rootExtra = CFrame.identity
		if emote then
			local poses = emote.Poses
			local total = emote.Beat * #poses * emote.Loops
			local elapsed = now - entry.Started
			if elapsed >= total + 0.25 then
				entry.Emote = nil
				local done = entry.OnDone
				entry.OnDone = nil
				if done then
					task.spawn(done)
				end
			else
				-- In and out of the emote smoothly (first and last quarter second).
				local weight = math.clamp(math.min(elapsed, total + 0.25 - elapsed) / 0.25, 0, 1)
				local beat = elapsed / emote.Beat
				local index = math.floor(beat) % #poses + 1
				local nextIndex = index % #poses + 1
				local t = ease(beat % 1)
				for name in entry.Joints do
					angles[name] = poseAngles(poses[index], name):Lerp(poseAngles(poses[nextIndex], name), t) * weight
				end
				local bob = (emote.Bounce or 0) * math.abs(math.sin(beat * math.pi)) * weight
				local spin = (emote.Spin or 0) * 2 * math.pi * math.clamp(elapsed / total, 0, 1)
				rootExtra = CFrame.new(0, bob, 0) * CFrame.Angles(0, spin, 0)
			end
		elseif entry.HoldPose and entry.HoldWeight > 0.001 then
			if entry.HoldAbsolute then
				for name, value in entry.HoldPose do
					local joint = entry.Joints[name]
					if joint and joint.Parent then
						setJoint(joint, value, entry.HoldWeight, touched)
					end
				end
			else
				for name, value in entry.HoldPose do
					angles[name] = value * entry.HoldWeight
				end
			end
		end
		for name, value in angles do
			local joint = entry.Joints[name]
			if joint and joint.Parent then
				turnJoint(joint, value, touched)
			end
		end
		local root = entry.Root
		if root and root.Parent and rootExtra ~= CFrame.identity then
			local frame = jointFrame(root).Rotation
			applyExtra(root, frame:Inverse() * rootExtra * frame, touched)
		end
		if not entry.Emote and (not entry.HoldPose or entry.HoldWeight <= 0.001) then
			active[character] = nil
		end
	end
	-- Joints we turned before but not this frame: take our turn back off.
	for joint in written do
		if not touched[joint] then
			if joint.Parent then
				setTransform(joint, cleanBase(joint))
			end
			written[joint] = nil
		end
	end
end
RunService.PreSimulation:Connect(step)

-- Plays an emote on a character (on this device only). Returns a function that stops it.
-- Playing another emote on the same character replaces the first one.
function Emotes.play(character: Model, id: string, onDone: (() -> ())?): () -> ()
	local emote = Emotes.find(id)
	if not emote then
		return function() end
	end
	local entry = state(character)
	-- Joints can be rebuilt when an outfit changes, so look them up again.
	active[character] = nil
	entry = state(character)
	entry.Emote = emote
	entry.Started = os.clock()
	entry.OnDone = onDone
	return function()
		local current = active[character]
		if current and current.Emote == emote then
			current.Emote = nil
		end
	end
end

-- Holds a still pose, blended in by weight (0 = normal, 1 = the full pose). Used to show
-- off the melee in the Locker. An emote that's playing wins over it.
-- Hanging from a glider's bar (lobby preview and matches): both arms up on the bar, flexing
-- a little, the torso swaying and twisting, the head looking around and the legs kicking.
-- Use it with Emotes.hold(character, Emotes.glidePose(os.clock()), weight, true) every frame
-- (absolute, so Roblox's falling animation can't push the arms out). phase offsets the
-- motion so several gliders don't move in step.
function Emotes.glidePose(clock: number, phase: number?): Pose
	local t = clock + (phase or 0)
	local sway = math.sin(t * 2.5)
	local swing = math.sin(t * 5)
	return {
		RightShoulder = Vector3.new(170 + 4 * sway, 0, -4 - 3 * sway),
		LeftShoulder = Vector3.new(170 - 4 * sway, 0, 4 - 3 * sway),
		RightElbow = Vector3.new(6 + 6 * math.max(0, sway), 0, 0),
		LeftElbow = Vector3.new(6 + 6 * math.max(0, -sway), 0, 0),
		RightWrist = Vector3.zero,
		LeftWrist = Vector3.zero,
		Waist = Vector3.new(6 + 5 * math.sin(t * 5 + 1), 10 * sway, 4 * math.sin(t * 1.7)),
		Neck = Vector3.new(6 + 6 * math.sin(t * 0.8), -14 * math.sin(t * 0.6), 0),
		RightHip = Vector3.new(10 + 28 * swing, 0, 0),
		LeftHip = Vector3.new(10 - 28 * swing, 0, 0),
		RightKnee = Vector3.new(-30 - 25 * math.max(0, -swing), 0, 0),
		LeftKnee = Vector3.new(-30 - 25 * math.max(0, swing), 0, 0),
	}
end

-- absolute: set the joints to exactly the pose instead of adding it to the animation.
function Emotes.hold(character: Model, pose: Pose, weight: number, absolute: boolean?)
	if weight <= 0.001 then
		local entry = active[character]
		if entry then
			entry.HoldPose = nil
			entry.HoldWeight = 0
			entry.HoldAbsolute = nil
		end
		return
	end
	local entry = state(character)
	entry.HoldPose = pose
	entry.HoldWeight = weight
	entry.HoldAbsolute = absolute
end

function Emotes.stop(character: Model)
	local entry = active[character]
	if entry then
		entry.Emote = nil
	end
end

function Emotes.usesBreaker(character: Model): boolean
	local entry = active[character]
	return entry ~= nil and entry.Emote ~= nil and entry.Emote.UsesBreaker == true
end

function Emotes.isPlaying(character: Model): boolean
	local entry = active[character]
	return entry ~= nil and entry.Emote ~= nil
end

return Emotes
