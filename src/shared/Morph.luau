-- The upgrade animation as pure math, shared by everything that is upgraded: the claw machine, the
-- gear standing in an Arcade and the podium in UPGRADES. client/MorphShow draws it.
--
-- `plan` is a new stage, rarity or tier, and steps through levels of detail (MorphLod):
--   the model turns to small voxels, a wave from the ground up
--   the voxels fold together into a few big blocks
--   the blocks fly the way their style says (MorphStyles) and spell what was reached
--   they stack up as the new model in big blocks, bottom to top
--   each block bursts into the new model's small voxels. They clear to show the real thing, or
--   are the thing: what stands on a podium stands in these same voxels (client/MorphModel)
-- `wave` is one new level: voxels jump off the model as light runs over it, and spell the level.
--
-- All of it is in "machine space": about 22 tall, standing on y 0, the front toward +Z. This is not
-- how toys break: that is VoxelFlight.
local MorphLod = require(script.Parent.MorphLod)
local MorphStyles = require(script.Parent.MorphStyles)

local Morph = {}

export type Times = { crumble: number, swirl: number, hold: number, build: number, finish: number, total: number }
type Block = {
	kind: "block", slot: number, neon: boolean,
	from: Vector3, to: Vector3?, fromColor: Color3, toColor: Color3,
	copy: boolean, -- there were too few old blocks, so this one splits off another
	letter: Vector3?, -- its place in the word; the others ring around it
	lane: MorphStyles.Lane,
	merges: number, lands: number, gone: number, -- when it forms, lands and is no more
	spin: Vector3,
}
type Voxel = {
	kind: "old" | "new", slot: number, neon: boolean,
	at: Vector3, middle: Vector3, color: Color3, -- its place, and its block's
	rest: CFrame, -- `at` as a frame, made once: most voxels stand still most of the time
	appears: number, moves: number, gone: number,
}
export type Cube = Block | Voxel
export type Plan = {
	cubes: { any }, slots: number, times: Times, high: number, glow: Color3, style: MorphStyles.Style,
	oldTurn: CFrame, newTurn: CFrame,
	letterCell: number, word: Vector3, oldCell: number, newCell: number, oldBig: number, newBig: number,
}

local WORD_AT = Vector3.new(0, 10.4, 11) -- in front of the machine
local MIDDLE = Vector3.new(0, 9.5, 1.6)
local WHITE = Color3.new(1, 1, 1)
Morph.Fov = 58 -- of the camera that shows it

local POP, FOLD = 0.16, 0.2 -- seconds a voxel jumps, and folds into its block
local FLIGHT = 0.6 -- seconds a block takes to reach its place in the new machine
local SQUASH, BURST, CLEAR = 0.1, 0.2, 0.1 -- a landed block, its voxels, and their end
local SETTLE = SQUASH + BURST + 0.04 -- from landing until the real thing can show
local FRAME = 18 -- blocks that ring around the word, at least
local TIGHT = 0.95 -- how much of its cell a voxel fills, so the grid can be seen
Morph.Tight = TIGHT

-- 1 = stage 2, 2 = stage 3, 3 = a new rarity: each one longer than the last
local TIMES = {
	{ crumble = 0.9, swirl = 0.9, hold = 0.7, build = 1.2, finish = 0.6 },
	{ crumble = 1.1, swirl = 1.3, hold = 0.9, build = 1.6, finish = 0.8 },
	{ crumble = 1.4, swirl = 1.8, hold = 1.4, build = 2.2, finish = 1.2 },
}

function Morph.grand(stage: number): number
	return if stage == 1 then 3 else stage - 1
end

function Morph.times(grand: number): Times
	local t = table.clone(TIMES[grand]) :: any
	t.total = t.crumble + t.swirl + t.hold + t.build + t.finish
	return t
end

-- 5 by 5 letters; the ones that tiers, rarities, stages, levels and ITEMS need
local FONT = {
	A = { " ### ", "#   #", "#####", "#   #", "#   #" }, B = { "#### ", "#   #", "#### ", "#   #", "#### " }, C = { " ####", "#    ", "#    ", "#    ", " ####" },
	D = { "#### ", "#   #", "#   #", "#   #", "#### " }, E = { "#####", "#    ", "#### ", "#    ", "#####" },
	G = { " ####", "#    ", "#  ##", "#   #", " ####" }, H = { "#   #", "#   #", "#####", "#   #", "#   #" },
	K = { "#   #", "#  # ", "###  ", "#  # ", "#   #" }, W = { "#   #", "#   #", "# # #", "## ##", "#   #" },
	I = { "###", " # ", " # ", " # ", "###" }, L = { "#    ", "#    ", "#    ", "#    ", "#####" },
	M = { "#   #", "## ##", "# # #", "#   #", "#   #" }, N = { "#   #", "##  #", "# # #", "#  ##", "#   #" },
	O = { " ### ", "#   #", "#   #", "#   #", " ### " }, P = { "#### ", "#   #", "#### ", "#    ", "#    " },
	R = { "#### ", "#   #", "#### ", "#  # ", "#   #" }, S = { " ####", "#    ", " ### ", "    #", "#### " },
	T = { "#####", "  #  ", "  #  ", "  #  ", "  #  " }, U = { "#   #", "#   #", "#   #", "#   #", " ### " },
	V = { "#   #", "#   #", "#   #", " # # ", "  #  " }, Y = { "#   #", " # # ", "  #  ", "  #  ", "  #  " },
	["0"] = { " ### ", "#   #", "#   #", "#   #", " ### " }, ["1"] = { " # ", "## ", " # ", " # ", "###" },
	["2"] = { "#### ", "    #", " ### ", "#    ", "#####" }, ["3"] = { "#### ", "    #", " ### ", "    #", "#### " },
	["4"] = { "#   #", "#   #", "#####", "    #", "    #" }, ["5"] = { "#####", "#    ", "#### ", "    #", "#### " },
	["6"] = { " ### ", "#    ", "#### ", "#   #", " ### " }, ["7"] = { "#####", "    #", "   # ", "  #  ", "  #  " },
	["8"] = { " ### ", "#   #", " ### ", "#   #", " ### " }, ["9"] = { " ### ", "#   #", " ####", "    #", " ### " },
	[" "] = { "  ", "  ", "  ", "  ", "  " },
}

-- the cells of a word, centred, and the size of one cell in studs. It fits in `wide` studs.
function Morph.word(text: string, wide: number?, most: number?): ({ Vector3 }, number)
	local cells, x = {}, 0
	for char in string.gmatch(string.upper(text), ".") do
		local rows = FONT[char]
		if rows then
			for r, row in rows do
				for c = 1, #row do
					if string.sub(row, c, c) == "#" then
						table.insert(cells, Vector3.new(x + c, 3 - r, 0))
					end
				end
			end
			x += #rows[1] + 1
		end
	end
	local cell = math.min(most or 0.95, (wide or 21.5) / math.max(x, 1))
	for i, at in cells do
		cells[i] = Vector3.new((at.X - x / 2) * cell, at.Y * cell, 0)
	end
	return cells, cell * 0.92
end

local function ease(t: number, a: number, b: number): number
	local u = math.clamp((t - a) / (b - a), 0, 1)
	return u * u * (3 - 2 * u)
end

-- the big change ------------------------------------------------------------------------------

-- when the old machine is gone up to height y, and when the real new one shows that high
function Morph.crumbleAt(plan: Plan, y: number): number
	return plan.times.crumble * (0.06 + 0.66 * math.clamp(y / plan.high, 0, 1))
end
local function landAt(plan: Plan, y: number): number
	local t = plan.times
	return t.crumble + t.swirl + t.hold + FLIGHT + (t.build - FLIGHT) * math.clamp(y / plan.high, 0, 1)
end
function Morph.showAt(plan: Plan, y: number): number
	return landAt(plan, y) + SETTLE
end

-- How the thing stands before and after. `was` is the limit of the voxels the old one stands in, so
-- they are there from the start. With `stays` the new one's do not clear away. Without, it is in real parts.
export type Stands = { was: number?, stays: boolean? }

-- `limit` is the most small voxels on screen at once
function Morph.plan(from: { any }, to: { any }, grand: number, text: string, glow: Color3, limit: number, random: () -> number, style: string?, stands: Stands?): Plan
	local times = Morph.times(grand)
	local was, stays = stands and stands.was, stands ~= nil and stands.stays == true
	local old, new = MorphLod.of(from, was or limit), MorphLod.of(to, limit)
	local letters, letterCell = Morph.word(text)
	local cubes: { any } = {}
	local plan: Plan = {
		cubes = cubes, slots = 0, times = times, high = 22, glow = glow, style = MorphStyles.get(style),
		oldTurn = old.turn, newTurn = new.turn, letterCell = letterCell, word = Vector3.zero,
		oldCell = old.cell, newCell = new.cell, oldBig = old.big, newBig = new.big,
	}
	for _, at in letters do
		plan.word = plan.word:Max(Vector3.new(math.abs(at.X), math.abs(at.Y), 0) * 2 + Vector3.new(letterCell, letterCell, 0))
	end

	-- old and new voxels are never there together, so they share their parts
	local small = math.max(#old.voxels, #new.voxels)
	local count = math.max(#old.blocks, #new.blocks, #letters + FRAME)
	if #old.blocks == 0 then
		count = 0
	end
	plan.slots = small + count
	-- letters go to blocks spread over the whole machine
	local order = table.create(count)
	for i = 1, count do
		order[i] = i
	end
	for i = count, 2, -1 do
		local j = math.floor(random() * i) + 1
		order[i], order[j] = order[j], order[i]
	end
	local letterOf = {}
	for i, at in letters do
		letterOf[order[i] or 0] = at
	end
	local merges, lands = {}, {}
	for i = 1, count do
		local source, target = old.blocks[(i - 1) % #old.blocks + 1], new.blocks[i]
		local merge = Morph.crumbleAt(plan, source.at.Y) + POP
		-- a block with no place of its own joins one that has
		local goal = target or new.blocks[(i - 1) % math.max(#new.blocks, 1) + 1]
		local land = landAt(plan, if goal then goal.at.Y else 0) - 0.05 * random()
		merges[i], lands[i] = merge, land
		table.insert(cubes, {
			kind = "block", slot = small + i, neon = letterOf[i] ~= nil,
			from = source.at, to = goal and goal.at, fromColor = source.color, toColor = if goal then goal.color else glow,
			copy = i > #old.blocks, extra = target == nil, letter = letterOf[i],
			lane = {
				angle = math.atan2(source.at.Z - MIDDLE.Z, source.at.X) + (random() - 0.5) * 0.8,
				height = 1.5 + 17 * random(), radius = 8.5 + 3 * random(), pick = random(),
			},
			merges = merge, lands = land, gone = land + (if target then SQUASH + 0.04 else 0),
			spin = Vector3.new(random() * 6 - 3, random() * 6 - 3, random() * 6 - 3),
		})
	end
	for i, voxel in old.voxels do
		local merge = merges[voxel.block]
		table.insert(cubes, {
			kind = "old", slot = i, neon = voxel.neon, at = voxel.at, rest = CFrame.new(voxel.at) * old.turn, middle = old.blocks[voxel.block].at, color = voxel.color,
			-- with its own height, or earlier when the part it was cut from is hidden in one piece
			appears = if was then 0 else math.min(Morph.crumbleAt(plan, voxel.at.Y), Morph.crumbleAt(plan, voxel.y)),
			moves = merge, gone = merge + FOLD,
		})
	end
	for i, voxel in new.voxels do
		local bursts = lands[voxel.block] + SQUASH
		table.insert(cubes, {
			kind = "new", slot = i, neon = voxel.neon, at = voxel.at, rest = CFrame.new(voxel.at) * new.turn, middle = new.blocks[voxel.block].at, color = voxel.color,
			appears = bursts, moves = bursts, stays = stays,
			gone = if stays then times.total else math.max(bursts + BURST, Morph.showAt(plan, voxel.y)) + CLEAR * (1 + 0.6 * random()),
		})
	end
	return plan
end

local function oldPose(plan: Plan, cube: any, t: number): (CFrame, Vector3, Color3)
	local cell = plan.oldCell
	local pop = math.clamp((t - (cube.moves - POP)) / POP, 0, 1)
	if pop <= 0 then
		return cube.rest, Vector3.one * cell * TIGHT, cube.color
	end
	-- jumps off the model with a flash, then folds into the middle of its block
	local jump = math.sin(pop * math.pi)
	local out = Vector3.new(cube.at.X - MIDDLE.X, 0, cube.at.Z - MIDDLE.Z)
	out = if out.Magnitude > 0.05 then out.Unit else Vector3.zAxis
	local fold = ease(t, cube.moves, cube.gone)
	local at = (cube.at + out * jump * cell * 0.9):Lerp(cube.middle, fold)
	return CFrame.new(at) * plan.oldTurn, Vector3.one * cell * TIGHT * (1 - 0.7 * fold), cube.color:Lerp(plan.glow:Lerp(WHITE, 0.4), 0.75 * jump)
end

local function newPose(plan: Plan, cube: any, t: number): (CFrame, Vector3, Color3)
	local cell = plan.newCell
	local u = math.clamp((t - cube.moves) / BURST, 0, 1)
	local left = if cube.stays then 1 else math.clamp((cube.gone - t) / CLEAR, 0, 1)
	if u >= 1 then
		return cube.rest, Vector3.one * cell * TIGHT * left, cube.color
	end
	-- out of the block, a little too far, and back
	local far = 1 + 2.2 * (u - 1) ^ 3 + 1.2 * (u - 1) ^ 2
	return CFrame.new(cube.middle:Lerp(cube.at, far)) * plan.newTurn, Vector3.one * cell * TIGHT * (0.45 + 0.55 * u) * left,
		(plan.glow:Lerp(WHITE, 0.5)):Lerp(cube.color, u * u)
end

local function blockPose(plan: Plan, cube: any, t: number): (CFrame, Vector3, Color3)
	local times = plan.times
	local spun = times.crumble + times.swirl
	local side = math.clamp(plan.oldBig, 0.9, 1.7) -- while it flies
	local grown = ease(t, cube.merges, cube.merges + FOLD)
	local age = math.max(0, t - cube.merges - FOLD * 0.7)
	local rest = plan.oldBig * TIGHT * (if cube.copy then grown else 0.3 + 0.7 * grown)
	local up = ease(age, 0, 0.5)
	local at = cube.from
	local size = Vector3.one * (rest + (side - rest) * up)
	local color = cube.fromColor:Lerp(cube.toColor, ease(t, times.crumble, spun))
	local rot = plan.oldTurn
	if up > 0 then
		at = at:Lerp(plan.style.orbit(cube.lane, age, t), up)
		rot *= CFrame.Angles(cube.spin.X * age, cube.spin.Y * age, cube.spin.Z * age)
	end

	if cube.letter then
		local join = ease(t, spun - 0.55, spun)
		if join > 0 then
			local beat = math.sin(t * 6 - cube.letter.X * 0.45)
			at = at:Lerp(WORD_AT + cube.letter + Vector3.new(0, beat * 0.22, 0), join)
			rot = rot:Lerp(CFrame.identity, join)
			size = size:Lerp(Vector3.one * plan.letterCell, join)
			color = color:Lerp(plan.glow:Lerp(WHITE, 0.3 + 0.2 * beat), join)
		end
	else
		-- the rest open up into a turning frame around the word, so it can be read
		local open = ease(t, spun - 0.6, spun)
		if open > 0 then
			local loop = cube.lane.angle * 3 + cube.lane.height + t * 0.7
			local band = 1 + 0.12 * (cube.lane.radius - 10)
			at = at:Lerp(Vector3.new(math.cos(loop) * 15.6 * band, WORD_AT.Y + math.sin(loop) * 6.8 * band, 8), open)
			size = size:Lerp(Vector3.one * side * 0.7, open)
		end
	end

	local start = cube.lands - FLIGHT
	if t > start and cube.to then
		local u = ease(t, start, cube.lands)
		at = at:Lerp(cube.to, u) + plan.style.hop(cube.lane, u)
		rot = rot:Lerp(plan.newTurn, math.min(1, u * 1.2))
		size = size:Lerp(Vector3.one * plan.newBig * TIGHT * (if cube.extra then 0.2 else 1), u * u)
		color = color:Lerp(cube.toColor, u)
		local flat = math.clamp((t - cube.lands) / SQUASH, 0, 1)
		if flat > 0 then
			local press = math.sin(flat * math.pi) * 0.28
			size *= Vector3.new(1 + press * 0.6, 1 - press, 1 + press * 0.6)
			at -= Vector3.new(0, plan.newBig * press / 2, 0)
			color = color:Lerp(plan.glow:Lerp(WHITE, 0.5), flat)
		end
	end
	return CFrame.new(at) * rot, size, color
end

-- a cube's frame (in the machine's space), size and color at time t; nil while it is not there
function Morph.pose(plan: Plan, cube: any, t: number): (CFrame?, Vector3?, Color3?)
	if t >= cube.gone then
		return nil, nil, nil
	elseif cube.kind == "block" then
		if t < cube.merges then
			return nil, nil, nil
		end
		return blockPose(plan, cube, t)
	elseif t < cube.appears then
		return nil, nil, nil
	elseif cube.kind == "old" then
		return oldPose(plan, cube, t)
	end
	return newPose(plan, cube, t)
end

-- One new level ----------------------------------------------------------------------------------

export type Wave = { cubes: { any }, slots: number, seconds: number, glow: Color3, turn: CFrame, cell: number, letterCell: number }

local WAVE, LEAP = 0.42, 0.34 -- seconds the light runs over the model, and one voxel jumps
local LEVEL_AT = Vector3.new(0, 20.6, 4) -- over the model
local LEVEL_HOLD = 0.75

-- `text` is spelled over the model by voxels that came off it; "" leaves it out
function Morph.wave(parts: { any }, text: string, glow: Color3, limit: number, random: () -> number, style: string?): Wave
	local lod = MorphLod.of(parts, limit)
	local letters, letterCell = Morph.word(text, 17, 0.8)
	if text == "" or #lod.voxels == 0 then
		letters = {}
	end
	local span = (lod.high - lod.low):Max(Vector3.one * 0.01)
	local middle = (lod.low + lod.high) / 2
	local order = MorphStyles.get(style).wave
	local cubes: { any } = {}
	for i, voxel in lod.voxels do
		local at = (voxel.at - lod.low) / span
		local out = Vector3.new(voxel.at.X - middle.X, 0, voxel.at.Z - middle.Z)
		cubes[i] = {
			kind = "leap", slot = i, neon = true, at = voxel.at, color = voxel.color, out = if out.Magnitude > 0.05 then out.Unit else Vector3.zAxis,
			appears = WAVE * math.clamp(order(at.X, at.Y, at.Z), 0, 1),
		}
	end
	for i, at in letters do
		local source: any = cubes[math.floor(random() * #lod.voxels) + 1]
		table.insert(cubes, { kind = "letter", slot = #lod.voxels + i, neon = true, at = source.at, letter = at, color = source.color, appears = source.appears })
	end
	return {
		cubes = cubes, slots = #cubes, glow = glow, turn = lod.turn, cell = lod.cell, letterCell = letterCell,
		seconds = if #letters > 0 then WAVE + LEAP + LEVEL_HOLD + 0.2 else WAVE + LEAP,
	}
end

function Morph.wavePose(wave: Wave, cube: any, t: number): (CFrame?, Vector3?, Color3?)
	local age = t - cube.appears
	if age < 0 or t >= wave.seconds then
		return nil, nil, nil
	end
	local bright = wave.glow:Lerp(WHITE, 0.25)
	if cube.kind == "leap" then
		local u = age / LEAP
		if u >= 1 then
			return nil, nil, nil
		end
		-- out of the surface, half a turn, and back into it
		local pop = math.sin(u * math.pi)
		local flip = CFrame.fromAxisAngle(Vector3.new(cube.out.Z, 0, -cube.out.X), u * u * (3 - 2 * u) * math.pi)
		return CFrame.new(cube.at + cube.out * pop * wave.cell * 1.8 + Vector3.new(0, pop * wave.cell * 0.5, 0)) * flip * wave.turn,
			Vector3.one * wave.cell * (0.35 + 0.55 * pop), cube.color:Lerp(bright, 0.25 + 0.75 * pop)
	end
	local u = ease(age, 0, 0.36)
	local left = ease(wave.seconds - t, 0, 0.18)
	local goal = LEVEL_AT + cube.letter + Vector3.new(0, math.sin(t * 8 - cube.letter.X * 0.5) * 0.18, 0)
	return CFrame.new(cube.at:Lerp(goal, u) + Vector3.new(0, 0, math.sin(u * math.pi) * 5)) * CFrame.Angles((1 - u) * 4, (1 - u) * 3, 0),
		Vector3.one * (wave.cell * 0.5 + (wave.letterCell - wave.cell * 0.5) * u) * math.max(left, 0.02), cube.color:Lerp(bright, u)
end

-- Pace ---------------------------------------------------------------------------------------------

-- Small things change faster than a claw machine, because players buy many levels, but their word
-- stays up at its normal speed so it can be read.
local FASTER = { 1.6, 2, 2.3 }

-- how far the change is after `seconds`
function Morph.warp(times: Times, grand: number, quick: boolean, seconds: number): number
	if not quick then
		return seconds
	end
	local faster = FASTER[grand]
	local word = times.crumble + times.swirl
	local reached = seconds * faster
	if reached <= word then
		return reached
	end
	local held = seconds - word / faster
	if held <= times.hold then
		return word + held
	end
	return word + times.hold + (held - times.hold) * faster
end

-- after how many seconds the change is as far as `t`; the other way round
function Morph.when(times: Times, grand: number, quick: boolean, t: number): number
	if not quick then
		return t
	end
	local faster = FASTER[grand]
	local word = times.crumble + times.swirl
	if t <= word then
		return t / faster
	elseif t <= word + times.hold then
		return word / faster + t - word
	end
	return word / faster + times.hold + (t - word - times.hold) / faster
end

-- Around it --------------------------------------------------------------------------------------------

export type Extra = { cf: CFrame, size: Vector3, transparency: number, dark: boolean? }

local RING_SECONDS, RING_CUBES, BEAMS = 0.9, 16, 5

-- rings of cubes racing over the floor and, for a new rarity, beams of light around the machine.
-- The list always has the same length, so the client can keep one part for each; 1 is unseen.
function Morph.extras(plan: Plan, grand: number, t: number): { Extra }
	local times = plan.times
	local built = times.crumble + times.swirl + times.hold + times.build
	local spun = times.crumble + times.swirl
	-- a dark board behind the word, so it reads against any room
	local board = if plan.word.X == 0 then 0 else ease(t, spun - 0.35, spun) * (1 - ease(t, spun + times.hold, spun + times.hold + 0.4))
	local out: { Extra } = { {
		cf = CFrame.new(WORD_AT + Vector3.new(0, 0, -0.9)),
		size = Vector3.new(plan.word.X + 1.8, (plan.word.Y + 1.6) * math.max(board, 0.05), 0.3),
		transparency = 1 - 0.85 * board,
		dark = true,
	} }
	-- one ring as the word forms, then one, two or three as the machine is done
	for i = 0, grand do
		local start = if i == 0 then times.crumble + times.swirl - 0.1 else built - 0.1 + (i - 1) * 0.24
		local u = math.clamp((t - start) / RING_SECONDS, 0, 1)
		local wide, side = 5 + 13 * (1 - (1 - u) * (1 - u)), math.max(0.8 * (1 - u), 0.05)
		for n = 1, RING_CUBES do
			local turn = (n + i * 0.5) / RING_CUBES * math.pi * 2
			table.insert(out, {
				cf = CFrame.new(math.cos(turn) * wide, side / 2 + 1.6 * math.sin(u * math.pi), MIDDLE.Z + math.sin(turn) * wide) * CFrame.Angles(0, -turn, 0),
				size = Vector3.new(side, side, side),
				transparency = if u > 0 and u < 1 then 0.1 else 1,
			})
		end
	end
	if grand == 3 then
		for i = 1, BEAMS do
			local start = times.crumble + times.swirl * 0.35 + i * 0.16
			local up = ease(t, start, start + 0.7) * (1 - ease(t, built, times.total - 0.1))
			local turn = math.pi * (1 + (i - 0.5) / BEAMS) -- behind the machine, so nothing is covered
			table.insert(out, {
				cf = CFrame.new(math.cos(turn) * 11, 14 * up, 1 + math.sin(turn) * 4),
				size = Vector3.new(0.7, math.max(28 * up, 0.05), 0.7),
				transparency = if up > 0.02 then 0.45 + 0.15 * math.sin(t * 9 + i) else 1,
			})
		end
	end
	return out
end

-- where the camera is and looks: a slow arc across the front, wider for a bigger step, that leans
-- in to read the word and ends close to the new machine. `aspect` is the screen's width over its
-- height: a narrow screen stands further back so nothing is cut off.
function Morph.view(plan: Plan, grand: number, t: number, aspect: number): (Vector3, Vector3)
	local times = plan.times
	local u = math.clamp(t / times.total, 0, 1)
	local word = times.crumble + times.swirl
	local lean = ease(t, word - 0.8, word) * (1 - ease(t, word + times.hold, word + times.hold + 1))
	local arc = math.rad(((-16 - 6 * grand) * (1 - u) + 10 * u) * (1 - 0.8 * lean))
	local across = 2 * math.tan(math.rad(Morph.Fov / 2)) * aspect -- studs seen per stud of distance
	local reach = math.max(36 + 2 * grand - 8 * u * u, 22 / across + 6)
	local reading = WORD_AT.Z + math.max(17, (plan.word.X + 3.5) / across)
	reach += (reading - reach) * lean
	return Vector3.new(math.sin(arc) * reach, 8 + 5 * u, math.cos(arc) * reach), Vector3.new(0, 10.6, 2)
end

return Morph
