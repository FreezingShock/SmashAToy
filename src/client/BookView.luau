-- The BOOK's enlarged view: what a pressed card opens over its page. On the left the thing itself, turning,
-- with its name, labels and one button; on the right its numbers, large, under whatever else the page adds.
-- Told what to show; the arrows ask the page for the next one, BACK goes to the page.
local Anim = require(script.Parent.Anim)
local BookPage = require(script.Parent.BookPage)
local BookParts = require(script.Parent.BookParts)
local BookStage = require(script.Parent.BookStage)
local Panels = require(script.Parent.Panels)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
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
	extra: { mark: string, height: number, draw: (parent: Frame, width: number, height: number) -> () }?,
}

export type View = {
	root: Frame,
	show: (Show) -> (),
	hide: () -> (),
	isOpen: () -> boolean,
}

local LAYOUT = {
	desktop = { left = 392, gap = 14, stage = 300, name = 36, tag = 28, line = 17, button = 54, back = Vector2.new(104, 42), space = 10, pad = 12, block = 3, head = 30 },
	phone = { left = 262, gap = 8, stage = 140, name = 20, tag = 18, line = 11, button = 36, back = Vector2.new(70, 32), space = 5, pad = 7, block = 2, head = 17 },
}

-- a small heading over a part of the view; returns how tall it is
function BookView.heading(parent: Instance, compact: boolean, y: number, width: number, text: string, color: Color3, side: string?): number
	local L = if compact then LAYOUT.phone else LAYOUT.desktop
	local label = Ui.text({ Name = "Heading", Position = UDim2.fromOffset(2, y), Size = UDim2.fromOffset(width - 4, L.head), FontFace = Theme.Fonts.heading,
		TextSize = if compact then 13 else 23, TextWrapped = false, TextColor3 = color:Lerp(C.text, 0.6), TextXAlignment = Enum.TextXAlignment.Left, Text = text, Parent = parent })
	Theme.shadow(label, C.ink, 0, 2, -1)
	if side then
		local count = Ui.text({ Name = "Side", Position = UDim2.fromOffset(2, y), Size = UDim2.fromOffset(width - (if compact and y == 0 then 64 else 6), L.head), TextWrapped = false, -- a phone's X hangs over the first row
			TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Right, Text = side, Parent = parent })
		Ui.value(count, if compact then 14 else 23)
	end
	return L.head + (if compact then 1 else 4)
end

function BookView.new(parent: Instance, compact: boolean, position: UDim2, size: Vector2, on: { step: (number) -> (), back: () -> () }): View
	local L = if compact then LAYOUT.phone else LAYOUT.desktop
	local root = Ui.clear({ Name = "View", Position = position, Size = UDim2.fromOffset(size.X, size.Y), Visible = false, ZIndex = 5, Parent = parent })
	local plate = BookParts.panel({ Name = "Plate", Size = UDim2.fromOffset(L.left, size.Y), Parent = root }, C.edge, C.dark, 0, L.block)
	plate.root:FindFirstChild("Lip").Visible = false
	local edge = L.block * 2 + (if compact then 3 else 6)
	local stage = BookStage.new(plate.root, UDim2.fromOffset(edge, edge), L.left - edge * 2, L.stage, on.step)
	stage.root.ZIndex = 2
	local about = Ui.clear({ Name = "About", Position = UDim2.fromOffset(edge, edge + L.stage + 4),
		Size = UDim2.new(1, -edge * 2, 1, -edge * 2 - L.stage - 4), ZIndex = 2, Parent = plate.root })
	local right = Ui.clear({ Name = "Right", Position = UDim2.fromOffset(L.left + L.gap, 0), Size = UDim2.fromOffset(size.X - L.left - L.gap, size.Y), Parent = root })
	local wide = size.X - L.left - L.gap
	local extra = Ui.clear({ Name = "Extra", Size = UDim2.fromOffset(wide, 0), Parent = right })
	local stats = Ui.clear({ Name = "Stats", Parent = right })
	local back = Ui.button({ parent = plate.root, face = "violet", text = "BACK", glow = false, size = UDim2.fromOffset(L.back.X, L.back.Y),
		position = UDim2.fromOffset(edge, edge), textSize = if compact then 16 else 22 }, on.back)
	back.root.Name, back.root.ZIndex = "Back", 8

	local changed = Panels.changes()
	local press: (() -> ())? = nil
	local shownKey: string? = nil

	local function words(what: Show)
		local marks = {}
		for i, spec in what.tags or {} do
			marks[i] = spec.text
		end
		press = if what.button then what.button.press else nil
		if not changed("about", what.key, what.found, what.line, table.concat(marks, ","), if what.button then what.button.text else "") then
			return
		end
		Panels.clear(about)
		local name = Ui.text({ Name = "Title", Size = UDim2.new(1, 0, 0, L.name + 6), TextSize = L.name, TextScaled = true, FontFace = Theme.Fonts.name,
			TextColor3 = if what.found then C.text else what.color:Lerp(C.text, 0.55), Text = what.title, Parent = about })
		Ui.make("UITextSizeConstraint", { MaxTextSize = L.name, MinTextSize = 10, Parent = name })
		Theme.outline(name, nil, 0.1)
		local row = Ui.clear({ Name = "Tags", Position = UDim2.fromOffset(0, L.name + 8), Size = UDim2.new(1, 0, 0, L.tag), Parent = about })
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, if compact then 4 else 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = row })
		for i, spec in what.tags or {} do
			Tag.new(row, spec, if compact then 9 else 15, L.tag).LayoutOrder = i
		end
		local y = L.name + 8 + L.tag + (if compact then 3 else 8)
		if what.line then
			local line = Ui.text({ Name = "Line", Position = UDim2.fromOffset(4, y), Size = UDim2.new(1, -8, 1, -y - (if what.button then L.button + 4 else 0)), FontFace = Theme.Fonts.body,
				TextSize = L.line, TextScaled = true, TextColor3 = C.soft, Text = what.line, Parent = about })
			-- with no button under it there is room to say it louder
			Ui.make("UITextSizeConstraint", { MaxTextSize = if what.button then L.line else math.floor(L.line * 1.4), MinTextSize = 8, Parent = line })
		end
		if what.button then
			local go = Ui.button({ parent = about, face = what.button.face, text = what.button.text, icon = what.button.icon, size = UDim2.new(1, -8, 0, L.button),
				anchor = Vector2.new(0.5, 1), position = UDim2.new(0.5, 0, 1, 0), textSize = if compact then 18 else 26 }, function()
				if press then
					press()
				end
			end)
			go.root.Name = "Go"
		end
	end

	local function numbers(what: Show, top: number)
		local marks = {}
		for i, info in what.stats do
			marks[i] = info.label .. info.value
		end
		if not changed("stats", top, table.concat(marks, ",")) then
			return
		end
		Panels.clear(stats)
		stats.Position, stats.Size = UDim2.fromOffset(0, top), UDim2.fromOffset(wide, size.Y - top)
		-- three to a row under the page's own part; alone, two, and so larger
		local columns = if top > 0 then 3 else 2
		local rows = math.max(1, math.ceil(#what.stats / columns))
		local each = math.floor((wide - (columns - 1) * L.space) / columns)
		local tall = math.floor((size.Y - top - (rows - 1) * L.space) / rows)
		for i, info in what.stats do
			BookParts.benefit(stats, UDim2.fromOffset((i - 1) % columns * (each + L.space), (i - 1) // columns * (tall + L.space)), each, tall, info)
		end
	end

	return {
		root = root,
		show = function(what: Show)
			local opening = not root.Visible
			root.Visible = true
			local border = BookPage.shades(what.color, true)
			plate.paint(if what.found then border else what.color:Lerp(C.ink, 0.3), what.color:Lerp(C.ink, if what.found then 0.72 else 0.84))
			stage.show(what.key, what.stage)
			words(what)
			local top = 0
			if what.extra then
				local part = what.extra
				top = part.height + L.space
				if changed("extra", part.mark, part.height) then
					Panels.clear(extra)
					extra.Size = UDim2.fromOffset(wide, part.height)
					part.draw(extra, wide, part.height)
				end
			elseif changed("extra", "", 0) then
				Panels.clear(extra)
			end
			numbers(what, top)
			if opening then
				Anim.slide(plate.root, Vector2.new(-40, 0))
				Anim.slide(right, Vector2.new(40, 0))
				Ui.select(back.root)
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

return BookView
