-- The uploaded card art of a trait or size, drawn by art/traits/cards.py.
local CardIds = require(script.Parent:WaitForChild("CardIds"))

local CardPicture = {}

-- sheets are 3 x 3 cells of this many pixels, in this order (art/traits/cards.py packs the same one).
-- Only ever add to the end: moving a name shows the wrong picture until its sheet is uploaded again.
CardPicture.Cell = 340
CardPicture.Names = {
	"trait_poisonous", "trait_zombified", "trait_frozen", "trait_candied", "trait_fiery", "trait_electric", "trait_shadow",
	"trait_golden", "trait_emerald", "trait_diamond", "trait_rainbow", "trait_galaxy",
	"size_tiny", "size_small", "size_large", "size_huge", "size_colossal",
	"", -- the last cell of sheet 2, uploaded empty
	"trait_wooden", "trait_rusty", "trait_inked", "trait_chrome", "trait_ruby", "trait_glitched", "trait_aurora", "trait_celestial",
	"", -- the last cell of sheet 3, uploaded empty
	"trait_snowcapped",
}

local function where(name: string): (number?, number?)
	local index = table.find(CardPicture.Names, name)
	if not index then
		return nil, nil
	end
	return math.floor((index - 1) / 9) + 1, (index - 1) % 9
end

-- false while the card's sheet has no id yet
function CardPicture.ready(name: string): boolean
	local sheet = where(name)
	return sheet ~= nil and (CardIds[sheet] or 0) ~= 0
end

-- a square picture `size` pixels wide; nil when not ready
function CardPicture.new(name: string, size: number, parent: Instance?): ImageLabel?
	local sheet, cell = where(name)
	if not sheet or not cell or not CardPicture.ready(name) then
		return nil
	end
	local label = Instance.new("ImageLabel")
	label.Name = "Card_" .. name
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromOffset(size, size)
	label.Image = "rbxassetid://" .. CardIds[sheet]
	label.ImageRectSize = Vector2.new(CardPicture.Cell, CardPicture.Cell)
	label.ImageRectOffset = Vector2.new(cell % 3 * CardPicture.Cell, math.floor(cell / 3) * CardPicture.Cell)
	label.Parent = parent
	return label
end

return CardPicture
