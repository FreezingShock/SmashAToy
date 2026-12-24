-- A scrolling list of chances in words and chips: the Worker Chute's odds are one (ChuteMenu.luau).
-- The toy machines' own odds are OddsWindow.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Odds = require(Shared:WaitForChild("Odds"))

local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local OddsList = {}

local function rgb(value: { number }): Color3
	return Color3.fromRGB(value[1], value[2], value[3])
end

-- an empty list of chances: what adds a line of text to it, and what adds a block of chips
function OddsList.new(stage: Frame, compact: boolean): ((string, Color3, number) -> (), ({ Odds.Line }, string?, Color3) -> ())
	local list = Panels.kit.scroller({ Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -12), ZIndex = 2, Parent = stage })
	Ui.make("UIListLayout", { Padding = UDim.new(0, if compact then 5 else 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	local order = 0
	local function line(text: string, tint: Color3, size: number)
		order += 1
		Ui.text({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextSize = size, TextColor3 = tint, Text = text,
			LayoutOrder = order, FontFace = if tint == C.soft then Theme.Fonts.body else Theme.Fonts.heading, TextXAlignment = Enum.TextXAlignment.Left, Parent = list })
	end
	local function chips(lines: { Odds.Line }, kind: string?, tint: Color3)
		order += 1
		local holder = Ui.clear({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order, Parent = list })
		-- a trait's or size's label hangs trim under it, so its chip is taller
		local tall = if compact then (if kind then 40 else 32) else (if kind then 56 else 46)
		Ui.make("UIGridLayout", { CellSize = UDim2.fromOffset(if compact then 168 else 224, tall),
			CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = holder })
		for i, entry in lines do
			local own = if entry.color then rgb(entry.color) else tint
			local chip = Ui.box({ BackgroundColor3 = C.window, LayoutOrder = i, Parent = holder }, 9)
			Ui.border(chip, 2, own)
			local id = entry.id
			if kind and id then
				Tooltip.attach(chip, function()
					return Tips.variant(if kind == "size_" then "size" else "trait", id)
				end)
			end
			local left = 10
			local art = if compact then 28 else 42
			local card = if kind and entry.id then Icons.card(kind .. entry.id, art, chip) else nil
			if card then
				card.Position = UDim2.new(0, 2, 0.5, -art / 2)
				left = art + 7
			elseif kind and entry.id and Icons.ready(kind .. entry.id) then
				local size = if compact then 24 else 36
				Icons.new(kind .. entry.id, size, chip).Position = UDim2.new(0, 5, 0.5, -size / 2)
				left = size + 9
			end
			local wide = if compact then 62 else 86
			local spec = if kind == "trait_" then Tag.trait(entry.id) elseif kind == "size_" then Tag.size(entry.id) else nil
			if spec then
				spec.value, spec.icon = nil, "" -- the picture is beside it already
				Tag.new(chip, spec, if compact then 10 else 14, if compact then 16 else 22).Position = UDim2.fromOffset(left, if compact then 2 else 4)
			else
				Ui.text({ Position = UDim2.fromOffset(left, 0), Size = UDim2.new(1, -left - wide, if entry.id then 0.58 else 1, 0), TextSize = if compact then 12 else 15,
					TextWrapped = false, TextColor3 = own:Lerp(C.text, 0.25), TextXAlignment = Enum.TextXAlignment.Left, Text = entry.name, Parent = chip })
			end
			if entry.id then
				Ui.text({ Position = UDim2.new(0, left, if spec then 0.65 else 0.55, 0), Size = UDim2.new(1, -left - 6, if spec then 0.3 else 0.4, 0), FontFace = Theme.Fonts.body,
					TextSize = if compact then 11 else 13, TextColor3 = C.soft, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false,
					Text = `1 in {Ui.number(entry.oneIn :: number)}{if entry.value ~= 1 then `  •  x{entry.value} value` else ""}`, Parent = chip })
			end
			Ui.text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 0), Size = UDim2.new(0, wide, if entry.id then 0.58 else 1, 0),
				FontFace = Theme.Fonts.value, TextSize = if compact then 12 else 14, TextColor3 = C.cream, TextWrapped = false,
				TextXAlignment = Enum.TextXAlignment.Right, Text = Odds.text(entry.percent), Parent = chip })
		end
	end
	return line, chips
end

return OddsList
