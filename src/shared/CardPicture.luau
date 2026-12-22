-- The uploaded card art of a trait or size, drawn by art/traits/cards.py.
local CardIds = require(script.Parent:WaitForChild("CardIds"))
local Traits = require(script.Parent:WaitForChild("Traits"))

local CardPicture = {}

-- sheets are 3 x 3 cells of this many pixels: the traits in Traits order, then these sizes
CardPicture.Cell = 340
CardPicture.Names = {} :: { string }
for _, trait in Traits.List do
	table.insert(CardPicture.Names, "trait_" .. trait.id)
end
for _, id in { "tiny", "small", "large", "huge", "colossal" } do
	table.insert(CardPicture.Names, "size_" .. id)
end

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
