-- Draws every room's workers. The server publishes where each one is going (see server/Crew);
-- here the bots are copied from their templates and walked and swung locally. Only bots near
-- the camera are moved, all of them in one bulk move a frame.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local FAR = 170 -- studs from the camera past which a bot is not animated

local WorkerView = {}

type Limb = { name: string, joint: CFrame, parts: { BasePart }, offsets: { CFrame } }
type View = {
	model: Model,
	parts: { BasePart }, -- everything that is not a limb
	offsets: { CFrame },
	limbs: { Limb },
	heading: Vector3,
	still: boolean, -- already posed for standing, so it can be skipped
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

local function build(state: Instance): View?
	local templates = ReplicatedStorage:FindFirstChild("WorkerTemplates")
	local template = templates and templates:FindFirstChild(state:GetAttribute("Model"))
	if not template then
		return nil
	end
	local model = template:Clone()
	model.Name = state.Name
	local view: View = { model = model, parts = {}, offsets = {}, limbs = {}, heading = Vector3.zAxis, still = false, pose = "" }
	local limbOf: { [Instance]: boolean } = {}
	local function prepare(part: BasePart)
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false -- or the bots would block the player's aim
		part.CanTouch = false
		part.CastShadow = false
	end
	-- templates stand at the world origin, so a part's CFrame is its offset from the feet
	for _, name in { "ArmL", "ArmR", "LegL", "LegR" } do
		local group = model:FindFirstChild(name)
		local joint = group and group:FindFirstChild("Joint")
		if joint then
			local limb: Limb = { name = name, joint = CFrame.new((joint :: BasePart).Position), parts = {}, offsets = {} }
			for _, part in (group :: Instance):GetDescendants() do
				if part:IsA("BasePart") then
					limbOf[part] = true
					prepare(part)
					table.insert(limb.parts, part)
					table.insert(limb.offsets, limb.joint:ToObjectSpace(part.CFrame))
				end
			end
			table.insert(view.limbs, limb)
		end
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and not limbOf[part] then
			prepare(part)
			table.insert(view.parts, part)
			table.insert(view.offsets, part.CFrame)
		end
	end
	model.Parent = folder
	return view
end

-- how far a limb is turned about its X axis; negative swings the hand or foot forward
local function swing(act: string, limb: string, clock: number): number
	local side = if limb == "ArmR" or limb == "LegL" then 1 else -1
	if act == "walk" then
		local stride = math.sin(clock * 9) * side
		return stride * (if string.sub(limb, 1, 3) == "Leg" then 0.65 else 0.45)
	elseif act == "work" then
		if limb == "ArmR" then
			return -0.55 - 0.85 * math.abs(math.sin(clock * 4.5))
		elseif limb == "ArmL" then
			return -0.35
		end
	elseif act == "rest" and string.sub(limb, 1, 3) == "Leg" then
		return -1.45 -- sits down
	end
	return 0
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
	if (act == "idle" or act == "rest") and view.still and view.pose == pose then
		return
	end
	view.still = act == "idle" or act == "rest"
	view.pose = pose
	local lift = if act == "walk" then math.abs(math.sin(now * 9)) * 0.22 elseif act == "rest" then -1.05 else 0
	-- bot fronts face +Z, so look away from the heading
	local root = CFrame.lookAt(position + Vector3.new(0, lift, 0), position + Vector3.new(0, lift, 0) - view.heading)
	for i, part in view.parts do
		table.insert(moveParts, part)
		table.insert(moveFrames, root * view.offsets[i])
	end
	for _, limb in view.limbs do
		local frame = root * limb.joint * CFrame.Angles(swing(act, limb.name, now), 0, 0)
		for i, part in limb.parts do
			table.insert(moveParts, part)
			table.insert(moveFrames, frame * limb.offsets[i])
		end
	end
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
