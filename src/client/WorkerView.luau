-- Draws every room's workers. The server publishes where each one is going (see server/Crew);
-- here each one is built from Shared/Cast and walked locally. client/Actors swings the joints from
-- the CastAct attribute, so only the root moves, and all of them move in one bulk move a frame.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Cast = require(ReplicatedStorage.Shared.Cast)
local Outfit = require(ReplicatedStorage.Shared.Outfit)
local Tiers = require(ReplicatedStorage.Shared.Tiers)
local Workers = require(ReplicatedStorage.Shared.Workers)
local NameTags = require(script.Parent.NameTags)
local Settings = require(script.Parent.Settings)
local Theme = require(script.Parent.Theme)

local FAR = 170 -- studs from the camera past which a worker is not moved

local WorkerView = {}

type View = {
	model: Model,
	tier: number, -- dressed for this one (Shared/Outfit)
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

local views: { [Instance]: View } = {}
local folder: Folder
local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}

function WorkerView.init()
	folder = Instance.new("Folder")
	folder.Name = "WorkerViews"
	folder.Parent = Workspace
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
	NameTags.add(gui, parent)
	return gui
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

local function tierOf(state: Instance): number
	return Tiers.of(state:GetAttribute("Level") or 0, Workers.MaxLevel)
end

local function build(state: Instance): View?
	local id = state:GetAttribute("Model")
	if not Cast.List[id] then
		return nil
	end
	local tier = tierOf(state)
	local model = Outfit.build(id, tier, CFrame.new(state:GetAttribute("To")))
	model.Name = state.Name
	local plate = billboard(model:FindFirstChild("Head") :: BasePart, 7, 1.6, 2.4, 55)
	label(plate, Cast.List[id].name, Cast.List[id].color, 0, 0.55)
	local status = label(plate, "", Color3.new(1, 1, 1), 0.55, 0.45)
	model.Parent = folder
	return {
		model = model,
		tier = tier,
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
			local view: View? = views[state]
			if view and view.tier ~= tierOf(state) then
				local old, heading = view, view.heading
				view = build(state)
				if view then
					view.heading, view.paid = heading, old.paid
				end
				old.model:Destroy()
			end
			view = view or build(state)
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
	if #moveParts > 0 then
		Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

return WorkerView
