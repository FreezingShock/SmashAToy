-- One timed reward in 3D (Shared/Models/RewardModels) in a ViewportFrame: a tile in the REWARDS window, the
-- one on its home page that turns, and the chest that opens on the whole screen. The blocks of each are made
-- once and copied. A stage that nobody moves costs nothing: Roblox keeps its picture.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RewardModels = require(Shared:WaitForChild("Models"):WaitForChild("RewardModels"))
local UpgradeShow = require(Shared:WaitForChild("UpgradeShow"))

local Preload = require(script.Parent.Preload)

local RewardStage = {}

export type Stage = {
	root: ViewportFrame,
	open: (share: number) -> (), -- 0 shut, 1 open; a little more swings past it
	turn: (degrees: number) -> (), -- which way it looks, 0 is straight at the player
}
export type Look = {
	room: number?, -- space around it, 1 fits it tightly; more for a lid that will open
	turn: number?,
	open: number?,
	empty: boolean?, -- its coins are gone
}

local SLANT = 0.34 -- how far the camera is above it
local VIEW = 20
local TURN = 24

type Template = { body: Model, lid: Model, heap: Model, pivot: CFrame, axis: string, swing: number, middle: Vector3, reach: number }
local templates: { [string]: Template } = {}

local function template(id: string): Template
	local kept = templates[id]
	if kept then
		return kept
	end
	local source = RewardModels.get(id)
	local groups = { body = Instance.new("Model"), lid = Instance.new("Model"), heap = Instance.new("Model") }
	local low, high = Vector3.new(math.huge, 0, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for i, piece in UpgradeShow.fromSpecs(source.parts) do
		local spec = source.parts[i]
		local part = Instance.new("Part")
		part.Anchored = true
		part.Material = (Enum.Material :: any)[piece.material]
		part.Color = Color3.fromRGB(piece.color[1], piece.color[2], piece.color[3])
		part.Size = Vector3.new(piece.size[1], piece.size[2], piece.size[3])
		if piece.shape then
			part.Shape = (Enum.PartType :: any)[piece.shape]
		end
		part.CFrame = piece.cf
		part.Parent = if spec.lid then groups.lid elseif spec.heap then groups.heap else groups.body
		local at = piece.cf.Position
		low, high = low:Min(at), high:Max(at)
	end
	local middle = Vector3.new(0, high.Y / 2 + 0.1, 0)
	local reach = 1
	for _, group in groups do
		for _, part in group:GetChildren() do
			reach = math.max(reach, ((part :: BasePart).Position - middle).Magnitude + (part :: BasePart).Size.Magnitude / 4)
		end
	end
	local hinge = source.hinge
	local made: Template = {
		body = groups.body, lid = groups.lid, heap = groups.heap,
		pivot = if hinge then CFrame.new(hinge.at[1], hinge.at[2], hinge.at[3]) else CFrame.new(),
		axis = if hinge then hinge.axis else "x",
		swing = if hinge then math.rad(hinge.open) else 0,
		middle = middle, reach = reach,
	}
	templates[id] = made
	return made
end

-- makes the blocks ahead of time, in the background
function RewardStage.warm(id: string)
	Preload.model("reward " .. id, function()
		template(id)
	end)
end

function RewardStage.new(parent: Instance, props: { [string]: any }, id: string, look: Look?): Stage
	local options: Look = look or {}
	local from = template(id)
	local frame = Instance.new("ViewportFrame")
	frame.Name = "Reward_" .. id
	frame.BackgroundTransparency = 1
	frame.Ambient = Color3.fromRGB(168, 166, 186)
	frame.LightColor = Color3.fromRGB(255, 248, 232)
	frame.LightDirection = Vector3.new(-0.35, -1, 0.7)
	for key, value in props do
		(frame :: any)[key] = value
	end
	from.body:Clone().Parent = frame
	local lid = from.lid:Clone()
	lid.Parent = frame
	-- where each piece of the lid is, seen from the hinge
	local pieces: { { part: BasePart, at: CFrame } } = {}
	for _, part in lid:GetChildren() do
		table.insert(pieces, { part = part :: BasePart, at = from.pivot:ToObjectSpace((part :: BasePart).CFrame) })
	end
	local heap: Model? = nil
	local opened = 0

	local camera = Instance.new("Camera")
	camera.FieldOfView = VIEW
	camera.Parent = frame
	local distance = from.reach / math.sin(math.rad(VIEW / 2)) * (options.room or 0.94)
	local function turn(degrees: number)
		local angle = math.rad(degrees)
		local eye = Vector3.new(math.sin(angle), SLANT, -math.cos(angle)).Unit * distance
		camera.CFrame = CFrame.lookAt(from.middle + eye, from.middle)
	end
	local function open(share: number)
		if share == opened then
			return
		end
		opened = share
		if share > 0 and not heap and not options.empty then
			heap = from.heap:Clone()
			;(heap :: Model).Parent = frame
		elseif share <= 0 and heap then
			heap:Destroy()
			heap = nil
		end
		local angle = from.swing * share
		local swung = from.pivot * (if from.axis == "x" then CFrame.Angles(angle, 0, 0) else CFrame.Angles(0, 0, angle))
		for _, piece in pieces do
			piece.part.CFrame = swung * piece.at
		end
	end
	turn(options.turn or TURN)
	open(options.open or 0)
	frame.CurrentCamera = camera
	frame.Parent = parent
	return { root = frame, open = open, turn = turn }
end

return RewardStage
