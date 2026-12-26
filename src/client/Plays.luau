-- What a play costs, floating at the opening it goes into on each of the player's own toy machines
-- (shared/ToyMachines): a ticket, or a coin when there are none, a capsule and a fuse, each with how many
-- are left under it. A press on PLAY makes it hop at once, before the server has answered; then Insert borrows it. Only on this screen, moving only while near.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Intake = require(Shared:WaitForChild("Models"):WaitForChild("Intake"))
local TicketModels = require(Shared:WaitForChild("Models"):WaitForChild("TicketModels"))
local ToyMachines = require(Shared:WaitForChild("ToyMachines"))

local Anim = require(script.Parent.Anim)
local Fx = require(script.Parent.Fx)
local Motion = require(script.Parent.Motion)
local Pace = require(script.Parent.Pace)
local Theme = require(script.Parent.Theme)
local Unbuilt = require(script.Parent.Unbuilt)

local Plays = {}

local NEAR, LIGHT_NEAR, LIGHT_TICK = 70, 40, 1 / 15 -- studs from the camera, and seconds between two moves on a slow device
local LOOK = 0.25 -- seconds between two looks for the machines
local POP = 0.3 -- seconds a new one takes to grow
local HOP, UP, HELD, DOWN = 0.7, 0.14, 0.8, 0.3 -- studs up at a press on PLAY; seconds up, at most there, and down again if no play comes
local GHOST = 0.6 -- how see-through it is when there are none
local GOLD, EDGE = Color3.fromRGB(255, 214, 74), Color3.fromRGB(214, 150, 30)
local WHITE, NONE = Color3.new(1, 1, 1), Color3.fromRGB(255, 110, 120)

-- each thing: its picture in ITEMS, its size against that, and how high its middle is there
local LOOKS: { [string]: { picture: string, big: number, middle: number } } = {
	ticket = { picture = "claw", big = 0.5, middle = 1.26 },
	capsule = { picture = "capsule", big = 0.5, middle = 1.55 },
	fuse = { picture = "fuse", big = 0.5, middle = 1.7 },
}

type Piece = { part: BasePart, offset: CFrame, size: Vector3 }
type Spot = {
	id: string, phase: number,
	pressed: number, -- when PLAY was
	origin: CFrame?, -- of the machine; nil while it is not there
	count: number,
	model: Model?, kind: string?, ghost: boolean, pieces: { Piece }, born: number,
	label: BillboardGui?, says: TextLabel?,
	away: boolean, -- Insert has it
}
local spots: { [string]: Spot } = {}
for i, entry in ToyMachines.List do
	spots[entry.id] = { id = entry.id, phase = i * 2.1, pressed = -math.huge, count = 0, ghost = false, pieces = {}, born = 0, away = false }
end
local busy = false -- a game or an upgrade has the screen
local known = false -- the first state has come
local nextLook, nextMove = 0, 0

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local new = Instance.new("Part")
	new.Name = name
	new.Anchored, new.CanCollide, new.CanQuery, new.CanTouch, new.CastShadow = true, false, false, false, false
	new.Size, new.Color, new.Material, new.CFrame = size, color, material or Enum.Material.SmoothPlastic, cf
	new.Parent = parent
	return new
end

-- one of them, its middle at `cf`
local function make(kind: string, cf: CFrame, ghost: boolean): Model
	local model = Instance.new("Model")
	model.Name = "Play"
	if kind == "coin" then -- on its edge, as it goes into the slot
		for _, disc in { { 0.21, 1.5, EDGE }, { 0.24, 1.2, GOLD } } :: { { any } } do
			part(model, "Disc", Vector3.new(disc[1], disc[2], disc[2]), cf, disc[3], Enum.Material.Metal).Shape = Enum.PartType.Cylinder
		end
	else
		local look = LOOKS[kind]
		for _, piece in TicketModels.List[look.picture]() do
			local size, at, color = piece[1], piece[2], piece[3]
			part(model, "Voxels", Vector3.new(size[1], size[2], size[3]) * look.big, cf * CFrame.new(Vector3.new(at[1], at[2] - look.middle, at[3]) * look.big),
				Color3.fromRGB(color[1], color[2], color[3]), if piece[4] == "Neon" then Enum.Material.Neon else nil)
		end
	end
	if ghost then
		for _, d in model:GetChildren() do
			(d :: BasePart).Transparency = GHOST
		end
	end
	return model
end

-- how far into its hop it is, 0 to 1
local function hopped(spot: Spot, now: number): number
	local since = now - spot.pressed
	if since >= UP + HELD + DOWN or Anim.reduced() then
		return 0
	elseif since < UP then
		return Motion.out(since / UP)
	end
	return 1 - Motion.smooth(math.clamp((since - UP - HELD) / DOWN, 0, 1))
end

-- where it floats by now
local function floating(spot: Spot, kind: string, now: number): CFrame
	local t = if Anim.reduced() then 0 else now + spot.phase
	return (spot.origin :: CFrame) * CFrame.new(Intake.Floats[spot.id] + Vector3.new(0, math.sin(t * 2) * 0.12 + hopped(spot, now) * HOP, 0))
		* CFrame.Angles(0, (if kind == "coin" then math.pi / 2 else math.pi) + math.sin(t) * 0.4, 0)
end

local function wants(spot: Spot): string
	local one = ToyMachines.get(spot.id).one
	return if one == "ticket" and spot.count == 0 then "coin" else one
end

local function clear(spot: Spot)
	if spot.model then
		spot.model:Destroy()
		spot.model, spot.kind = nil, nil
		table.clear(spot.pieces)
	end
end

local function place(spot: Spot, now: number)
	local at = floating(spot, spot.kind :: string, now)
	local grown = if Anim.reduced() then 1 else math.clamp((now - spot.born) / POP, 0, 1)
	local size = if grown < 1 then math.max(0.05, 1 + 2.7 * (grown - 1) ^ 3 + 1.7 * (grown - 1) ^ 2) else 1
	local parts, frames = table.create(#spot.pieces), table.create(#spot.pieces)
	for i, piece in spot.pieces do
		piece.part.Size = piece.size * size
		parts[i], frames[i] = piece.part, at * CFrame.new(piece.offset.Position * size) * piece.offset.Rotation
	end
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

local function board(spot: Spot): (BillboardGui, TextLabel)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PlaysLeft"
	gui.ResetOnSpawn = false -- it lives in PlayerGui: a death would destroy it, and draw() would fail every frame
	gui.Size, gui.MaxDistance, gui.LightInfluence = UDim2.fromScale(2.6, 1.05), NEAR, 0
	local label = Instance.new("TextLabel")
	label.Size, label.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	label.TextSize, label.TextScaled = 40, true
	label.FontFace = Theme.Fonts.value
	label.Parent = gui
	Theme.outline(label, nil, 0.12)
	return gui, label
end

-- the right thing in the right place, or nothing
local function draw(spot: Spot)
	local kind, ghost = wants(spot), spot.count == 0 and wants(spot) ~= "coin"
	local shown = known and spot.origin ~= nil and not spot.away and not busy
	if spot.model and (not shown or spot.kind ~= kind or spot.ghost ~= ghost) then
		clear(spot)
	end
	if shown and not spot.model then
		local at = floating(spot, kind, os.clock())
		local model = make(kind, at, ghost)
		spot.model, spot.kind, spot.ghost, spot.born = model, kind, ghost, os.clock()
		for _, d in model:GetChildren() do
			table.insert(spot.pieces, { part = d :: BasePart, offset = at:ToObjectSpace((d :: BasePart).CFrame), size = (d :: BasePart).Size })
		end
		model.Parent = Workspace
		place(spot, os.clock())
	end
	local counted = shown and kind ~= "coin" -- a coin play's price is on the prompt
	if counted and not spot.label then
		spot.label, spot.says = board(spot)
	end
	local gui, says = spot.label, spot.says
	if gui and says then
		gui.Enabled = counted
		gui.Adornee = if counted and spot.model then spot.model:FindFirstChildWhichIsA("BasePart") else nil
		gui.StudsOffsetWorldSpace = Vector3.new(0, -1.35, 0)
		gui.Parent = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		says.Text = `x{spot.count}`
		says.TextColor3 = if spot.count > 0 then WHITE else NONE
	end
end

-- the player's own machines, those that stand
local function find()
	local factories = Workspace:FindFirstChild("Factories")
	local own: Instance? = nil
	for _, plot in if factories then factories:GetChildren() else {} do
		if plot:GetAttribute("Owner") == Players.LocalPlayer.UserId then
			own = plot
		end
	end
	for id, spot in spots do
		local machine = own and Unbuilt.stands(own, id) and own:FindFirstChild(ToyMachines.get(id).machine)
		spot.origin = if machine then machine:GetAttribute("Origin") else nil
	end
end

function Plays.setState(state: any)
	known = true
	for _, entry in ToyMachines.List do
		spots[entry.id].count = state[entry.pays] or 0
	end
	find()
	for _, spot in spots do
		draw(spot)
	end
end

-- where it floats right now. Nil when the machine is not there
function Plays.at(id: string): CFrame?
	local spot = spots[id]
	return if spot.origin then floating(spot, wants(spot), os.clock()) else nil
end

-- Hands over a "ticket", "coin", "capsule" or "fuse" from a machine's opening and says where it is: the caller
-- moves it and destroys it. None floats there until `back`. Nil when there is no machine. The kind is asked
-- for because the last ticket is already gone from the state when it is on its way in.
function Plays.take(id: string, kind: string): (Model?, CFrame?)
	find()
	local spot = spots[id]
	if not spot.origin then
		return nil, nil
	end
	local now = os.clock()
	local at = floating(spot, kind, now)
	-- the very one that floats there, unless it is another thing or only the ghost of one
	local model = if spot.kind == kind and not spot.ghost then spot.model else nil
	if model then
		spot.born = -math.huge -- full size, however new
		place(spot, now)
		spot.model, spot.kind, spot.pieces = nil, nil, {}
	end
	clear(spot)
	spot.away, spot.pressed = true, -math.huge
	draw(spot)
	local taken = model or make(kind, at, false)
	taken.Parent = Workspace
	return taken, at
end

-- PLAY was pressed: it hops where it floats, so the press is seen to do something while the server answers
function Plays.press(id: string)
	local spot = spots[id]
	if spot.model and not spot.ghost and os.clock() - spot.pressed > UP + HELD + DOWN then
		spot.pressed = os.clock()
		Fx.play("claw_touch", 1.7)
	end
end

function Plays.init()
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		for id, spot in spots do
			local entry = ToyMachines.get(id)
			if spot.model and prompt:GetAttribute("PromptGroup") == entry.machine and prompt:GetAttribute("PromptRow") == 1 and prompt:GetAttribute("PromptAfford") then
				Plays.press(id)
			end
		end
	end)
end

-- the next one may show again, once the game is over
function Plays.back(id: string)
	spots[id].away = false
	draw(spots[id])
end

-- every frame; `playing` while a game or an upgrade has the screen, when none of them shows
function Plays.update(playing: boolean)
	local now = os.clock()
	local light = Pace.light()
	if playing ~= busy or now >= nextLook then
		busy, nextLook = playing, now + LOOK
		find()
		for _, spot in spots do
			draw(spot)
		end
	end
	if light and now < nextMove then
		return
	end
	nextMove = now + LIGHT_TICK
	local camera = Workspace.CurrentCamera.CFrame
	for _, spot in spots do
		if spot.model and spot.origin then
			local off = spot.origin.Position - camera.Position
			if off.Magnitude < (if light then LIGHT_NEAR else NEAR) and off:Dot(camera.LookVector) > -8 then
				place(spot, now)
			end
		end
	end
end

-- for the tests: what floats at a machine, how many it says are left, and its model
function Plays.shown(id: string): (string?, number, Model?)
	local spot = spots[id]
	return if spot.ghost then "ghost" else spot.kind, spot.count, spot.model
end

return Plays
