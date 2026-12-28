-- The button every coin purchase in a window uses: what you get in big letters, and under it the
-- price on a dark plate with the coin, green when you can pay and red when you can't.
-- It is an Ui.button with `price(amount, affordable)`; `price(nil)` leaves only the words.
local Amount = require(script.Parent.Amount)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local BuyButton = {}

export type Button = Ui.Button & { price: (amount: number?, affordable: boolean?) -> () }

-- `props` as for Ui.button, without an icon; its height should be 42 or more
function BuyButton.new(props: any, onClick: () -> ()): Button
	local height = props.size.Y.Offset
	local textSize = props.textSize or math.floor(height * 0.34)
	props.icon, props.textSize = nil, textSize
	local button = Ui.button(props, onClick)
	local lip = math.max(4, math.floor(height / 10))
	local inner = height - lip
	local plateHeight = math.floor(inner * 0.46)
	local label = button.label
	-- the words shrink only when they would not fit
	label.TextScaled = true
	Ui.make("UITextSizeConstraint", { MaxTextSize = textSize, Parent = label })
	local plate, rim = Tag.price({ Name = "Cost", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, inner - 2),
		Size = UDim2.new(0.56, 0, 0, plateHeight), Visible = false, ZIndex = 2, Parent = button.body })
	local row, set, value = Amount.new(plate, { unit = "coins", size = math.floor(plateHeight * 0.8), icon = math.floor(plateHeight * 0.84),
		align = Enum.HorizontalAlignment.Center })
	row.ZIndex, value.ZIndex = 3, 3

	local setIcon = button.setIcon
	local pictured = false
	local function price(amount: number?, affordable: boolean?)
		plate.Visible = amount ~= nil
		if amount then
			setIcon(nil)
			pictured = false
		end
		if not pictured then -- else Ui.button has made room for the picture
			label.Position = UDim2.fromOffset(6, 0)
			label.Size = UDim2.new(1, -12, 0, if amount then inner - plateHeight - 1 else inner)
		end
		if amount then
			local words = Ui.priceText(amount)
			-- eight letters and more ("5,000,000") run past the usual plate, onto green where they can't be read
			plate.Size = UDim2.new(if #words >= 8 then 0.94 else 0.56, 0, 0, plateHeight)
			set(words)
			value.TextColor3 = if affordable then C.green else C.red
			rim(if affordable then nil else Theme.Faces.grey[1])
		end
	end
	price(nil)
	local out = button :: any
	out.price = price
	-- for a button without a price: the words and the plate need the whole width
	out.setIcon = function(name: string?)
		setIcon(name)
		pictured = name ~= nil
		if not pictured then
			price(nil)
		end
	end
	return out
end

return BuyButton
