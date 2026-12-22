-- The upgrade animation as pure math: the old machine crumbles into cubes from the ground up, the
-- cubes swirl around it, spell out what was reached, then stack up as the new machine.
-- `plan` decides every cube once; `pose` says where it is at time t. The client only draws it.
-- The upgrade workshop (client/UpgradeStage) runs weapons, gear and workers through it too.
local ClawMorph = {}

export type Times = { crumble: number, swirl: number, hold: number, build: number, finish: number, total: number }
export type Chunk = { cf: CFrame, size: Vector3, color: Color3, neon: boolean, y: number }
export type Cube = {
	from: Chunk, to: Chunk?,
	letter: Vector3?, -- its place in the word; the others ring around it
	angle: number, height: number, radius: number, -- its place in the swirl
	appears: number, leaves: number, lands: number,
	spin: Vector3,
}
export type Plan = { cubes: { Cube }, times: Times, high: number, glow: Color3, cell: number, word: Vector3 }

local WORD_AT = Vector3.new(0, 10.4, 11) -- in front of the machine
local MIDDLE = Vector3.new(0, 9.5, 1.6)
ClawMorph.Fov = 58 -- of the camera that shows it

local FLIGHT = 0.55 -- seconds a cube takes to reach its place in the new machine

-- 1 = stage 2, 2 = stage 3, 3 = a new rarity: each one longer than the last
local TIMES = {
	{ crumble = 0.9, swirl = 0.8, hold = 0.7, build = 1.2, finish = 0.6 },
	{ crumble = 1.1, swirl = 1.2, hold = 0.9, build = 1.6, finish = 0.8 },
	{ crumble = 1.4, swirl = 1.8, hold = 1.4, build = 2.2, finish = 1.2 },
}

function ClawMorph.grand(stage: number): number
	return if stage == 1 then 3 else stage - 1
end

function ClawMorph.times(grand: number): Times
	local t = table.clone(TIMES[grand]) :: any
	t.total = t.crumble + t.swirl + t.hold + t.build + t.finish
	return t
end

-- 5 by 5 letters; only the ones the words below need
local FONT = {
	A = { " ### ", "#   #", "#####", "#   #", "#   #" }, C = { " ####", "#    ", "#    ", "#    ", " ####" },
	D = { "#### ", "#   #", "#   #", "#   #", "#### " }, E = { "#####", "#    ", "#### ", "#    ", "#####" },
	G = { " ####", "#    ", "#  ##", "#   #", " ####" }, H = { "#   #", "#   #", "#####", "#   #", "#   #" },
	I = { "###", " # ", " # ", " # ", "###" }, L = { "#    ", "#    ", "#    ", "#    ", "#####" },
	M = { "#   #", "## ##", "# # #", "#   #", "#   #" }, N = { "#   #", "##  #", "# # #", "#  ##", "#   #" },
	O = { " ### ", "#   #", "#   #", "#   #", " ### " }, P = { "#### ", "#   #", "#### ", "#    ", "#    " },
	R = { "#### ", "#   #", "#### ", "#  # ", "#   #" }, S = { " ####", "#    ", " ### ", "    #", "#### " },
	T = { "#####", "  #  ", "  #  ", "  #  ", "  #  " }, U = { "#   #", "#   #", "#   #", "#   #", " ### " },
	V = { "#   #", "#   #", "#   #", " # # ", "  #  " }, Y = { "#   #", " # # ", "  #  ", "  #  ", "  #  " },
	["2"] = { "#### ", "    #", " ### ", "#    ", "#####" }, ["3"] = { "#### ", "    #", " ### ", "    #", "#### " },
	[" "] = { "  ", "  ", "  ", "  ", "  " },
}

-- the cells of a word, centred, and the size of one cell in studs
function ClawMorph.word(text: string): ({ Vector3 }, number)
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
	local cell = math.min(0.95, 21.5 / math.max(x, 1))
	for i, at in cells do
		cells[i] = Vector3.new((at.X - x / 2 - 0.5 + 0.5) * cell, at.Y * cell, 0)
	end
	return cells, cell * 0.92
end

-- a part says where it is with pos and rot, or with a CFrame in cf
local function frameOf(part: any): CFrame
	if part.cf then
		return part.cf
	end
	local rot = part.rot or { 0, 0, 0 }
	return CFrame.new(part.pos[1], part.pos[2], part.pos[3]) * CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
end

-- cuts a machine's parts into at most `limit` pieces, the biggest first
function ClawMorph.chunks(parts: { any }, limit: number): { Chunk }
	local solid = {}
	for _, part in parts do
		if (part.transparency or 0) < 0.5 then
			table.insert(solid, part)
		end
	end
	table.sort(solid, function(a, b)
		local va, vb = a.size[1] * a.size[2] * a.size[3], b.size[1] * b.size[2] * b.size[3]
		return va > vb
	end)
	local edge, cuts, total = 1.6, {}, 0
	repeat
		edge += 0.4
		total = 0
		for i, part in solid do
			local n = {}
			for axis = 1, 3 do
				n[axis] = math.max(1, math.round(part.size[axis] / edge))
			end
			cuts[i] = n
			total += n[1] * n[2] * n[3]
		end
	until total <= limit * 1.25 or edge > 7
	local out: { Chunk } = {}
	for i, part in solid do
		local n, cf = cuts[i], frameOf(part)
		local size = Vector3.new(part.size[1] / n[1], part.size[2] / n[2], part.size[3] / n[3])
		local color = Color3.fromRGB(part.color[1], part.color[2], part.color[3])
		for x = 1, n[1] do
			for y = 1, n[2] do
				for z = 1, n[3] do
					if #out >= limit then
						return out
					end
					local at = cf * CFrame.new((x - (n[1] + 1) / 2) * size.X, (y - (n[2] + 1) / 2) * size.Y, (z - (n[3] + 1) / 2) * size.Z)
					table.insert(out, { cf = at, size = size, color = color, neon = part.material == "Neon", y = at.Position.Y })
				end
			end
		end
	end
	return out
end

-- when the crumbling reaches height y, and when the new machine is stacked that high
function ClawMorph.crumbleAt(plan: Plan, y: number): number
	return plan.times.crumble * (0.12 + 0.68 * math.clamp(y / plan.high, 0, 1))
end
function ClawMorph.landAt(plan: Plan, y: number): number
	local t = plan.times
	return t.crumble + t.swirl + t.hold + FLIGHT + (t.build - FLIGHT) * math.clamp(y / plan.high, 0, 1)
end

function ClawMorph.plan(from: { any }, to: { any }, grand: number, text: string, glow: Color3, limit: number, random: () -> number): Plan
	local times = ClawMorph.times(grand)
	local a, b = ClawMorph.chunks(from, limit), ClawMorph.chunks(to, limit)
	local letters, cell = ClawMorph.word(text)
	local plan: Plan = { cubes = {}, times = times, high = 22, glow = glow, cell = cell, word = Vector3.zero }
	for _, at in letters do
		plan.word = plan.word:Max(Vector3.new(math.abs(at.X), math.abs(at.Y), 0) * 2 + Vector3.new(cell, cell, 0))
	end
	local count = math.max(#a, #b)
	-- letters go to cubes spread over the whole machine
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
		if order[i] then
			letterOf[order[i]] = at
		end
	end
	for i = 1, count do
		local source, target = a[(i - 1) % #a + 1], b[i]
		local appears = ClawMorph.crumbleAt(plan, source.y)
		local at = source.cf.Position
		plan.cubes[i] = {
			from = source,
			to = target,
			letter = letterOf[i],
			angle = math.atan2(at.Z - MIDDLE.Z, at.X) + (random() - 0.5) * 0.8,
			height = 1.5 + 17 * random(),
			radius = 8.5 + 3 * random(),
			appears = appears,
			leaves = appears + times.crumble * (0.06 + 0.16 * random()),
			lands = if target then ClawMorph.landAt(plan, target.y) - 0.06 * random() else times.crumble + times.swirl + times.hold + FLIGHT * (0.5 + random()),
			spin = Vector3.new(random() * 6 - 3, random() * 6 - 3, random() * 6 - 3),
		}
	end
	return plan
end

local function ease(t: number, a: number, b: number): number
	local u = math.clamp((t - a) / (b - a), 0, 1)
	return u * u * (3 - 2 * u)
end

-- a cube's frame (in the machine's space), size and color at time t; nil while it is not there
function ClawMorph.pose(plan: Plan, cube: Cube, t: number): (CFrame?, Vector3?, Color3?)
	if t < cube.appears or t >= cube.lands + 0.05 then
		return nil, nil, nil
	end
	local times = plan.times
	local spun = times.crumble + times.swirl
	local side = 0.86
	local cubeSize = Vector3.new(side, side, side)
	if t < cube.leaves then
		-- shaking loose
		local shake = 0.1 * math.sin(t * 70 + cube.angle * 9)
		return cube.from.cf * CFrame.new(shake, 0, -shake), cube.from.size * 0.94, cube.from.color
	end
	-- the swirl: speeds up, rises and tightens until the word forms
	local age = t - cube.leaves
	local turn = cube.angle + age * 1.2 + age * age * (if times.swirl > 1.5 then 1.1 else 1.3)
	local tight = 1 - 0.22 * ease(t, times.crumble, spun)
	local ring = Vector3.new(
		math.cos(turn) * cube.radius * tight,
		cube.height + math.sin(t * 2.4 + cube.angle) * 0.7,
		MIDDLE.Z + math.sin(turn) * cube.radius * tight * 0.48
	)
	local up = ease(t, cube.leaves, cube.leaves + 0.5)
	local at = cube.from.cf.Position:Lerp(ring, up)
	local rot = CFrame.Angles(cube.spin.X * age, cube.spin.Y * age, cube.spin.Z * age)
	local size = cube.from.size:Lerp(cubeSize, up)
	local color = cube.from.color:Lerp(if cube.to then cube.to.color else plan.glow, ease(t, times.crumble, spun))

	if cube.letter then
		local join = ease(t, spun - 0.55, spun)
		local wave = math.sin(t * 6 - cube.letter.X * 0.45) * 0.22
		at = at:Lerp(WORD_AT + cube.letter + Vector3.new(0, wave, 0), join)
		rot = rot:Lerp(CFrame.identity, join)
		size = size:Lerp(Vector3.new(plan.cell, plan.cell, plan.cell), join)
		color = color:Lerp(plan.glow:Lerp(Color3.new(1, 1, 1), 0.3 + 0.2 * math.sin(t * 6 - cube.letter.X * 0.45)), join)
	else
		-- the rest open up into a turning frame around the word, so it can be read
		local open = ease(t, spun - 0.6, spun)
		local loop = cube.angle * 3 + cube.height + t * 0.7
		local band = 1 + 0.12 * (cube.radius - 10)
		at = at:Lerp(Vector3.new(math.cos(loop) * 15.6 * band, WORD_AT.Y + math.sin(loop) * 6.8 * band, 8), open)
		size = size:Lerp(cubeSize * 0.8, open)
	end

	local target = cube.to
	local start = cube.lands - FLIGHT
	if t > start then
		local u = ease(t, start, cube.lands)
		if target then
			-- drops in from above so the machine stacks up
			local hop = Vector3.new(0, math.sin(u * math.pi) * 2.2, 0)
			at = at:Lerp(target.cf.Position, u) + hop
			rot = rot:Lerp(target.cf.Rotation, u)
			size = size:Lerp(target.size, u * u)
			color = color:Lerp(target.color, u)
		else
			size *= 1 - u * 0.98
		end
	end
	return CFrame.new(at) * rot, size, color
end

export type Extra = { cf: CFrame, size: Vector3, transparency: number, dark: boolean? }

local RING_SECONDS, RING_CUBES, BEAMS = 0.9, 20, 5

-- rings of cubes racing over the floor and, for a new rarity, beams of light around the machine.
-- The list always has the same length, so the client can keep one part for each; 1 is unseen.
function ClawMorph.extras(plan: Plan, grand: number, t: number): { Extra }
	local times = plan.times
	local built = times.crumble + times.swirl + times.hold + times.build
	local spun = times.crumble + times.swirl
	-- a dark board behind the word, so it reads against any room
	local board = ease(t, spun - 0.35, spun) * (1 - ease(t, spun + times.hold, spun + times.hold + 0.4))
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
function ClawMorph.view(plan: Plan, grand: number, t: number, aspect: number): (Vector3, Vector3)
	local times = plan.times
	local u = math.clamp(t / times.total, 0, 1)
	local word = times.crumble + times.swirl
	local lean = ease(t, word - 0.8, word) * (1 - ease(t, word + times.hold, word + times.hold + 1))
	local arc = math.rad(((-16 - 6 * grand) * (1 - u) + 10 * u) * (1 - 0.8 * lean))
	local across = 2 * math.tan(math.rad(ClawMorph.Fov / 2)) * aspect -- studs seen per stud of distance
	local reach = math.max(36 + 2 * grand - 8 * u * u, 22 / across + 6)
	local reading = WORD_AT.Z + math.max(17, (plan.word.X + 3.5) / across)
	reach += (reading - reach) * lean
	return Vector3.new(math.sin(arc) * reach, 8 + 5 * u, math.cos(arc) * reach), Vector3.new(0, 10.6, 2)
end

return ClawMorph
