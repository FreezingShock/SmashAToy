-- A line of text that starts with a crossed-out price, "<s>49</s> with Roblox Plus". The line through it is drawn here:
-- Roblox's own <s> sits near the foot of these fonts' digits and reads as an underline.
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local Rich = require(script.Parent.Rich)

local Struck = {}

-- the text for a price, for `Struck.text`
function Struck.price(price: string): string
	return `<s>{price}</s>`
end

-- as Ui.text; anything that does not start with a crossed-out price is only that
function Struck.text(props: { [string]: any }): GuiObject
	local price, rest = string.match(props.Text, "^<s>(.-)</s>%s*(.*)$")
	if not price then
		return Ui.text(props)
	end
	local size, zindex = props.TextSize, props.ZIndex or 1
	local row = Ui.clear({ Name = props.Name or "Struck", AnchorPoint = props.AnchorPoint or Vector2.zero, Position = props.Position, Size = props.Size,
		ZIndex = zindex, Parent = props.Parent })
	local align = props.TextXAlignment or Enum.TextXAlignment.Center
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, math.ceil(size * 0.26)),
		HorizontalAlignment = if align == Enum.TextXAlignment.Left then Enum.HorizontalAlignment.Left elseif align == Enum.TextXAlignment.Right
			then Enum.HorizontalAlignment.Right else Enum.HorizontalAlignment.Center, Parent = row })
	local function piece(order: number, text: string, color: Color3): TextLabel
		return Ui.text({ Name = "Text" .. order, Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, FontFace = props.FontFace, TextSize = size,
			TextColor3 = color, TextWrapped = false, RichText = true, LayoutOrder = order, Text = text, ZIndex = zindex, Parent = row })
	end
	local red = Rich.tone("red")
	local number = piece(1, price, red)
	-- the value font is pushed down to look centered (Ui.value), and that padding moves the line as well
	local drop = number:FindFirstChild("Drop") :: UIPadding?
	-- white, because in the digits' own red it gets lost among them
	Ui.make("Frame", { Name = "Strike", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, if drop then -math.floor(drop.PaddingTop.Offset / 2 + 0.5) else 0),
		Size = UDim2.new(1, 4, 0, math.max(1, math.floor(size * 0.1 + 0.5))), BackgroundColor3 = Theme.Colors.text, BorderSizePixel = 0, ZIndex = zindex + 1, Parent = number })
	if rest ~= "" then
		piece(2, rest, props.TextColor3 or Theme.Colors.text)
	end
	return row
end

return Struck
