-- The one way to light something up: a voxel outline in moving gradient colors, round any model. It fits
-- whatever is there, so it follows a character that walks and a toy that loses voxels. How to use it:
-- docs/reference/highlights.md
--
--   Highlighter.set("goal", { model = machine, colors = look.colors, priority = Highlighter.Priority.goal })
--   Highlighter.set("goal", nil)
--
-- Safe to call every frame. Loose parts have their own cheaper path, PileGlow.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GlowLooks = require(Shared:WaitForChild("GlowLooks"))
local PartAnim = require(Shared:WaitForChild("Models"):WaitForChild("PartAnim"))
local VoxelShell = require(Shared:WaitForChild("VoxelShell"))

local Anim = require(script.Parent.Anim)
local GlowBars = require(script.Parent.GlowBars)
local PileGlow = require(script.Parent.PileGlow)

local Highlighter = {}

-- when two callers light the same thing, the higher one shows
Highlighter.Priority = { trait = 1, prompt = 2, claw = 3, goal = 4 }

export type Spec = {
	model: Instance?, -- a Model or a part; leave it out to frame a place with `frame` and `size`
	frame: CFrame?,
	size: Vector3?,
	colors: { Color3 }, -- 2 to 6, bottom to top. Keep the same table: a new one is mixed again
	strength: number?, -- 0 to 1, how thick; 1 if left out
	speed: number?, -- runs of the colors a second; 0.35 if left out
	priority: number?,
	range: number?, -- studs from the camera it can be seen from
}

type Light = {
	spec: Spec,
	gone: boolean, -- nobody asks for it any more, and it has left the screen
	shown: number, -- 0 to 1, swept up from the floor
	cage: GlowBars.Cage?,
	ref: BasePart?, -- the part the outline is held to
	rel: CFrame, -- from that part to the outline's own axes
	parts: { BasePart },
	seats: { CFrame }, -- where each part was, from `ref`, when the outline was last worked out
	stale: boolean, -- parts came or went
	checkAt: number,
	pause: number, -- seconds between looks at whether it moved; short while it does
	made: number, -- when the outline was last worked out
	cost: number, -- the seconds that took
	small: boolean,
	cell: number, -- how fine it came out, so the next try starts there
	links: { RBXScriptConnection },
}

local TICK = 1 / 14 -- seconds between steps of the colors
local QUICK, SLOW = 1 / 12, 0.4 -- how often a moving and a resting model is measured again
local SHARE = 0.03 -- of the time, at most, goes into measuring one thing, so a slow phone does it less often
local SLICE = 0.0015 -- seconds a frame, at most, for working outlines out
local SWEEP, LEAVE = 0.32, 0.18 -- seconds to light up and go out
local BIGGEST = 34 -- studs; a whole shop or room is not a thing to outline
local MOST_PARTS = 900
local MOVED = 0.04
local SMALL = 5 -- studs; under this a glow is most of what you see, and bloom would drown the thing itself
local THIN = 1.15 -- in a model marked "WholeGlow", parts thinner than this both ways do not count
local GAP = 0.07 -- at least this between two measures of one thing, however fast it breaks

local lights: { [any]: Light } = {}
local leaving: { Light } = {}
local ticked = 0

-- measuring ------------------------------------------------------------------------------------

local function visible(part: BasePart): boolean
	return part.Transparency < 0.95 and part.LocalTransparencyModifier < 0.95
end

-- a rope, a coin or a carpet: it would only put a bump on the shape
local function flimsy(part: BasePart): boolean
	local s = part.Size
	local least, most = math.min(s.X, s.Y, s.Z), math.max(s.X, s.Y, s.Z)
	return least < 0.2 or s.X + s.Y + s.Z - least - most < THIN
end

local function collect(light: Light)
	light.stale = false
	table.clear(light.parts)
	local model = light.spec.model
	if not model then
		return
	end
	if model:IsA("BasePart") then
		table.insert(light.parts, model)
	end
	-- one simple shape for a stand full of odds and ends; whoever works there is a model inside it
	local whole = model:GetAttribute("WholeGlow")
	for _, d in if whole then model:GetChildren() else model:GetDescendants() do
		-- a turning crown or a waving tentacle would have the whole machine measured again all day
		if d:IsA("BasePart") and not d:HasTag(PartAnim.Tag) then
			table.insert(light.parts, d)
		end
	end
end

-- the axes to build the outline along: the part's own, turned so that up is up
local function upright(turn: CFrame): CFrame
	local best, way = turn.UpVector, 0
	for _, axis in { turn.RightVector, turn.UpVector, turn.LookVector } do
		if math.abs(axis.Y) > way then
			best, way = axis * math.sign(axis.Y), math.abs(axis.Y)
		end
	end
	if way < 0.96 then
		return CFrame.identity -- the part leans, so it says nothing about the model
	end
	local side = if math.abs(turn.RightVector.Y) < 0.3 then turn.RightVector else turn.LookVector
	side = (side - best * side:Dot(best)).Unit
	return CFrame.fromMatrix(Vector3.zero, side, best)
end

local function pickRef(light: Light): BasePart?
	local best, size = nil, -1
	for _, part in light.parts do
		if part.Name == "HumanoidRootPart" then
			return part
		end
		local volume = part.Size.X * part.Size.Y * part.Size.Z
		if volume > size and visible(part) then
			best, size = part, volume
		end
	end
	return best
end

local function drop(light: Light)
	if light.cage then
		GlowBars.clear(light.cage)
		light.cage = nil
	end
end

-- works the outline out again
local function measure(light: Light, now: number, breathe: () -> ())
	light.made = now
	local spec = light.spec
	local boxes: { VoxelShell.Box } = {}
	local whole = spec.model ~= nil and spec.model:GetAttribute("WholeGlow") == true
	-- the old outline is held to the old part until the new one is ready
	local ref, rel, seats = light.ref, light.rel, {}
	if spec.model then
		collect(light)
		if #light.parts > MOST_PARTS then
			return drop(light)
		end
		if not ref or not ref:IsDescendantOf(spec.model) and ref ~= spec.model then
			ref = pickRef(light)
			rel = if ref then ref.CFrame.Rotation:Inverse() * upright(ref.CFrame.Rotation) else CFrame.identity
		end
		if not ref then
			return drop(light) -- nothing left of it, or not streamed in yet
		end
		local home = ref.CFrame
		local back = (home * rel):Inverse()
		for i, part in light.parts do
			seats[i] = home:ToObjectSpace(part.CFrame)
			if visible(part) and not (whole and flimsy(part)) then
				table.insert(boxes, { cframe = back * part.CFrame, size = part.Size })
			end
		end
	elseif spec.size then
		table.insert(boxes, { cframe = CFrame.identity, size = spec.size })
	end
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, box in boxes do
		low, high = low:Min(box.cframe.Position), high:Max(box.cframe.Position)
	end
	local across = if #boxes > 0 then high - low else Vector3.zero
	local longest = math.max(across.X, across.Y, across.Z)
	if longest > BIGGEST then
		return drop(light)
	end
	local phone = GlowBars.phone()
	local small = longest < SMALL
	local shell = VoxelShell.build(boxes, math.max(math.clamp(longest / (if whole or small then 9 elseif phone then 11 else 16), 0.12, 2.4), light.cell), {
		bars = if phone then 260 else 620,
		planes = if phone then 20 else 30,
	}, #boxes > 24, breathe, whole)
	drop(light)
	if light.gone then
		return
	end
	light.ref, light.rel, light.seats = ref, rel, seats
	light.cage = shell and GlowBars.cage(shell)
	light.small = small
	light.cell = if shell then shell.cell else 0
end

-- One outline is worked out at a time, a slice each frame, so lighting up something big never makes a
-- hitch. Until the new one is ready the old one stays up.
local job: { light: Light, thread: thread, spent: number }? = nil
local slice = 0

local function breathe()
	if os.clock() - slice > SLICE then
		coroutine.yield()
	end
end

local function work()
	local now_ = job
	if not now_ then
		return
	end
	slice = os.clock()
	local ok, problem = coroutine.resume(now_.thread)
	now_.spent += os.clock() - slice
	if not ok or coroutine.status(now_.thread) == "dead" then
		now_.light.cost = now_.spent
		job = nil
		if not ok then
			error(problem)
		end
	end
end

local function start(light: Light, now: number)
	job = { light = light, thread = coroutine.create(function()
		measure(light, now, breathe)
	end), spent = 0 }
	work()
end

-- has any part moved against the others, or gone, since the outline was worked out?
local function changed(light: Light): boolean
	local ref = light.ref
	if light.stale or not ref or not ref.Parent then
		return true
	end
	local home = ref.CFrame
	for i, part in light.parts do
		local seat, was = home:ToObjectSpace(part.CFrame), light.seats[i]
		if not part.Parent or not was or (seat.Position - was.Position).Magnitude > MOVED or (seat.LookVector - was.LookVector).Magnitude > 0.06 then
			return true
		end
	end
	return false
end

-- asking for light -------------------------------------------------------------------------------

local function unlink(light: Light)
	for _, link in light.links do
		link:Disconnect()
	end
	table.clear(light.links)
end

local function retire(key: any)
	local light = lights[key]
	if light then
		lights[key] = nil
		unlink(light)
		table.insert(leaving, light)
	end
end

-- `key` names who is asking: "goal", "prompt", or the thing itself. nil puts it out.
function Highlighter.set(key: any, spec: Spec?)
	local light = lights[key]
	if not spec then
		return retire(key)
	end
	if light then
		local old = light.spec
		if old.model == spec.model and (spec.model or old.size == spec.size) then
			light.spec = spec
			return
		end
		retire(key)
	end
	local new: Light = {
		spec = spec, gone = false, shown = 0, cage = nil, ref = nil, rel = CFrame.identity, parts = {}, seats = {},
		stale = true, checkAt = 0, pause = SLOW, made = -math.huge, cost = 0, small = false, cell = 0, links = {},
	}
	if spec.model then
		local function stale(d: Instance)
			if d:IsA("BasePart") then
				new.stale, new.checkAt = true, 0
			end
		end
		table.insert(new.links, spec.model.DescendantAdded:Connect(stale))
		table.insert(new.links, spec.model.DescendantRemoving:Connect(stale))
	end
	lights[key] = new
end

-- Loose parts are the goal: they glow stronger until this is called with nil. Their colors stay their rarity's.
function Highlighter.pile(wanted: any)
	PileGlow.want(wanted ~= nil and wanted ~= false)
end

-- the dark to light gradient of a thing's own rarity, or nil if it has none: a claw machine, a toy
function Highlighter.rarity(model: Instance?): { Color3 }?
	if not model then
		return nil
	end
	local name = model:GetAttribute("Rarity") or model.Parent and model.Parent:GetAttribute("Rarity")
	return GlowLooks.rarity(name)
end

local function frameOf(light: Light): CFrame?
	if light.spec.model then
		return if light.ref then light.ref.CFrame * light.rel else nil
	end
	return light.spec.frame
end

-- the middle of the top of what `key` lights up, to hang something over it
function Highlighter.top(key: any): Vector3?
	local light = lights[key]
	local frame, cage = light and frameOf(light), light and light.cage
	if not frame or not cage then
		return nil
	end
	local middle = (cage.low + cage.high) / 2
	return frame * Vector3.new(middle.X, cage.high.Y, middle.Z)
end

-- every frame, after everything that moves things and the camera ----------------------------------------------------------------------------------------

local order: { Light } = {}

function Highlighter.update(dt: number)
	local now = os.clock()
	local eye = Workspace.CurrentCamera.CFrame.Position
	local recolor = now - ticked >= TICK
	if recolor then
		ticked = now
	end
	local halo = not GlowBars.phone()

	table.clear(order)
	for key, light in lights do
		local model = light.spec.model
		if model and not model:IsDescendantOf(Workspace) then
			lights[key] = nil -- it is gone, so there is nothing to fade out
			unlink(light)
			light.gone = true
			drop(light)
		else
			table.insert(order, light)
		end
	end
	table.sort(order, function(a, b)
		return (a.spec.priority or 2) > (b.spec.priority or 2)
	end)

	local taken: { [Instance]: boolean } = {}
	work()
	for _, light in order do
		local spec = light.spec
		local want = true
		if spec.model then
			want = not taken[spec.model]
			taken[spec.model] = true
		end
		local frame = frameOf(light)
		if frame then
			-- a little slack, so it does not come and go at the edge
			local range = (spec.range or 130) + (if light.shown > 0 then 4 else 0)
			want = want and (frame.Position - eye).Magnitude < range
		end
		-- one outline is worked out a frame, so a row of new things never makes a hitch
		if want and not job and now >= light.checkAt and now - light.made >= math.max(GAP, light.cost / SHARE) then
			if not light.cage or spec.model and changed(light) then
				light.pause = if light.cage and not light.stale then QUICK else light.pause
				start(light, now)
				frame = frameOf(light)
			else
				light.pause = math.min(SLOW, light.pause * 1.3)
			end
			light.checkAt = now + (if light.cage then light.pause else SLOW)
		end
		local step = if Anim.reduced() then 1 elseif want then dt / SWEEP else -dt / LEAVE
		light.shown = math.clamp(if Anim.reduced() then (if want then 1 else 0) else light.shown + step, 0, 1)
		local cage = light.cage
		if cage and frame then
			if light.shown > 0 then
				GlowBars.draw(cage, frame, eye, light.shown, spec.strength or 1, spec.colors, spec.speed or 0.35, now, recolor, halo and not light.small, nil, light.small)
			elseif cage.frame then
				GlowBars.clear(cage)
			end
		elseif want then
			light.shown = 0
		end
	end

	for i = #leaving, 1, -1 do
		local light = leaving[i]
		light.shown -= dt / LEAVE
		local cage, frame, model = light.cage, frameOf(light), light.spec.model
		local gone = light.shown <= 0 or not cage or not frame or model and not model:IsDescendantOf(Workspace) or Anim.reduced()
		if gone then
			light.gone = true
			drop(light)
			table.remove(leaving, i)
		else
			GlowBars.draw(cage :: any, frame :: CFrame, eye, light.shown, light.spec.strength or 1, light.spec.colors, light.spec.speed or 0.35, now, recolor, halo and not light.small, nil, light.small)
		end
	end
	GlowBars.flush()
end

-- what is lit, for the tests and the Studio check
function Highlighter.stats(): { [string]: number }
	local count = 0
	for _ in lights do
		count += 1
	end
	local bars = GlowBars.stats()
	return { lights = count, leaving = #leaving, used = bars.used, made = bars.made }
end

return Highlighter
