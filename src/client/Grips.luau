-- The three timing games on screen: closing rings, circles in order, and a drag along a path.
-- Draws them, reads the presses, scores them with the shared rules (Shared/Grip) and tells the
-- server. ClawGame owns the claw; it hears about every result through `onBeat`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Economy = require(Shared:WaitForChild("Economy"))
local Grip = require(Shared:WaitForChild("Grip"))
local Rules = require(Shared:WaitForChild("Rules"))

local ClawHud = require(script.Parent.ClawHud)
local Fx = require(script.Parent.Fx)
local Particles = require(script.Parent.Particles)
local Settings = require(script.Parent.Settings)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local K = Config.Claw
local Grips = {}

local RING = 118 -- width of the ring to hit
local GROW = 2.3 -- how much wider a ring starts, in ring widths
local SHOW = 0.6 -- seconds the board is up before it starts

Grips.Colors = { Perfect = C.gold, Good = C.green, Miss = C.red }
local WORDS = { Perfect = "PERFECT!", Good = "GOOD!", Miss = "WEAK..." }

local TITLES = {
	rings = { "SQUEEZE!", "grip_rings", "Click or press SPACE as each ring closes", "Tap as each ring closes", "Press A as each ring closes" },
	dots = { "CONNECT!", "grip_dots", "Click the circles in order", "Tap the circles in order", "Press each circle's button, in order" },
	path = { "TRACE IT!", "grip_path", "Drag the knob along the line, ahead of the fuse", "Drag the knob along the line, ahead of the fuse",
		"Steer the knob along the line, ahead of the fuse" },
}

type Game = {
	step: (dt: number, now: number) -> (),
	press: ((at: Vector2?, now: number) -> ())?,
	button: ((key: Enum.KeyCode, now: number) -> ())?,
}

local live: any = nil

local function gamepad(): boolean
	local last = UserInputService:GetLastInputType()
	return last ~= nil and string.find(last.Name, "Gamepad") ~= nil
end

-- shared pieces ---------------------------------------------------------------------------

local function round(props: { [string]: any }): Frame
	props.AnchorPoint = Vector2.new(0.5, 0.5)
	return Ui.box(props, 999)
end

local function tween(object: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad), goal):Play()
end

-- a word that pops where the hit was, rises and goes
local function floater(at: UDim2, result: string, clear: number)
	local label = Ui.text({ Name = "Hit", AnchorPoint = Vector2.new(0.5, 0.5), Position = at - UDim2.fromOffset(0, clear - 28),
		Size = UDim2.fromOffset(320, 60), FontFace = Theme.Fonts.hit, TextSize = if live.compact then 32 else 50, TextWrapped = false,
		TextColor3 = Grips.Colors[result], Text = WORDS[result], Rotation = math.random(-7, 7), ZIndex = 9, Parent = live.layer })
	Theme.outline(label, nil, 0.12)
	tween(label, 0.24, { Position = at - UDim2.fromOffset(0, clear) }, Enum.EasingStyle.Back)
	task.delay(0.5, function()
		label:Destroy()
	end)
end

-- a hoop that runs outward from a hit
local function ripple(at: UDim2, size: number, color: Color3)
	if Settings.on("calm") then
		return
	end
	local hoop = round({ Position = at, Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, ZIndex = 7, Parent = live.layer })
	local stroke = Ui.border(hoop, 8, color)
	tween(hoop, 0.35, { Size = UDim2.fromOffset(size * 2.2, size * 2.2) })
	tween(stroke, 0.35, { Thickness = 0, Transparency = 1 })
	task.delay(0.36, function()
		hoop:Destroy()
	end)
end

local EFFECT = { Perfect = "perfect", Good = "good", Miss = "miss" }

local function land(result: string, at: UDim2, size: number)
	local s = live
	s.beat += 1
	ClawHud.judge(s.beat, result)
	floater(at, result, math.max(62, size * 0.5 + 34)) -- over the target, never on it
	if result ~= "Miss" then
		ripple(at, size, Grips.Colors[result])
	end
	Particles.screen(EFFECT[result], s.layer, at, { color = Grips.Colors[result], accent = s.color })
	s.onBeat(s.beat, s.count, result)
end

-- where a place on the board is on the page
local function place(x: number, y: number): UDim2
	return UDim2.fromOffset(live.middle.X + x * live.unit, live.middle.Y + y * live.unit)
end

local function toBoard(at: Vector2): (number, number)
	return (at.X - live.middle.X) / live.unit, (at.Y - live.middle.Y) / live.unit
end

-- a straight bar with round ends between two places on the board
local function bar(x1: number, y1: number, x2: number, y2: number, wide: number, props: { [string]: any }): Frame
	local dx, dy = (x2 - x1) * live.unit, (y2 - y1) * live.unit
	props.Position = place((x1 + x2) / 2, (y1 + y2) / 2)
	props.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + wide, wide)
	props.Rotation = math.deg(math.atan2(dy, dx))
	props.Parent = live.layer
	return round(props)
end

-- rings -------------------------------------------------------------------------------------------

local function rings(): Game
	local s = live
	local width = if s.compact then RING * 0.72 else RING
	local holder = Ui.clear({ Name = "Rings", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(width, width), Visible = false, Parent = s.layer })
	local function hoop(name: string, thickness: number, color: Color3, clear: number): (Frame, UIStroke)
		local frame = Ui.clear({ Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1), Parent = holder })
		Ui.round(999, frame)
		local stroke = Ui.border(frame, thickness, color)
		stroke.Transparency = clear
		return frame, stroke
	end
	local _, back = hoop("Back", 22, C.ink, 0.45)
	local _, good = hoop("Good", 10, C.green, 0.45)
	local _, perfect = hoop("Perfect", 10, C.gold, 0.05)
	-- marks on the target that the ring closes onto
	for i = 0, 3 do
		local turn = math.pi / 4 + i * math.pi / 2
		round({ Position = UDim2.fromScale(0.5 + math.cos(turn) * 0.5, 0.5 + math.sin(turn) * 0.5), Size = UDim2.fromOffset(20, 7),
			Rotation = math.deg(turn), BackgroundColor3 = C.text, ZIndex = 2, Parent = holder })
	end
	local echo, echoStroke = hoop("Echo", if s.compact then 2 else 3, s.color, 0.4)
	local ring, ringStroke = hoop("Ring", if s.compact then 6 else 9, C.text, 0)
	ring.ZIndex = 3

	-- one second of ring travel, in pixels of radius
	local speed = width / 2 * GROW / K.RingLead
	good.Thickness = s.good * speed
	back.Thickness = s.good * speed + 8
	perfect.Thickness = math.max(5, s.perfect * speed)
	local spot = UDim2.fromOffset(s.middle.X, s.middle.Y)
	holder.Position = spot
	local targets: { number } = s.answer.targets

	return {
		step = function(_, now)
			local target = targets[s.beat + 1]
			local left = (target or math.huge) - now
			holder.Visible = left < K.RingLead
			if left < -s.good then
				land("Miss", spot, width)
			elseif holder.Visible then
				local size = math.max(0.15, 1 + GROW * left / K.RingLead)
				ring.Size, echo.Size = UDim2.fromScale(size, size), UDim2.fromScale(1 + (size - 1) * 1.35, 1 + (size - 1) * 1.35)
				echoStroke.Transparency = math.clamp(1 - left / K.RingLead, 0.3, 1)
				ringStroke.Color = if math.abs(left) <= s.perfect then C.gold elseif math.abs(left) <= s.good then C.green else C.text
			end
		end,
		press = function(_, now)
			local target = targets[s.beat + 1]
			if target and now >= target - K.EarlyPress then
				s.send({ index = s.beat + 1, time = now })
				land(Rules.judge(now - target, s.perfect, s.good), spot, width)
			end
		end,
	}
end

-- dots -----------------------------------------------------------------------------------------------

local PAD_KEYS = { Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonA }
local PAD_LOOK = {
	ButtonX = { "X", Theme.hex("4FA3FF") }, ButtonY = { "Y", C.gold }, ButtonB = { "B", C.red }, ButtonA = { "A", C.green },
}

local function dots(): Game
	local s = live
	local places: { { number } } = s.answer.dots
	local limit = Grip.dotLimit(Economy, s.level)
	local size = K.DotSize * 2 * s.unit
	local opened, slipped = s.answer.begins, false
	local pad = gamepad()
	local out, links = {}, {}
	for i = 2, #places do
		local a, b = places[i - 1], places[i]
		links[i] = bar(a[1], a[2], b[1], b[2], if s.compact then 5 else 7, { BackgroundColor3 = C.edge, BackgroundTransparency = 0.35 })
		links[i].Visible = false
	end
	local lastKey
	for i, spot in places do
		local body = round({ Name = "Dot" .. i, Position = place(spot[1], spot[2]), Size = UDim2.fromOffset(0, 0), BackgroundColor3 = C.text,
			ZIndex = 4, Parent = s.layer })
		Theme.gradient(body, { C.card, C.window })
		local rim = Ui.border(body, if s.compact then 4 else 6, C.edge)
		local label = Ui.text({ Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0, 0.04), FontFace = Theme.Fonts.button, TextSize = size * 0.56,
			Text = tostring(i), TextColor3 = C.soft, ZIndex = 5, Parent = body })
		Theme.outline(label, nil, 0.1)
		local key
		if pad then
			repeat
				key = PAD_KEYS[math.random(#PAD_KEYS)]
			until key ~= lastKey
			lastKey = key
			local look = PAD_LOOK[key.Name]
			local plate = round({ Position = UDim2.fromScale(0.9, 0.9), Size = UDim2.fromScale(0.56, 0.56), BackgroundColor3 = look[2], ZIndex = 6, Parent = body })
			Ui.border(plate, 3)
			Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.button, TextSize = size * 0.34, TextColor3 = C.ink, Text = look[1], ZIndex = 7, Parent = plate })
		end
		-- the hoop that closes on the circle to click next
		local hoop = round({ Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(2, 2), BackgroundTransparency = 1, Visible = false, ZIndex = 4, Parent = body })
		local hoopStroke = Ui.border(hoop, if s.compact then 3 else 5, C.gold)
		out[i] = { body = body, rim = rim, label = label, key = key, hoop = hoop, hoopStroke = hoopStroke }
		task.delay((i - 1) * 0.05, function()
			if live == s then
				tween(body, 0.25, { Size = UDim2.fromOffset(size, size) }, Enum.EasingStyle.Back)
				if links[i] then
					links[i].Visible = true
				end
				Fx.play("circle_in", 1 + i * 0.08)
			end
		end)
	end

	local function open(i: number)
		local dot = out[i]
		if dot then
			dot.rim.Color, dot.label.TextColor3, dot.hoop.Visible = C.gold, C.text, true
			dot.body.ZIndex = 5
			dot.body.BackgroundColor3 = s.color:Lerp(C.text, 0.4)
		end
	end
	local function resolve(i: number, result: string)
		local dot, color = out[i], Grips.Colors[result]
		dot.hoop.Visible = false
		dot.rim.Color = color
		dot.label.TextColor3 = color
		if links[i] then
			links[i].BackgroundColor3, links[i].BackgroundTransparency = color, 0
		end
		tween(dot.body, 0.2, { Size = UDim2.fromOffset(size * 0.62, size * 0.62), BackgroundTransparency = 0.35 })
		slipped = false
		land(result, dot.body.Position, size)
		open(i + 1)
	end
	local shown = false

	local function hit(i: number, now: number)
		local spot = places[i]
		s.send({ index = i, time = now, x = spot[1], y = spot[2], slip = slipped })
		local result = Grip.judgeDot(Economy, now - opened, s.level, slipped)
		opened = now
		resolve(i, result)
	end
	local function wrong(i: number)
		slipped = true
		Fx.play("beat_miss", 1.25)
		local dot = out[i]
		dot.rim.Color = C.red
		task.delay(0.2, function()
			if live == s and i > s.beat + 1 then
				dot.rim.Color = C.edge
			end
		end)
	end

	return {
		step = function(_, now)
			if now < s.answer.begins then
				return
			end
			if not shown then
				shown = true
				open(1)
			end
			local i = s.beat + 1
			local dot = out[i]
			if not dot then
				return
			end
			local waited = now - opened
			if waited > limit then
				opened += limit
				resolve(i, "Miss")
				return
			end
			-- it closes just as the hit stops being perfect
			local perfect = Economy.Qte.dots.perfect * Grip.grow(Economy, s.level)
			local near = 1 + 1.1 * math.max(0, 1 - waited / perfect)
			dot.hoop.Size = UDim2.fromScale(near, near)
			dot.hoopStroke.Color = if waited <= perfect then C.gold elseif waited <= Economy.Qte.dots.good * Grip.grow(Economy, s.level) then C.green else C.red
		end,
		press = function(at, now)
			if not at or now < s.answer.begins or s.beat >= s.count then
				return
			end
			local x, y = toBoard(at)
			local best, bestOff = nil, K.DotSize * K.DotSlack
			for i = s.beat + 1, #places do
				local off = math.sqrt((places[i][1] - x) ^ 2 + (places[i][2] - y) ^ 2)
				if off <= bestOff then
					best, bestOff = i, off
				end
			end
			if best == s.beat + 1 then
				hit(best, now)
			elseif best then
				wrong(best)
			end
		end,
		button = function(key, now)
			local dot = out[s.beat + 1]
			if not dot or now < s.answer.begins then
				return
			end
			if dot.key == key then
				hit(s.beat + 1, now)
			elseif dot.key then
				slipped = true
				Fx.play("beat_miss", 1.25)
			end
		end,
	}
end

-- path ------------------------------------------------------------------------------------------------

local EMBER = Theme.hex("3B1430")

local function path(): Game
	local s = live
	local line = Grip.measure(s.answer.path)
	local begins = s.answer.begins
	local trace = Grip.trace(line, s.count, begins)
	local rules, grow = Economy.Qte.path, Grip.grow(Economy, s.level)
	local lanes, cores, state = {}, {}, {}
	local function lay(wide: number, color: Color3, clear: number, layer: number, into: { Frame }?)
		for i = 2, #line.points do
			local a, b = line.points[i - 1], line.points[i]
			local piece = bar(a[1], a[2], b[1], b[2], wide * 2 * s.unit, { BackgroundColor3 = color, BackgroundTransparency = clear, ZIndex = layer })
			if into then
				into[i] = piece
			end
		end
	end
	lay(rules.good * grow * 0.9 + 0.03, C.ink, 0, 2)
	lay(rules.good * grow * 0.9, C.card, 0, 3, lanes)
	lay(rules.perfect * grow * 0.55, C.edge, 0, 4, cores)

	-- a stop at the end of every stretch
	local stops = {}
	for i = 1, s.count do
		local x, y = Grip.along(line, line.length * i / s.count)
		local across = (if i == s.count then 0.3 else 0.22) * s.unit
		local stop = round({ Position = place(x, y), Size = UDim2.fromOffset(across, across), BackgroundColor3 = C.window, ZIndex = 5, Parent = s.layer })
		stops[i] = { body = stop, rim = Ui.border(stop, if s.compact then 3 else 5, C.text) }
	end
	local across = 0.3 * s.unit
	local knob = round({ Name = "Knob", Size = UDim2.fromOffset(across, across), BackgroundColor3 = C.text, ZIndex = 8, Parent = s.layer })
	Theme.gradient(knob, { s.color:Lerp(C.text, 0.6), s.color })
	Ui.border(knob, if s.compact then 4 else 6)
	round({ Position = UDim2.fromScale(0.36, 0.32), Size = UDim2.fromScale(0.26, 0.26), BackgroundColor3 = C.text, ZIndex = 9, Parent = knob })
	local halo = round({ Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.5, 1.5), BackgroundTransparency = 1, ZIndex = 7, Parent = knob })
	local haloStroke = Ui.border(halo, 4, C.gold)
	-- arrows that say which way to go
	local arrows = {}
	for i = 1, 4 do
		arrows[i] = Ui.text({ AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(40, 40), FontFace = Theme.Fonts.button,
			TextSize = 0.2 * s.unit, TextColor3 = C.gold, Text = ">", ZIndex = 6, Parent = s.layer })
	end
	local flame = round({ Name = "Fuse", Size = UDim2.fromOffset(0.17 * s.unit, 0.17 * s.unit), BackgroundColor3 = Theme.hex("FFB13B"), Visible = false, ZIndex = 7, Parent = s.layer })
	Ui.border(flame, 5, C.red)

	local hx, hy = line.points[1][1], line.points[1][2] -- where the knob is
	local offset: Vector2? = nil -- from the pointer to the knob, so a finger never has to cover it
	local samples: { number } = {}
	local sent, nextPuff, travelled = false, 0, 0

	local function finish()
		if sent then
			return
		end
		sent = true
		s.send({ index = 1, time = Workspace:GetServerTimeNow(), points = samples })
		-- whatever the fuse took is lost
		while s.beat < s.count do
			land("Miss", stops[s.beat + 1].body.Position, 0.3 * s.unit)
		end
	end

	return {
		step = function(dt, now)
			local clock = os.clock()
			local place_ = place(hx, hy)
			knob.Position = place_
			local pulse = 1.45 + 0.2 * math.sin(clock * 9)
			halo.Size, haloStroke.Transparency = UDim2.fromScale(pulse, pulse), if offset then 0.7 else 0
			if now < begins or sent then
				return
			end
			-- the knob moves as the pointer does, or at a set speed with a stick or keys
			local pointer = ClawHud.pointer()
			local x, y = hx, hy
			local moved = false
			if pointer then
				local px, py = toBoard(pointer)
				if not offset then
					offset = Vector2.new(hx - px, hy - py)
				end
				x, y = px + (offset :: Vector2).X, py + (offset :: Vector2).Y
				moved = true
			else
				offset = nil
				local stick = s.steer()
				if stick.Magnitude > 0.05 then
					x, y = hx + stick.X * K.StickSpeed * dt, hy + stick.Y * K.StickSpeed * dt
					moved = true
				end
			end
			x, y = math.round(x * 1000) / 1000, math.round(y * 1000) / 1000
			local before = #trace.results
			if moved and #samples < K.MaxSamples * 3 then
				table.insert(samples, x)
				table.insert(samples, y)
				table.insert(samples, now)
				Grip.follow(K, Economy, trace, s.level, x, y, now)
				travelled += math.abs(x - hx) + math.abs(y - hy)
				hx, hy = x, y
				if clock > nextPuff and travelled > 0.05 then
					nextPuff, travelled = clock + 0.04, 0
					Particles.screen("trail", s.layer, place_, { color = s.color })
				end
			end
			local ax, ay = Grip.along(line, trace.progress)
			-- let go, or too far off: back onto the line
			if not moved or (ax - hx) ^ 2 + (ay - hy) ^ 2 > K.PathHold ^ 2 then
				if moved then
					Fx.play("beat_miss", 1.25)
				end
				hx, hy, offset = ax, ay, nil
			end
			local burned = Grip.fuse(Economy, begins, now)
			flame.Visible = burned > 0
			if burned > 0 then
				local fx, fy = Grip.along(line, burned)
				flame.Position = place(fx, fy)
				if clock > (s.nextSpark or 0) then
					s.nextSpark = clock + 0.06
					Particles.screen("fuse", s.layer, flame.Position)
				end
			end
			for i = 2, #line.points do
				local look = if line.at[i] <= burned then "burned" elseif line.at[i] <= trace.progress then "done" else "ahead"
				if state[i] ~= look then
					state[i] = look
					lanes[i].BackgroundColor3 = if look == "burned" then EMBER elseif look == "done" then s.color:Lerp(C.window, 0.35) else C.card
					cores[i].BackgroundColor3 = if look == "burned" then C.red elseif look == "done" then C.gold else C.edge
				end
			end
			for i, arrow in arrows do
				local along = trace.progress + ((clock * 0.9 + (i - 1) * 0.28) % 1.12) + 0.25
				arrow.Visible = along < line.length - 0.1
				local x1, y1, turn = Grip.along(line, along)
				arrow.Position, arrow.Rotation = place(x1, y1), math.deg(turn)
			end
			for i = before + 1, #trace.results do
				local stop, color = stops[i], Grips.Colors[trace.results[i]]
				stop.rim.Color, stop.body.BackgroundColor3 = color, color
				land(trace.results[i], stop.body.Position, 0.3 * s.unit)
			end
			if Grip.traced(trace) or burned >= math.max(trace.progress, 1e-3) then
				finish()
			end
		end,
	}
end

local GAMES: { [string]: () -> Game } = { rings = rings, dots = dots, path = path }

-- running one -------------------------------------------------------------------------------------------

export type Setup = {
	answer: any, -- the server's grab message
	at: Vector3, -- the middle of the toy
	color: Color3,
	level: number, -- of the claw upgrade
	perfect: number,
	good: number,
	send: (any) -> (),
	steer: () -> Vector2,
	onBeat: (number, number, string) -> (),
}

-- shows what is coming at once, so there is a moment to read it
function Grips.announce(kind: string, count: number)
	local title = TITLES[kind]
	ClawHud.beginGrip(title[1], title[2], count)
	ClawHud.teach(if gamepad() then title[5] elseif UserInputService.TouchEnabled then title[4] else title[3])
end

function Grips.start(setup: Setup)
	Grips.close()
	local page, compact, scale = ClawHud.page()
	if not page then
		return
	end
	local unit = if compact then K.BoardUnit.compact else K.BoardUnit.wide
	local view = Workspace.CurrentCamera.ViewportSize / scale
	-- on the toy, but never off the edge of the screen
	local seen = Workspace.CurrentCamera:WorldToViewportPoint(setup.at)
	local kind = setup.answer.kind
	local wide, tall = (K.Board.x + K.DotSize) * unit, (K.Board.y + K.DotSize) * unit
	local middle = Vector2.new(seen.X, seen.Y) / scale
	if kind ~= "rings" then
		local top = if compact then 40 else 96
		middle = Vector2.new(math.clamp(middle.X, wide, math.max(wide, view.X - wide)),
			math.clamp(middle.Y, tall + top, math.max(tall + top, view.Y - tall - 24)))
	end
	live = setup :: any
	live.compact, live.unit, live.middle = compact, unit, middle
	live.count, live.beat = setup.answer.count, 0
	live.layer = Ui.clear({ Name = "Grip", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = page })
	if kind ~= "rings" then
		-- quietens the machine behind the board
		local shade = Ui.box({ Name = "Shade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.well, BackgroundTransparency = 1, Parent = live.layer })
		tween(shade, 0.3, { BackgroundTransparency = 0.45 })
	end
	live.game = GAMES[kind]()
end

-- when the board should be up
function Grips.shows(answer: any): number
	return if answer.kind == "rings" then answer.targets[1] - K.RingLead else answer.begins - SHOW
end

function Grips.step(dt: number)
	if live and live.beat < live.count then
		live.game.step(dt, Workspace:GetServerTimeNow())
	end
end

-- a click or tap at `at` on the page, or a key press with no place
function Grips.press(at: Vector2?)
	if live and live.beat < live.count and live.game.press then
		live.game.press(at, Workspace:GetServerTimeNow())
	end
end

function Grips.button(key: Enum.KeyCode)
	if live and live.beat < live.count and live.game.button then
		live.game.button(key, Workspace:GetServerTimeNow())
	end
end

function Grips.done(): boolean
	return live == nil or live.beat >= live.count
end

function Grips.close()
	if live then
		live.layer:Destroy()
		live = nil
	end
end

return Grips
