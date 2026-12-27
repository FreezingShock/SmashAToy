-- The one number of a claw win: what the toy in the claw pays, right under it. It climbs with every die that hits the toy, then
-- what they changed about it stands under the number as labels. The rest is the reveal's to say (client/ClawReveal).

local Anim = require(script.Parent.Anim)
local Icons = require(script.Parent.Icons)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local ClawTally = {}

export type Tally = {
	set: (worth: number, color: Color3?) -> (), -- the number climbs there with a punch
	wear: (look: { trait: string?, size: string? }) -> (), -- the labels of what it has by now
	visible: (on: boolean) -> (),
	leave: () -> (), -- it drops away with the toy
	destroy: () -> (),
}

function ClawTally.new(page: Frame, compact: boolean, worth: number): Tally
	local k = if compact then 0.56 else 1
	local root = Ui.clear({
		Name = "Tally",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, if compact then 0.5 else 0.565),
		Size = UDim2.fromOffset(900 * k, 200 * k),
		ZIndex = 6,
		Parent = page,
	})
	local row = Ui.clear({ Name = "Row", Size = UDim2.fromOffset(900 * k, 92 * k), Parent = root })
	Ui.make(
		"UIListLayout",
		{
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 12 * k),
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = row,
		}
	)
	local coin = Icons.new("coin", math.floor(78 * k), row)
	coin.LayoutOrder = 1
	local label = Ui.text({
		Name = "Worth",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		FontFace = Theme.Fonts.button,
		TextSize = math.floor(84 * k),
		TextWrapped = false,
		TextColor3 = C.gold,
		Text = Ui.number(worth),
		LayoutOrder = 2,
		Parent = row,
	})
	Theme.outline(label, nil, 0.09)
	Anim.punch(label, 1.4)
	local tags = Ui.clear({
		Name = "Tags",
		Position = UDim2.fromOffset(0, 96 * k),
		Size = UDim2.fromOffset(900 * k, 44 * k),
		Parent = root,
	})
	Ui.make(
		"UIListLayout",
		{
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 8 * k),
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = tags,
		}
	)
	local now, token = worth, 0
	local self = {}
	function self.set(to: number, color: Color3?)
		token += 1
		local mine, from = token, now
		now = to
		label.TextColor3 = color or C.gold
		Anim.punch(label, 1.25)
		task.spawn(function()
			for i = 1, 6 do
				if token ~= mine or not label.Parent then
					return
				end
				label.Text = Ui.number(math.floor(from + (to - from) * i / 6 + 0.5))
				task.wait(0.03)
			end
			label.TextColor3 = C.gold
		end)
	end
	function self.wear(look: { trait: string?, size: string? })
		for _, one in tags:GetChildren() do
			if one:IsA("GuiObject") then
				one:Destroy()
			end
		end
		for i, spec in { Tag.size(look.size) or false, Tag.trait(look.trait) or false } :: { any } do
			if spec then
				Tag.new(tags, spec, math.floor(26 * k), math.floor(42 * k)).LayoutOrder = i
			end
		end
		Anim.show(tags, { from = 1.5, rise = 0, seconds = 0.22 })
	end
	function self.visible(on: boolean)
		root.Visible = on
	end
	function self.leave()
		token += 1
		Anim.close(root, function()
			root:Destroy()
		end)
	end
	function self.destroy()
		token += 1
		root:Destroy()
	end
	return self :: any
end

return ClawTally
