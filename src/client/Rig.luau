-- Poses a player's character, R6 or R15, from the angles in Shared/AttackPose. Angles are about the
-- body's own axes whatever the joint's are, and are laid over the walking animation by weight.
-- Only `Transform` is written, on this screen, so nothing is sent and the character stays put.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AttackPose = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AttackPose"))

local Rig = {}
Rig.__index = Rig

local NAMES = {
	Root = "body", RootJoint = "body", Waist = "waist", Neck = "head",
	RightShoulder = "right", ["Right Shoulder"] = "right", RightElbow = "rightElbow", RightWrist = "rightWrist",
	LeftShoulder = "left", ["Left Shoulder"] = "left", LeftElbow = "leftElbow", LeftWrist = "leftWrist",
	RightHip = "rightLeg", ["Right Hip"] = "rightLeg", RightKnee = "rightKnee",
	LeftHip = "leftLeg", ["Left Hip"] = "leftLeg", LeftKnee = "leftKnee",
}
local ARMS = { right = true, rightElbow = true, rightWrist = true }
local LEFT = { left = true, leftElbow = true, leftWrist = true }

export type Frames = { [string]: CFrame }

function Rig.new(character: Model): any
	local self = setmetatable({ joints = {}, wrote = {}, root = character:FindFirstChild("HumanoidRootPart") }, Rig)
	for _, d in character:GetDescendants() do
		-- newer characters use AnimationConstraints, which carry the same C0, C1 and Transform
		local name = NAMES[d.Name]
		if name and (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) then
			self.joints[name] = d
		end
	end
	self.hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	return self
end

function Rig.ready(self): boolean
	return self.root ~= nil and self.hand ~= nil and self.joints.right ~= nil and self.joints.body ~= nil
end

-- what each joint should turn by, in body axes. `move` shifts and turns the whole body.
function Rig.turns(self, pose: any, move: CFrame): Frames
	local turn = AttackPose.turn
	local waist = turn(pose.waist)
	local out: Frames = {
		body = move * CFrame.new(AttackPose.vector(pose.hop)) * turn(pose.body),
		waist = waist, head = turn(pose.head),
		right = turn(pose.right), left = turn(pose.left),
		rightElbow = turn(pose.rightElbow), leftElbow = turn(pose.leftElbow),
		rightWrist = CFrame.identity, leftWrist = CFrame.identity,
		rightLeg = turn(pose.rightLeg), leftLeg = turn(pose.leftLeg),
		rightKnee = turn(pose.rightKnee), leftKnee = turn(pose.leftKnee),
	}
	if not self.joints.waist then
		-- R6 twists at the hips instead, so the legs turn back
		out.body *= waist
		out.rightLeg = waist:Inverse() * out.rightLeg
		out.leftLeg = waist:Inverse() * out.leftLeg
	end
	if not self.joints.rightElbow then
		out.right *= out.rightElbow
		out.left *= out.leftElbow
	end
	return out
end

local function through(joint: any, turn: CFrame?): CFrame
	if not joint then
		return CFrame.identity
	end
	local c0 = joint.C0
	return CFrame.new(c0.Position) * (turn or CFrame.identity) * c0.Rotation * joint.C1:Inverse()
end

-- Where the upper body, the right hand and the held tool end up, seen from the root part.
function Rig.solve(self, turns: Frames): (CFrame, CFrame)
	local joints = self.joints
	local chest = through(joints.body, turns.body) * through(joints.waist, turns.waist)
	local hand = chest * through(joints.right, turns.right) * through(joints.rightElbow, turns.rightElbow)
		* through(joints.rightWrist, turns.rightWrist)
	local grip = self.hand:FindFirstChild("RightGrip")
	if grip and grip:IsA("JointInstance") then
		hand *= grip.C0 * grip.C1:Inverse()
	end
	return chest, hand
end

-- A hand part, and how far below its middle the fist is (R6 has only an arm).
function Rig.fist(self, side: string): (BasePart?, number)
	local character = self.root.Parent
	local name = if side == "left" then "Left" else "Right"
	local hand = character:FindFirstChild(name .. "Hand")
	if hand then
		return hand, 0
	end
	return character:FindFirstChild(name .. " Arm"), 0.8
end

-- where one hand ends up, seen from the root part, and how far below that its fist is
function Rig.limb(self, turns: Frames, side: string): (CFrame, number)
	local joints = self.joints
	local chest = through(joints.body, turns.body) * through(joints.waist, turns.waist)
	local hand = chest * through(joints[side], turns[side]) * through(joints[side .. "Elbow"], turns[side .. "Elbow"])
		* through(joints[side .. "Wrist"], turns[side .. "Wrist"])
	return hand, if joints[side .. "Elbow"] then 0 else 0.8
end

-- bends the left arm so its hand meets `target`, a point seen from the root part
function Rig.reach(self, turns: Frames, chest: CFrame, target: Vector3)
	local shoulder = self.joints.left
	if not shoulder then
		return
	end
	local to = chest:PointToObjectSpace(target) - shoulder.C0.Position
	if to.Magnitude < 0.1 then
		return
	end
	-- the arm hangs to the outside of its joint, so it leans in by that much to bring the hand onto the spot
	local beside = through(shoulder).Position.X - shoulder.C0.Position.X
	local far = math.sqrt(math.max(to.Magnitude ^ 2 - beside ^ 2, 0.01))
	local up = -to.Unit
	local right = Vector3.xAxis - up * up.X
	right = if right.Magnitude < 0.1 then Vector3.zAxis else right.Unit
	local aim = CFrame.fromMatrix(Vector3.zero, right, up, right:Cross(up)) * CFrame.Angles(0, 0, -math.atan2(beside, far))
	local elbow, wrist = self.joints.leftElbow, self.joints.leftWrist
	if elbow then
		local upper = (elbow.C0.Position - shoulder.C1.Position).Magnitude
		local lower = (if wrist then (wrist.C0.Position - elbow.C1.Position).Magnitude else 0.6) + 0.15
		local reach = math.clamp(far, math.abs(upper - lower) + 0.05, upper + lower - 0.01)
		local bend = math.acos(math.clamp((upper ^ 2 + lower ^ 2 - reach ^ 2) / (2 * upper * lower), -1, 1))
		local lead = math.acos(math.clamp((upper ^ 2 + reach ^ 2 - lower ^ 2) / (2 * upper * reach), -1, 1))
		turns.leftElbow = CFrame.Angles(math.pi - bend, 0, 0)
		turns.left = aim * CFrame.Angles(-lead, 0, 0)
	else
		turns.left = aim
	end
end

-- While the body is away from the character, its limbs must not bump into anything or pull on it, so
-- the root part does the standing and colliding. Only for the player's own character: this screen
-- works out its physics. Call every frame, because a Humanoid turns its limbs solid again.
function Rig.loosen(self, away: boolean)
	if not away and not self.solid then
		return
	end
	if not self.solid then
		self.solid = {}
		for _, part in self.root.Parent:GetChildren() do
			if part:IsA("BasePart") then
				self.solid[part] = { part.CanCollide, part.Massless }
			end
		end
	end
	for part, was in self.solid do
		if part == self.root then
			part.CanCollide = away or was[1]
		else
			part.CanCollide = not away and was[1]
			part.Massless = away or was[2]
		end
	end
	if not away then
		self.solid = nil
	end
end

-- Lays the turns over whatever the character is already doing.
function Rig.apply(self, turns: Frames, bodyWeight: number, armWeight: number, leftWeight: number)
	for name, joint in self.joints do
		local weight = if ARMS[name] then armWeight elseif LEFT[name] then leftWeight else bodyWeight
		local base = joint.Transform
		if self.wrote[name] == base then
			base = CFrame.identity -- nothing animates this joint, so that was our own pose
		end
		if weight > 0.001 then
			local axes = joint.C0.Rotation
			joint.Transform = base:Lerp(axes:Inverse() * turns[name] * axes, math.min(weight, 1))
			self.wrote[name] = joint.Transform
		elseif self.wrote[name] then
			joint.Transform = base
			self.wrote[name] = nil
		end
	end
end

return Rig
