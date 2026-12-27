-- Every UI animation lives here: screens call these instead of making their own tweens, so
-- timings match and reduced motion is honoured in one place. How to use it: docs/reference/ui.md
-- Needs nothing but Roblox services, so any client script can require it.
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Anim = {}

-- seconds
Anim.Time = {
	hover = 0.12,
	press = 0.06,
	release = 0.22,
	open = 0.28, -- windows: short, so menus answer right away
	close = 0.15,
	popup = 0.38, -- toasts and banners
	popupOut = 0.34,
	unroll = 0.26, -- a ticket rolling out of its seal
	switchOff = 0.26, -- a sign going dark like an old screen
	step = 0.04, -- between items that arrive one after another
	count = 0.45, -- numbers rolling to their new value
}

local weak = { __mode = "k" }
local tokens = setmetatable({}, weak) -- newest show/hide wins
local homes = setmetatable({}, weak) -- where a moving object belongs
-- transparencies before a fade. Not weak: Roblox drops an Instance from a weak table once no script
-- holds it, even while it is on screen, and whatever was dropped mid-fade stayed see-through.
local faded: { [Instance]: { [string]: number } } = {}
local watched: { [Instance]: RBXScriptConnection } = {} -- forgets a faded object that is destroyed

local function forget(object: Instance)
	faded[object] = nil
	local connection = watched[object]
	if connection then
		watched[object] = nil
		connection:Disconnect()
	end
end
local fading = setmetatable({}, weak) -- the fade running on an object
local counts = setmetatable({}, weak)
local loops = setmetatable({}, weak)
local shiny = setmetatable({}, weak) -- starts the sway of each thing that sparkles
local disabled = setmetatable({}, weak) -- buttons switched off by a close

-- reduced motion ---------------------------------------------------------------

local wanted = false
local calm = false

-- true when the player asked for less motion, here or in Roblox's own settings
function Anim.reduced(): boolean
	if wanted then
		return true
	end
	local ok, value = pcall(function()
		return GuiService.ReducedMotionEnabled
	end)
	return ok and value == true
end

-- for the settings menu
function Anim.setReducedMotion(on: boolean)
	wanted = on
	if on then
		for object in loops do
			Anim.stop(object)
		end
	end
end

-- the "Reduce flashing" setting: nothing on screen blinks or glints. What already sways stops at once,
-- and sways again when it is turned off.
function Anim.setCalm(on: boolean)
	if calm == on then
		return
	end
	calm = on
	for object, start in shiny do
		if on then
			Anim.stop(object)
		else
			start()
		end
	end
end

-- basics ------------------------------------------------------------------------

function Anim.tween(object: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?): Tween
	local tween = TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad,
		direction or Enum.EasingDirection.Out), goal)
	tween:Play()
	return tween
end

-- the one UIScale this module drives on an object. It grows from the AnchorPoint, so centre
-- the anchor of anything that should grow from its middle.
function Anim.scale(object: Instance): UIScale
	local scale = object:FindFirstChild("AnimScale")
	if not scale then
		scale = Instance.new("UIScale")
		scale.Name = "AnimScale"
		scale.Parent = object
	end
	return scale :: UIScale
end

local function nextToken(object: Instance): number
	local token = (tokens[object] or 0) + 1
	tokens[object] = token
	return token
end

local function alive(object: Instance, token: number): boolean
	return tokens[object] == token and object.Parent ~= nil
end

-- buttons -----------------------------------------------------------------------

export type Feel = {
	hover: number?, -- size under the pointer or gamepad selection
	press: number?, -- size while held
	lift: number?, -- pixels up on hover
	sink: number?, -- pixels down while held
	onHover: ((boolean) -> ())?,
}

-- a mouse came over something that can be pressed; init.client gives it its sound
Anim.onHover = function() end

-- Hover, press and release for mouse, touch and gamepad. `body` is what moves: a centred
-- child (Anim.tile makes one), so the click area and any layout stay still.
function Anim.button(button: GuiButton, body: GuiObject?, feel: Feel?)
	local target: GuiObject = body or button
	local options: Feel = feel or {}
	local home = target.Position
	local scale = Anim.scale(target)
	local selected = false
	local last = "Idle"

	local function apply()
		local state = button.GuiState
		local name = if state == Enum.GuiState.Press then "Press"
			elseif state == Enum.GuiState.Hover or selected then "Hover"
			else "Idle"
		if name == last then
			return
		end
		local released = last == "Press"
		last = name
		local size, offset = 1, 0
		local seconds, style = Anim.Time.hover, Enum.EasingStyle.Quad
		if name == "Press" then
			size, offset, seconds = options.press or 0.94, options.sink or 0, Anim.Time.press
		elseif name == "Hover" then
			size, offset = options.hover or 1.05, -(options.lift or 0)
			if not released and not selected and UserInputService:GetLastInputType() ~= Enum.UserInputType.Touch then
				Anim.onHover()
			end
		end
		-- letting go springs back past the resting size
		if released then
			seconds, style = Anim.Time.release, Enum.EasingStyle.Back
		end
		if Anim.reduced() then
			size, seconds, style = 1, 0.05, Enum.EasingStyle.Linear
		end
		Anim.tween(scale, seconds, { Scale = size }, style)
		if options.lift or options.sink then
			Anim.tween(target, seconds, { Position = home + UDim2.fromOffset(0, offset) }, style)
		end
		if options.onHover then
			options.onHover(name ~= "Idle")
		end
	end

	button:GetPropertyChangedSignal("GuiState"):Connect(apply)
	button.SelectionGained:Connect(function()
		selected = true
		apply()
	end)
	button.SelectionLost:Connect(function()
		selected = false
		apply()
	end)
end

-- A plain button whose look sits in a centred body, for cards and slots inside a layout.
-- Parent the visuals to the body and connect Activated on the button.
function Anim.tile(props: { [string]: any }, feel: Feel?): (TextButton, Frame)
	local button = Instance.new("TextButton")
	button.BackgroundTransparency = 1
	button.AutoButtonColor = false
	button.Text = ""
	for key, value in props do
		if key ~= "Parent" then
			(button :: any)[key] = value
		end
	end
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.AnchorPoint = Vector2.new(0.5, 0.5)
	body.Position = UDim2.fromScale(0.5, 0.5)
	body.Size = UDim2.fromScale(1, 1)
	body.BorderSizePixel = 0
	body.Parent = button
	button.Parent = props.Parent
	Anim.button(button, body, feel)
	return button, body
end

-- appearing and leaving -----------------------------------------------------------

local function transparencyOf(object: Instance): { string }
	if object:IsA("UIStroke") or object:IsA("UIShadow") then
		return { "Transparency" }
	end
	if not object:IsA("GuiObject") then
		return {}
	end
	local list = { "BackgroundTransparency" }
	if object:IsA("TextLabel") or object:IsA("TextButton") then
		table.insert(list, "TextTransparency")
	elseif object:IsA("ImageLabel") or object:IsA("ImageButton") or object:IsA("ViewportFrame") then
		table.insert(list, "ImageTransparency")
	end
	return list
end

local EDGE = 40 -- pixels round a clip: rims and glows stick out of their objects

-- whether any of `object` can show inside the box from `low` to `high`; true when there is no telling
local function within(object: any, low: Vector2?, high: Vector2?): boolean
	if not low or not high then
		return true
	end
	local at, size = object.AbsolutePosition, object.AbsoluteSize
	if not at or not size or size.X == 0 and size.Y == 0 then
		return true
	end
	return at.X < high.X + EDGE and at.Y < high.Y + EDGE and at.X + size.X > low.X - EDGE and at.Y + size.Y > low.Y - EDGE
end

-- What would be seen to fade: not what is hidden, nor scrolled out of its window. A long page like the
-- SHOP is thousands of objects, and a tween for each of them froze the frame it closed on.
local function seen(root: Instance): { Instance }
	local out: { Instance } = {}
	local function walk(object: any, low: Vector2?, high: Vector2?)
		local gui = object:IsA("GuiObject")
		if gui and object ~= root and not object.Visible then
			return
		end
		local shows = not gui or within(object, low, high)
		if shows then
			table.insert(out, object)
		end
		if gui and (object.ClipsDescendants or object:IsA("ScrollingFrame")) then
			if not shows then
				return
			end
			local at, size = object.AbsolutePosition, object.AbsoluteSize
			if at and size and size.X > 0 then
				low, high = if low then low:Max(at) else at, if high then high:Min(at + size) else at + size
			end
		end
		for _, child in object:GetChildren() do
			-- a stroke or a shadow goes with what it is round
			if child:IsA("GuiObject") or shows then
				walk(child, low, high)
			end
		end
	end
	walk(root, nil, nil)
	return out
end

-- fades an object and everything in it out, or back to how it was
function Anim.fade(root: Instance, show: boolean, seconds: number)
	local all = if show then root:GetDescendants() else seen(root)
	if show then
		table.insert(all, root)
	end
	for _, object in all do
		local goal = {}
		local original = faded[object]
		if not original then
			if show then
				continue
			end
			original = {}
			for _, property in transparencyOf(object) do
				local value = (object :: any)[property] or 0
				if value < 1 then -- what is clear already needs no tween
					original[property] = value
				end
			end
			faded[object] = original
			watched[object] = object.Destroying:Connect(function()
				forget(object)
			end)
		end
		for property, value in original do
			goal[property] = if show then value else 1
		end
		if next(goal) then
			-- a fade still running would write over this one
			local running = fading[object]
			if running then
				running:Cancel()
				fading[object] = nil
			end
			if seconds > 0 then
				fading[object] = Anim.tween(object, seconds, goal)
			else
				for property, value in goal do
					(object :: any)[property] = value
				end
			end
		end
		if show then
			-- forget them, so a later change by the screen is not undone
			forget(object)
		end
	end
end

export type Entrance = {
	from: number?, -- starting size
	rise: number?, -- starts this many pixels low
	seconds: number?,
	delay: number?,
}

-- pops an object in: it grows into place with a small overshoot
function Anim.open(object: GuiObject, entrance: Entrance?)
	local options: Entrance = entrance or {}
	local token = nextToken(object)
	local home = homes[object] or object.Position
	homes[object] = home
	Anim.fade(object, true, 0)
	for _, button in disabled[object] or {} do
		button.Interactable = true
	end
	disabled[object] = nil
	local scale = Anim.scale(object)
	if Anim.reduced() then
		scale.Scale = 1
		object.Position = home
		return
	end
	local seconds = options.seconds or Anim.Time.open
	scale.Scale = options.from or 0.86
	object.Position = home + UDim2.fromOffset(0, options.rise or 18)
	local function go()
		if not alive(object, token) then
			return
		end
		Anim.tween(scale, seconds, { Scale = 1 }, Enum.EasingStyle.Back)
		Anim.tween(object, seconds, { Position = home }, Enum.EasingStyle.Quart)
	end
	if options.delay then
		task.delay(options.delay, go)
	else
		go()
	end
end

-- shrinks and fades an object away, then calls `done` (which destroys it unless given).
-- Its buttons stop answering at once, so a new screen can be used straight away.
-- Studio only (DevClient's `closing`): steps of a close to leave out, to find the one that costs
Anim.without = {} :: { [string]: boolean }

function Anim.close(object: GuiObject, done: (() -> ())?)
	local token = nextToken(object)
	local finish = done or function()
		if not Anim.without.destroy then
			object:Destroy()
		else
			object.Visible = false
		end
	end
	local off = disabled[object] or {}
	disabled[object] = off
	local all = if Anim.without.buttons then {} else object:GetDescendants()
	table.insert(all, object)
	for _, child in all do
		if child:IsA("GuiButton") and child.Interactable ~= false then
			child.Interactable = false
			table.insert(off, child)
		end
	end
	local seconds = if Anim.reduced() then 0.08 else Anim.Time.close
	if not Anim.reduced() and not Anim.without.scale then
		homes[object] = homes[object] or object.Position
		Anim.tween(Anim.scale(object), seconds, { Scale = 0.92 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		Anim.tween(object, seconds, { Position = homes[object] + UDim2.fromOffset(0, 14) }, Enum.EasingStyle.Quad,
			Enum.EasingDirection.In)
	end
	if not Anim.without.fade then
		Anim.fade(object, false, seconds)
	end
	task.delay(seconds, function()
		if tokens[object] == token then
			finish()
		end
	end)
end

-- for things that are kept and toggled rather than destroyed
function Anim.show(object: GuiObject, entrance: Entrance?)
	object.Visible = true
	Anim.open(object, entrance)
end

function Anim.hide(object: GuiObject)
	if not object.Visible then
		return
	end
	Anim.close(object, function()
		object.Visible = false
		-- leave it whole for the next time it is shown
		Anim.fade(object, true, 0)
		Anim.scale(object).Scale = 1
		object.Position = homes[object] or object.Position
	end)
end

-- moves a thing in from `offset` pixels away, without resizing it
function Anim.slide(object: GuiObject, offset: Vector2, delay: number?)
	local token = nextToken(object)
	local home = homes[object] or object.Position
	homes[object] = home
	if Anim.reduced() then
		object.Position = home
		return
	end
	object.Position = home + UDim2.fromOffset(offset.X, offset.Y)
	task.delay(delay or 0, function()
		if alive(object, token) then
			Anim.tween(object, Anim.Time.popup, { Position = home }, Enum.EasingStyle.Back)
		end
	end)
end

-- pops several things in one after another; the whole run never takes more than 0.35 s
function Anim.stagger(objects: { GuiObject }, entrance: Entrance?)
	if Anim.reduced() then
		return
	end
	local options: Entrance = entrance or {}
	local step = math.min(Anim.Time.step, 0.35 / math.max(1, #objects))
	for i, object in objects do
		local token = nextToken(object)
		local scale = Anim.scale(object)
		scale.Scale = options.from or 0.7
		task.delay((options.delay or 0) + (i - 1) * step, function()
			if alive(object, token) then
				Anim.tween(scale, options.seconds or Anim.Time.open, { Scale = 1 }, Enum.EasingStyle.Back)
			end
		end)
	end
end

-- glides a thing to a new resting place, for a list that closes up
function Anim.moveTo(object: GuiObject, position: UDim2)
	homes[object] = position
	if Anim.reduced() then
		object.Position = position
	else
		Anim.tween(object, Anim.Time.open, { Position = position }, Enum.EasingStyle.Quart)
	end
end

-- a stamp: lands from large (or from nothing) with a turn, and a small overshoot
function Anim.stamp(object: GuiObject, from: number, turn: number, delay: number?)
	local token = nextToken(object)
	local scale = Anim.scale(object)
	if Anim.reduced() then
		return
	end
	scale.Scale = from
	object.Rotation = turn
	object.Visible = false
	task.delay(delay or 0, function()
		if alive(object, token) then
			object.Visible = true
			Anim.tween(scale, Anim.Time.popup, { Scale = 1 }, Enum.EasingStyle.Back)
			Anim.tween(object, Anim.Time.popup, { Rotation = 0 }, Enum.EasingStyle.Back)
		end
	end)
end

-- the stamp backwards: spins down to nothing
function Anim.unstamp(object: GuiObject, delay: number?)
	local token = nextToken(object)
	task.delay(delay or 0, function()
		if alive(object, token) then
			local seconds = Anim.Time.popupOut / 2
			Anim.tween(Anim.scale(object), seconds, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
			Anim.tween(object, seconds, { Rotation = 90 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
	end)
end

-- a strip rolling out to its full width, or back up to `width`
function Anim.roll(object: GuiObject, width: number, delay: number?, back: boolean?)
	local token = nextToken(object)
	local goal = { Size = UDim2.new(UDim.new(0, width), object.Size.Y) }
	task.delay(delay or 0, function()
		if alive(object, token) then
			Anim.tween(object, Anim.Time.unroll, goal, if back then Enum.EasingStyle.Quad else Enum.EasingStyle.Back,
				if back then Enum.EasingDirection.In else Enum.EasingDirection.Out)
		end
	end)
end

-- switches a sign off like an old screen: squashed to a bright line, then to nothing
function Anim.switchOff(object: GuiObject, done: () -> ())
	local token = nextToken(object)
	local seconds = Anim.Time.switchOff / 2
	Anim.tween(object, seconds, { Size = UDim2.new(object.Size.X, UDim.new(0, 6)) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(seconds, function()
		if alive(object, token) then
			Anim.tween(object, seconds, { Size = UDim2.fromOffset(0, 6) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
	end)
	task.delay(seconds * 2, function()
		if tokens[object] == token then
			done()
		end
	end)
end

-- moves or turns something at a steady pace, once: rays, stripes, a glint
function Anim.drift(object: Instance, seconds: number, goal: { [string]: any })
	if not calm and not Anim.reduced() then
		Anim.tween(object, seconds, goal, Enum.EasingStyle.Linear)
	end
end

-- choreography: one piece of a bigger thing arriving or leaving on its own ------------------

export type Move = {
	offset: Vector2?, -- where it comes from and leaves to, in pixels from its place
	from: number?, -- the size it comes from and leaves at
	turn: number?, -- degrees it turns through on the way
	delay: number?,
	seconds: number?,
	keep: boolean?, -- stays Visible: in a row, hiding it would move its neighbors
}

local function placed(object: GuiObject): UDim2
	homes[object] = homes[object] or object.Position
	return homes[object]
end

-- Puts `object` in a see-through frame as big as its parent, pivoted on the object's own middle
-- (`x`, `y` as shares of the parent). Move and scale that: the object keeps its own place and bumps.
function Anim.cell(object: GuiObject, x: number, y: number): Frame
	local cell = Instance.new("Frame")
	cell.Name = "Cell"
	cell.BackgroundTransparency = 1
	cell.BorderSizePixel = 0
	cell.AnchorPoint = Vector2.new(x, y)
	cell.Position = UDim2.fromScale(x, y)
	cell.Size = UDim2.fromScale(1, 1)
	cell.ZIndex = object.ZIndex or 1 -- the mock engine has no default
	cell.Parent = object.Parent
	object.Parent = cell
	return cell
end

-- puts a piece straight back in its place, whole
function Anim.rest(object: GuiObject)
	nextToken(object)
	object.Position = placed(object)
	object.Rotation = 0
	Anim.scale(object).Scale = 1
	object.Visible = true
end

-- lands in its place with a small overshoot, after `delay`
function Anim.enter(object: GuiObject, move: Move)
	Anim.rest(object)
	if Anim.reduced() then
		return
	end
	local token, home, scale = nextToken(object), placed(object), Anim.scale(object)
	local offset = move.offset or Vector2.zero
	scale.Scale = move.from or 1
	object.Position = home + UDim2.fromOffset(offset.X, offset.Y)
	object.Rotation = move.turn or 0
	object.Visible = move.keep == true
	local function go()
		if not alive(object, token) then
			return
		end
		local seconds = move.seconds or Anim.Time.popup
		object.Visible = true
		Anim.tween(scale, seconds, { Scale = 1 }, Enum.EasingStyle.Back)
		Anim.tween(object, seconds, { Position = home, Rotation = 0 }, Enum.EasingStyle.Back)
	end
	if (move.delay or 0) > 0 then
		task.delay(move.delay, go)
	else
		go()
	end
end

-- the same backwards: winds up a little, then goes, and stays gone until `enter` or `rest`
function Anim.exit(object: GuiObject, move: Move)
	local token = nextToken(object)
	if Anim.reduced() then
		return
	end
	local home, scale = placed(object), Anim.scale(object)
	local offset = move.offset or Vector2.zero
	task.delay(move.delay or 0, function()
		if not alive(object, token) then
			return
		end
		local seconds = move.seconds or Anim.Time.close
		Anim.tween(scale, seconds, { Scale = move.from or 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		Anim.tween(object, seconds, { Position = home + UDim2.fromOffset(offset.X, offset.Y), Rotation = move.turn or 0 },
			Enum.EasingStyle.Back, Enum.EasingDirection.In)
		task.delay(seconds, function()
			if tokens[object] == token and not move.keep then
				object.Visible = false
			end
		end)
	end)
end

-- attention -------------------------------------------------------------------------

-- a quick bump, for something that changed
function Anim.punch(object: GuiObject, size: number?)
	if Anim.reduced() then
		return
	end
	local scale = Anim.scale(object)
	scale.Scale = size or 1.18
	Anim.tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
end

local function swing(object: GuiObject, angles: { number }, seconds: number)
	local token = nextToken(object)
	local home = object:GetAttribute("AnimRotation")
	if home == nil then
		home = object.Rotation
		object:SetAttribute("AnimRotation", home)
	end
	task.spawn(function()
		for _, angle in angles do
			if tokens[object] ~= token then
				return
			end
			Anim.tween(object, seconds, { Rotation = home + angle }, Enum.EasingStyle.Sine)
			task.wait(seconds)
		end
	end)
end

-- "no": locked, or too expensive
function Anim.shake(object: GuiObject)
	if Anim.reduced() then
		return
	end
	swing(object, { -5, 4, -3, 2, 0 }, 0.05)
end

-- a happy wobble: a coin landing, an icon under the pointer
function Anim.wiggle(object: GuiObject)
	if Anim.reduced() then
		return
	end
	swing(object, { -12, 9, -4, 0 }, 0.08)
end

-- stops a breathe or sway
function Anim.stop(object: Instance)
	local loop = loops[object]
	if loop then
		loops[object] = nil
		if loop.tween then
			loop.tween:Cancel()
		end
		for property, value in loop.rest do
			(loop.target :: any)[property] = value
		end
	end
end

local function cycle(object: Instance, target: Instance, goal: { [string]: any }, rest: { [string]: any }, period: number)
	if loops[object] or Anim.reduced() then
		return
	end
	local tween = TweenService:Create(target,
		TweenInfo.new(period / 2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), goal)
	tween:Play()
	loops[object] = { tween = tween, target = target, rest = rest }
	-- an endless tween would otherwise keep a destroyed screen alive
	object.Destroying:Connect(function()
		Anim.stop(object)
	end)
end

-- slowly grows and shrinks until Anim.stop. Do not use it on a button body: hover owns that.
function Anim.breathe(object: GuiObject, size: number?, period: number?)
	cycle(object, Anim.scale(object), { Scale = size or 1.12 }, { Scale = 1 }, period or 1.1)
end

-- rocks gently from side to side until Anim.stop
function Anim.sway(object: GuiObject, degrees: number?, period: number?)
	local home = object.Rotation
	local angle = degrees or 4
	if Anim.reduced() then
		return
	end
	object.Rotation = home - angle
	cycle(object, object, { Rotation = home + angle }, { Rotation = home }, period or 2.4)
end

-- a sway for something with stars or rays on it: "Reduce flashing" keeps it still too
function Anim.shimmer(object: GuiObject, degrees: number?, period: number?)
	local function start()
		if not calm then
			Anim.sway(object, degrees, period)
		end
	end
	shiny[object] = start
	object.Destroying:Connect(function()
		shiny[object] = nil
	end)
	start()
end

-- slides back and forth between two places, resting at each end: words too long for their space.
-- Stays at `from` with reduced motion. Anim.stop ends it.
local PAN_REST = 1.2
function Anim.pan(object: GuiObject, from: UDim2, to: UDim2, seconds: number)
	Anim.stop(object)
	object.Position = from
	if Anim.reduced() then
		return
	end
	local mine: any = { target = object, rest = { Position = from } }
	loops[object] = mine
	object.Destroying:Connect(function()
		Anim.stop(object)
	end)
	task.spawn(function()
		local there = true
		while true do
			task.wait(PAN_REST)
			if loops[object] ~= mine then
				return
			end
			mine.tween = Anim.tween(object, seconds, { Position = if there then to else from }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			there = not there
			task.wait(seconds)
		end
	end)
end

-- a neon tube catching: a few quick blinks
function Anim.flicker(label: TextLabel)
	if calm or Anim.reduced() then
		return
	end
	local token = nextToken(label)
	task.spawn(function()
		for _, step in { { 0.7, 0.05 }, { 0, 0.07 }, { 0.5, 0.04 }, { 0, 0.12 }, { 0.3, 0.03 }, { 0, 0 } } do
			if tokens[label] ~= token then
				break
			end
			label.TextTransparency = step[1]
			task.wait(step[2])
		end
		label.TextTransparency = 0
	end)
end

-- values ----------------------------------------------------------------------------------

-- writes a number at once, stopping a roll; the next `count` carries on from it
function Anim.set(label: TextLabel, value: number, format: (number) -> string)
	local entry = counts[label]
	if not entry then
		entry = { token = 0 }
		counts[label] = entry
	end
	entry.shown, entry.goal = value, value
	entry.token += 1
	label.Text = format(value)
end

-- rolls a number up or down to `value`; the first call just writes it. Returns true when it grew.
function Anim.count(label: TextLabel, value: number, format: (number) -> string, seconds: number?): boolean
	local entry = counts[label]
	if not entry then
		counts[label] = { shown = value, goal = value, token = 0 }
		label.Text = format(value)
		return false
	end
	if entry.goal == value then
		return false
	end
	local grew = value > entry.goal
	entry.goal = value
	entry.token += 1
	local token, from, started = entry.token, entry.shown, os.clock()
	if Anim.reduced() then
		entry.shown = value
		label.Text = format(value)
		return grew
	end
	task.spawn(function()
		while entry.token == token do
			local alpha = math.min(1, (os.clock() - started) / (seconds or Anim.Time.count))
			entry.shown = from + (value - from) * (1 - (1 - alpha) ^ 3)
			label.Text = format(if alpha >= 1 then value else math.floor(entry.shown))
			if alpha >= 1 then
				break
			end
			task.wait()
		end
	end)
	return grew
end

return Anim
