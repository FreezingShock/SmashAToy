-- A player's own Roblox avatar in 3D, waving at the camera from a round stand: the picture on their card.
-- The body comes from Roblox by user id. Without one (Studio's test players, or Roblox not answering) it
-- is a copy of the character they are playing with.
--
-- Every part is anchored and set in place, so the pose never waits on an animation or on physics. The
-- joints get the same pose, which keeps layered clothes on the body.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Anim = require(script.Parent.Anim)
local Rig = require(script.Parent.Rig)
local Theme = require(script.Parent.Theme)
local C = Theme.Colors

local AvatarStage = {}

local FOV = 24
local SWAY = math.rad(14) -- how far the view drifts to each side
local PERIOD = 6 -- seconds there and back
local HAT = 1.3 -- studs of hat or hair that still count for the framing; longer ones may be cut off

type Turns = { [string]: CFrame }

local function turn(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- an arm lifted forward and up, then leaned `out` degrees away from the head. Swung up sideways instead, a
-- blocky arm turns about its inner edge and goes through the shoulder and behind the head. The shoulder comes
-- up by `lift` studs, as a real one does.
local function raised(out: number, lift: number): CFrame
	return CFrame.new(0, lift, 0) * turn(0, 0, -out) * turn(172, 0, 0)
end

-- A big wave with one hand, the other on the hip. Turns are about the body's own axes: it faces -Z and
-- its right hand is on +X. R6 has no elbows, knees or waist, so its other arm hangs easily at the side:
-- a straight arm that reaches for the hip only sticks out.
local R15: Turns = {
	body = turn(0, -10, 0), waist = turn(0, 0, -4), head = turn(4, 6, 8),
	right = raised(42, 0.2), rightElbow = turn(0, 0, -46), rightWrist = turn(0, 0, 10),
	left = turn(-14, 0, -34), leftElbow = turn(20, 0, 66), leftWrist = turn(0, 0, 10),
	rightLeg = turn(0, 0, 6), leftLeg = turn(4, 0, -10), leftKnee = turn(-6, 0, 6),
}
local R6: Turns = {
	body = turn(0, -10, -3), head = turn(4, 6, 8), right = raised(20, 0.45), left = turn(-8, 0, -3),
	rightLeg = turn(0, 0, 7), leftLeg = turn(5, 0, -7),
}

-- where each part ends up, following the joints and welds out from the root
local function pose(model: Model)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local rig = Rig.new(model)
	local turns = if rig.joints.rightElbow then R15 else R6
	local turnOf: { [Instance]: CFrame } = {}
	for name, joint in rig.joints do
		if turns[name] then
			turnOf[joint] = turns[name]
		end
	end

	-- what hangs from each part, and where
	local links: { [Instance]: { { part: BasePart, at: CFrame } } } = {}
	local function link(a: Instance?, b: Instance?, at: CFrame)
		if a and b then
			links[a], links[b] = links[a] or {}, links[b] or {}
			table.insert(links[a], { part = b :: BasePart, at = at })
			table.insert(links[b], { part = a :: BasePart, at = at:Inverse() })
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("JointInstance") or d:IsA("AnimationConstraint") then
			local joint = d :: any
			local c0: CFrame, axes = joint.C0, joint.C0.Rotation
			local turned = turnOf[d]
			link(joint.Part0, joint.Part1, CFrame.new(c0.Position) * (turned or CFrame.identity) * axes * joint.C1:Inverse())
			if turned then
				joint.Transform = axes:Inverse() * turned * axes
			end
		elseif d:IsA("WeldConstraint") then
			local a, b = d.Part0, d.Part1
			link(a, b, if a and b then a.CFrame:ToObjectSpace(b.CFrame) else CFrame.identity)
		elseif d:IsA("RigidConstraint") then
			local a, b = d.Attachment0, d.Attachment1
			if a and b then
				link(a.Parent, b.Parent, a.CFrame * b.CFrame:Inverse())
			end
		end
	end

	local placed: { [Instance]: CFrame } = { [root] = CFrame.identity }
	local queue: { BasePart } = { root }
	while #queue > 0 do
		local from = table.remove(queue) :: BasePart
		for _, to in links[from] or {} do
			if not placed[to.part] then
				placed[to.part] = placed[from] * to.at
				table.insert(queue, to.part)
			end
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			if placed[d] then
				d.CFrame = placed[d]
			else
				d.Transparency = 1 -- joined to nothing: it would float beside them
			end
		end
	end
end

-- takes off what only matters in the world
local function strip(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("LayerCollector") or d:IsA("Sound") or d:IsA("ForceField") or d:IsA("Highlight") or d:IsA("Tool") then
			d:Destroy()
		elseif d:IsA("Humanoid") then
			d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			d.EvaluateStateMachine = false
		elseif d:IsA("BasePart") then
			d.LocalTransparencyModifier = 0
		end
	end
end

local function copy(player: Player): Model?
	local character = player.Character
	if not character then
		return nil
	end
	local was = character.Archivable
	character.Archivable = true
	local model = character:Clone()
	character.Archivable = was
	return model
end

-- may wait for Roblox
local function fetch(player: Player): Model?
	local model: Model? = nil
	if player.UserId > 0 then
		pcall(function()
			model = (Players :: any):CreateHumanoidModelFromUserIdAsync(player.UserId)
		end)
	end
	return model or copy(player)
end

-- the box the body fills, seen from the front
local function bounds(model: Model): (Vector3, Vector3)
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	local hatLow, hatHigh = low, high
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 and d.Name ~= "HumanoidRootPart" then
			local x, y, z = d.CFrame.RightVector, d.CFrame.UpVector, d.CFrame.LookVector
			local half = d.Size / 2
			local reach = Vector3.new(
				math.abs(x.X) * half.X + math.abs(y.X) * half.Y + math.abs(z.X) * half.Z,
				math.abs(x.Y) * half.X + math.abs(y.Y) * half.Y + math.abs(z.Y) * half.Z,
				math.abs(x.Z) * half.X + math.abs(y.Z) * half.Y + math.abs(z.Z) * half.Z)
			hatLow, hatHigh = hatLow:Min(d.Position - reach), hatHigh:Max(d.Position + reach)
			if d.Parent == model then
				low, high = low:Min(d.Position - reach), high:Max(d.Position + reach)
			end
		end
	end
	local spare = Vector3.new(0.3, HAT, 0)
	return low:Max(hatLow - spare):Min(low), high:Max(hatHigh:Min(high + spare))
end

-- the stand: two flat drums in their Arcade's color
local function stand(parent: Instance, floor: number, color: Color3)
	for i, drum in { { 4.6, 0.3, C.ink:Lerp(color, 0.45) }, { 4.1, 0.16, color } } do
		local part = Instance.new("Part")
		part.Name = "Stand"
		part.Shape = Enum.PartType.Cylinder
		part.Anchored = true
		part.Material = if i == 2 then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Color = drum[3] :: Color3
		part.Size = Vector3.new(drum[2] :: number, drum[1] :: number, drum[1] :: number)
		part.CFrame = CFrame.new(0, floor - (if i == 2 then 0.08 else 0.3), 0) * CFrame.Angles(0, 0, math.pi / 2)
		part.Parent = parent
	end
end

-- Fills `parent`, which is `width` by `height`, once the avatar is there; then calls `ready`.
function AvatarStage.new(parent: GuiObject, player: Player, color: Color3, width: number, height: number, ready: () -> ())
	local frame = Instance.new("ViewportFrame")
	frame.Name = "Avatar"
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(1, 1)
	frame.ZIndex = 4
	frame.Ambient = Color3.fromRGB(170, 165, 190)
	frame.LightColor = Color3.fromRGB(255, 248, 235)
	frame.LightDirection = Vector3.new(-0.4, -0.8, 1)
	frame.Parent = parent
	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	camera.Parent = frame
	frame.CurrentCamera = camera

	task.spawn(function()
		local model = fetch(player)
		if not model then
			return
		elseif not frame.Parent then
			model:Destroy() -- the card was shut while Roblox was answering
			return
		end
		strip(model)
		pose(model)
		local low, high = bounds(model)
		if low.X > high.X then
			model:Destroy()
			return
		end
		-- a WorldModel, because layered clothes only fit inside one
		local world = Instance.new("WorldModel")
		model.Parent = world
		stand(world, low.Y, color)
		world.Parent = frame

		low -= Vector3.new(0, 0.5, 0) -- room for the stand
		local middle = Vector3.new((low.X + high.X) / 2, (low.Y + high.Y) / 2, 0)
		local half = math.max((high.Y - low.Y) / 2, (high.X - low.X) / 2 * height / width) * 1.08
		local away = half / math.tan(math.rad(FOV / 2)) + 1
		local function look(angle: number)
			local eye = CFrame.Angles(0, angle, 0) * Vector3.new(0, away * 0.09, -away)
			camera.CFrame = CFrame.lookAt(middle + eye, middle)
		end
		look(0)
		Anim.open(frame, { from = 0.8 })
		ready()

		local began = os.clock()
		local drift: RBXScriptConnection
		drift = RunService.RenderStepped:Connect(function()
			if not Anim.reduced() then
				look(math.sin((os.clock() - began) / PERIOD * math.pi * 2) * SWAY)
			end
		end)
		frame.Destroying:Connect(function()
			drift:Disconnect()
		end)
	end)
end

return AvatarStage
