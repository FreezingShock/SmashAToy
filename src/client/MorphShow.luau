-- Draws the upgrade animation of Shared/Morph anywhere: round a claw machine, on the podium in
-- UPGRADES, or on a stand in an Arcade. One show belongs to one place; it owns the cubes, their
-- sounds and sparks, and hides the real thing while they fly. Whoever starts it says what changes.
--
-- Cheap on purpose: parts are made once and used again, a cube that stands still is not touched, and
-- slow devices draw 30 times a second.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Morph = require(Shared:WaitForChild("Morph"))

local Pace = require(script.Parent.Pace)

local MorphShow = {}

local LIGHT_STEP = 1 / 30 -- seconds between drawings on a slow device
local TICK_GAP = 0.07 -- seconds between the clicks of blocks landing
local INK = Color3.fromRGB(14, 10, 34)

-- The most small voxels at once: { computer, phone, slow device }. MorphLod sizes the cubes to fit.
MorphShow.Budget = {
	machine = { 420, 240, 150 },
	-- these also stand in them all the time (MorphModel)
	podium = { 760, 320, 200 },
	stand = { 480, 260, 160 },
	far = { 260, 160, 100 }, -- somebody else's
}
function MorphShow.budget(name: string): number
	local set = (MorphShow.Budget :: any)[name]
	return if Pace.light() then set[3] elseif UserInputService.TouchEnabled then set[2] else set[1]
end

export type Change = {
	from: { any }, to: { any }, -- parts in machine space (see Morph)
	word: string, grand: number, glow: Color3, limit: number,
	was: number?, stays: boolean?, -- see Morph.Stands
	style: string?, quick: boolean?,
	pace: number?, -- how many times faster than usual
	sound: ((name: string, pitch: number) -> ())?,
	sparks: ((name: string, at: Vector3, scale: number) -> ())?, -- `at` in machine space
	built: (() -> ())?, -- the new thing stands
	ended: (() -> ())?,
}
export type Level = {
	parts: { any }, word: string, glow: Color3, limit: number, style: string?,
	sparks: ((name: string, at: Vector3, scale: number) -> ())?,
}
type Real = { object: any, y: number, fresh: boolean, hidden: boolean, was: number? }
export type Show = {
	folder: Instance,
	change: (Change) -> any,
	level: (Level) -> (),
	track: (object: Instance, y: number, fresh: boolean, own: boolean?) -> (),
	place: (CFrame) -> (),
	update: () -> (),
	finish: () -> (),
	playing: () -> string?, -- "change", "level" or nil
	time: () -> number, -- how far the change is, in Morph's time
	destroy: () -> (),
}

-- `mover` is what the cubes are in: Workspace or a WorldModel. `scale` is studs for each stud of machine space.
function MorphShow.new(props: { name: string, mover: any, origin: CFrame, scale: number? }): Show
	local mover, origin, scale = props.mover, props.origin, props.scale or 1
	local folder = Instance.new("Folder")
	folder.Name = props.name

	local cubes: { Part } = {}
	local extras: { Part } = {}
	-- what every cube looks like right now, so nothing is set twice
	local frames: { CFrame | false } = {}
	local sizes: { Vector3 } = {}
	local colors: { Color3 } = {}
	local neons: { boolean } = {}
	local moved = false -- the whole show was turned or carried since the last drawing

	local real: { Real } = {}
	local plan: any = nil
	local wave: any = nil
	local change: any = nil
	local cues: { { at: number, run: () -> () } } = {}
	local started, lastDraw, lastTick, landed = 0, 0, 0, 0

	local function piece(neon: boolean): Part
		local part = Instance.new("Part")
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Transparency = 1
		part.Parent = folder
		return part
	end

	local function setHidden(entry: Real, hidden: boolean)
		if entry.hidden == hidden then
			return
		end
		entry.hidden = hidden
		local object = entry.object
		if entry.was then
			object.Transparency = if hidden then 1 else entry.was
		elseif object:IsA("BasePart") then
			object.LocalTransparencyModifier = if hidden then 1 else 0
		else
			object.Enabled = not hidden
		end
	end

	local function clear()
		for i, part in cubes do
			part.Transparency, frames[i] = 1, false
		end
		for _, part in extras do
			part.Transparency = 1
		end
	end

	local function finish()
		if not plan and not wave then
			return
		end
		local ended = change and change.ended
		plan, wave, change = nil, nil, nil
		table.clear(cues)
		for _, entry in real do
			if entry.object.Parent then
				setHidden(entry, false)
			end
		end
		table.clear(real)
		clear()
		folder.Parent = nil
		if ended then
			ended()
		end
	end

	local function draw(t: number)
		local cubeList = if plan then plan.cubes else wave.cubes
		local pose: any, source = if plan then Morph.pose else Morph.wavePose, plan or wave
		local parts, targets = {}, {}
		local shown: { [number]: boolean } = {}
		for _, cube in cubeList do
			local cf, size, color = pose(source, cube, t)
			if not cf then
				continue
			end
			local i = cube.slot
			shown[i] = true
			local part = cubes[i]
			if not part then
				part = piece(cube.neon)
				cubes[i], neons[i] = part, cube.neon
			elseif neons[i] ~= cube.neon then
				neons[i] = cube.neon
				part.Material = if cube.neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
			end
			if not frames[i] then
				part.Transparency = 0
			end
			if sizes[i] ~= size then
				sizes[i] = size
				part.Size = size * scale
			end
			if colors[i] ~= color then
				colors[i] = color
				part.Color = color
			end
			if moved or frames[i] ~= cf then
				frames[i] = cf
				table.insert(parts, part)
				table.insert(targets, origin * CFrame.new(cf.Position * scale) * cf.Rotation)
			end
			if cube.kind == "block" and not cube.landed and t >= cube.lands then
				cube.landed = true
				landed += 1
			end
		end
		for i, frame in frames do
			if frame and not shown[i] then
				frames[i] = false
				cubes[i].Transparency = 1
			end
		end
		if plan then
			for i, extra in Morph.extras(plan, change.grand, t) do
				local part = extras[i]
				if not part then
					part = piece(not extra.dark)
					extras[i] = part
				end
				if part.Transparency ~= extra.transparency then
					part.Transparency = extra.transparency
				end
				if extra.transparency < 1 then
					part.Size, part.Color = extra.size * scale, if extra.dark then INK else plan.glow
					table.insert(parts, part)
					table.insert(targets, origin * CFrame.new(extra.cf.Position * scale) * extra.cf.Rotation)
				end
			end
			for _, entry in real do
				if entry.fresh then
					setHidden(entry, t < Morph.showAt(plan, entry.y))
				else
					setHidden(entry, t >= Morph.crumbleAt(plan, entry.y))
				end
			end
		end
		moved = false
		if #parts > 0 then
			mover:BulkMoveTo(parts, targets, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end

	-- sounds and sparks at their moments, the same for everything
	local function addCues(new: Change)
		local times, grand = plan.times, new.grand
		local function cue(t: number, run: () -> ())
			table.insert(cues, { at = Morph.when(times, grand, new.quick == true, t) / (new.pace or 1), run = run })
		end
		local function sound(name: string, pitch: number)
			if new.sound then
				new.sound(name, pitch)
			end
		end
		local function sparks(name: string, x: number, y: number, z: number, size: number)
			if new.sparks then
				new.sparks(name, Vector3.new(x, y, z), size)
			end
		end
		for i = 0, 3 do
			cue(times.crumble * (0.1 + 0.2 * i), function()
				sound("up_crumble", 1 + 0.2 * i)
				sparks("chips", 0, 2 + 5 * i, 4, 1.4)
			end)
		end
		-- a rising run of notes while the blocks fly
		for i = 1, 3 + 2 * grand do
			cue(times.crumble + times.swirl * i / (4 + 2 * grand), function()
				sound("up_swirl", 1 + 0.2 * i)
			end)
		end
		local word = times.crumble + times.swirl
		cue(word, function()
			sound("up_word", 1)
			sparks("reveal", 0, 10.4, 12, 0.8 + 0.3 * grand)
		end)
		if grand == 3 then
			cue(word + 0.35, function()
				sparks("confetti", -8, 12, 8, 1.4)
				sparks("confetti", 8, 12, 8, 1.4)
			end)
		end
		local built = word + times.hold + times.build
		cue(built, function()
			sound("up_built", 1)
			sparks("levelup", 0, 1, 5, 1 + 0.4 * grand)
			if new.built then
				new.built()
			end
		end)
		for i = 2, grand do
			cue(built + 0.24 * (i - 1), function()
				sound("up_cheer", 1 + 0.25 * (i - 1))
				sparks("confetti", if i % 2 == 0 then -6 else 6, 20, 4, 1 + 0.2 * grand)
			end)
		end
		table.sort(cues, function(a, b)
			return a.at < b.at
		end)
	end

	local function begin()
		started, lastDraw, lastTick, landed = os.clock(), os.clock(), 0, 0
		moved = true
		folder.Parent = mover
		draw(0)
	end

	local show = {}
	show.folder = folder

	function show.change(new: Change): any
		if plan or wave then
			finish()
		end
		change = new
		plan = Morph.plan(new.from, new.to, new.grand, new.word, new.glow, new.limit, math.random, new.style, { was = new.was, stays = new.stays })
		addCues(new)
		begin()
		return plan
	end

	function show.level(new: Level)
		finish()
		wave = Morph.wave(new.parts, new.word, new.glow, new.limit, math.random, new.style)
		if new.sparks then
			new.sparks("levelup", Vector3.new(0, 1, 5), 0.8)
		end
		begin()
	end

	-- A piece of the real thing, `y` up in machine space: the old one goes as its voxels appear, the
	-- new one (`fresh`) comes as they clear. `own` is for parts made on this client. Call `finish`,
	-- then this for every piece, then `change`; more may come while it plays.
	function show.track(object: any, y: number, fresh: boolean, own: boolean?)
		local entry: Real = { object = object, y = y, fresh = fresh, hidden = false, was = if own then object.Transparency else nil }
		table.insert(real, entry)
		if fresh then
			setHidden(entry, true)
		end
	end

	function show.place(at: CFrame)
		if at ~= origin then
			origin, moved = at, true
		end
	end

	function show.time(): number
		return if plan then Morph.warp(plan.times, change.grand, change.quick == true, (os.clock() - started) * (change.pace or 1)) else 0
	end

	function show.playing(): string?
		return if plan then "change" elseif wave then "level" else nil
	end

	function show.update()
		if not plan and not wave then
			return
		end
		local now = os.clock()
		local seconds = now - started
		while cues[1] and seconds >= cues[1].at do
			table.remove(cues, 1).run()
		end
		local t = if plan then show.time() else seconds
		if t >= (if plan then plan.times.total else wave.seconds) then
			finish()
			return
		end
		if not Pace.light() or now - lastDraw >= LIGHT_STEP then
			lastDraw = now
			draw(t)
		end
		-- landing blocks click, a little higher as the new thing grows
		if plan and landed > 0 and now - lastTick > TICK_GAP then
			lastTick, landed = now, 0
			if change.sound then
				change.sound("up_cubes", 1 + t / plan.times.total)
			end
		end
	end

	show.finish = finish
	function show.destroy()
		if change then
			change.ended = nil
		end
		finish()
		folder:Destroy()
	end
	return show :: any
end

return MorphShow
