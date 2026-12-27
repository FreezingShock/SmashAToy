-- The health bar of the toy on the smash pad, at the top of the screen. It is a prize ticket like the
-- pop-ups under it (Ticket.luau), in the toy's rarity color: the toy in the seal; its rarity, name and
-- breaking power over its health; and the hits left with the weapon in hand (HitsLeft.luau) on the stub.
-- The smash meter (SmashMeter.luau) hangs on its bottom rim, and the toys waiting and the trait under that.
-- Positions and sizes come from shared/HudLayout. Coming near the pad, every piece arrives on its own
-- (`arrive`); walking off, or the toy going, sends them away again (`depart`).
-- A toy breaking is told on this same ticket (`smashed`): SMASHED! stamps onto the health bar, the line
-- over it says what to do and the stub shows what to grab. The next toy may land at once; SMASHED! keeps
-- the card for a moment (LEAST), or gives way sooner if that toy is hit, and turns into its health bar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Badges = require(Shared:WaitForChild("Badges"))
local CoopRules = require(Shared:WaitForChild("Coop"))
local HudLayout = require(Shared:WaitForChild("HudLayout"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Traits = require(Shared:WaitForChild("Traits"))

local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local Icons = require(script.Parent.Icons)
local Particles = require(script.Parent.Particles)
local Settings = require(script.Parent.Settings)
local SmashMeter = require(script.Parent.SmashMeter)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ticket = require(script.Parent.Ticket)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local ToyPreview = require(script.Parent.ToyPreview)
local Ui = require(script.Parent.Ui)
local Numbers = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Numbers"))
local C = Theme.Colors

local ToyHud = {}

local SEGMENTS = 10 -- blocks in the health bar, so each is a tenth
local FEW = 3 -- hits left that make the number throb
local LEAST, HOLD = 0.85, 2.4 -- seconds of SMASHED!: before the next toy takes the card, and with none coming

-- health colors, at the same points where the toy gets scared and panics
local SCARED, PANIC = 0.55, 0.25
local function faceFor(share: number): { Color3 }
	return Theme.Faces[if share > SCARED then "lime" elseif share > PANIC then "yellow" else "red"]
end

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- big numbers shortened to fit a badge
local function short(n: number): string
	return if n >= 1e6 then Numbers.plate(n) elseif n >= 10000 then `{math.floor(n / 1000 + 0.5)}K` else Ui.number(n)
end

local function hitsText(n: number): string
	return if n > 999 then "999+" else tostring(math.floor(n + 0.5))
end

-- what `smashed` is told about the toy that broke
export type Break = {
	sub: string?, -- the line over SMASHED!
	core: boolean?, -- false when it left no Core (a Keeper)
	toy: string?, name: string?, rarity: string?, trait: string?, size: string?, -- to draw it, if the bar never saw it
}

export type ToyHud = {
	root: Frame,
	-- `waiting` is how many more toys the player has to smash, `hits` about how many this one takes
	-- `team` is how many players are smashing it; no `waiting` for a toy in somebody else's Arcade
	draw: (toy: any?, waiting: number?, hits: number?, team: number?) -> (),
	-- the toy on the pad has broken: SMASHED! on this ticket
	smashed: (info: Break) -> (),
	-- another weapon in hand
	hits: (count: number?) -> (),
	-- the smash meter: `share` 0 to 1, or nil to put it away; `left` is the seconds left of a frenzy
	meter: (share: number?, left: number?, calm: boolean?, team: boolean?) -> (),
	-- the y just under everything showing, for pop-ups
	bottom: () -> number,
	-- false puts the whole ticket away (the player has left the pad) without losing what it shows
	near: (on: boolean) -> (),
}

function ToyHud.new(parent: Instance, layout: HudLayout.Layout, moved: (() -> ())?): ToyHud
	local size = layout.toy
	local phone = layout.compact
	local width, tall = size.width, size.height
	local edge = math.ceil(tall * 0.15)
	local stub = if phone then 52 else 72
	local stubLeft = width - edge - stub
	-- the same margin on both sides, so the name, the bar, the smash meter and the labels share one middle
	local left = math.max(math.floor(tall / 2 + size.medal / 2) + (if phone then 3 else 6), edge + stub + (if phone then 6 else 8))
	local column = width - left * 2
	-- (12 is the least a phone's small words can be: at 640 wide the screen is drawn at three quarters)
	local small, nameSize = if phone then 12 else 13, if phone then 14 else 21
	local least = if phone then 11 else 16 -- a long name shrinks this far before it slides
	local barHeight = if phone then 14 else 19
	local barTop = tall - edge - barHeight - (if phone then 2 else 3)
	local face = Theme.Faces.cyan

	local holder = Ui.clear({ Name = "NearPad", Size = UDim2.fromScale(1, 1), Parent = parent })
	local root = Ui.clear({ Name = "ToyHealth", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, size.top),
		Size = UDim2.fromOffset(width, tall), Visible = false, Parent = holder })
	local ticket = Ui.clear({ Name = "Ticket", Size = UDim2.fromOffset(width, tall), Parent = root })
	-- the card itself, apart from what is printed on it, so it can unroll out of the seal
	local card = Ui.clear({ Name = "Card", Size = UDim2.fromOffset(width, tall), Parent = ticket })
	local _, setBody = Ticket.body(card, width, tall, face)
	local content = Ui.clear({ Name = "Content", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = ticket })

	-- the toy, in the seal
	local medal, setSeal = Ticket.seal(root, face, size.medal, Badges.of({ rarity = "Common" }))
	medal.Position = UDim2.fromOffset(tall / 2, tall / 2)
	local picture = Ui.clear({ Name = "Picture", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.72, 0.72), ZIndex = 3, Parent = medal })

	-- The heading, one row over the bar: rarity at its left end, how hard the toy is to break
	-- (`toy.power`) at its right end, and the name in the middle of what they leave.
	local top = edge + (if phone then 0 else 1)
	local heading = Ui.clear({ Name = "Heading", Position = UDim2.fromOffset(left, top),
		Size = UDim2.fromOffset(column, barTop - top - (if phone then 4 else 5)), Parent = content })
	local rowTall = heading.Size.Y.Offset
	local rarity = Ui.text({ Name = "Rarity", Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X,
		FontFace = Theme.Fonts.button, TextSize = small, TextWrapped = false, Text = "", Parent = heading })
	Theme.outline(rarity, nil, 0.16)
	local power = Ui.clear({ Name = "Power", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, Visible = false, Parent = heading })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, if phone then 1 else 3), Parent = power })
	local powerIcon = if Icons.ready("power") then small + (if phone then 3 else 6) else 0
	if powerIcon > 0 then
		Icons.new("power", powerIcon, power).LayoutOrder = 1
	end
	local powerText = Ui.text({ Name = "Value", Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 2,
		FontFace = Theme.Fonts.value, TextSize = small, TextColor3 = C.cream, TextWrapped = false, Text = "", Parent = power })
	Theme.outline(powerText, nil, 0.16)
	local window = Ui.clear({ Name = "NameWindow", ClipsDescendants = true, Parent = heading })
	local name = Ui.text({ Name = "ToyName", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromScale(0, 1),
		AutomaticSize = Enum.AutomaticSize.X, TextSize = nameSize, TextWrapped = false, Text = "", Parent = window })
	Theme.outline(name, nil, 0.12)

	-- how wide words are, in the screen's own units; a guess from the letters until they have been drawn. `unread`: the
	-- words changed just now, and what is measured is still the last toy's
	local unread = false
	local function wide(object: GuiObject, letters: number, each: number): number
		local real = object.AbsoluteSize
		return if not unread and real.X > 0 and real.Y > 0 then real.X * rowTall / real.Y else letters * each
	end
	local placed, crowded = "", ""
	local function placeName()
		local gap = if phone then 5 else 10
		local rim = math.ceil(nameSize * 0.12) -- the outline reaches a little past the letters
		local from = wide(rarity, #rarity.Text, small * 0.47) + gap
		local to = column - (if power.Visible then wide(power, #powerText.Text, small * 0.55) + powerIcon * (if power.AbsoluteSize.X > 0 and not unread then 0 else 1) + gap else 0)
		local room = to - from
		local need = wide(name, #name.Text, name.TextSize * 0.44)
		-- A phone has no room for a long name beside its rarity: the word leaves, the bar, the seal and its badge still
		-- wear the color. Once per toy, or it would come and go with every rounding.
		local toy = `{name.Text}/{rarity.Text}`
		if phone and need * least / name.TextSize + rim * 2 > room then
			crowded = toy
		end
		rarity.Visible = crowded ~= toy
		if crowded == toy then
			from = 0
			room = to
		end
		-- the same words in the same space keep scrolling where they are
		local key = `{name.Text}/{math.floor(from / 2 + 0.5)}/{math.floor(to / 2 + 0.5)}/{math.floor(need / 2 + 0.5)}/{name.TextSize}`
		if key == placed then
			return
		end
		placed = key
		window.Position = UDim2.fromOffset(from, 0)
		window.Size = UDim2.new(0, room, 1, 0)
		Anim.stop(name)
		if need + rim * 2 <= room then
			-- over the middle of the bar, or as near as its neighbors let it
			name.Position = UDim2.new(0, math.clamp(column / 2 - need / 2, from + rim, to - rim - need) - from, 0.5, 0)
		elseif Anim.reduced() then
			name.Position = UDim2.new(0, rim, 0.5, 0)
			name.TextSize = math.max(8, math.floor(name.TextSize * (room - rim * 2) / need))
		elseif math.floor(name.TextSize * (room - rim * 2) / need) >= least then
			-- a little smaller reads better than a name that slides, cut off right beside the rarity
			name.TextSize = math.floor(name.TextSize * (room - rim * 2) / need)
			name.Position = UDim2.new(0, rim, 0.5, 0)
		else
			local far = need + rim * 2 - room
			Anim.pan(name, UDim2.new(0, rim, 0.5, 0), UDim2.new(0, rim - far, 0.5, 0), math.max(0.8, far / (if phone then 28 else 40)))
		end
	end
	for _, object in { rarity, power, name } :: { GuiObject } do
		object:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			-- every hit bumps the whole bar; sizes in the middle of that are rounded, so wait for its end
			if math.abs(Anim.scale(root).Scale - 1) < 1e-3 then
				placeName()
			end
		end)
	end

	-- health: a well, a white chip that trails behind a hit, then the colored fill
	local drawn = Art.ready("bar")
	local corner = if drawn then 2 else 6
	local function frame(bar: GuiObject)
		if drawn then
			Art.new("bar", { Position = UDim2.fromOffset(-5, -5), Size = UDim2.new(1, 10, 1, 10), ZIndex = 3, Parent = bar })
		else
			Ui.border(bar, 3)
		end
	end
	local back = Ui.box({ Name = "Health", Position = UDim2.fromOffset(left + 3, barTop), Size = UDim2.fromOffset(column - 6, barHeight),
		BackgroundColor3 = C.well, Parent = content }, corner)
	local ghost = Ui.box({ Name = "Ghost", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, Parent = back }, corner)
	local fill = Ui.box({ Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, ZIndex = 2, Parent = back }, corner)
	local gradient = Theme.gradient(fill, { C.text, C.text })
	for i = 1, SEGMENTS - 1 do
		Ui.box({ Name = "Mark", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(i / SEGMENTS, 0),
			Size = UDim2.new(0, if phone then 2 else 3, 1, 0), BackgroundColor3 = C.edge, BackgroundTransparency = 0.2, ZIndex = 3, Parent = back })
	end
	frame(back)
	local percent = Ui.text({ Name = "Percent", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.value, TextSize = if phone then 13 else 17, TextWrapped = false, Text = "",
		ZIndex = 4, Parent = back })
	Theme.outline(percent, nil, 0.16)

	-- the stub past the tear line: about how many more hits
	local hits = Ui.clear({ Name = "Hits", Position = UDim2.fromOffset(stubLeft, 0), Size = UDim2.fromOffset(stub, tall), Parent = content })
	Ticket.tear(hits, tall, phone)
	local hitsLabel = Ui.text({ Name = "Label", Position = UDim2.fromOffset(3, top), Size = UDim2.new(1, -3, 0, small + 1),
		FontFace = Theme.Fonts.button, TextSize = small, TextWrapped = false, Text = "HITS LEFT", Parent = hits })
	Theme.outline(hitsLabel, nil, 0.16)
	local hitsTop = top + small + 2
	local hitsSize = if phone then 23 else 34
	local hitsValue = Ui.text({ Name = "HitsLeft", AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 2, 0, (hitsTop + tall - edge) / 2 ), Size = UDim2.new(1, -14, 0, math.ceil(Ui.valueSize(hitsSize) * 1.12)),
		FontFace = Theme.Fonts.value, TextScaled = true, TextWrapped = false, Text = "?", Parent = hits })
	Ui.make("UITextSizeConstraint", { MaxTextSize = Ui.valueSize(hitsSize), Parent = hitsValue })
	Ticket.loud(hitsValue, Theme.Faces.yellow, if phone then 2 else 4)

	-- the smash meter, hung on the ticket's bottom rim and centered under it, clear of the seal
	local lap = if phone then 7 else 11
	local meterTall = size.meter + lap - (if phone then 1 else 2)
	local meter = SmashMeter.new(root, UDim2.new(0.5, 0, 0, tall - lap + meterTall / 2), column, meterTall, phone)

	-- SMASHED!, drawn over the heading and the bar, and what to grab on the stub
	local hint = Ui.text({ Name = "SmashedHint", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(left + column / 2, top + rowTall / 2),
		Size = UDim2.fromOffset(column, rowTall), FontFace = Theme.Fonts.body, TextScaled = true, TextWrapped = false, Text = "",
		Visible = false, ZIndex = 5, Parent = content })
	Ui.make("UITextSizeConstraint", { MaxTextSize = if phone then 12 else 16, Parent = hint })
	Theme.outline(hint, nil, 0.14)
	local wordTall = math.floor(barHeight * 1.8)
	local word = Ui.text({ Name = "Smashed", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(left + column / 2, barTop + barHeight / 2),
		Size = UDim2.fromOffset(column, wordTall), FontFace = Theme.Fonts.button, TextScaled = true, TextWrapped = false, Text = "SMASHED!",
		Visible = false, ZIndex = 6, Parent = content })
	Ui.make("UITextSizeConstraint", { MaxTextSize = wordTall, Parent = word })
	Ticket.loud(word, Theme.Faces.lime, if phone then 2 else 4)
	local flash = Ui.box({ Name = "BarFlash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, BackgroundTransparency = 1,
		Visible = false, ZIndex = 3, Parent = back }, corner)

	local prize = Ui.clear({ Name = "SmashedPrize", Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 4, Parent = hits })
	local prizeLabel = Ui.text({ Name = "Label", Position = UDim2.fromOffset(3, top), Size = UDim2.new(1, -3, 0, small + 1),
		FontFace = Theme.Fonts.button, TextSize = small, TextWrapped = false, Text = "GRAB", Parent = prize })
	Theme.outline(prizeLabel, nil, 0.16)
	local prizeIcon = Ui.clear({ Name = "Icon", AnchorPoint = Vector2.new(0.5, 0.5), Position = hitsValue.Position, Parent = prize })
	local prizeSize = if phone then 24 else 36
	prizeIcon.Size = UDim2.fromOffset(prizeSize, prizeSize)

	-- The pieces that arrive and leave on their own. Each is a cell around the thing itself, so the
	-- entrance never fights a thing's own bump, throb or scrolling.
	local function at(object: GuiObject, x: number, y: number): Frame
		return Anim.cell(object, x, y)
	end
	local middle = tall / 2 / width -- the seal's center, along the ticket
	local sealCell = at(medal, middle, 0.5)
	local pictureCell = at(picture, 0.5, 0.5)
	local rarityCell = at(rarity, 0, 0.5)
	local nameCell = at(window, 0.5, 0.5)
	local powerCell = at(power, 1, 0.5)
	local labelCell = at(hitsLabel, 0.5, (top + small / 2) / tall)
	local valueCell = at(hitsValue, 0.5, hitsValue.Position.Y.Scale + hitsValue.Position.Y.Offset / tall)
	local percentCell = at(percent, 0.5, 0.5)
	local dashes, marks = {}, {}
	for _, child in hits:GetChildren() do
		if child.Name == "Dash" then
			table.insert(dashes, child :: GuiObject)
		end
	end
	for _, child in back:GetChildren() do
		if child.Name == "Mark" then
			table.insert(marks, child :: GuiObject)
		end
	end
	table.sort(marks, function(a, b)
		return a.Position.X.Scale < b.Position.X.Scale
	end)

	-- under it all: the toys waiting, then this one's trait and size
	local tags = Ui.clear({ Name = "Tags", Position = UDim2.new(0, 0, 1, 7), Size = UDim2.new(1, 0, 0, size.tag - 8), Parent = root })
	Ui.make("UIListLayout", { VerticalAlignment = Enum.VerticalAlignment.Center, FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, if phone then 6 else 10), Parent = tags })
	local function group(groupName: string, order: number): Frame
		local frame = Ui.clear({ Name = groupName, Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = order, Parent = tags })
		Ui.make("UIListLayout", { VerticalAlignment = Enum.VerticalAlignment.Center, FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, if phone then 4 else 6), Parent = frame })
		return frame
	end
	local tagSize, tagTall = if phone then 12 else 17, size.tag - (if phone then 6 else 7)
	local queue = group("Waiting", 1)
	local _, setQueue = Tag.new(queue, nil, tagSize, tagTall)
	local crew = group("Team", 0)
	crew.Visible = false
	local variant = group("Variant", 2)
	Tooltip.attach(ticket, Tips.toy, { side = "bottom", tap = true })
	Tooltip.attach(meter.root, Tips.meter, { side = "bottom", tap = true })
	Tooltip.attach(crew, Tips.team, { side = "bottom", tap = true })
	Tooltip.attach(queue, Tips.queue, { side = "bottom", tap = true })

	local shown: string? = nil -- which toy is drawn
	local share = 1
	local closing = 0
	local meterOn = false
	local waitingShown: number? = nil
	local nearPad = true
	local up = false -- the ticket has come in and has not been sent away
	local round = 0 -- newest entrance or exit wins
	local arriving = false -- the pieces are still landing
	local drawnToy: any = nil -- the last toy drawn
	local dead: any = nil -- the toy that broke: state from before the break may still be painted
	-- SMASHED! is up, since when, and the next toy that is waiting for the card
	local party: { since: number, next: { toy: any, waiting: number?, hits: number?, team: number? }? }? = nil
	local boom = false -- its pieces are showing
	local draw: (any?, number?, number?, number?) -> () -- below

	local function height(): number
		return tall + (if meterOn then size.meter else 0)
	end

	local function changed()
		if moved then
			moved()
		end
	end

	-- whether anything hangs on the row under the ticket
	local tagged = false
	local function hanging(): boolean
		return queue.Visible or variant.Visible or crew.Visible
	end

	local function setWaiting(count: number)
		if count == waitingShown then
			return
		end
		local before = waitingShown
		waitingShown = count
		-- short, so that a long trait still fits beside it; the icon says "toys"
		setQueue({ tag = "waiting", color = Theme.Faces[if count == 0 then "grey" else "cyan"][1], text = `{count} waiting` })
		if before and root.Visible then
			Anim.punch(queue, 1.12)
		end
	end

	-- two or more at it: how many, and how much stronger that makes every hit
	local teamShown = 0
	local setTeam: ((any) -> ())? = nil
	local function showTeam(count: number)
		if count == teamShown then
			return
		end
		local grew = count > teamShown
		teamShown = count
		crew.Visible = count > 1
		if count < 2 then
			return
		end
		local spec = { tag = "team", text = if phone then `x{count}` else `Team of {count}`, value = `+{math.floor((CoopRules.boost(count) - 1) * 100 + 0.5)}%` }
		if setTeam then
			setTeam(spec)
		else
			local _, set = Tag.new(crew, spec, tagSize, tagTall)
			setTeam = set
		end
		if grew and root.Visible then
			Anim.punch(crew, 1.3)
		end
	end

	-- nil when there is nothing to count with
	local hitsShown: number? = nil
	local function setHits(count: number?, hit: boolean)
		hitsShown = count
		if not count then
			Anim.stop(hitsValue)
			hitsValue.Text = "?"
			return
		end
		if hit and hitsValue.Text ~= "?" then -- a count would leave the "?" up
			Anim.count(hitsValue, count, hitsText, 0.2)
		else
			Anim.set(hitsValue, count, hitsText)
		end
		if count > 0 and count <= FEW then
			Anim.breathe(hitsValue, 1.14, 0.6)
		else
			Anim.stop(hitsValue)
			if hit then
				Anim.punch(hitsValue, 1.25)
			end
		end
	end

	local function paintHealth(to: number)
		local color = faceFor(to)
		gradient.Color = ColorSequence.new(color[2], color[1])
		-- through Anim.set, which also stops the count-up of an entrance
		Anim.set(percent, to * 100, function(n: number): string
			return if to <= 0 then "SMASHED!" else `{math.max(1, math.ceil(n - 1e-6))}%`
		end)
		fill.Visible = to > 0
		if to > 0 and to <= PANIC then
			Anim.breathe(percent, 1.12, 0.7)
		else
			Anim.stop(percent)
		end
	end

	-- "-7%" at the right end of the health bar. It stays inside the bar, so it never covers the
	-- name above it, and the percent in the middle stays readable.
	local function pop(lost: number)
		local number = math.floor(lost * 100 + 0.5)
		if number < 1 or Anim.reduced() then
			return
		end
		local word = Ui.text({ Name = "Damage", AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -(if phone then 14 else 24), 0.5, 0),
			Size = UDim2.fromOffset(if phone then 50 else 76, barHeight), FontFace = Theme.Fonts.value,
			TextSize = if phone then 14 else 22, TextColor3 = C.cream, TextWrapped = false,
			TextXAlignment = Enum.TextXAlignment.Right, Text = `-{number}%`, ZIndex = 6, Parent = back })
		Theme.outline(word, nil, 0.16)
		-- the outline does not fade with the letters by itself
		Anim.tween(word:FindFirstChildOfClass("UIStroke") :: UIStroke, 0.55, { Transparency = 1 }, Enum.EasingStyle.Quad,
			Enum.EasingDirection.In)
		Anim.punch(word, 1.15)
		Anim.tween(word, 0.55, { Position = UDim2.new(1, -6, 0.5, 0), TextTransparency = 1 },
			Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.55, function()
			word:Destroy()
		end)
	end

	local function setHealth(to: number, hit: boolean)
		local from = share
		share = to
		paintHealth(to)
		local goal = UDim2.fromScale(to, 1)
		if hit and not Anim.reduced() then
			Anim.tween(fill, 0.12, { Size = goal })
			task.delay(0.22, function()
				if share == to then
					Anim.tween(ghost, 0.35, { Size = goal })
				end
			end)
			Anim.punch(root, 1.03)
			Anim.punch(medal, 1.14)
			pop(from - to)
		else
			fill.Size = goal
			ghost.Size = goal
		end
	end

	local function look(toy: any)
		local info = Rarity.Info[toy.rarity]
		-- Common's light grey would swallow the white words, so its ticket is the darker slate
		face = Ticket.face(if info and toy.rarity ~= "Common" then rgb(info.trim) else C.edge)
		setBody(face)
		meter.color(face)
		setSeal(face, Badges.of({ rarity = toy.rarity }))
		name.TextSize = nameSize
		name.Text = toy.name
		rarity.Text = string.upper(toy.rarity)
		rarity.TextColor3 = face[2]
		hitsLabel.TextColor3 = face[2]
		local strength: number? = toy.power
		power.Visible = strength ~= nil
		powerText.Text = if strength then short(strength) else ""
		placed, unread = "", true
		placeName()
		unread = false

		for _, child in picture:GetChildren() do
			child:Destroy()
		end
		ToyPreview.new(toy.id, picture, toy.trait).Size = UDim2.fromScale(1, 1)

		for _, child in variant:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local trait, grown = Tag.trait(toy.trait), Tag.size(toy.size)
		variant.Visible = trait ~= nil or grown ~= nil
		if variant.Visible then
			local worth = Traits.value(toy.trait, toy.size)
			local bonus = if worth ~= 1 then `x{math.round(worth * 100) / 100}` else nil
			if phone then
				-- no room for three: one tag, its name and what it is worth
				local spec = (trait or grown) :: any
				spec.text, spec.value = Traits.prefix(toy.trait, toy.size), bonus
				Tooltip.attach(Tag.new(variant, spec, tagSize, tagTall), Tips.padVariant, { side = "bottom", tap = true })
			else
				-- the odds were shown at the win; here the value matters
				for i, spec in { grown or false, trait or false } :: { any } do
					if spec then
						spec.value = nil
						local label = Tag.new(variant, spec, tagSize, tagTall)
						label.LayoutOrder = i
						Tooltip.attach(label, function()
							return Tips.padVariant(if i == 1 then "size" else "trait")
						end, { side = "bottom", tap = true })
					end
				end
				if bonus then
					Tag.new(variant, { tag = "worth", text = bonus }, tagSize, tagTall).LayoutOrder = 3
				end
			end
		end
	end

	-- the trait, size and worth labels, and how many are waiting, left to right
	local function labels(): { GuiObject }
		local list = {}
		for _, group in { crew, queue, variant } do
			if group.Visible then
				local mine = {}
				for _, child in group:GetChildren() do
					if child:IsA("GuiObject") then
						table.insert(mine, child)
					end
				end
				table.sort(mine, function(a, b)
					return a.LayoutOrder < b.LayoutOrder
				end)
				table.move(mine, 1, #mine, #list + 1, list)
			end
		end
		return list
	end

	-- after `seconds`, unless the ticket has been sent away or called back since
	local function later(seconds: number, action: () -> ())
		local mine = round
		task.delay(seconds, function()
			if round == mine then
				action()
			end
		end)
	end

	-- the words and pictures on the ticket, each from its own side
	local function landWords(start: number)
		Anim.enter(pictureCell, { from = 0, turn = 40, delay = start + 0.14 })
		Anim.enter(rarityCell, { offset = Vector2.new(-width * 0.08, 0), delay = start + 0.12 })
		Anim.enter(nameCell, { offset = Vector2.new(0, -tall * 0.3), delay = start + 0.18 })
		Anim.enter(powerCell, { offset = Vector2.new(width * 0.08, 0), delay = start + 0.24 })
		for i, tag in labels() do
			Anim.enter(tag, { from = 0, delay = start + 0.42 + i * 0.07, keep = true })
		end
	end

	local meterMove = { offset = Vector2.new(0, meterTall), from = 0.4 } -- from under the card, clear of the health bar
	local function landMeter(start: number)
		Anim.enter(meter.root, { offset = meterMove.offset, from = meterMove.from, delay = start })
		Anim.enter(meter.parts[1], { from = 0, turn = -90, delay = start + 0.16 })
		Anim.enter(meter.parts[2], { from = 0.3, delay = start + 0.21 })
		Anim.enter(meter.parts[3], { offset = Vector2.new(meterTall, 0), from = 0, delay = start + 0.27 })
	end

	-- takes SMASHED! off the ticket, popping the health bar's own pieces back with `animate`
	local function clearBoom(animate: boolean)
		if not boom then
			return
		end
		boom = false
		Anim.stop(word)
		local moving = animate and not Anim.reduced()
		if moving then
			Anim.exit(word, { offset = Vector2.new(0, -tall * 0.4), from = 0.2, turn = 8, seconds = 0.16 })
			Anim.exit(hint, { offset = Vector2.new(0, -tall * 0.25), from = 0.4, seconds = 0.14 })
			Anim.exit(prize, { from = 0, turn = 40, seconds = 0.16 })
		else
			word.Visible, hint.Visible, prize.Visible = false, false, false
		end
		flash.Visible = false
		heading.Visible, percent.Visible = true, true
		Anim.rest(hitsLabel)
		Anim.rest(hitsValue)
		Anim.rest(labelCell)
		Anim.rest(valueCell)
		for i, mark in marks do
			if moving then
				Anim.enter(mark, { offset = Vector2.new(0, -barHeight), from = 0, delay = 0.08 + i * 0.015 })
			else
				Anim.rest(mark)
			end
		end
		if moving then
			Anim.enter(labelCell, { from = 0, delay = 0.12 })
			Anim.enter(valueCell, { from = 1.8, turn = -14, delay = 0.16 })
		end
	end

	-- everything back in its place at once
	local function settle()
		for _, piece in { sealCell, pictureCell, rarityCell, nameCell, powerCell, labelCell, valueCell, percentCell, meter.root } :: { GuiObject } do
			Anim.rest(piece)
		end
		for _, list in { dashes, marks, meter.parts, labels() } :: { { GuiObject } } do
			for _, piece in list do
				Anim.rest(piece)
			end
		end
		meter.root.Visible = meterOn
		card.Size = UDim2.fromOffset(width, tall)
		card.Visible = true
		back.Size = UDim2.fromOffset(column - 6, barHeight)
		back.Visible = true
		fill.Size = UDim2.fromScale(share, 1)
		ghost.Size = fill.Size
	end

	-- comes in, a piece at a time: the seal spins down, the card unrolls out of it, then what is on it
	local function arrive()
		round += 1
		up = true
		holder.Visible = true
		root.Visible = true
		settle()
		paintHealth(share)
		if Anim.reduced() then
			arriving = false
			return
		end
		arriving = true
		later(0.95, function()
			arriving = false
			placeName()
		end)

		Anim.enter(sealCell, { from = 0, turn = -160 })
		card.Size = UDim2.fromOffset(size.medal, tall)
		card.Visible = false
		later(0.08, function()
			card.Visible = true
			Anim.roll(card, width)
		end)
		landWords(0.14)
		for i, dash in dashes do
			Anim.enter(dash, { offset = Vector2.new(0, -tall * 0.2), from = 0, delay = 0.2 + i * 0.03 })
		end
		Anim.enter(labelCell, { offset = Vector2.new(0, -tall * 0.25), delay = 0.3 })
		Anim.enter(valueCell, { from = 2.2, turn = -14, delay = 0.46 })
		if hitsShown then
			Anim.set(hitsValue, 0, hitsText)
			later(0.5, function()
				if hitsShown then
					Anim.count(hitsValue, hitsShown, hitsText, 0.35)
				end
			end)
		end

		-- the health bar stretches out, its blocks drop in and it fills up from nothing
		back.Visible = false
		back.Size = UDim2.fromOffset(0, barHeight)
		fill.Size = UDim2.fromScale(0, 1)
		ghost.Size = fill.Size
		later(0.24, function()
			back.Visible = true
			Anim.roll(back, column - 6)
		end)
		for i, mark in marks do
			Anim.enter(mark, { offset = Vector2.new(0, -barHeight), delay = 0.34 + i * 0.025 })
		end
		Anim.enter(percentCell, { from = 0, delay = 0.4 })
		local function climbing(n: number): string
			return `{math.max(1, math.ceil(n - 1e-6))}%`
		end
		if share > 0 then
			Anim.set(percent, 0, climbing)
		end
		later(0.46, function()
			-- a hit on the way in has already moved the bar on
			Anim.tween(fill, 0.35, { Size = UDim2.fromScale(share, 1) })
			if share > 0 then
				Anim.count(percent, share * 100, climbing, 0.4)
			end
		end)
		later(0.56, function()
			Anim.tween(ghost, 0.35, { Size = UDim2.fromScale(share, 1) })
		end)
		if meterOn then
			landMeter(0.36)
		end
	end

	-- goes, last in first out: labels, meter, numbers, words, bar, then the card rolls back into the seal
	local function depart()
		round += 1
		up = false
		arriving = false
		local function gone()
			root.Visible = false
			holder.Visible = nearPad
			clearBoom(false)
			settle()
		end
		if Anim.reduced() then
			gone()
			return
		end
		for i, tag in labels() do
			Anim.exit(tag, { from = 0, delay = (i - 1) * 0.03, keep = true })
		end
		for i, part in meter.parts do
			Anim.exit(part, { from = 0, delay = i * 0.02 })
		end
		Anim.exit(meter.root, { offset = meterMove.offset, from = meterMove.from, delay = 0.08 })
		Anim.exit(valueCell, { from = 0, turn = 14, delay = 0.04 })
		Anim.exit(labelCell, { offset = Vector2.new(0, -tall * 0.25), from = 0, delay = 0.08 })
		Anim.exit(nameCell, { offset = Vector2.new(0, -tall * 0.3), delay = 0.08 })
		Anim.exit(rarityCell, { offset = Vector2.new(-width * 0.08, 0), delay = 0.11 })
		Anim.exit(powerCell, { offset = Vector2.new(width * 0.08, 0), delay = 0.11 })
		Anim.exit(percentCell, { from = 0, delay = 0.08 })
		for i, mark in marks do
			Anim.exit(mark, { offset = Vector2.new(0, barHeight), from = 0, delay = 0.08 + (#marks - i) * 0.012 })
		end
		for i, dash in dashes do
			Anim.exit(dash, { offset = Vector2.new(0, tall * 0.2), from = 0, delay = 0.1 + i * 0.015 })
		end
		if boom then
			Anim.stop(word)
			Anim.exit(word, { from = 0, turn = 10, delay = 0.06 })
			Anim.exit(hint, { offset = Vector2.new(0, -tall * 0.3), from = 0, delay = 0.08 })
			Anim.exit(prize, { from = 0, turn = 30, delay = 0.04 })
		end
		later(0.18, function()
			Anim.roll(back, 0, 0, true)
		end)
		later(0.18 + Anim.Time.unroll * 0.7, function()
			back.Visible = false
		end)
		Anim.exit(pictureCell, { from = 0, turn = -40, delay = 0.22 })
		later(0.24, function()
			Anim.roll(card, size.medal, 0, true)
		end)
		later(0.24 + Anim.Time.unroll, function()
			card.Visible = false
		end)
		Anim.exit(sealCell, { from = 0, turn = 160, delay = 0.46, seconds = 0.2 })
		later(0.68, gone)
	end

	-- SMASHED! gives the card to the toy waiting for it, which pops in and fills up, or goes
	local function hand(animate: boolean)
		local mine = party
		if not mine then
			return
		end
		party = nil
		local after = mine.next
		if not after then
			shown = nil
			depart()
			changed()
			return
		end
		clearBoom(animate)
		shown = nil -- drawn as a new toy
		draw(after.toy, after.waiting, after.hits, after.team)
		if animate and up and not Anim.reduced() then
			local to = share
			fill.Visible = to > 0
			fill.Size = UDim2.fromScale(0, 1)
			ghost.Size = fill.Size
			Anim.tween(fill, 0.4, { Size = UDim2.fromScale(to, 1) }, Enum.EasingStyle.Back)
			Anim.set(percent, 0, function(n: number): string
				return `{math.max(1, math.ceil(n - 1e-6))}%`
			end)
			Anim.count(percent, to * 100, function(n: number): string
				return `{math.max(1, math.ceil(n - 1e-6))}%`
			end, 0.4)
			later(0.42, function()
				if share == to then
					ghost.Size = fill.Size
					paintHealth(to)
				end
			end)
		end
	end

	-- the pieces of SMASHED! land on the bar
	local function burst(core: boolean)
		boom = true
		Anim.stop(percent)
		Anim.stop(hitsValue)
		heading.Visible, percent.Visible = false, false
		local lime = Theme.Faces.lime
		gradient.Color = ColorSequence.new(lime[2], lime[1])
		fill.Visible = true
		Anim.tween(fill, 0.15, { Size = UDim2.fromScale(1, 1) })
		ghost.Size = UDim2.fromScale(1, 1)
		flash.Visible = not Settings.on("calm")
		flash.BackgroundTransparency = 0
		Anim.tween(flash, 0.4, { BackgroundTransparency = 1 })
		for i, mark in marks do
			if Anim.reduced() then
				mark.Visible = false
			else
				Anim.exit(mark, { offset = Vector2.new(0, barHeight), from = 0, delay = i * 0.012 })
			end
		end

		prizeLabel.Text = if core then "GRAB" else "DONE"
		prizeLabel.TextColor3 = face[2]
		for _, child in prizeIcon:GetChildren() do
			child:Destroy()
		end
		local icon = if core then "core" else "check"
		if Icons.ready(icon) then
			Icons.new(icon, prizeSize, prizeIcon)
		end
		if Anim.reduced() then
			labelCell.Visible, valueCell.Visible = false, false
		else
			Anim.exit(labelCell, { from = 0, seconds = 0.12 })
			Anim.exit(valueCell, { from = 0, turn = 20, seconds = 0.12 })
		end

		for _, piece in { word, hint, prize } :: { GuiObject } do
			Anim.rest(piece)
		end
		Anim.stamp(word, 2.4, -10, 0.05)
		Anim.stamp(hint, 0.3, 0, 0.18)
		Anim.stamp(prize, 2, 30, 0.22)
		Anim.punch(root, 1.09)
		Anim.punch(medal, 1.3)
		Anim.wiggle(medal)

		local mine = party
		later(0.16, function()
			if party ~= mine then
				return
			end
			local y = barTop + barHeight / 2
			local amount = if phone then 0.55 else 0.8
			-- the ring goes round the seal, where it does not cover the word
			Particles.screen("perfect", root, medal.Position, { color = lime[1], accent = C.gold, scale = amount })
			for _, x in { left, left + column } do
				Particles.screen("confetti", root, UDim2.fromOffset(x, y), { color = face[1], accent = C.gold, scale = amount, amount = 0.4 })
			end
		end)
		later(0.5, function()
			if party == mine and boom then
				Anim.breathe(word, 1.07, 0.7)
			end
		end)
	end

	local function smashed(info: Break)
		if party then
			-- broken again already: the toy that was waiting takes its turn first
			if party.next then
				hand(false)
			else
				clearBoom(false)
				party = nil
			end
		end
		closing += 1
		dead = drawnToy
		if not shown then
			if not info.toy then
				return
			end
			shown = `{info.toy}:{info.trait or ""}:{info.size or ""}`
			look({ id = info.toy, name = info.name or "", rarity = info.rarity, trait = info.trait, size = info.size })
		end
		if not up then
			-- a friend broke it from far off: the ticket comes over to say so
			up, arriving = true, false
			round += 1
			holder.Visible, root.Visible = true, true
			settle()
		elseif arriving then
			arriving = false
			round += 1
			settle()
		end
		share = 0
		setHits(0, false)
		local mine = { since = os.clock(), next = nil }
		party = mine
		hint.Text = info.sub or ""
		burst(info.core ~= false)
		changed()
		task.delay(LEAST, function()
			if party == mine and mine.next then
				hand(true)
			end
		end)
		task.delay(HOLD, function()
			if party == mine then
				hand(true)
			end
		end)
	end

	function draw(toy: any?, waiting: number?, count: number?, team: number?)
		if toy ~= nil and toy == dead then
			toy = nil
		end
		queue.Visible = (waiting or 0) > 0 -- nothing waiting is nothing to say
		setWaiting(waiting or 0)
		showTeam(team or 0)
		if hanging() ~= tagged then
			tagged = hanging()
			changed() -- the pop-ups below move to suit
		end
		if party then
			local held = party.next
			if not toy then
				party.next = nil
				return
			end
			-- hit while it waits: the player is on to it already, so it takes the card now
			local hurt = held ~= nil and toy.left < held.toy.left
			party.next = { toy = toy, waiting = waiting, hits = count, team = team }
			if hurt or os.clock() - party.since >= LEAST then
				hand(true)
			end
			return
		end
		if toy then
			drawnToy = toy
			closing += 1
			local key = `{toy.id}:{toy.trait or ""}:{toy.size or ""}`
			-- the toy is smashed once only its Core is left, so that is where the bar runs out
			local core = toy.core or 0
			local left = math.max(0, toy.left - core)
			local to = math.clamp(left / math.max(1, toy.total - core), 0, 1)
			-- a different toy, or a fresh one of the same kind: nothing was lost
			if key ~= shown or to > share + 1e-6 then
				shown = key
				look(toy)
				setHealth(to, false)
				setHits(count, false)
				if up then
					Anim.punch(root, 1.06)
					landWords(0)
				end
				changed()
			elseif to < share - 1e-6 then
				setHealth(to, true)
				setHits(count, true)
			elseif count ~= hitsShown then
				setHits(count, true)
			end
			if nearPad and not up then
				arrive()
				changed()
			end
		elseif shown then
			shown = nil
			closing += 1
			local token = closing
			-- nearly gone means it was smashed, not put away: let the bar empty first
			local smashed = share <= PANIC
			if smashed then
				setHealth(0, true)
				setHits(0, true)
			end
			task.delay(if smashed then 0.6 else 0, function()
				if closing == token and up then
					depart()
					changed()
				end
			end)
		end
	end

	return {
		root = root,
		draw = draw,
		smashed = smashed,
		near = function(on: boolean)
			if on == nearPad then
				return
			end
			nearPad = on
			if on then
				holder.Visible = true
				if shown and not up then
					arrive()
				end
			elseif up then
				if party then
					-- walking off ends SMASHED!; a toy that was waiting is the one to come back to
					if party.next then
						hand(false)
					else
						party, shown = nil, nil
					end
				end
				depart()
			else
				holder.Visible = false
			end
			changed()
		end,
		hits = function(count: number?)
			if party then
				if party.next then
					party.next.hits = count
				end
				return
			end
			if shown and count ~= hitsShown then
				setHits(count, true)
			end
		end,
		meter = function(amount: number?, seconds: number?, calm: boolean?, team: boolean?)
			local on = amount ~= nil
			if on then
				meter.set(amount :: number, seconds, calm, team)
			end
			if on ~= meterOn then
				meterOn = on
				meter.root.Visible = on
				if on and up then
					-- with the rest of the ticket if that is still coming in, else on its own
					landMeter(if arriving then 0.36 else 0)
				end
				root.Size = UDim2.fromOffset(width, height())
				changed()
			end
		end,
		bottom = function(): number
			if not up or shown == nil then
				return size.top
			end
			-- under the lowest thing showing, so pop-ups move up when there is no meter or label
			-- (the seal reaches a little past a ticket with neither)
			return size.top + (if hanging() then height() + size.tag else math.max(height(), (size.height + size.medal) // 2))
		end,
	}
end

return ToyHud
