-- A number with its picture beside it: a coin for coins, a backpack for bag space, a fist for damage.
-- Every number of those kinds is drawn here, so they look the same in every window.
--   local row, set = Amount.new(parent, { unit = "coins", text = "1,250", size = 20 })
--   set("900")             the text; rich text is fine
--   set("40", "bag")       and another unit; "" shows no picture
-- The row fills its parent's height. Place it with `props`, line it up with `align`.
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

local Amount = {}

-- the shared icon of each unit; any other unit is the name of an icon itself
Amount.Icons = { coins = "coin", bag = "bag", damage = "power" }

export type Spec = {
	unit: string?,
	text: string?,
	size: number, -- of the text
	icon: number?, -- of the picture, 1.3 times the text when left out
	color: Color3?,
	align: Enum.HorizontalAlignment?, -- Left when left out
	outline: number?, -- as in Theme.outline
	props: { [string]: any }?, -- of the row
}

function Amount.new(parent: Instance, spec: Spec): (Frame, (text: string, unit: string?) -> (), TextLabel)
	local props = table.clone(spec.props or {})
	props.Name, props.Size, props.Parent = props.Name or "Amount", props.Size or UDim2.fromScale(1, 1), parent
	local row = Ui.clear(props)
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = spec.align or Enum.HorizontalAlignment.Left, VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, math.max(2, math.floor(spec.size / 5))), Parent = row })
	local art = spec.icon or math.floor(spec.size * 1.3)
	local slot = Ui.clear({ Name = "Icon", Size = UDim2.fromOffset(art, art), LayoutOrder = 1, Visible = false, Parent = row })
	local label = Ui.text({ Name = "Value", Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false, RichText = true,
		FontFace = Theme.Fonts.value, TextSize = spec.size, TextColor3 = spec.color or Theme.Colors.cream, Text = "", LayoutOrder = 2, Parent = row })
	if spec.outline then
		Theme.outline(label, nil, spec.outline)
	end
	local shown = ""
	local function set(text: string, unit: string?)
		label.Text = text
		if unit and unit ~= shown then
			shown = unit
			slot:ClearAllChildren()
			slot.Visible = unit ~= ""
			if unit ~= "" then
				Icons.new(Amount.Icons[unit] or unit, art, slot)
			end
		end
	end
	set(spec.text or "", spec.unit)
	return row, set, label
end

return Amount
