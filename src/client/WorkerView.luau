-- Draws every room's workers. The server publishes where each one is going (see server/Crew);
-- here each one is built from Shared/Cast and walked locally. client/Actors swings the joints from
-- the CastAct attribute, so only the root moves, and all of them move in one bulk move a frame.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Cast = require(ReplicatedStorage.Shared.Cast)
local Settings = require(script.Parent.Settings)
local Theme = require(script.Parent.Theme)

local FAR = 170 -- studs from the camera past which a worker is not moved
local CLOSE = 14 -- studs from the camera: tags stop growing on screen nearer than this

local WorkerView = {}

type View = {
	model: Model,
	root: BasePart,
	heading: Vector3,
	still: boolean, -- already standing where it belongs, so it can be skipped
	pose: string,
	status: TextLabel,
	paid: number, -- the last PaySeq shown
}

-- coin amounts and toy chips that fly off a station; gone within a second
type Bit = { part: BasePart, from: Vector3, velocity: Vector3, gravity: number, born: number, life: number }
local bits: { Bit } = {}

-- every tag, with its full size in studs
type Tag = { gui: BillboardGui, on: BasePart, width: number, height: number, scale: number }
local tags: { [BillboardGui]: Tag } = {}

local views: { [Instance]: View } = {}
local folder: Folder
local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}

function WorkerView.init()
	folder = Instance.new("Folder")
	folder.Name = "WorkerViews"
	folder.Parent = Workspace
end

-- what a worker carries, held in the right hand: { size, offset from the arm, color }
local WOOD = Color3.fromRGB(160, 110, 70)
local DOWN = CFrame.Angles(math.rad(-45), 0, 0)
local TOOLS: { [string]: { any } } = {
	worker_collector = { -- a broom that reaches the floor
		{ Vector3.new(0.18, 0.18, 2.5), CFrame.new(0, -0.9, 0) * DOWN * CFrame.new(0, 0, -1.1), WOOD },
		{ Vector3.new(1.1, 0.5, 0.45), CFrame.new(0, -0.9, 0) * DOWN * CFrame.new(0, 0, -2.45), Color3.fromRGB(255, 204, 60) },
	},
	worker_smasher = { -- a mallet
		{ Vector3.new(0.22, 0.22, 1.9), CFrame.new(0, -0.9, -0.8), WOOD },
		{ Vector3.new(1.1, 0.75, 0.65), CFrame.new(0, -0.9, -1.85), Color3.fromRGB(120, 126, 148) },
	},
}

local function equip(model: Model, id: string)
	local arm = model:FindFirstChild("Right Arm") :: BasePart?
	if not arm then
		return
	end
	for _, piece in TOOLS[id] or {} do
		local part = Instance.new("Part")
		part.Name = "Held"
		part.Size = piece[1]
		part.Color = piece[3]
		part.Material = Enum.Material.SmoothPlastic
		part.Anchored = false
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CastShadow = false
		part.CFrame = arm.CFrame * piece[2]
		part.Parent = model
		local motor = Instance.new("Motor6D")
		motor.Name = "HeldJoint"
		motor.Part0 = arm
		motor.Part1 = part
		motor.C0 = piece[2]
		motor.Parent = arm
	end
end

local INK = Color3.fromRGB(23, 16, 46)

local function label(parent: Instance, text: string, color: Color3, top: number, height: number): TextLabel
	local out = Instance.new("TextLabel")
	out.BackgroundTransparency = 1
	out.Position = UDim2.fromScale(0, top)
	out.Size = UDim2.fromScale(1, height)
	out.FontFace = Theme.Fonts.name
	out.TextScaled = true
	out.Text = text
	out.TextColor3 = color
	out.TextStrokeColor3 = INK
	out.TextStrokeTransparency = 0
	out.Parent = parent
	return out
end

local function billboard(parent: BasePart, width: number, height: number, lift: number, distance: number): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(width, height)
	gui.StudsOffsetWorldSpace = Vector3.new(0, lift, 0)
	gui.MaxDistance = distance
	gui.LightInfluence = 0
	gui.Parent = parent
	tags[gui] = { gui = gui, on = parent, width = width, height = height, scale = 1 }
	return gui
end

-- A tag is sized in studs, so it fills the screen when the camera comes close. Shrinking the studs
-- with the distance keeps it the size it has at CLOSE. (BillboardGui.DistanceLowerLimit is
-- deprecated and did not hold it in Studio.)
local function capTags(eye: Vector3)
	for gui, tag in tags do
		if not tag.on:IsDescendantOf(Workspace) then
			tags[gui] = nil
			continue
		end
		local scale = math.clamp((tag.on.Position - eye).Magnitude / CLOSE, 0.05, 1)
		if math.abs(scale - tag.scale) > 0.01 or (scale == 1 and tag.scale ~= 1) then
			tag.scale = scale
			gui.Size = UDim2.fromScale(tag.width * scale, tag.height * scale)
		end
	end
end

local function loosePart(size: number, at: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = "Chip"
	part.Size = Vector3.one * size
	part.CFrame = CFrame.new(at)
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = folder
	return part
end

local function throw(part: BasePart, velocity: Vector3, gravity: number, life: number, now: number)
	table.insert(bits, { part = part, from = part.Position, velocity = velocity, gravity = gravity, born = now, life = life })
end

local function payOut(state: Instance, now: number)
	local at = state:GetAttribute("PayAt")
	local anchor = loosePart(0.2, at, INK)
	anchor.Name = "Coins"
	anchor.Transparency = 1
	label(billboard(anchor, 4, 1.2, 0.5, 90), `+{state:GetAttribute("Pay")}`, Color3.fromRGB(255, 214, 70), 0, 1)
	throw(anchor, Vector3.new(0, 3, 0), 0, 1, now)
	for _ = 1, math.floor(6 * (Settings.get("particles") :: number) + 0.5) do
		local velocity = Vector3.new(math.random(-60, 60) / 10, math.random(80, 160) / 10, math.random(-60, 60) / 10)
		throw(loosePart(0.45, at - Vector3.new(0, 1.5, 0), state:GetAttribute("PayColor")), velocity, 45, 0.7, now)
	end
end

local function fly(now: number)
	for i = #bits, 1, -1 do
		local bit = bits[i]
		local t = now - bit.born
		if t >= bit.life then
			bit.part:Destroy()
			table.remove(bits, i)
		else
			bit.part.CFrame = CFrame.new(bit.from + bit.velocity * t - Vector3.new(0, bit.gravity * t * t / 2, 0))
		end
	end
end

local function build(state: Instance): View?
	local id = state:GetAttribute("Model")
	if not Cast.List[id] then
		return nil
	end
	local model = Cast.build(id, nil, CFrame.new(state:GetAttribute("To")))
	model.Name = state.Name
	equip(model, id)
	local plate = billboard(model:FindFirstChild("Head") :: BasePart, 7, 1.6, 2.4, 55)
	label(plate, Cast.List[id].name, Cast.List[id].color, 0, 0.55)
	local status = label(plate, "", Color3.new(1, 1, 1), 0.55, 0.45)
	model.Parent = folder
	return {
		model = model,
		root = model.PrimaryPart :: BasePart,
		heading = Vector3.zAxis,
		still = false,
		pose = "",
		status = status,
		paid = state:GetAttribute("PaySeq") or 0,
	}
end

local function place(view: View, state: Instance, now: number, eye: Vector3)
	local from, to = state:GetAttribute("From"), state:GetAttribute("To")
	local act = state:GetAttribute("Act")
	local position, facing = to, nil
	if act == "walk" then
		local alpha = math.clamp((now - state:GetAttribute("Start")) / math.max(0.05, state:GetAttribute("Time")), 0, 1)
		position = from:Lerp(to, alpha)
		facing = to - from
		if alpha >= 1 then
			act = "idle"
		end
	else
		local look = state:GetAttribute("Look")
		facing = if look then look - to else nil
	end
	view.status.Text = state:GetAttribute("Status") or ""
	local paid = state:GetAttribute("PaySeq") or 0
	if paid ~= view.paid then
		view.paid = paid
		if (position - eye).Magnitude <= FAR then
			payOut(state, now)
		end
	end
	if view.model:GetAttribute("CastAct") ~= act then
		view.model:SetAttribute("CastAct", act)
	end
	if (position - eye).Magnitude > FAR then
		view.still = false
		return
	end
	if facing then
		local flat = Vector3.new(facing.X, 0, facing.Z)
		if flat.Magnitude > 0.2 then
			view.heading = flat.Unit
		end
	end
	local pose = `{act}{position}{view.heading}`
	if act ~= "walk" and view.still and view.pose == pose then
		return
	end
	view.still = act ~= "walk"
	view.pose = pose
	table.insert(moveParts, view.root)
	table.insert(moveFrames, Cast.rootAt(CFrame.lookAt(position, position + view.heading)))
end

function WorkerView.update()
	local root = ReplicatedStorage:FindFirstChild("WorkerState")
	if not root then
		return
	end
	local now = Workspace:GetServerTimeNow()
	local camera = Workspace.CurrentCamera
	local eye = camera.CFrame.Position
	local seen: { [Instance]: boolean } = {}
	table.clear(moveParts)
	table.clear(moveFrames)
	for _, room in root:GetChildren() do
		for _, state in room:GetChildren() do
			local view = views[state] or build(state)
			if view then
				views[state] = view
				seen[state] = true
				place(view, state, now, eye)
			end
		end
	end
	for state, view in views do
		if not seen[state] then
			view.model:Destroy()
			views[state] = nil
		end
	end
	fly(now)
	capTags(eye)
	if #moveParts > 0 then
		Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

return WorkerView
