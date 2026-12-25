-- The pieces that make a card at a thing in the world look like the SHOP's cards: its picture on a
-- starburst tile, its name in big capitals on a color band (DealCard's), and its colors. Prompts draws
-- with these; any other card at a stand or machine should too.
--
--   local art = CardKit.art(card, 8, 8, 104, 160)     art.well holds the picture, art.spin(t) turns the rays
--   local band = CardKit.band(card, 120, 8, 232, 32)  band.label is the title
--   art.paint(CardKit.faces(color)); band.paint(CardKit.faces(color))
local DealCard = require(script.Parent.DealCard)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local CardKit = {}

local RAYS = 6 -- bars through the middle, so twice as many points

-- the card's own face: the color, far down toward black, as the SHOP's cards are
function CardKit.body(color: Color3): Color3
	return color:Lerp(C.ink, 0.74)
end

-- a button-like set of three shades from one color: itself, a light one and a dark one
function CardKit.faces(color: Color3): { Color3 }
	return { color, color:Lerp(C.text, 0.5), color:Lerp(C.ink, 0.45) }
end

export type Art = {
	root: Frame,
	well: Frame, -- the middle of the tile, for the picture
	paint: (faces: { Color3 }) -> (),
	spin: (seconds: number) -> (),
}

-- a tile with a starburst behind what stands in it
function CardKit.art(parent: Instance, x: number, y: number, width: number, height: number): Art
	local root = Ui.box({ Name = "Art", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = C.text, ZIndex = 3, Parent = parent }, 8)
	local back = Theme.gradient(root, { C.text, C.text }, 90)
	Ui.border(root, 3)
	-- a turned frame is not clipped, so the bars stay inside the circle the tile can hold
	local reach = math.min(width, height) - 8
	local rays = {}
	for i = 1, RAYS do
		rays[i] = Ui.box({ Name = "Ray", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(reach, 9), Rotation = (i - 1) * 180 / RAYS, BackgroundColor3 = C.text,
			BackgroundTransparency = 0.72, ZIndex = 3, Parent = root }, 4)
	end
	local halo = math.floor(reach * 0.66)
	Ui.box({ Name = "Halo", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(halo, halo), BackgroundColor3 = C.text, BackgroundTransparency = 0.68, ZIndex = 3, Parent = root }, halo // 2)
	-- a few loose blocks, like the confetti on the shop's pictures
	for _, bit in { { 0.14, 0.12, 6 }, { 0.84, 0.2, 4 }, { 0.2, 0.86, 4 }, { 0.82, 0.8, 6 } } do
		Ui.box({ Name = "Bit", Position = UDim2.fromScale(bit[1], bit[2]), Size = UDim2.fromOffset(bit[3], bit[3]),
			BackgroundColor3 = C.text, BackgroundTransparency = 0.15, ZIndex = 4, Parent = root })
	end
	local well = Ui.clear({ Name = "Well", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(88, 88), ZIndex = 4, Parent = root })
	return {
		root = root,
		well = well,
		paint = function(faces)
			back.Color = ColorSequence.new(faces[1], faces[3])
		end,
		spin = function(seconds)
			for i, ray in rays do
				ray.Rotation = (i - 1) * 180 / RAYS + seconds * 14
			end
		end,
	}
end

export type Band = {
	label: TextLabel,
	paint: (faces: { Color3 }) -> (),
}

-- the SHOP's name band, with the title standing on it
function CardKit.band(parent: Instance, x: number, y: number, width: number, height: number): Band
	local item = { name = "", hue = "violet" }
	local paint = DealCard.band(item, false, parent, x, y, width, height, 3, false)
	local label = DealCard.title(item, { Name = "Title", Position = UDim2.fromOffset(x + 8, y + 2), Size = UDim2.fromOffset(width - 16, height - 5),
		ZIndex = 4, Parent = parent }, 27, true)
	local ink = label:FindFirstChildOfClass("UIGradient") :: UIGradient
	return {
		label = label,
		paint = function(faces)
			paint(faces)
			ink.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, C.text), ColorSequenceKeypoint.new(0.5, C.text), ColorSequenceKeypoint.new(1, faces[2]) })
		end,
	}
end

return CardKit
