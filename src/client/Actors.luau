-- Brings the arcade's characters to life on this client: Roblox's own R6 idle and wave
-- (client/WorkerAnim), with looking at you, talking and nodding laid over them by turning the joints. A
-- character is any model with a CastId attribute; whoever owns it owns where it stands.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local FrameCost = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameCost"))
local NameTags = require(script.Parent.NameTags)
local Tag = require(script.Parent.Tag)
local WorkerAnim = require(script.Parent.WorkerAnim)

local Actors = {}

local NEAR = 110 -- studs from the camera; farther characters hold still
local LOOK = 18 -- studs: they turn their head to you
local GREET = 11 -- studs: they wave as you walk up
local WAVE = 1.4 -- seconds a wave lasts

local JOINTS = { "Neck", "Left Shoulder", "Right Shoulder" }

type Actor = {
	model: Model,
	root: BasePart,
	head: BasePart,
	joints: { [string]: Motor6D },
	rest: { [string]: CFrame },
	anim: any,
	offset: number, -- so they do not all move together
	greetAt: number,
	near: boolean,
	yaw: number,
	pitch: number,
	nodAt: number,
}

local actors: { [Model]: Actor } = {}
local speaking: Model? = nil
local speakingUntil = 0
local watching: Model? = nil
local watchPoint = Vector3.zero
local count = 0
local platesShown = true

local function showPlate(head: Instance)
	local plate = head:FindFirstChild("NamePlate") :: BillboardGui?
	if plate then
		plate.Enabled = platesShown
	end
end

local function add(model: Instance)
	if not model:IsA("Model") or not model:GetAttribute("CastId") or actors[model] then
		return
	end
	task.spawn(function()
		local root = model:WaitForChild("HumanoidRootPart", 10) :: BasePart?
		local torso = model:WaitForChild("Torso", 10)
		local head = model:WaitForChild("Head", 10) :: BasePart?
		if not root or not torso or not head then
			return
		end
		local joints, rest = {}, {}
		for _, d in model:GetDescendants() do
			if d:IsA("Motor6D") and table.find(JOINTS, d.Name) then
				joints[d.Name], rest[d.Name] = d, d.C0
			end
		end
		count += 1
		showPlate(head)
		local plate = head:FindFirstChild("NamePlate") :: BillboardGui?
		if plate then
			NameTags.add(plate, head)
			local job = model:GetAttribute("Job")
			if job then
				Tag.plate(plate, job)
			end
		end
		-- fetched now, so the first wave is not over before Roblox has sent it
		local anim = WorkerAnim.new(model)
		anim:track("wave")
		actors[model] = {
			model = model,
			root = root,
			head = head,
			joints = joints,
			rest = rest,
			anim = anim,
			offset = count * 1.7,
			greetAt = -10,
			near = false,
			yaw = 0,
			pitch = 0,
			nodAt = -10,
		}
	end)
end

-- the overhead names, hidden while a conversation is on screen (the dialogue box names the speaker)
function Actors.setPlates(shown: boolean)
	platesShown = shown
	for _, actor in actors do
		showPlate(actor.head)
	end
end

-- moves the hands and head of `model` for `seconds`
function Actors.speak(model: Model?, seconds: number)
	speaking = model
	speakingUntil = os.clock() + seconds
end

-- `model` looks at `point` (the camera of a conversation) instead of the player; nil to stop
function Actors.watch(model: Model?, point: Vector3?)
	watching = model
	watchPoint = point or watchPoint
end

-- the character has finished its line
function Actors.hush()
	speakingUntil = 0
end

function Actors.nod(model: Model?)
	local actor = model and actors[model]
	if actor then
		actor.nodAt = os.clock()
	end
end

local function step(actor: Actor, now: number, dt: number, me: BasePart?)
	local t = now + actor.offset
	-- turns on top of whatever Roblox's animation is doing
	local left, right = CFrame.identity, CFrame.identity
	local yaw, pitch = 0, 0

	local distance = math.huge
	if me then
		distance = (me.Position - actor.root.Position).Magnitude
	end
	local watched = actor.model == watching
	if watched or distance <= LOOK then
		local at = actor.root.CFrame:PointToObjectSpace(if watched then watchPoint else (me :: BasePart).Position)
		-- a character faces -Z, and a head cannot turn right round
		yaw = math.clamp(math.atan2(-at.X, -at.Z), -1.1, 1.1)
		pitch = math.clamp(math.atan2(at.Y - 1.6, math.max(1, math.sqrt(at.X * at.X + at.Z * at.Z))), -0.35, 0.35)
	end
	local near = distance <= GREET
	if near and not actor.near and now - actor.greetAt > 8 then
		actor.greetAt = now
	end
	actor.near = near
	local talking = actor.model == speaking and now < speakingUntil
	actor.anim:play(if now - actor.greetAt < WAVE and not talking then "wave" else "idle")

	if actor.model == speaking and now < speakingUntil then
		right = CFrame.Angles(0.8 + math.sin(t * 6) * 0.3, 0, 0.25 + math.sin(t * 3.7) * 0.2)
		left = CFrame.Angles(0.3 + math.sin(t * 4.3) * 0.2, 0, -0.15)
		pitch += math.sin(t * 8) * 0.04
	end
	local nodding = now - actor.nodAt
	if nodding < 0.5 then
		pitch -= math.sin(nodding / 0.5 * math.pi) * 0.3
	end

	local ease = math.min(1, dt * 8)
	actor.yaw += (yaw - actor.yaw) * ease
	actor.pitch += (pitch - actor.pitch) * ease

	local turns = {
		Neck = CFrame.Angles(0, actor.yaw, 0) * CFrame.Angles(actor.pitch, 0, 0),
		["Left Shoulder"] = left,
		["Right Shoulder"] = right,
		["Left Hip"] = leftLeg,
		["Right Hip"] = rightLeg,
	}
	for name, joint in actor.joints do
		-- the turns are written along the parent's axes; R6 joints have frames of their own
		local rest = actor.rest[name]
		joint.C0 = CFrame.new(rest.Position) * turns[name] * rest.Rotation
	end
end

function Actors.init()
	for _, d in Workspace:GetDescendants() do
		add(d)
	end
	Workspace.DescendantAdded:Connect(add)
	RunService.RenderStepped:Connect(FrameCost.wrap("actors", function(dt: number)
		local now = os.clock()
		local camera = Workspace.CurrentCamera
		local character = Players.LocalPlayer.Character
		local me = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		for model, actor in actors do
			if not model.Parent then
				actors[model] = nil
			elseif (actor.root.Position - camera.CFrame.Position).Magnitude <= NEAR then
				step(actor, now, dt or 1 / 60, me)
			end
		end
	end))
end

return Actors
