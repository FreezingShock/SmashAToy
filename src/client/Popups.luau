-- The two pop-ups. Both take a message as src/shared/Notices.luau describes it.
--   Popups.notice(data)   a prize ticket that rolls out of its seal: small news, up to three at a time
--   Popups.banner(data)   a marquee with chasing bulbs, for the big moments: one at a time, above the notices
-- A banner also takes `sub` (its second line), `color`, `seconds` and `level` (1 to 3: how big a win).
-- Hud.luau says where they go (Popups.place) and when they must wait (Popups.pause).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Badges = require(Shared:WaitForChild("Badges"))
local Config = require(Shared:WaitForChild("Config"))
local HudLayout = require(Shared:WaitForChild("HudLayout"))
local Notices = require(Shared:WaitForChild("Notices"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Store = require(Shared:WaitForChild("Store"))
local Workers = require(Shared:WaitForChild("Workers"))

local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local CharmArt = require(script.Parent.CharmArt)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local Particles = require(script.Parent.Particles)
local Settings = require(script.Parent.Settings)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ticket = require(script.Parent.Ticket)
local ToyPreview = require(script.Parent.ToyPreview)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors
local K = Config.Popups

local Popups = {}

export type Message = { [string]: any }
export type Place = {
	x: number, -- 0 to 1 across the screen, and the side they hang from
	inset: number, -- pixels in from that side
	top: number, -- the first one's top edge
	quiet: boolean?, -- see Panels.Panel
	low: boolean, -- stacked up from the bottom instead
	slot: Vector2?, -- one at a time here instead, from the middle of the screen: a window with room in its header
	max: number?,
}

type Notice = {
	key: string, message: Message, count: number, amount: number?, holder: Frame, ticket: Frame, medal: Frame, words: Frame,
	text: TextLabel, label: TextLabel, value: TextLabel?, worth: Frame?, born: number, token: number, kind: Notices.Kind, face: { Color3 },
	width: number, wide: number, left: number, -- the ticket's, what its words need, and where they start
}
type Banner = {
	id: string, root: Frame, sign: Frame, words: Frame, medal: Frame, main: TextLabel, sub: TextLabel, amount: number?, token: number, seconds: number, level: number, fixed: boolean?,
}

local layer: Frame? = nil
local layout: HudLayout.Layout
local place: Place = { x = 0.5, inset = 0, top = 0, low = false }
local paused = false
local live: { Notice } = {} -- oldest first
local waiting: { Message } = {}
local banner: Banner? = nil
-- the guide card's drawer, which no pop-up may lie over (Popups.card)
local card: { top: () -> number?, shut: () -> (), road: (() -> number?)? }? = nil

-- looks ------------------------------------------------------------------------------

local faceOf, fill, loud = Ticket.face, Ticket.fill, Ticket.loud

local function faceFor(data: Message, kind: Notices.Kind): { Color3 }
	if data.color then
		return faceOf(data.color)
	end
	local rarity = data.rarity and Rarity.Info[data.rarity]
	-- Common's grey says nothing, so it keeps the kind's own color
	if rarity and data.rarity ~= "Common" then
		return faceOf(Color3.fromRGB(rarity.trim[1], rarity.trim[2], rarity.trim[3]))
	end
	return Theme.Faces[kind.face]
end

local function iconFor(data: Message, kind: Notices.Kind): string
	local name: string? = nil
	if data.tool then
		name = data.tool
	elseif data.bag then
		name = Icons.bag(data.bag)
	elseif data.worker then
		local info = Workers.kind(data.worker)
		name = info and info.icon
	elseif data.boost then
		local boost = Store.Boosts[data.boost]
		local item = boost and Store.get(boost.item)
		name = item and item.icon
	elseif data.item then
		local item = Store.get(data.item)
		name = item and item.icon
	elseif data.machine then
		-- claw_epic_1 has its machine's icon, claw_epic; vending machines share one
		name = string.gsub(data.machine, "_%d$", "")
		if not Icons.ready(name :: string) then
			name = if string.find(data.machine, "vend") then "vending" elseif string.find(data.machine, "^drop_") then "drop" elseif string.find(data.machine, "^cannon_") then "cannon" else nil
		end
	end
	return if name and Icons.ready(name) then name else kind.icon
end

-- the seal with the picture of what this is about; `size` across
local function seal(parent: Instance, data: Message, kind: Notices.Kind, face: { Color3 }, size: number): Frame
	local _, id = Notices.kind(data.kind, data.tone)
	local shape = Badges.of({ rarity = data.rarity, character = data.character, worker = data.worker, kind = id })
	local medal = Ticket.seal(parent, face, size, shape)
	local picture: GuiObject
	if data.toy then
		picture = ToyPreview.new(data.toy, medal, data.trait)
		picture.Size = UDim2.fromScale(0.72, 0.72)
	elseif data.charm then
		picture = CharmArt.picture(medal, data.charm, math.floor(size * 0.58))
	else
		picture = Icons.new(iconFor(data, kind), math.floor(size * 0.62), medal)
	end
	picture.AnchorPoint = Vector2.new(0.5, 0.5)
	picture.Position = UDim2.fromScale(0.5, 0.5)
	picture.ZIndex = 3
	return medal
end

-- turning light rays behind a seal
local function rays(parent: Instance, at: UDim2, size: number, color: Color3, seconds: number)
	if not Art.ready("burst") then
		return
	end
	local art = Art.new("burst", { Name = "Rays", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size, size),
		ImageColor3 = color, ImageTransparency = 0.6, ZIndex = 0, Parent = parent })
	Anim.drift(art, seconds, { Rotation = 28 * seconds })
end

-- a glint that crosses a ticket or sign
local function glint(parent: GuiObject, width: number, delay: number)
	if Settings.on("calm") or Anim.reduced() then
		return
	end
	local bar = Ui.box({ Name = "Glint", Position = UDim2.fromOffset(-90, 0), Size = UDim2.new(0, 80, 1, 0), BackgroundColor3 = C.text, ZIndex = 3,
		Parent = parent })
	local fade = Ui.make("UIGradient", { Rotation = 20, Parent = bar })
	fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 1) })
	task.delay(delay, function()
		if bar.Parent then
			Anim.drift(bar, 0.45, { Position = UDim2.fromOffset(width + 20, 0) })
			task.wait(0.5)
			bar:Destroy()
		end
	end)
end

local function plus(kind: Notices.Kind): (number) -> string
	return function(n: number)
		return (if kind.sum then "+" else "") .. Ui.coinText(n)
	end
end

-- notices ------------------------------------------------------------------------------

local early = false -- a new player who has not sold yet: see Popups.firstSale

local function bannerRoom(): number
	return if banner and not banner.fixed then banner.root.Size.Y.Offset + layout.pop.gap else 0
end

-- about how wide a line comes out: Roblox cannot say before it is drawn
local function wide(text: string, size: number, per: number): number
	return math.ceil((utf8.len(text) or 0) * size * per)
end

local function spot(index: number, width: number): UDim2
	local pop = layout.pop
	-- the seal reaches past its ticket's left end: half of that back, so the two sit centered
	local lean = math.ceil((pop.medal - pop.height) / 4)
	if place.slot then
		return UDim2.new(0.5, place.slot.X + lean, 0.5, place.slot.Y - pop.height / 2)
	end
	local step = (index - 1) * (pop.height + pop.gap)
	-- the seal reaches past its ticket
	local over = math.ceil((pop.medal - pop.height) / 2)
	local x = if place.x == 1 then -place.inset - width / 2 else lean
	return if place.low
		then UDim2.new(place.x, x, 1, -over - pop.height - 4 - step)
		else UDim2.new(place.x, x, 0, place.top + over + bannerRoom() + step)
end

-- whether the nth notice would lie over the road (see Popups.card)
local function overRoad(index: number): boolean
	local road = if card and not place.low and not place.slot then (card.road and card.road()) else nil
	return road ~= nil and spot(index, 0).Y.Offset + layout.pop.height > road
end

local function limit(): number
	local most = if banner or place.slot or early then 1 else (place.max or layout.pop.max)
	-- a wide phone is low: what has no room above the road waits its turn, for a banner too
	while most > (if banner then 0 else 1) and overRoad(most) do
		most -= 1
	end
	return most
end

local function arrange()
	for i, notice in live do
		-- the newest sits at the bottom of the screen when they stack from there
		Anim.moveTo(notice.holder, spot(if place.low then #live - i + 1 else i, notice.width))
	end
end

local pump: () -> ()

-- off the screen at once; one nobody had time to read comes back later
local function putAway(index: number)
	local notice = table.remove(live, index) :: Notice
	if os.clock() - notice.born < K.Least then
		table.insert(waiting, 1, notice.message)
	end
	notice.holder:Destroy()
end

local function endNotice(notice: Notice)
	local at = table.find(live, notice)
	if not at then
		return
	end
	table.remove(live, at)
	if Anim.reduced() then
		Anim.close(notice.holder)
	else
		-- it rolls back up into its seal, which spins away
		Anim.roll(notice.ticket, layout.pop.height, 0, true)
		Anim.unstamp(notice.medal, Anim.Time.unroll * 0.75)
		task.delay(Anim.Time.unroll, function()
			notice.ticket.Visible = false
		end)
		task.delay(Anim.Time.unroll + Anim.Time.popupOut / 2, function()
			notice.holder:Destroy()
		end)
	end
	arrange()
end

local function endLater(notice: Notice)
	notice.token += 1
	local token = notice.token
	task.delay(Notices.hold(notice.text.Text, notice.kind.win == true, K), function()
		if notice.token == token and table.find(live, notice) then
			endNotice(notice)
			pump()
		end
	end)
end

-- A ticket is as wide as what it says, up to the layout's width.
local function fit(notice: Notice, stub: number): number
	local pop = layout.pop
	local least = if layout.compact then 170 else 220
	local need = notice.left + notice.wide + (if stub > 0 then stub + 6 else 0) + math.ceil(pop.height * 0.15) + 12
	return math.clamp(need, least, pop.width)
end

local function resize(notice: Notice, width: number, stub: number)
	local pop = layout.pop
	notice.width = width
	notice.holder.Size = UDim2.fromOffset(width, pop.height)
	notice.words.Size = UDim2.fromOffset(width - notice.left - math.ceil(pop.height * 0.15) - 4, pop.height)
	local space = notice.words.Size.X.Offset - (if stub > 0 then stub + 4 else 0)
	notice.text.Size = UDim2.fromOffset(space, notice.text.Size.Y.Offset)
	notice.label.Size = UDim2.fromOffset(space, notice.label.Size.Y.Offset)
	if notice.worth then
		(notice.worth :: Frame).Position = UDim2.fromOffset(notice.words.Size.X.Offset, 0)
	end
end

-- the end of the ticket past the tear line: coins, or how many times it happened
local function setWorth(notice: Notice, text: string, coin: boolean)
	local compact, pop = layout.compact, layout.pop
	local size = if compact then 18 else 24
	local art = if coin then size + 2 else 0
	local stub = math.ceil(#text * size * 0.52) + art + (if compact then 14 else 22)
	if notice.worth then
		-- grows with a longer number, and never jumps back and forth with a shorter one
		stub = math.max(stub, (notice.worth :: Frame).Size.X.Offset)
		notice.worth.Size = UDim2.fromOffset(stub, pop.height)
	else
		local worth = Ui.clear({ Name = "Worth", AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(stub, pop.height), Parent = notice.words })
		Ticket.tear(worth, pop.height, compact)
		-- the row pops from its middle when the number changes
		local row = Ui.clear({ Name = "Row", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 1, 0.5, 0), Size = UDim2.fromScale(1, 1),
			Parent = worth })
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 3),
			Parent = row })
		if coin then
			Icons.new("coin", art, row).LayoutOrder = 1
		end
		local value = Ui.text({ Name = "Value", Size = UDim2.fromOffset(0, size), AutomaticSize = Enum.AutomaticSize.X, FontFace = Theme.Fonts.value,
			TextSize = size, TextWrapped = false, LayoutOrder = 2, Text = text, Parent = row })
		loud(value, Theme.Faces.yellow, if compact then 2 else 3)
		notice.worth, notice.value = worth, value
	end
	local width = math.max(fit(notice, stub), notice.width)
	resize(notice, width, stub)
	notice.ticket.Size = UDim2.fromOffset(width, pop.height)
	if place.x == 1 then
		arrange() -- it grew: its right end stays at the edge of the title screen
	end
end

local function sparkle(notice: Notice, amount: number)
	local effect = notice.kind.effect
	if effect then
		local pop = layout.pop
		Particles.screen(effect, notice.holder, UDim2.new(0, pop.height / 2, 0.5, 0), { color = notice.face[1], accent = notice.face[2],
			scale = if layout.compact then 0.55 else 0.8, amount = amount })
	end
end

local function sayNo(notice: Notice)
	if notice.kind.no then
		Anim.shake(notice.medal)
	end
end

local function open(data: Message)
	local parent = layer
	if not parent then
		return
	end
	local kind = Notices.kind(data.kind, data.tone)
	local compact, pop = layout.compact, layout.pop
	local face = faceFor(data, kind)
	local height = pop.height
	local edge = math.ceil(height * 0.15)
	local left = math.floor(height / 2 + pop.medal / 2) + (if compact then 3 else 6)

	-- A short line is a name and reads large. A long one shrinks into two lines, and then the heading
	-- goes, as a ticket is too low for all three: the seal and the color already say it.
	local small, big = if compact then 11 else 13, if compact then 15 else 19
	local room = pop.width - left - edge - 12 - (if data.amount then (if compact then 80 else 100) else 0)
	local named = wide(data.text, big, 0.54) <= room
	if not named then
		big = if compact then 12 else 15
	end
	local long = wide(data.text, big, 0.52) > room
	local need = if long then room else math.max(wide(data.text, big, if named then 0.54 else 0.52), wide(kind.label, small, 0.5))

	local holder = Ui.clear({ Name = "Notice", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(pop.width, height), Parent = parent })
	local ticket = Ui.clear({ Name = "Ticket", Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = holder })
	-- built for the widest, so the stripes still reach the end of a ticket that grows
	local shine = Ticket.body(ticket, pop.width, height, face)

	-- the words keep their places while the ticket rolls out over them
	local clip = Ui.clear({ Name = "Clip", Size = UDim2.new(1, -edge, 1, 0), ClipsDescendants = true, ZIndex = 3, Parent = ticket })
	local words = Ui.clear({ Name = "Words", Position = UDim2.fromOffset(left, 0), Size = UDim2.fromOffset(0, height), Parent = clip })
	local top = math.floor((height - small - big - 2) / 2)
	local label = Ui.text({ Name = "Kind", Position = UDim2.fromOffset(0, top - 1), Size = UDim2.fromOffset(0, small + 2),
		FontFace = Theme.Fonts.button, TextSize = small, TextColor3 = face[2], TextWrapped = false, Text = kind.label, Parent = words })
	Theme.outline(label, nil, 0.16)
	label.Visible = not long
	local from = if long then math.floor(height * 0.1) else top + small + 1
	local text = Ui.text({ Name = "Message", Position = UDim2.fromOffset(0, from),
		Size = UDim2.fromOffset(0, if long then height - from * 2 else big + 4), TextScaled = true,
		FontFace = if named then Theme.Fonts.name else Theme.Fonts.body, Text = data.text, Parent = words })
	Ui.make("UITextSizeConstraint", { MaxTextSize = big, Parent = text })
	Theme.outline(text, nil, 0.12)

	local medal = seal(holder, data, kind, face, pop.medal)
	medal.Position = UDim2.new(0, height / 2, 0.5, 0)

	local notice: Notice = { key = data.key, message = data, count = 1, amount = data.amount, holder = holder, ticket = ticket, medal = medal,
		words = words, text = text, label = label, value = nil, worth = nil, born = os.clock(), token = 0, kind = kind, face = face,
		width = 0, wide = need, left = left }
	resize(notice, fit(notice, 0), 0)
	ticket.Size = UDim2.fromOffset(notice.width, height)
	table.insert(live, notice)
	local over = if card and not place.low then card.top() else nil
	if over and spot(if place.low then 1 else #live, notice.width).Y.Offset + height > over then
		(card :: any).shut()
	end
	holder.Position = spot(if place.low then 1 else #live, notice.width)
	arrange()

	if notice.amount then
		local format = plus(kind)
		setWorth(notice, format(notice.amount :: number), true)
		if kind.sum then
			Anim.count(notice.value :: TextLabel, 0, format)
			task.delay(Anim.Time.unroll, function()
				if holder.Parent and notice.count == 1 then
					Anim.count(notice.value :: TextLabel, notice.amount :: number, format)
				end
			end)
		end
	end
	if Anim.reduced() then
		Anim.fade(holder, false, 0)
		Anim.fade(holder, true, 0.15)
	else
		-- the seal stamps down, then the ticket rolls out of it
		local width = notice.width
		ticket.Size = UDim2.fromOffset(height, height)
		Anim.stamp(medal, 0.2, -120)
		Anim.roll(ticket, width, 0.12)
	end
	glint(shine, notice.width, 0.5)
	task.delay(0.14, function()
		if holder.Parent then
			sparkle(notice, 1)
		end
	end)
	task.delay(Anim.Time.popup + 0.05, function()
		if table.find(live, notice) then
			sayNo(notice)
			if kind.win then
				Particles.screen("confetti", holder, UDim2.fromScale(0.5, 0.5), { color = face[1], accent = C.gold,
					scale = if compact then 0.45 else 0.7, amount = 0.6 })
			end
		end
	end)
	if kind.sound then
		Fx.play(kind.sound)
	end
	endLater(notice)
end

-- news that can wait stays while a window is open, and a quiet window holds all but refusals
local function held(kind: Notices.Kind): boolean
	return (place.low and kind.later == true) or (place.quiet == true and not kind.no)
end

-- the next message that may be shown now
local function nextUp(): number?
	-- finds (Notices `sold`) are said one at a time: a worker ticket waits while a new charm is up
	local finding = banner ~= nil and Notices.kind((banner :: Banner).id).sold == true
	for _, notice in live do
		finding = finding or notice.kind.sold == true
	end
	for i, data in waiting do
		local kind = Notices.kind(data.kind, data.tone)
		-- before the first sale one thing is said at a time; a refusal still shakes its head at once
		if not (held(kind) or finding and kind.sold or early and (kind.sold or banner and not kind.no)) then
			return i
		end
	end
	return nil
end

-- shows what is waiting, as far as there is room
local quiet = 0 -- no new ticket before this

-- new tickets wait this many seconds: a shot is on (client/FinalSmash)
function Popups.hush(seconds: number)
	quiet = math.max(quiet, os.clock() + seconds)
	task.delay(seconds + 0.02, pump)
end

function pump()
	if paused or not layer or os.clock() < quiet then
		return
	end
	while #live > limit() do
		-- the banner needs the room: news nobody had time to read comes back after it
		local last = live[#live]
		if os.clock() - last.born < K.Least and last.count == 1 then
			table.insert(waiting, 1, last.message)
		end
		endNotice(last)
	end
	local at = nextUp()
	while at do
		if #live >= limit() then
			if not live[1] then -- no room beside the banner, whose end calls this again
				return
			end
			local left = K.Least - (os.clock() - live[1].born)
			if left > 0 then
				task.delay(left + 0.02, pump)
				return
			end
			endNotice(live[1])
		end
		open(table.remove(waiting, at) :: Message)
		at = nextUp()
	end
end

-- the same thing again: the one on screen counts it
local function again(notice: Notice, data: Message)
	notice.count += 1
	if data.amount and notice.amount then
		notice.amount = if notice.kind.sum then notice.amount + data.amount else data.amount
		local format = plus(notice.kind)
		setWorth(notice, format(notice.amount :: number), true)
		Anim.count(notice.value :: TextLabel, notice.amount :: number, format)
	else
		setWorth(notice, `x{notice.count}`, false);
		(notice.value :: TextLabel).Text = `x{notice.count}`
	end
	Anim.punch(notice.medal, 1.2)
	Anim.punch((notice.value :: TextLabel).Parent :: GuiObject, 1.35)
	sparkle(notice, 0.6)
	sayNo(notice)
	if notice.kind.sound then
		-- each one a little higher
		Fx.play(notice.kind.sound, 1 + math.min(notice.count - 1, 8) * 0.05)
	end
	endLater(notice)
end

function Popups.notice(data: Message)
	local _, id = Notices.kind(data.kind, data.tone)
	local message = table.clone(data)
	message.key = data.key or `{id}:{data.text}`
	for _, notice in live do
		if notice.key == message.key then
			again(notice, message)
			return
		end
	end
	for _, other in waiting do
		if other.key == message.key then
			if other.amount and message.amount then
				other.amount = if Notices.Kinds[id].sum then other.amount + message.amount else message.amount
			end
			return
		end
	end
	if #waiting >= K.Waiting then
		table.remove(waiting, 1)
	end
	table.insert(waiting, message)
	pump()
end

-- the banner ------------------------------------------------------------------------------

local TAGS = 34 -- what a toy's labels add under the sign
local SCALES = { 0.9, 1, 1.05 } -- how large the sign is at each level
local COUNTS = { 0.45, 0.7, 1.05 } -- seconds the number runs

local function endBanner(now: boolean?)
	local old = banner
	if not old then
		return
	end
	banner = nil
	if now then
		old.root:Destroy()
	elseif Anim.reduced() then
		Anim.close(old.root)
	else
		-- the sign switches off, and the seal spins away
		old.words.Visible = false
		Anim.unstamp(old.medal)
		Anim.switchOff(old.sign, function()
			old.root:Destroy()
		end)
	end
	arrange()
	pump()
end

local function endBannerLater(one: Banner)
	one.token += 1
	local token = one.token
	task.delay(one.seconds, function()
		if banner == one and one.token == token then
			endBanner()
		end
	end)
end

local function burst(one: Banner, kind: Notices.Kind, face: { Color3 })
	local compact = layout.compact
	local scale = (if compact then 0.65 else 1) * SCALES[one.level]
	-- from the seal and the sign's two ends, so nothing hides the number
	if kind.effect then
		Particles.screen(kind.effect, one.root, one.medal.Position, { color = face[1], accent = face[2], scale = scale * 1.2, amount = 0.3 + one.level * 0.25 })
	end
	if one.level == 3 then
		for _, x in { 0.04, 0.96 } do
			Particles.screen("confetti", one.root, UDim2.fromScale(x, 0.5), { color = face[1], accent = C.pink, scale = scale,
				amount = 0.35 })
		end
	end
end

function Popups.banner(data: Message)
	local parent = layer
	if not parent then
		return
	end
	local kind, id = Notices.kind(data.kind, data.tone)
	local current = banner
	-- another sale while the last is still up adds to it
	if current and current.id == id and kind.sum and current.amount and data.amount then
		current.amount += data.amount
		if data.note then
			current.sub.Text = data.note
		end
		Anim.count(current.main, current.amount :: number, plus(kind))
		Anim.punch(current.main, 1.25)
		Anim.punch(current.medal, 1.2)
		Fx.play(kind.sound or "news_coins", 1.1)
		endBannerLater(current)
		return
	end
	endBanner(true)
	-- a find on the marquee has the screen to itself: a find already on a ticket makes way
	if kind.sold then
		for i = #live, 1, -1 do
			local notice = live[i]
			if notice.kind.sold then
				if os.clock() - notice.born < K.Least then
					table.insert(waiting, 1, notice.message)
				end
				endNotice(notice)
			end
		end
	end

	local level = math.clamp(data.level or 2, 1, 3)
	local compact, pop, size = layout.compact, layout.pop, SCALES[level]
	local face = faceFor(data, kind)
	local width, height = math.floor(pop.bannerWidth * size), math.floor(pop.bannerHeight * size)
	-- a sum of coins is the biggest thing the sign says, so its sign is taller
	if data.amount then
		height = math.floor(height * 1.24)
	end
	local inset = math.ceil(height * (if data.amount then 0.18 else 0.2))
	local room = height - inset * 2
	local kicker = math.floor(room * 0.34) -- the word over a sum
	local numberSize = room - kicker + 2 -- Ui.text makes a number's font bigger to match
	local coin = math.floor((room - kicker) * 1.12)
	-- the sign is as wide as its words, never under two thirds of its full width
	do
		local words = if data.amount
			then math.max(coin + 6 + wide(plus(kind)(data.amount), Ui.valueSize(numberSize), 0.45), wide(data.note or "", kicker + 2, 0.5))
			else math.max(wide(data.text or kind.label, room * 0.66, 0.56), wide(data.sub or "", room * 0.36, 0.5))
		width = math.clamp(math.floor(height * 0.42 + height * 0.58) + words + height, math.floor(width * 0.66), width)
	end
	local seconds = data.seconds or (K.Banner + (level - 1) * 0.4)
	local top = if place.low then layout.toy.top else place.top
	-- a call to hit the thing in the middle of the screen sits low, above the guide card
	local fixed = kind.low and not place.low
	if fixed then
		top = layout.screen.h - layout.hint.bottom - layout.hint.height - (if layout.compact then 0 else layout.hint.saving) - height - 8
	end
	-- over the open drawer it steps up above it, and with no room there the drawer makes way
	local tall = height + 8 + (if data.trait or data.size then TAGS else 0)
	local over = if card and not place.low then card.top() else nil
	if over and top + tall > over then
		if over - tall >= place.top then
			top, fixed = over - tall, true
		else
			(card :: any).shut()
		end
	end
	local lean = math.floor(height * 0.08) -- as with a ticket, the seal and sign sit centered together
	local root = Ui.clear({ Name = "Banner", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, lean, 0, top + height / 2 + 4),
		Size = UDim2.fromOffset(width, height), ZIndex = 2, Parent = parent })
	local medalSize = math.floor(height * 1.24)
	local medalAt = UDim2.new(0, math.floor(height * 0.42), 0.5, 0)
	rays(root, medalAt, medalSize * (1.1 + level * 0.1), face[2], seconds + 1)

	local sign = Ui.clear({ Name = "Sign", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
		ZIndex = 2, Parent = root })
	if Art.ready("marquee") then
		local art = Art.new("marquee", { Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Stretch, Parent = sign })
		Theme.gradient(art, { face[2], face[1], face[1] })
		fill(sign, face, { Position = UDim2.fromScale(0.037, 0.18), Size = UDim2.fromScale(0.926, 0.64) })
	else
		local plate = Ui.card({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = face[3], Parent = sign }, face[1])
		Theme.glow(plate, face[1], 24, 0.4)
	end
	if Art.ready("marquee_a") and Art.ready("marquee_b") then
		local a = Art.new("marquee_a", { Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Stretch, ZIndex = 2, Parent = sign })
		local b = Art.new("marquee_b", { Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Stretch, ZIndex = 2, Visible = false, Parent = sign })
		-- the bulbs take turns, unless flashing is turned down
		if not Settings.on("calm") and not Anim.reduced() then
			task.spawn(function()
				while a.Parent and root.Parent do
					task.wait(0.2)
					if not Settings.on("calm") then
						a.Visible, b.Visible = b.Visible, a.Visible
					end
				end
			end)
		end
	end
	local shine = Ui.clear({ Name = "Shine", Position = UDim2.fromOffset(inset, inset), Size = UDim2.new(1, -inset * 2, 1, -inset * 2),
		ClipsDescendants = true, ZIndex = 3, Parent = sign })
	glint(shine, width, 0.45)

	-- right of the seal: the number or word, and a line under it
	local left = math.floor(height * 0.42 + medalSize / 2)
	local words = Ui.clear({ Name = "Words", Position = UDim2.fromOffset(left, inset), Size = UDim2.new(1, -left - inset, 1, -inset * 2), ZIndex = 4,
		Parent = root })
	local format = plus(kind)
	local main: TextLabel, sub: TextLabel
	local row: Frame? = nil
	if data.amount then
		-- the word on top, then the coin with the amount beside it
		sub = Ui.text({ Name = "Sub", Size = UDim2.new(1, 0, 0, kicker + 2), FontFace = Theme.Fonts.button, TextScaled = true, TextWrapped = false,
			Text = data.note or kind.label .. "!", Parent = words })
		Ui.make("UITextSizeConstraint", { MaxTextSize = kicker + 2, Parent = sub })
		local line = Ui.clear({ Name = "Sum", Position = UDim2.fromOffset(0, kicker), Size = UDim2.new(1, 0, 0, room - kicker), Parent = words })
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6),
			Parent = line })
		Icons.new("coin", coin, line).LayoutOrder = 1
		main = Ui.text({ Name = "Main", Size = UDim2.fromOffset(0, Ui.valueSize(numberSize)), AutomaticSize = Enum.AutomaticSize.X,
			FontFace = Theme.Fonts.value, TextSize = numberSize, TextWrapped = false, LayoutOrder = 2, Text = format(data.amount), Parent = line })
		row = line
	else
		local subSize = math.floor(room * (if compact then 0.42 else 0.36))
		local mainHeight = room - subSize
		main = Ui.text({ Name = "Main", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, mainHeight * 0.52),
			Size = UDim2.new(1, 0, 0, mainHeight + 10), FontFace = Theme.Fonts.button, TextScaled = true, TextWrapped = false,
			Text = data.text or kind.label, Parent = words })
		Ui.make("UITextSizeConstraint", { MaxTextSize = mainHeight + 4, Parent = main })
		sub = Ui.text({ Name = "Sub", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 1), Size = UDim2.new(1, 0, 0, subSize + 2),
			FontFace = Theme.Fonts.button, TextScaled = true, TextWrapped = false, Text = data.sub or "", Parent = words })
		Ui.make("UITextSizeConstraint", { MaxTextSize = subSize + 2, Parent = sub })
	end
	loud(main, if data.amount then Theme.Faces.yellow else face, if compact then 2 else 4)
	Theme.outline(sub, nil, 0.14)

	local medal = seal(root, data, kind, face, medalSize)
	medal.Position = medalAt

	-- a toy that rolled something wears its labels under the sign
	if data.trait or data.size then
		local tags = Ui.clear({ Name = "Tags", Position = UDim2.new(0, 0, 1, 6), Size = UDim2.new(1, 0, 0, 28), Parent = root })
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8), Parent = tags })
		for i, spec in { Tag.size(data.size) or false, Tag.trait(data.trait) or false } :: { any } do
			if spec then
				spec.value = nil
				Tag.new(tags, spec, if compact then 10 else 14).LayoutOrder = i
			end
		end
	end

	local one: Banner = { id = id, root = root, sign = sign, words = words, medal = medal, main = main, sub = sub, amount = data.amount, token = 0, fixed = fixed == true,
		seconds = seconds, level = level }
	banner = one
	if Anim.reduced() then
		Anim.fade(root, false, 0)
		Anim.fade(root, true, 0.15)
	else
		-- the sign swings down, the seal stamps onto it and the words land last
		Anim.open(sign, { from = 0.35, rise = -height, seconds = Anim.Time.popup })
		Anim.stamp(medal, 1.6, 60, 0.1)
		Anim.stamp(row or main, 1.9, -5, 0.16)
		Anim.stamp(sub, 0.5, 0, 0.22)
	end
	if data.amount then
		Anim.count(main, 0, format)
		task.delay(0.2, function()
			if banner == one then
				Anim.count(main, one.amount :: number, format, COUNTS[level])
			end
		end)
		-- the number settles with a last bump
		task.delay(0.2 + COUNTS[level], function()
			if banner == one then
				Anim.punch(main, 1.12 + level * 0.06)
				if level >= 2 then
					burst(one, kind, face)
				end
			end
		end)
	end
	task.delay(0.24, function()
		if banner == one then
			burst(one, kind, face)
		end
	end)
	if kind.sound then
		Fx.play(kind.sound)
	end
	while live[1] and overRoad(#live) do -- pushed down onto the road
		putAway(#live)
	end
	arrange()
	pump()
	endBannerLater(one)
end

-- whether one is up at the top of the screen, where a phone's boost cards reach under it
function Popups.showing(): boolean
	return not place.low and (banner ~= nil or #live > 0)
end

-- where and when ------------------------------------------------------------------------------

-- (`road`: where the road over the card begins, while it shows)
function Popups.card(top: () -> number?, shut: () -> (), road: (() -> number?)?)
	card = { top = top, shut = shut, road = road }
end

-- the drawer opened under a banner: the banner steps up, or leaves if there is nowhere to go
function Popups.cardOpened()
	local one, over = banner, if card then card.top() else nil
	if not one or not over or place.low then
		return
	end
	local height = one.root.Size.Y.Offset
	local tall = height + 8 + (if one.root:FindFirstChild("Tags") then TAGS else 0)
	if one.root.Position.Y.Offset - height / 2 - 4 + tall <= over then
		return
	elseif over - tall < place.top then
		endBanner()
		return
	end
	one.fixed = true
	Anim.moveTo(one.root, UDim2.new(0.5, one.root.Position.X.Offset, 0, over - tall + height / 2 + 4))
	arrange()
end

-- starts over on a new layer: the HUD was built again for another screen size
function Popups.mount(parent: Instance, shape: HudLayout.Layout)
	layout = shape
	table.clear(live)
	banner = nil
	layer = Ui.clear({ Name = "Popups", Size = UDim2.fromScale(1, 1), ZIndex = 30, Parent = parent })
end

function Popups.place(where: Place)
	place = where
	local one = banner
	if one then
		if where.low then
			endBanner(true) -- a window opened: it would cover its title
		elseif not one.fixed then
			Anim.moveTo(one.root, UDim2.new(0.5, one.root.Position.X.Offset, 0, where.top + one.root.Size.Y.Offset / 2 + 4))
		end
	end
	for i = #live, 1, -1 do
		if held(live[i].kind) then
			putAway(i)
		end
	end
	arrange()
	pump()
end

-- Until a new player's first sale there is one ticket at a time, and news of what they found
-- (Notices `sold`) waits for it.
function Popups.firstSale(waitingForIt: boolean)
	if early ~= waitingForIt then
		early = waitingForIt
		pump()
	end
end

-- whether a message of this kind is waiting for that sale
function Popups.holds(kind: string?): boolean
	return early and Notices.kind(kind).sold == true
end

-- while paused, notices wait instead of running out unseen
function Popups.pause(on: boolean)
	paused = on
	if on then
		for i = #live, 1, -1 do
			putAway(i)
		end
	else
		pump()
	end
end

-- where the banner is on the screen, in viewport pixels: its left, right and bottom; nil while none is up
function Popups.bannerSpot(): (number?, number, number)
	local one = banner
	local gui = one and one.root:FindFirstAncestorOfClass("ScreenGui")
	if not one or not gui then
		return nil, 0, 0
	end
	-- the screen starts at the very top, but AbsolutePosition counts from under Roblox's top bar
	local at, size = one.root.AbsolutePosition - gui.AbsolutePosition, one.root.AbsoluteSize
	return at.X, at.X + size.X, at.Y + size.Y
end

function Popups.closeBanner()
	endBanner(true)
end

return Popups
