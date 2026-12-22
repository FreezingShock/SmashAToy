-- Draws every room's workers. The server publishes where each one is going (see server/Crew);
-- here each one is built from Shared/Cast and walked locally. client/Actors swings the joints from
-- the CastAct attribute, so only the root moves, and all of them move in one bulk move a frame.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Cast = require(ReplicatedStorage.Shared.Cast)

local FAR = 170 -- studs from the camera past which a worker is not moved

local WorkerView = {}

type View = {
	model: Model,
	root: BasePart,
	heading: Vector3,
	still: boolean, -- already standing where it belongs, so it can be skipped
	pose: string,
}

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

local function build(state: Instance): View?
	local id = state:GetAttribute("Model")
	if not Cast.List[id] then
		return nil
	end
	local model = Cast.build(id, nil, CFrame.new(state:GetAttribute("To")))
	model.Name = state.Name
	equip(model, id)
	model.Parent = folder
	return { model = model, root = model.PrimaryPart :: BasePart, heading = Vector3.zAxis, still = false, pose = "" }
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
	if #moveParts > 0 then
		Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

return WorkerView
