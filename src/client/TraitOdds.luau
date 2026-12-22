-- The odds table under the prize list: every trait and size, its real chance and what it does to the value.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CardPicture = require(Shared:WaitForChild("CardPicture"))
local Traits = require(Shared:WaitForChild("Traits"))

local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local TraitOdds = {}

function TraitOdds.row(parent: Instance, compact: boolean, order: number)
	local row = Ui.box({ Name = "TraitOdds", Size = UDim2.new(1, -4, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = order, Parent = parent }, 16)
	Ui.border(row, 3, C.edge)
	Ui.make("UIPadding", { PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 14), PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 14), Parent = row })
	Ui.make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = row })

	local function line(text: string, index: number, color: Color3, size: number)
		Ui.text({ Size = UDim2.new(1, 0, 0, size + 8), TextSize = size, TextColor3 = color, Text = text, LayoutOrder = index,
			TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
	end
	local function chips(list: { any }, index: number, kind: string)
		local holder = Ui.clear({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = index, Parent = row })
		Ui.make("UIGridLayout", { CellSize = UDim2.fromOffset(if compact then 146 else 196, if compact then 40 else 52),
			CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = holder })
		for i, entry in list do
			local color = Color3.fromRGB(entry.color[1], entry.color[2], entry.color[3])
			local chip = Ui.box({ BackgroundColor3 = C.window, LayoutOrder = i, Parent = holder }, 10)
			Ui.border(chip, 2, color)
			local left = 10
			local art = if compact then 34 else 46
			local picture = CardPicture.new(kind .. entry.id, art, chip)
			if picture then
				picture.Position = UDim2.new(0, 3, 0.5, -art / 2)
				left = art + 8
			elseif Icons.ready(kind .. entry.id) then
				local size = if compact then 28 else 38
				Icons.new(kind .. entry.id, size, chip).Position = UDim2.new(0, 6, 0.5, -size / 2)
				left = size + 10
			end
			Ui.text({ Position = UDim2.fromOffset(left, 4), Size = UDim2.new(1, -left - 6, 0.5, -4), TextSize = if compact then 13 else 18,
				TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left, Text = entry.name, Parent = chip })
			local effect = if entry.value ~= 1 then `x{entry.value} value` else "smashes faster"
			Ui.text({ Position = UDim2.new(0, left, 0.5, 0), Size = UDim2.new(1, -left - 6, 0.5, -4), TextSize = if compact then 10 else 13,
				FontFace = Theme.Fonts.body, TextColor3 = C.soft, TextXAlignment = Enum.TextXAlignment.Left,
				Text = `1 in {Ui.number(entry.oneIn)}  •  {effect}`, Parent = chip })
		end
	end

	local heading, note = if compact then 15 else 20, if compact then 11 else 15
	line("Traits and sizes", 1, C.cream, heading)
	line("Every toy on the shelf can roll one trait and one size. Their values multiply.", 2, C.soft, note)
	chips(Traits.List, 3, "trait_")
	chips(Traits.Sizes, 4, "size_")
end

return TraitOdds
