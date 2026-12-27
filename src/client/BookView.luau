-- The enlarged view: the panel a pressed card opens beside its list, which stays in sight (Nate: never a full
-- page). The thing itself turning, its name, labels and one button, then whatever the page adds, then its
-- numbers, large. The layout follows the size: wide enough, the name goes beside the picture, else under it.
-- What does not fit scrolls. BOOK pages use `beside`, which narrows the page's list; other windows use `new`.
local Controls = require(script.Parent.Controls)
local Anim = require(script.Parent.Anim)
local BookPage = require(script.Parent.BookPage)
local BookParts = require(script.Parent.BookParts)
local BookStage = require(script.Parent.BookStage)
local Panels = require(script.Parent.Panels)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local BookView = {}

export type Show = {
	key: string, -- which thing this is: a new one hops onto the stage
	stage: BookStage.Show,
	title: string,
	color: Color3,
	found: boolean,
	tags: { Tag.Spec }?, -- under the name, two at most
	line: string?, -- one short sentence
	stats: { BookParts.Benefit },
	button: { text: string, face: string, icon: string?, press: () -> () }?,
	-- the page's own part above the numbers: draws into `parent` and is `height` tall. Redrawn when `mark` changes
	extra: { mark: string, height: number, draw: (parent: Frame, width: number, height: number) -> () }?, -- its `width` comes with the call
}

export type View = {
	root: Frame,
	show: (Show) -> (),
	hide: () -> (),
	isOpen: () -> boolean,
}

-- what a number means, said when it is pointed at or tapped
local ABOUT: { [string]: string } = {
	["Parts pay"] = "The coins you get for all its parts, before your bonuses.",
	["Sell bonus"] = "Win this toy once and everything you sell pays this much more, forever.",
	["Times won"] = "How often you have won it.",
	Toughness = "How much power it takes to smash it all. Better weapons need fewer hits.",
	["Ticket drop"] = "The chance of a claw ticket, a free play, when you finish smashing it.",
}

local LAYOUT = {
	desktop = { broad = 380, stage = 152, tallStage = 176, name = 28, tag = 26, line = 15, button = 46, space = 8, block = 3, edge = 12, stat = 48, head = 24, back = Vector2.new(78, 36), gap = 6 },
	phone = { broad = 300, stage = 100, tallStage = 96, name = 18, tag = 17, line = 11, button = 32, space = 5, block = 2, edge = 7, stat = 39, head = 16, back = Vector2.new(54, 28), gap = 4 },
}

-- a small heading over a part of the view; returns how tall it is
function BookView.heading(parent: Instance, compact: boolean, y: number, width: number, text: string, color: Color3, side: string?): number
	local L = if compact then LAYOUT.phone else LAYOUT.desktop
	local label = Ui.text({ Name = "Heading", Position = UDim2.fromOffset(2, y), Size = UDim2.fromOffset(width - 4, L.head), FontFace = Theme.Fonts.heading,
		TextSize = if compact then 12 else 19, TextWrapped = false, TextColor3 = color:Lerp(C.text, 0.6), TextXAlignment = Enum.TextXAlignment.Left, Text = text, Parent = parent })
	Theme.shadow(label, C.ink, 0, 2, -1)
	if side then
		local count = Ui.text({ Name = "Side", Position = UDim2.fromOffset(2, y), Size = UDim2.fromOffset(width - 6, L.head), TextWrapped = false,
			TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Right, Text = side, Parent = parent })
		Ui.value(count, if compact then 14 else 20)
	end
	return L.head + 2
end

function BookView.new(parent: Instance, compact: boolean, position: UDim2, size: Vector2, on: { step: (number) -> (), back: () -> (), pin: boolean? }): View
	local L = if compact then LAYOUT.phone else LAYOUT.desktop
	local broad = size.X >= L.broad
	local root = Ui.clear({ Name = "View", Position = position, Size = UDim2.fromOffset(size.X, size.Y), Visible = false, ZIndex = 5, Parent = parent })
	local plate = BookParts.panel({ Name = "Plate", Size = UDim2.fromScale(1, 1), Parent = root }, C.edge, C.dark, 0, L.block)
	plate.root:FindFirstChild("Lip").Visible = false
	local edge, wide = L.edge, size.X - L.edge * 2
	-- the scroll bar has the strip at the edge, so nothing moves when it is needed
	-- `pin` keeps the button at the foot of the panel, always in reach, and the rest scrolls above it
	local pinned = if on.pin then L.button + L.space * 2 else 0
	local body = Panels.scroller({ Name = "Scroll", Position = UDim2.fromOffset(edge - 8, L.block * 2), Size = UDim2.fromOffset(wide + 16, size.Y - L.block * 4 - pinned),
		AutomaticCanvasSize = Enum.AutomaticSize.None, ScrollBarThickness = if compact then 3 else 4, ZIndex = 2, Parent = plate.root })
	local pads = body:FindFirstChildOfClass("UIPadding") :: UIPadding
	pads.PaddingTop, pads.PaddingBottom = UDim.new(0, edge - L.block * 2), UDim.new(0, edge - L.block * 2)
	local stageWide = if broad then math.floor(wide * 0.47) else wide
	local stageTall = if broad then L.stage elseif compact and on.pin then 86 else L.tallStage
	local stage = BookStage.new(body, UDim2.new(), stageWide, stageTall, on.step)
	local about = Ui.clear({ Name = "About", Position = if broad then UDim2.fromOffset(stageWide + 8, 0) else UDim2.fromOffset(0, stageTall + L.gap),
		Size = UDim2.fromOffset(if broad then wide - stageWide - 8 else wide, 0), Parent = body })
	local extra = Ui.clear({ Name = "Extra", Parent = body })
	local stats = Ui.clear({ Name = "Stats", Parent = body })
	local foot = Ui.clear({ Name = "Foot", Parent = body })
	if on.pin then
		foot = Ui.clear({ Name = "Pinned", Position = UDim2.new(0, edge, 1, -L.button - L.space - L.block * 2), Size = UDim2.fromOffset(wide, L.button),
			ZIndex = 3, Parent = plate.root })
	end
	local shut = Ui.button({ parent = plate.root, face = "violet", text = "BACK", glow = false, size = UDim2.fromOffset(L.back.X, L.back.Y),
		position = UDim2.fromOffset(L.block * 2 + 3, L.block * 2 + 3), textSize = if compact then 14 else 19 }, on.back)
	shut.root.Name, shut.root.ZIndex = "Back", 8
	Controls.badge(shut, "back", { press = on.back, corner = "topRight", scale = 0.75 })

	local changed = Panels.changes()
	local press: (() -> ())? = nil
	local shownKey: string? = nil

	-- the name, its labels, a sentence and the button; returns how tall it is
	local function words(what: Show, redraw: boolean): number
		local nameTall = if broad then L.name * 2 + 6 else L.name + 4
		local tagTop = nameTall + L.gap
		local y = tagTop + L.tag + (if compact then 6 else 9)
		local lineTall = if what.line then L.line * 2 + 6 else 0
		-- beside the picture, the button stands level with its foot
		local buttonTop = if broad and not on.pin then math.max(stageTall - L.button, y + lineTall) else 0
		local tall = if broad then math.max(stageTall, if what.button and not on.pin then buttonTop + L.button else y + lineTall) else y + lineTall
		if not redraw then
			return tall
		end
		Panels.clear(about)
		Panels.clear(foot)
		about.Size = UDim2.new(0, about.Size.X.Offset, 0, tall)
		local name = Ui.text({ Name = "Title", Size = UDim2.new(1, 0, 0, nameTall), TextSize = L.name, TextScaled = true, FontFace = Theme.Fonts.name,
			TextColor3 = if what.found then C.text else what.color:Lerp(C.text, 0.55), Text = what.title, Parent = about })
		Ui.make("UITextSizeConstraint", { MaxTextSize = L.name, MinTextSize = 10, Parent = name })
		Theme.outline(name, nil, 0.1)
		local row = Ui.clear({ Name = "Tags", Position = UDim2.fromOffset(0, tagTop), Size = UDim2.new(1, 0, 0, L.tag), Parent = about })
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, if compact then 3 else 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = row })
		for i, spec in what.tags or {} do
			Tag.new(row, spec, if compact then 10 else 13, L.tag).LayoutOrder = i
		end
		if what.line then
			local line = Ui.text({ Name = "Line", Position = UDim2.fromOffset(2, y), Size = UDim2.new(1, -4, 0, lineTall - 4), FontFace = Theme.Fonts.body,
				TextSize = L.line, TextScaled = true, TextColor3 = C.soft, Text = what.line, Parent = about })
			-- with no button under it there is room to say it louder
			Ui.make("UITextSizeConstraint", { MaxTextSize = if what.button then L.line else math.floor(L.line * 1.4), MinTextSize = 8, Parent = line })
		end
		if what.button then
			local go = Ui.button({ parent = if broad and not on.pin then about else foot, face = what.button.face, text = what.button.text, icon = what.button.icon, size = UDim2.new(1, -8, 0, L.button),
				anchor = Vector2.new(0.5, 0), position = UDim2.new(0.5, 0, 0, buttonTop), textSize = if compact then 15 else 22 }, function()
				if press then
					press()
				end
			end)
			go.root.Name = "Go"
		end
		return tall
	end

	local function numbers(list: { BookParts.Benefit }, y: number): number
		local columns = if broad then 3 else 2
		local rows = math.ceil(#list / columns)
		local each = math.floor((wide - (columns - 1) * L.gap) / columns)
		-- they fill what is left of the panel, up to twice as tall
		local spare = math.floor((size.Y - pinned - edge * 2 - y - (rows - 1) * L.gap) / math.max(1, rows))
		local tall = math.clamp(spare, L.stat, L.stat + (if compact then 14 else 26))
		local marks = {}
		for i, info in list do
			marks[i] = info.label .. info.value
		end
		if changed("stats", tall, table.concat(marks, ",")) then
			Panels.clear(stats)
			for i, info in list do
				local plate = BookParts.benefit(stats, UDim2.fromOffset((i - 1) % columns * (each + L.gap), (i - 1) // columns * (tall + L.gap)), each, tall, info)
				local about = ABOUT[info.label]
				if about then
					Tooltip.attach(plate, function()
						return { title = info.label, icon = info.icon, face = info.hue, text = about, rows = { { icon = info.icon, name = "Now", value = info.value } } }
					end, { tap = true, side = "left" })
				end
			end
		end
		local high = rows * (tall + L.gap) - L.gap
		stats.Position, stats.Size = UDim2.fromOffset(0, y), UDim2.fromOffset(wide, high)
		return high
	end

	return {
		root = root,
		show = function(what: Show)
			local opening = not root.Visible
			root.Visible = true
			local border = BookPage.shades(what.color, true)
			plate.paint(if what.found then border else what.color:Lerp(C.ink, 0.3), what.color:Lerp(C.ink, if what.found then 0.74 else 0.84))
			stage.show(what.key, what.stage)
			press = if what.button then what.button.press else nil
			local marks = {}
			for i, spec in what.tags or {} do
				marks[i] = spec.text
			end
			local y = (if broad then 0 else stageTall + L.gap) + words(what, changed("about", what.key, what.title, what.found, what.line, table.concat(marks, ","), if what.button then what.button.text else ""))
			y += L.space
			local part = what.extra
			if changed("extra", if part then part.mark else "", if part then part.height else 0) then
				Panels.clear(extra)
				if part then
					extra.Position, extra.Size = UDim2.fromOffset(0, y), UDim2.fromOffset(wide, part.height)
					part.draw(extra, wide, part.height)
				end
			end
			if part then
				extra.Position = UDim2.fromOffset(0, y)
				y += part.height + L.space
			end
			local under = if what.button and not broad and not on.pin then L.button + L.space else 0
			y += numbers(what.stats, y + under)
			if not on.pin then
				foot.Position, foot.Size = UDim2.fromOffset(0, y + L.space), UDim2.fromOffset(wide, under)
			end
			body.CanvasSize = UDim2.fromOffset(0, y + under + (edge - L.block * 2) * 2)
			if opening then
				body.CanvasPosition = Vector2.zero
				Anim.slide(root, Vector2.new(60, 0))
				Ui.select(shut.root)
			elseif shownKey ~= what.key then
				local title = about:FindFirstChild("Title")
				if title then
					Anim.punch(title, 1.1)
				end
			end
			shownKey = what.key
		end,
		hide = function()
			root.Visible = false
		end,
		isOpen = function()
			return root.Visible
		end,
	}
end

-- how wide the panel beside a BOOK page is
function BookView.width(compact: boolean): number
	return if compact then 392 else 500
end

-- The view of a BOOK page, at its right: opening it narrows the page's list to two cards in a row, and
-- closing gives the room back. `size` is the page's own.
function BookView.beside(parent: Instance, compact: boolean, page: BookPage.Page, size: Vector2, on: { step: (number) -> (), back: () -> () }): View
	local width = BookView.width(compact)
	local view = BookView.new(parent, compact, UDim2.fromOffset(size.X - width, 0), Vector2.new(width, size.Y), on)
	local show, hide = view.show, view.hide
	view.show = function(what: Show)
		if not view.isOpen() then
			page.narrow(size.X - page.left - width - page.gap)
		end
		show(what)
	end
	view.hide = function()
		if view.isOpen() then
			hide()
			page.narrow(nil)
			page.choose(nil)
		end
	end
	return view
end

return BookView
