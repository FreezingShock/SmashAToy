-- A small floating sign over something another player did: a line of words and, under it, the labels everything uses
-- (client/Tag). Sized in studs, like the name plates.
local Client = script.Parent.Parent
local NameTags = require(Client.NameTags)
local Tag = require(Client.Tag)
local Ui = require(Client.Ui)

local PX, LINE = 320, 40
local STUDS = 0.95 -- how tall a line is

local Sign = {}

-- over `on`, its lower edge `lift` studs above the middle of it
function Sign.new(on: BasePart, lift: number, specs: { Tag.Spec }): BillboardGui
	local tall = #specs * LINE
	local studs = #specs * STUDS
	local gui = Ui.make("BillboardGui", { Name = "ShowSign", Size = UDim2.fromScale(studs * PX / tall, studs), LightInfluence = 0, MaxDistance = 90,
		StudsOffsetWorldSpace = Vector3.new(0, lift + studs / 2, 0), Parent = on })
	local page = Ui.clear({ Name = "Page", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(PX, tall), Parent = gui })
	Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Bottom,
		SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4), Parent = page })
	local scale = Ui.make("UIScale", { Parent = page })
	local function fit()
		if gui.AbsoluteSize.Y > 0 then
			scale.Scale = gui.AbsoluteSize.Y / tall
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	for i, spec in specs do
		Tag.new(page, spec, if i == 1 then 22 else 18, LINE - 4).LayoutOrder = i
	end
	NameTags.add(gui, on)
	return gui
end

return Sign
