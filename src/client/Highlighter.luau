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
local Outline = require(Shared:WaitForChild("Outline"))

local FrameCost = require(Shared:WaitForChild("FrameCost"))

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
	cage: GlowBars.Cage,
	parts: { BasePart },
	seats: { CFrame }, -- where each part was when the outline was last traced
	eye: Vector3, -- and where the camera was
	want: boolean, -- it should be showing this frame
	stale: boolean, -- parts came or went
	counted: number, -- when the parts were last looked up
	made: number, -- when the outline was last traced
	looked: number, -- and when it was last checked for a change
	cost: number, -- the seconds that took
	small: boolean,
	links: { RBXScriptConnection },
}

local TICK = 1 / 14 -- seconds between steps of the colors
-- of the time, at most, goes into tracing one thing, so a slow device does it less often; and seconds a frame
local SHARE, PHONE_SHARE = 0.2, 0.08
local SLICE, PHONE_SLICE = 0.0025, 0.0015
local SWEEP, LEAVE = 0.32, 0.18 -- seconds to light up and go out
local BIGGEST = 34 -- studs; a whole shop or room is not a thing to outline
local MOST_PARTS = 900
local MOVED = 0.04
local TURNED = 0.02 -- how far the camera goes, as a share of its distance, before the outline is traced again
-- A shake moves every part as one, and its blocks ride along, so the outline still sits right: it is traced
-- again only past this share of the distance, or once the whole thing has moved this far
local RIDE, RIDE_FAR = 0.08, 1.5
-- seconds between traces of a thing that keeps changing: a claw machine's swaying parts, a toy being broken.
-- A line on a part that broke off goes out at once (GlowBars.draw), so only new edges wait.
local LIVE = 0.25
local SMALL = 5 -- studs; under this a glow is most of what you see, and bloom would drown the thing itself
local RECOUNT = 1 -- seconds; parts that were see-through may show by now
local FAR = 6 -- times its own size away, a thing gets the simpler outline
-- how full the pool of blocks may be for each priority, so toys with a trait never leave the goal without
local SHARES = { 0.6, 0.85, 0.9, 1 }
local GAP = 0.06 -- at least this between two traces of one thing

local lights: { [any]: Light } = {}
local leaving: { Light } = {}
local ticked = 0
local traces = 0 -- started since the game did, for the tests and the Studio check

-- tracing --------------------------------------------------------------------------------------

local function visible(part: BasePart): boolean
	return part.Transparency < 0.95 and part.LocalTransparencyModifier < 0.95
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
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and visible(d) then
			table.insert(light.parts, d)
		end
	end
end

-- finds the outline again
local function trace(light: Light, eye: Vector3, now: number, breathe: () -> ())
	light.made, light.eye = now, eye
	local spec, cage = light.spec, light.cage
	if spec.model then
		if light.stale or #light.parts == 0 or now - light.counted > RECOUNT then
			collect(light)
			light.counted = now
			if #light.parts > MOST_PARTS then
				return GlowBars.clear(cage)
			end
			GlowBars.fit(cage, light.parts :: any)
		end
		table.clear(light.seats)
		for i, part in light.parts do
			light.seats[i] = part.CFrame
		end
	elseif spec.size and spec.frame then
		GlowBars.fit(cage, { { CFrame = spec.frame, Size = spec.size } })
	end
	local size = (cage.high - cage.low).Magnitude
	local coarse = GlowBars.phone() or cage.traced and ((cage.low + cage.high) / 2 - eye).Magnitude > size * FAR
	cage.share = SHARES[spec.priority or 2] or 1
	local traced = Outline.trace(cage.items, eye, if coarse then Outline.Coarse else Outline.Fine, breathe)
	if light.gone then
		return
	end
	local across = traced and traced.high - traced.low
	if not traced or not across or math.max(across.X, across.Y, across.Z) > BIGGEST then
		return GlowBars.clear(cage) -- nothing left of it, not streamed in yet, or far too big
	end
	light.small = math.max(across.X, across.Y, across.Z) < SMALL
	cage.floor = traced.low.Y
	GlowBars.follow(cage, traced)
end

-- One outline is traced at a time, a slice each frame, so lighting up something big never makes a hitch.
-- Until the new one is ready the old one stays up.
local job: { light: Light, key: any, thread: thread, spent: number }? = nil
local slice, most = 0, SLICE

local function breathe()
	if os.clock() - slice > most then
		coroutine.yield()
	end
end

local function work()
	local now_ = job
	if not now_ then
		return
	end
	slice, most = os.clock(), if GlowBars.phone() then PHONE_SLICE else SLICE
	local ok, problem = coroutine.resume(now_.thread)
	now_.spent += os.clock() - slice
	FrameCost.record(`trace {tostring(now_.key)}`, slice)
	if not ok or coroutine.status(now_.thread) == "dead" then
		now_.light.cost = now_.spent
		-- for `cost`: one call a finished trace, so its ms a call is what a whole trace takes
		FrameCost.record(`whole trace {tostring(now_.key)}`, os.clock() - now_.spent)
		job = nil
		if not ok then
			error(problem)
		end
	end
end

-- why the last yes was said, for `cost` (a `why` line counts traces by cause)
local why = ""

local function start(light: Light, key: any, eye: Vector3, now: number)
	traces += 1
	-- only the count matters here: traces begun, by what asked for them
	FrameCost.record(`why {tostring(key)}: {why}`, os.clock())
	job = { light = light, key = key, thread = coroutine.create(function()
		trace(light, eye, now, breathe)
	end), spent = 0 }
	work()
end

local function moved(now: CFrame, was: CFrame): boolean
	return (now.Position - was.Position).Magnitude > MOVED or (now.LookVector - was.LookVector).Magnitude > 0.06
end

-- does it look any different from here than when the outline was traced?
local function changed(light: Light, eye: Vector3, now: number): boolean
	local cage = light.cage
	if not cage.traced then
		why = "new"
		-- never traced, or the last trace found nothing it could draw, which is not asked again at once
		return now - light.made >= LIVE
	elseif light.stale then
		why = "parts came or went"
		return now - light.made >= LIVE
	end
	local middle = (cage.low + cage.high) / 2
	-- how the first part has moved: the others are asked whether they went with it
	local first, seat = light.parts[1], light.seats[1]
	local ride = if first and seat then first.CFrame * seat:Inverse() else CFrame.identity
	local shaken, apart = false, false
	for i, part in light.parts do
		if not part.Parent or not visible(part) then
			light.stale = true
			why = "parts came or went"
			return now - light.made >= LIVE
		end
		local was = light.seats[i]
		if not was then
			why = "new"
			return true
		end
		local place = part.CFrame
		if moved(place, was) then
			shaken = true
			apart = apart or moved(place, ride * was)
		end
	end
	if shaken then
		local far = (ride * middle - middle).Magnitude > RIDE_FAR
		if apart then
			why = if far then "moved far" else "parts moved apart"
			return far or now - light.made >= LIVE
		end
		-- the camera as the thing sees it, now that it has turned
		why = if far then "moved far" else "shake or turn"
		return far or (ride:Inverse() * eye - light.eye).Magnitude > (middle - eye).Magnitude * RIDE
	end
	why = "camera"
	return (eye - light.eye).Magnitude > (middle - eye).Magnitude * TURNED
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
		spec = spec, gone = false, shown = 0, cage = GlowBars.cage(true), parts = {}, seats = {}, eye = Vector3.zero,
		want = false, stale = true, counted = -math.huge, made = -math.huge, looked = -math.huge, cost = 0, small = false, links = {},
	}
	if spec.model then
		local function stale(d: Instance)
			if d:IsA("BasePart") then
				new.stale = true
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

-- the middle of the top of what `key` lights up, to hang something over it
function Highlighter.top(key: any): Vector3?
	local light = lights[key]
	if not light or not light.cage.traced then
		return nil
	end
	local low, high = light.cage.low, light.cage.high
	return Vector3.new((low.X + high.X) / 2, high.Y, (low.Z + high.Z) / 2)
end

-- every frame, after everything that moves things and the camera ----------------------------------------------------------------------------------------

local order: { Light } = {}
local names: { [Light]: any } = {}
local cages: { GlowBars.Cage } = {}

-- Studio only (DevClient's `outlines`): leaves every outline out, to see what they cost in all
Highlighter.off = false

function Highlighter.update(dt: number)
	if Highlighter.off then
		for _, light in lights do
			GlowBars.clear(light.cage)
		end
		GlowBars.flush()
		return
	end
	local now = os.clock()
	local eye = Workspace.CurrentCamera.CFrame.Position
	local recolor = now - ticked >= TICK
	if recolor then
		ticked = now
	end
	local halo = not GlowBars.phone()

	table.clear(order)
	table.clear(names)
	for key, light in lights do
		local model = light.spec.model
		if model and not model:IsDescendantOf(Workspace) then
			lights[key] = nil -- it is gone, so there is nothing to fade out
			unlink(light)
			light.gone = true
			GlowBars.clear(light.cage)
		else
			table.insert(order, light)
			names[light] = key
		end
	end
	-- what matters most is drawn first, then what is nearest
	table.sort(order, function(a, b)
		local first, second = a.spec.priority or 2, b.spec.priority or 2
		if first ~= second then
			return first > second
		end
		return (a.cage.low - eye).Magnitude < (b.cage.low - eye).Magnitude
	end)

	table.clear(cages)
	for _, light in leaving do
		table.insert(cages, light.cage)
	end
	local taken: { [Instance]: boolean } = {}
	local next_: Light?, waited, cause = nil, 0, ""
	local share = if halo then SHARE else PHONE_SHARE
	work()
	for _, light in order do
		local spec, cage = light.spec, light.cage
		local want = true
		if spec.model then
			want = not taken[spec.model]
			taken[spec.model] = true
		end
		local at = if cage.traced then (cage.low + cage.high) / 2
			elseif spec.frame then spec.frame.Position
			elseif spec.model then (if spec.model:IsA("BasePart") then spec.model.Position else (spec.model :: Model):GetPivot().Position)
			else nil
		if at then
			-- a little slack, so it does not come and go at the edge
			local range = (spec.range or 130) + (if light.shown > 0 then 4 else 0)
			want = want and (at - eye).Magnitude < range
		end
		-- whoever has waited longest is traced next
		local since = now - light.made
		-- checking reads every part, so a thing that sat still is not asked again for a moment
		if want and not job and since > waited and since >= math.max(GAP, light.cost / share)
			and (light.stale or now - light.looked >= GAP) then
			light.looked = now
			if changed(light, eye, now) then
				next_, waited, cause = light, since, why
			end
		end
		light.want = want
		if light.shown > 0 or want then
			table.insert(cages, cage)
		end
	end
	GlowBars.allot(cages)
	local drawing = os.clock()
	for _, light in order do
		local spec, cage, want = light.spec, light.cage, light.want
		local step = if want then dt / SWEEP else -dt / LEAVE
		light.shown = math.clamp(if Anim.reduced() then (if want then 1 else 0) else light.shown + step, 0, 1)
		if not cage.traced or not cage.fits then
			light.shown = 0
		end
		if light.shown > 0 then
			GlowBars.draw(cage, eye, light.shown, spec.strength or 1, spec.colors, spec.speed or 0.35, now, recolor, halo and not light.small, light.small)
		elseif want and cage.traced then
			GlowBars.hide(cage) -- no room in the pool: cleared, it would be traced again every frame
		else
			GlowBars.clear(cage)
		end
	end
	if next_ then
		why = cause
		start(next_, names[next_], eye, now)
		if next_.cage.traced and next_.shown > 0 then
			local spec = next_.spec
			GlowBars.draw(next_.cage, eye, next_.shown, spec.strength or 1, spec.colors, spec.speed or 0.35, now, recolor, halo and not next_.small, next_.small)
		end
	end

	for i = #leaving, 1, -1 do
		local light = leaving[i]
		light.shown -= dt / LEAVE
		local cage, spec = light.cage, light.spec
		if light.shown <= 0 or not cage.traced or spec.model and not spec.model:IsDescendantOf(Workspace) or Anim.reduced() then
			light.gone = true
			GlowBars.clear(cage)
			table.remove(leaving, i)
		else
			GlowBars.draw(cage, eye, light.shown, spec.strength or 1, spec.colors, spec.speed or 0.35, now, recolor, halo and not light.small, light.small)
		end
	end
	FrameCost.record("highlighter.draw", drawing)
	local flushing = os.clock()
	GlowBars.flush()
	FrameCost.record("highlighter.flush", flushing)
end

-- what is lit, for the tests and the Studio check
function Highlighter.stats(): { [string]: number }
	local count = 0
	for _ in lights do
		count += 1
	end
	local bars = GlowBars.stats()
	return { lights = count, leaving = #leaving, used = bars.used, made = bars.made, traces = traces }
end

return Highlighter
