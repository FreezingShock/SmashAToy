-- The labels of a player (Shared/PlayerTag, drawn by Tag like the ones over their head) in front of words in the same
-- line: the chat and the news. A TextLabel cannot hold them, so they lie over its first line, which starts with as
-- many hard spaces as they are wide.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerTag = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PlayerTag"))

local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

local InlineTags = {}

local HARD_SPACE = "\u{A0}" -- a space that never ends a line
local GAP = 5
local MOST = 90 -- spaces, should Roblox ever measure nonsense

InlineTags.Crown = 7 -- how far OWNER's crown stands out over its label

-- how tall the labels are beside words of this size
function InlineTags.tall(size: number): number
	return size + 7
end

-- how wide a hard space is, in the same on-screen pixels as the labels
local function ruler(parent: Instance, size: number, font: Font): () -> number
	local function probe(text: string): TextLabel
		return Ui.text({ Name = "Ruler", TextTransparency = 1, TextWrapped = false, AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 1), FontFace = font, TextSize = size, Text = text, Parent = parent })
	end
	local long, short = probe("|" .. string.rep(HARD_SPACE, 20) .. "|"), probe("||")
	return function()
		local a, b = long.AbsoluteSize, short.AbsoluteSize
		return if a and b then (a.X - b.X) / 20 else 0
	end
end

-- Puts `specs` at `position` in `parent`, for words of `size` and `font`. `high` is the text size of the spaces: bigger ones
-- push a second line down, clear of what hangs from the labels. `paint` gets what the words have to start with, now
-- and whenever the labels turn out wider.
function InlineTags.new(parent: Instance, specs: { PlayerTag.Spec }, position: UDim2, size: number, font: Font, layer: number, high: number, paint: (lead: string) -> ())
	if #specs == 0 then
		paint("")
		return
	end
	local tall = InlineTags.tall(size)
	local letters = math.floor(size * 0.74)
	local tags = Ui.clear({ Name = "Tags", Position = position, Size = UDim2.fromOffset(0, tall), AutomaticSize = Enum.AutomaticSize.X, ZIndex = layer, Parent = parent })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4), Parent = tags })
	local guess = GAP
	for i, spec in specs do
		Tag.new(tags, spec :: any, letters, tall).LayoutOrder = i
		guess += tall + 17 + (if spec.text == "" then 0 else 3 + #spec.text * letters * 0.52)
	end
	local space = ruler(parent, high, font)
	local indent = -1
	local function measure()
		local wide, one = tags.AbsoluteSize, space()
		local known = wide and wide.X > 0 and one > 0
		-- the gap in the same on-screen pixels
		local gap = if known and wide.Y > 0 then GAP * wide.Y / tall else GAP
		local many = math.min(MOST, if known then math.ceil((wide.X + gap) / one)
			else math.ceil(guess / (high * (if font == Theme.Fonts.chat then 0.3 else 0.24)))) -- until Roblox has measured them
		if many ~= indent then
			indent = many
			paint(if high == size then string.rep(HARD_SPACE, many) else `<font size="{high}">{string.rep(HARD_SPACE, many)}</font>`)
		end
	end
	tags:GetPropertyChangedSignal("AbsoluteSize"):Connect(measure)
	measure()
	task.defer(function()
		if tags.Parent then
			measure()
		end
	end)
end

return InlineTags
