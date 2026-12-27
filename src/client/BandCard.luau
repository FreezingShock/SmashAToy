-- A card of a list in the SHOP's look: its picture on a lit tile, its name in big capitals on a bright band, and
-- its numbers on the darker bar under it. BookPage builds these when its page asks for `shop` cards.
-- One not found yet is a dark shape against its own color, never a grey card: its numbers stay easy to read.
local Art = require(script.Parent.Art)
local BookParts = require(script.Parent.BookParts)
local CardKit = require(script.Parent.CardKit)
local DealCard = require(script.Parent.DealCard)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local BandCard = {}

export type Band = {
	root: Frame,
	paint: (found: boolean, lit: boolean) -> (),
}

-- what a picture is tinted: a toy not found is its dark shape, a drawn picture only dims
function BandCard.tint(picture: Instance, color: Color3, found: boolean): Color3
	if found then
		return Color3.new(1, 1, 1)
	end
	return if picture:IsA("ViewportFrame") then color:Lerp(C.ink, 0.8) else C.muted:Lerp(C.ink, 0.3)
end

-- `room` is how tall the picture's tile is, `band` its name's band, `under` the bar of numbers
function BandCard.new(cell: Frame, compact: boolean, name: string, color: Color3, room: number, band: number, under: number, size: number): Band
	local block = if compact then 2 else 3
	local edge = block * 2
	local faces = CardKit.faces(color)
	local panel = BookParts.panel({ Name = "Frame", Size = UDim2.fromScale(1, 1), Parent = cell }, color, CardKit.body(color), under, block)

	local tile = Ui.box({ Name = "Tile", Position = UDim2.fromOffset(edge, edge), Size = UDim2.new(1, -edge * 2, 0, room), BackgroundColor3 = C.text, ZIndex = 2, Parent = panel.root })
	local back = Theme.gradient(tile, { C.text, C.text })
	local rays: ImageLabel? = nil
	if Art.ready("burst") then
		rays = Art.new("burst", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(room, room), Parent = tile })
	end

	local strip = Ui.box({ Name = "NameBand", Position = UDim2.fromOffset(edge, edge + room), Size = UDim2.new(1, -edge * 2, 0, band), BackgroundColor3 = C.text, ZIndex = 4, Parent = panel.root })
	local fill = Theme.gradient(strip, { C.text, C.text })
	local top = Ui.box({ Size = UDim2.new(1, 0, 0, block), ZIndex = 4, Parent = strip })
	local foot = Ui.box({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, block), ZIndex = 4, Parent = strip })
	local label = DealCard.title({ name = name, faces = faces }, { Position = UDim2.fromOffset(5, block), Size = UDim2.new(1, -10, 1, -block * 2),
		TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5, Parent = strip }, size, true)

	local glow = Theme.glow(panel.root, color, 18, 1)
	return {
		root = panel.root,
		paint = function(found, lit)
			local dim = if found then 0 else 0.32
			panel.paint(if lit then C.text else color:Lerp(C.ink, if found then 0 else 0.3), CardKit.body(color):Lerp(C.dark, dim))
			local from, to = faces[1]:Lerp(C.ink, if found then 0.12 else 0.2), faces[3]:Lerp(C.ink, if found then 0.1 else 0.25)
			back.Color = ColorSequence.new(from, to)
			if rays then
				rays.ImageColor3, rays.ImageTransparency = faces[2], if found then 0.45 else 0.62
			end
			fill.Color = ColorSequence.new(faces[1]:Lerp(faces[3], 0.35):Lerp(C.card, dim), faces[3]:Lerp(C.card, dim))
			top.BackgroundColor3, foot.BackgroundColor3 = faces[2]:Lerp(C.card, dim), faces[3]:Lerp(C.ink, 0.55)
			label.TextTransparency = if found then 0 else 0.12
			if glow then
				glow.Transparency = if lit then 0.25 else 1
			end
		end,
	}
end

return BandCard
