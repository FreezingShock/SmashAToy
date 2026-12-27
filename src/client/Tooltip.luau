-- The one tooltip of the game. Anything on screen gets one with a single call:
--
--   Tooltip.attach(button, function() return Tips.coins() end, { side = "left" })
--
-- The function is asked when the pointer arrives and a few times a second while the card is up, so
-- numbers stay true; nil shows nothing. What a card may hold: TooltipCard.luau. The words of the shared
-- ones: Tips.luau. How to use it: docs/reference/tooltips.md.
--
--   mouse    rest on it; a click puts it away until the pointer comes back
--   gamepad  select it
--   touch    hold a finger on it, which does not press it; with `tap`, for things that are not
--            buttons, a tap opens it and another puts it away
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Anim = require(script.Parent.Anim)
local TooltipCard = require(script.Parent.TooltipCard)
local Ui = require(script.Parent.Ui)

local Tooltip = {}

export type Side = "right" | "left" | "top" | "bottom"
export type Options = {
	side: Side?, -- where the card goes when there is room; the other sides are tried after it
	tap: boolean?,
}
type Entry = { object: GuiObject, make: () -> TooltipCard.Tip?, side: Side, tap: boolean, dismissed: boolean, ready: number,
	from: Vector2? } -- where it was on the screen when the mouse came to it; nil for a gamepad

-- seconds
local REST = 0.2 -- the pointer has to rest this long, so crossing the screen opens nothing
local PAD_REST = 0.4
local WARM = 0.35 -- after one closes, the next opens at once
local HOLD = 0.4 -- a finger
local STAY = 3 -- how long a card opened by touch stays after the finger lifts
local READ = 6 -- and one that a tap opened, which is there to be read
local FRESH = 0.2 -- between looking up its numbers again

local GAP, MARGIN = 14, 8 -- from what it belongs to, and from the edge of the screen
local SLACK = 6 -- pixels a thing may move, or lie from the pointer, and still count as under it
local WANDER = 14 -- pixels a holding finger may move before it is a swipe
local ORDER: { Side } = { "right", "left", "top", "bottom" }

local layer: Frame? = nil
local scaler: UIScale
local isCompact: () -> boolean

local pointer: Vector2? = nil -- the mouse, in the same pixels as AbsolutePosition
local over: { Entry } = {} -- everything under the pointer, or selected
local shown: { entry: Entry, card: TooltipCard.Card, spot: Frame, side: Side, at: Rect, asked: number }? = nil
local closedAt = -math.huge
local fading: Frame? = nil -- the card on its way out
local pinned: { entry: Entry, untilTime: number }? = nil -- opened by touch
local tapped: { entry: Entry, input: InputObject, from: Vector2, was: boolean }? = nil -- a finger on something with `tap`: a tap once it lifts, unless it swiped
local finger: { entry: Entry, input: InputObject, from: Vector2, since: number, held: boolean }? = nil

-- whether it can still be seen: nothing around it was hidden or taken away, and no list scrolled it out of sight
local function visible(object: GuiObject): boolean
	local from, size = object.AbsolutePosition, object.AbsoluteSize
	local to = from + size
	local laidOut = size.X > 0 and size.Y > 0
	local node: Instance? = object
	while node and not node:IsA("LayerCollector") do
		if node:IsA("GuiObject") then
			if not node.Visible then
				return false
			end
			if laidOut and node ~= object and node.ClipsDescendants then
				local a, b = node.AbsolutePosition, node.AbsolutePosition + node.AbsoluteSize
				if b.X > a.X and b.Y > a.Y and (to.X <= a.X or from.X >= b.X or to.Y <= a.Y or from.Y >= b.Y) then
					return false
				end
			end
		end
		node = node.Parent
	end
	return node ~= nil
end

-- Roblox says that the mouse left something only when the mouse moves, not when a list scrolls away under it. Asked
-- only once the thing has moved, so a button that grows or bounces under the pointer keeps its card.
local function slidAway(entry: Entry): boolean
	local at, size = entry.object.AbsolutePosition, entry.object.AbsoluteSize
	if not pointer or not entry.from or (at - entry.from).Magnitude <= SLACK then
		return false
	end
	return pointer.X < at.X - SLACK or pointer.Y < at.Y - SLACK or pointer.X > at.X + size.X + SLACK or pointer.Y > at.Y + size.Y + SLACK
end

local function byTouch(): boolean
	local ok, kind = pcall(function()
		return UserInputService:GetLastInputType()
	end)
	return ok and kind == Enum.UserInputType.Touch
end

-- in the layout's own units, as everything on the screen's root
local function rectOf(object: GuiObject): Rect
	local home, scale = (layer :: Frame).AbsolutePosition, scaler.Scale
	local from = (object.AbsolutePosition - home) / scale
	local size = object.AbsoluteSize / scale
	return Rect.new(from.X, from.Y, from.X + size.X, from.Y + size.Y)
end

local function screenSize(): Vector2
	local real = (layer :: Frame).AbsoluteSize
	return (if real.X > 0 then real else Workspace.CurrentCamera.ViewportSize) / scaler.Scale
end

-- Where a card of this size goes: its side, its top left corner, and how far along that edge the
-- pointer sits. Pure, for the tests.
function Tooltip.place(target: Rect, size: Vector2, screen: Vector2, wanted: Side): (Side, Vector2, number)
	local room = {
		right = screen.X - target.Max.X - GAP - MARGIN - size.X,
		left = target.Min.X - GAP - MARGIN - size.X,
		top = target.Min.Y - GAP - MARGIN - size.Y,
		bottom = screen.Y - target.Max.Y - GAP - MARGIN - size.Y,
	}
	local side = wanted
	if room[side] < 0 then
		for _, other in ORDER do
			if room[other] >= 0 then
				side = other
				break
			end
		end
		if room[side] < 0 then -- no side has room for all of it: the least bad one
			for _, other in ORDER do
				side = if room[other] > room[side] then other else side
			end
		end
	end
	local middle = (target.Min + target.Max) / 2
	local x = if side == "right" then target.Max.X + GAP elseif side == "left" then target.Min.X - GAP - size.X else middle.X - size.X / 2
	local y = if side == "bottom" then target.Max.Y + GAP elseif side == "top" then target.Min.Y - GAP - size.Y else middle.Y - size.Y / 2
	local corner = Vector2.new(math.clamp(x, MARGIN, math.max(MARGIN, screen.X - size.X - MARGIN)),
		math.clamp(y, MARGIN, math.max(MARGIN, screen.Y - size.Y - MARGIN)))
	local along = if side == "right" or side == "left" then (middle.Y - corner.Y) / size.Y else (middle.X - corner.X) / size.X
	return side, corner, math.clamp(along, 0, 1)
end

local function settle()
	local now = shown
	if not now then
		return
	end
	local size = now.card.size()
	local side, corner, along = Tooltip.place(now.at, size, screenSize(), now.side)
	now.spot.Position = UDim2.fromOffset(math.round(corner.X), math.round(corner.Y))
	now.spot.Size = UDim2.fromOffset(size.X, size.Y)
	now.card.point(side, along)
end

local function close()
	local now = shown
	if not now then
		return
	end
	shown = nil
	closedAt = os.clock()
	fading = now.spot
	now.card.leave(function()
		now.spot:Destroy()
	end)
end

local function open(entry: Entry, again: boolean?)
	local tip = entry.make()
	if not tip or not layer then
		if again then
			close()
		end
		return
	end
	local old = shown
	if old and again then
		old.spot:Destroy() -- the same card with other rows: no motion
	elseif old then
		close()
	end
	-- a card still on its way out goes at once, or it shows round the edges of the new one
	if fading then
		fading:Destroy()
		fading = nil
	end
	local quick = os.clock() - closedAt < WARM
	local spot = Ui.clear({ Name = "Spot", Parent = layer })
	local card = TooltipCard.new(spot, tip, isCompact(), function()
		if shown and shown.spot == spot then
			settle()
		end
	end)
	local at = rectOf(entry.object)
	local side, _, along = Tooltip.place(at, card.size(), screenSize(), entry.side)
	-- it grows out of the tip of its pointer
	card.root.AnchorPoint = if side == "right" then Vector2.new(0, along) elseif side == "left" then Vector2.new(1, along)
		elseif side == "top" then Vector2.new(along, 1) else Vector2.new(along, 0)
	card.root.Position = UDim2.fromScale(card.root.AnchorPoint.X, card.root.AnchorPoint.Y)
	shown = { entry = entry, card = card, spot = spot, side = side, at = at, asked = os.clock() }
	settle()
	if not again then
		card.arrive(quick)
	end
end

-- of the things under the pointer, the innermost and newest one that is still there
local function wanted(): Entry?
	if pinned then
		return pinned.entry
	end
	local best: Entry? = nil
	for i = #over, 1, -1 do
		local entry = over[i]
		if not best or entry.object:IsDescendantOf(best.object) then
			best = entry
		end
	end
	return if best and not best.dismissed then best else nil
end

local function step()
	local now = os.clock()
	for i = #over, 1, -1 do
		if not visible(over[i].object) or slidAway(over[i]) then
			table.remove(over, i)
		end
	end
	local tap = tapped
	if tap then
		local state = tap.input.UserInputState
		if (Vector2.new(tap.input.Position.X, tap.input.Position.Y) - tap.from).Magnitude > WANDER or state == Enum.UserInputState.Cancel then
			tapped = nil -- it scrolls the list
		elseif state == Enum.UserInputState.End then
			tapped = nil
			pinned = if tap.was then nil else { entry = tap.entry, untilTime = now + READ }
		end
	end
	local press = finger
	if press then
		local input = press.input
		local gone = input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel
		local moved = Vector2.new(input.Position.X, input.Position.Y) - press.from
		if gone or not visible(press.entry.object) then
			finger = nil
			if press.held then
				if pinned then
					pinned.untilTime = now + STAY
				end
				-- after the release has gone by, so that it is no press
				task.delay(0.1, function()
					(press.entry.object :: any).Interactable = true
				end)
			end
		elseif not press.held and moved.Magnitude > WANDER then
			finger = nil
		elseif not press.held and now - press.since >= HOLD then
			press.held = true
			pinned = { entry = press.entry, untilTime = math.huge }
			-- letting go of a button that was held to read about it must not press it
			if press.entry.object:IsA("GuiButton") then
				(press.entry.object :: any).Interactable = false
			end
		end
	end
	if pinned and (now > pinned.untilTime or not visible(pinned.entry.object)) then
		pinned = nil
	end

	local want = wanted()
	if shown and shown.entry ~= want then
		close()
	end
	if want and not shown and (pinned or now >= want.ready) then
		open(want)
	end
	local up = shown
	if not up then
		return
	end
	if now - up.asked >= FRESH then
		up.asked = now
		local tip = up.entry.make()
		if not tip then
			close()
			return
		elseif not up.card.update(tip) then
			open(up.entry, true)
			return
		end
	end
	-- follow what it belongs to, but not each small bounce of it
	local at = rectOf(up.entry.object)
	if (at.Min - up.at.Min).Magnitude > 4 or (at.Max - up.at.Max).Magnitude > 4 then
		up.at = at
		settle()
	end
end

-- once, on the screen's root, over everything else
function Tooltip.mount(root: Frame, scale: UIScale, compact: () -> boolean)
	local first = layer == nil
	layer = Ui.clear({ Name = "Tooltips", Size = UDim2.fromScale(1, 1), ZIndex = 100, Parent = root })
	scaler, isCompact = scale, compact
	if first then
		RunService.RenderStepped:Connect(step)
		UserInputService.InputChanged:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.MouseWheel then
				pointer = Vector2.new(input.Position.X, input.Position.Y)
			end
		end)
		UserInputService.InputBegan:Connect(function(input)
			-- a touch anywhere else puts away what a touch opened
			if input.UserInputType == Enum.UserInputType.Touch and pinned and (not finger or finger.input ~= input) then
				local at = pinned
				task.defer(function()
					if pinned == at and not (finger and finger.entry == at.entry) then
						pinned = nil
					end
				end)
			end
		end)
	end
end

function Tooltip.attach(object: GuiObject, make: () -> TooltipCard.Tip?, options: Options?)
	local given: Options = options or {}
	local entry: Entry = { object = object, make = make, side = given.side or "right", tap = given.tap == true, dismissed = false, ready = 0 }
	local function enter(rest: number)
		entry.dismissed = false
		entry.ready = os.clock() + (if shown or os.clock() - closedAt < WARM then 0 else rest)
		if not table.find(over, entry) then
			table.insert(over, entry)
		end
	end
	local function leave()
		local i = table.find(over, entry)
		if i then
			table.remove(over, i)
		end
	end
	if entry.tap then
		object.Active = true -- it answers a tap, so the tap is not a swing at the toy behind it
	end
	object.MouseEnter:Connect(function()
		if not byTouch() then -- a touch also "enters", and never leaves
			pinned = nil
			entry.from = object.AbsolutePosition
			enter(REST)
		end
	end)
	object.MouseLeave:Connect(leave)
	object.SelectionGained:Connect(function()
		entry.from = nil
		enter(PAD_REST)
	end)
	object.SelectionLost:Connect(leave)
	object.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			entry.dismissed = not entry.tap
		elseif input.UserInputType == Enum.UserInputType.Touch then
			local from = Vector2.new(input.Position.X, input.Position.Y)
			if entry.tap then
				local was = pinned ~= nil and pinned.entry == entry
				tapped = { entry = entry, input = input, from = from, was = was }
			elseif not finger or object:IsDescendantOf(finger.entry.object) then
				finger = { entry = entry, input = input, from = from, since = os.clock(), held = false }
			end
		end
	end)
end

-- puts away whatever is up, for a screen that takes over
function Tooltip.hide()
	table.clear(over)
	pinned, tapped = nil, nil
	close()
end

-- for the tests and previews
function Tooltip.current(): (Frame?, Side?)
	return if shown then shown.card.root else nil, if shown then shown.side else nil
end

return Tooltip
