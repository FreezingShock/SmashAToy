-- The two showpieces of an ODDS page: the plate that says something in a sentence, and the bar that shows how
-- a play's 100% is shared out. Both answer the pointer, a finger and a gamepad.
local Anim = require(script.Parent.Anim)
local BookParts = require(script.Parent.BookParts)
local CardKit = require(script.Parent.CardKit)
local Icons = require(script.Parent.Icons)
local Shine = require(script.Parent.Shine)
local Theme = require(script.Parent.Theme)
local Tooltip = require(script.Parent.Tooltip)
local TooltipCard = require(script.Parent.TooltipCard)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local OddsShow = {}

export type Note = {
	text: string, -- *words* between stars stand out
	head: string?, -- a few words over it, in capitals
	icon: string,
	color: Color3,
	meter: (() -> (number, number))?, -- a bar of coins under the head: have, and need
	button: { text: string, press: () -> () }?, -- at the right
}

local NOTE = {
	desktop = { tile = 78, icon = 60, block = 3, pad = 11, head = 30, headSize = 28, text = 17, line = 22, meter = 28, value = 20, button = Vector2.new(150, 50), gap = 6 },
	phone = { tile = 46, icon = 36, block = 2, pad = 7, head = 19, headSize = 18, text = 14, line = 16, meter = 18, value = 14, button = Vector2.new(92, 34), gap = 4 },
}

local function plain(text: string): string
	return (string.gsub(text, "%*", ""))
end
local function rich(text: string, color: Color3): string
	return (string.gsub(text, "%*(.-)%*", `<font color="#{color:ToHex()}">%1</font>`))
end

local function room(note: Note, L: any, width: number): number
	return width - L.block * 4 - L.tile - L.pad * 2 - (if note.button then L.button.X + L.pad else 0)
end
local function textHeight(note: Note, L: any, width: number): number
	-- Nunito Bold is a little over half as wide as it is tall
	return math.max(1, math.ceil(#plain(note.text) * L.text * 0.53 / math.max(1, room(note, L, width)))) * L.line
end

function OddsShow.noteHeight(note: Note, compact: boolean, width: number): number
	local L = if compact then NOTE.phone else NOTE.desktop
	local words = (if note.head then L.head else 0) + (if note.meter then L.meter + L.gap * 2 else 0) + textHeight(note, L, width)
	return math.max(words, L.icon) + L.pad * 2 + L.block * 4
end

-- returns what to call when the coins of its meter changed
function OddsShow.note(parent: Instance, y: number, width: number, compact: boolean, note: Note): (() -> ())?
	local L = if compact then NOTE.phone else NOTE.desktop
	local high = OddsShow.noteHeight(note, compact, width)
	local color, faces, edge = note.color, CardKit.faces(note.color), L.block * 2
	local plate = BookParts.panel({ Name = "NotePlate", Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(width, high), ZIndex = 3, Parent = parent }, color, color:Lerp(C.ink, 0.66), 0, L.block).root
	plate:FindFirstChild("Lip").Visible = false
	local fade = Ui.box({ Name = "Fade", Position = UDim2.fromOffset(edge, edge), Size = UDim2.new(1, -edge * 2, 1, -edge * 2), BackgroundColor3 = C.text, ZIndex = 2, Parent = plate })
	Theme.gradient(fade, { color:Lerp(C.ink, 0.5), color:Lerp(C.ink, 0.82) }, 0)

	-- its picture on a lit tile, with a step down to the words
	local tile = Ui.box({ Name = "Tile", Position = UDim2.fromOffset(edge, edge), Size = UDim2.new(0, L.tile, 1, -edge * 2), BackgroundColor3 = C.text, ZIndex = 3, Parent = plate })
	Theme.gradient(tile, { faces[2], color, faces[3] })
	Ui.box({ Name = "Side", Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0, L.block, 1, 0), BackgroundColor3 = faces[2], ZIndex = 3, Parent = tile })
	for _, bit in { { 0.12, 0.12 }, { 0.78, 0.2 }, { 0.16, 0.8 }, { 0.8, 0.78 } } do
		Ui.box({ Name = "Bit", Position = UDim2.fromScale(bit[1], bit[2]), Size = UDim2.fromOffset(L.block * 2, L.block * 2), BackgroundColor3 = C.text, BackgroundTransparency = 0.45, ZIndex = 3, Parent = tile })
	end
	local picture = Icons.new(note.icon, L.icon, tile)
	picture.AnchorPoint, picture.Position, picture.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 5

	local left, wide = edge + L.tile + L.pad, room(note, L, width)
	local down = textHeight(note, L, width)
	local at = math.floor((high - down - (if note.head then L.head else 0) - (if note.meter then L.meter + L.gap * 2 else 0)) / 2)
	if note.head then
		local head = Ui.text({ Name = "NoteHead", Position = UDim2.fromOffset(left, at), Size = UDim2.fromOffset(wide, L.head), FontFace = Theme.Fonts.button, TextSize = L.headSize, TextScaled = true, TextWrapped = false,
			TextXAlignment = Enum.TextXAlignment.Left, Text = string.upper(note.head), ZIndex = 5, Parent = plate })
		Ui.make("UITextSizeConstraint", { MaxTextSize = L.headSize, MinTextSize = 10, Parent = head })
		Theme.gradient(head, { C.text, faces[2] })
		Theme.outline(head, nil, 0.13)
		at += L.head
	end
	local again: (() -> ())? = nil
	local meter = note.meter
	if meter then
		at += L.gap
		local well = Ui.box({ Name = "Meter", Position = UDim2.fromOffset(left, at), Size = UDim2.fromOffset(wide, L.meter), BackgroundColor3 = C.ink, ZIndex = 4, Parent = plate })
		Ui.border(well, L.block, C.gold)
		local fill = Ui.box({ Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.text, ZIndex = 5, Parent = well })
		Theme.gradient(fill, { C.gold:Lerp(C.text, 0.5), C.gold, C.orange })
		local coin = Icons.new("coin", L.meter - 4, well)
		coin.Position, coin.ZIndex = UDim2.fromOffset(3, 2), 7
		local count = Ui.text({ Name = "MeterCount", Size = UDim2.fromScale(1, 1), TextWrapped = false, TextColor3 = C.text, ZIndex = 7, Parent = well })
		Ui.value(count, L.value)
		Theme.outline(count, nil, 0.14)
		again = function()
			local have, need = meter()
			fill.Size = UDim2.fromScale(math.clamp(have / math.max(1, need), 0, 1), 1)
			count.Text = `{Ui.number(have)} / {Ui.number(need)}`
		end;
		(again :: () -> ())()
		at += L.meter + L.gap
	end
	Ui.text({ Name = "Note", Position = UDim2.fromOffset(left, at), Size = UDim2.fromOffset(wide, down), FontFace = Theme.Fonts.body, TextSize = L.text, RichText = true,
		TextColor3 = C.text:Lerp(color, 0.12), TextXAlignment = Enum.TextXAlignment.Left, Text = rich(note.text, C.gold:Lerp(C.text, 0.15)), ZIndex = 5, Parent = plate })
	local button = note.button
	if button then
		Ui.button({ parent = plate, face = "violet", text = string.upper(button.text), textSize = if compact then 14 else 21, size = UDim2.fromOffset(L.button.X, L.button.Y), anchor = Vector2.new(1, 0.5),
			position = UDim2.new(1, -edge - L.pad, 0.5, 0) }, button.press).root.ZIndex = 6
	end

	local function hello()
		Anim.wiggle(picture)
		Anim.punch(tile, 1.08)
	end
	BookParts.over(plate, color, L.block, 5)
	plate.MouseEnter:Connect(hello)
	return again
end

-- the bar ------------------------------------------------------------------------------------------

export type Share = {
	name: string,
	percent: number,
	said: string, -- its chance in few letters: "7.5%"
	color: Color3,
	icon: string?,
	row: Frame?, -- its line in the list under the bar, which lights up with it
	tip: () -> TooltipCard.Tip?,
}

local BAR = {
	desktop = { tall = 66, block = 3, gap = 3, least = 38, icon = 35, name = 22, value = 24, hop = 3 },
	phone = { tall = 44, block = 2, gap = 2, least = 28, icon = 26, name = 16, value = 17, hop = 2 },
}
local HELD = 6 -- seconds a piece stays lit after a tap, as its card does

function OddsShow.barHeight(compact: boolean): number
	return (if compact then BAR.phone else BAR.desktop).tall
end

-- how wide each piece is. The rarest would be thinner than a line, so all start with room for a picture and
-- share out only the rest: a likelier one is never narrower
function OddsShow.widths(percents: { number }, wide: number, least: number): { number }
	local start = math.min(least, math.floor(wide * 0.6 / math.max(1, #percents)))
	local rest, total, out, used = wide - start * #percents, 0, {}, 0
	for _, percent in percents do
		total += percent
	end
	for i, percent in percents do
		out[i] = start + math.floor(rest * percent / math.max(total, 1e-9))
		used += out[i]
	end
	out[1] += wide - used -- what rounding left goes to the widest
	return out
end

-- `shares` from the likeliest to the rarest
function OddsShow.bar(parent: Instance, y: number, width: number, compact: boolean, color: Color3, shares: { Share })
	local L = if compact then BAR.phone else BAR.desktop
	local plate = BookParts.panel({ Name = "Shares", Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(width, L.tall), ZIndex = 3, Parent = parent }, color, C.ink, 0, L.block).root
	plate:FindFirstChild("Lip").Visible = false
	plate:FindFirstChild("Shine").Visible = false
	BookParts.over(plate, color, L.block, 9)
	local edge = L.block * 2 -- the pieces fill the border to its edge, and only a dark line parts them
	local percents = {}
	for i, share in shares do
		percents[i] = share.percent
	end
	local wide = width - edge * 2 - (#shares - 1) * L.gap
	local widths = OddsShow.widths(percents, wide, L.least)
	local pieces: { { words: Frame, glow: Frame, shade: Frame, row: UIStroke?, was: Color3? } } = {}
	local lit: number? = nil

	local function light(which: number?)
		if which == lit then
			return
		end
		lit = which
		for i, piece in pieces do
			local on = i == which
			-- it stays inside the border: it lights up, its words hop, and the others go dim
			Anim.tween(piece.words, 0.14, { Position = UDim2.fromOffset(0, if on then -L.hop else 0) }, Enum.EasingStyle.Back)
			Anim.tween(piece.glow, 0.12, { BackgroundTransparency = if on then 0.75 else 1 })
			Anim.tween(piece.shade, 0.12, { BackgroundTransparency = if which and not on then 0.58 else 1 })
			local row = piece.row
			if row then
				row.Color, row.Thickness = if on then C.text else piece.was :: Color3, if on then 3 else 2
			end
		end
		local picture = which and pieces[which].words:FindFirstChild("Picture", true)
		if picture then
			Anim.wiggle(picture :: GuiObject)
		end
	end
	local function answers(object: GuiObject, i: number)
		object.MouseEnter:Connect(function()
			light(i)
		end)
		object.MouseLeave:Connect(function()
			if lit == i then
				light(nil)
			end
		end)
		object.SelectionGained:Connect(function()
			light(i)
		end)
		object.SelectionLost:Connect(function()
			if lit == i then
				light(nil)
			end
		end)
		object.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				light(i)
				task.delay(HELD, function()
					if lit == i and plate.Parent then
						light(nil)
					end
				end)
			end
		end)
	end

	local x = edge
	for i, share in shares do
		local own, room = share.color, widths[i]
		local root = Ui.clear({ Name = "Share_" .. share.name, Position = UDim2.fromOffset(x, edge), Size = UDim2.new(0, room, 1, -edge * 2), Selectable = true, ZIndex = 4, Parent = plate })
		x += room + L.gap
		-- a chunky block: a lit face, a bright line along the top and a dark foot. It reaches 1 px under the
		-- border, and its top line keeps clear of the border's corners
		local first, last = i == 1, i == #shares
		local before, after = if first then 1 else 0, if last then 1 else 0
		local face = Ui.box({ Name = "Face", Position = UDim2.fromOffset(-before, -1), Size = UDim2.new(1, before + after, 1, 2), BackgroundColor3 = C.text, ClipsDescendants = true, ZIndex = 4, Parent = root })
		Theme.gradient(face, { own:Lerp(C.text, 0.35), own, own:Lerp(C.ink, 0.3) })
		local from, to = if first then L.block * 3 + 1 else L.block, if last then L.block * 3 + 1 else L.block
		Ui.box({ Name = "Top", Position = UDim2.fromOffset(from, L.block + 1), Size = UDim2.new(1, -from - to, 0, L.block), BackgroundColor3 = C.text, BackgroundTransparency = 0.35, ZIndex = 5, Parent = face })
		Ui.box({ Name = "Foot", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, L.block * 2 + 1), BackgroundColor3 = own:Lerp(C.ink, 0.42), ZIndex = 5, Parent = face })
		local glow = Ui.box({ Name = "Glow", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, BackgroundTransparency = 1, ZIndex = 6, Parent = face })
		local words = Ui.clear({ Name = "Words", Size = UDim2.fromScale(1, 1), ZIndex = 7, Parent = root })
		local shade = Ui.box({ Name = "Shade", Position = face.Position, Size = face.Size, BackgroundColor3 = C.ink, BackgroundTransparency = 1, ZIndex = 8, Parent = root })

		-- every picture is the same size. With room for all three, the name stands in the middle, its picture and
		-- its number at the ends; with less, the picture and the number stand in the middle as a pair
		local art, side = math.min(L.icon, room - 2), L.block * 2 + 2
		local long, count = #share.name * L.name * 0.47, #share.said * L.value * 0.67
		local whole = room >= (math.max(art, count) + side + 3) * 2 + long
		local pair = art + 3 + count
		local half = not whole and room >= pair + L.block
		if share.icon then
			local picture = Icons.new(share.icon, art, words)
			picture.Name = "Picture"
			picture.AnchorPoint, picture.ZIndex = Vector2.new(0.5, 0.5), 7
			picture.Position = if whole then UDim2.new(0, side + art / 2, 0.5, 0) elseif half then UDim2.new(0.5, (art - pair) / 2, 0.5, 0) else UDim2.fromScale(0.5, 0.5)
		end
		if whole then
			local name = Ui.text({ Name = "ShareName", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0, long + 8, 1, -L.block), FontFace = Theme.Fonts.button, TextSize = L.name, TextScaled = true, TextWrapped = false,
				TextColor3 = C.text, Text = string.upper(share.name), ZIndex = 7, Parent = words })
			Ui.make("UITextSizeConstraint", { MaxTextSize = L.name, MinTextSize = 8, Parent = name })
			Theme.outline(name, nil, 0.14)
		end
		if whole or half then
			local number = Ui.text({ Name = "SharePercent", AnchorPoint = Vector2.new(1, 0), Position = if whole then UDim2.new(1, -side, 0, 0) else UDim2.new(0.5, pair / 2, 0, 0), Size = UDim2.new(0, count, 1, -L.block), TextWrapped = false,
				TextColor3 = C.cream, TextXAlignment = if whole then Enum.TextXAlignment.Right else Enum.TextXAlignment.Center, Text = share.said, ZIndex = 7, Parent = words })
			Ui.value(number, L.value)
			Theme.outline(number, nil, 0.14)
		end
		local row = share.row
		local stroke = row and row:FindFirstChildOfClass("UIStroke")
		pieces[i] = { words = words, glow = glow, shade = shade, row = stroke, was = if stroke then stroke.Color else nil }
		Tooltip.attach(root, share.tip, { tap = true, side = "top" })
		answers(root, i)
		if row then
			answers(row, i) -- and the other way round: a line lights its piece
		end
	end
	if pieces[1] then
		Shine.group(plate).glint(pieces[1].glow.Parent :: GuiObject, { every = 6 })
	end
end

return OddsShow
