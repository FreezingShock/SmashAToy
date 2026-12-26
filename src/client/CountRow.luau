-- One count in the top-right column, on the same plate as the coins and the bag (CounterPlate.luau): the
-- thing's picture in the medallion, its name, and how many at the right end. Claw tickets (Tickets),
-- capsules and fuses (PlayCounter) are each one. Each is a button: `open` runs when it is pressed.
local Anim = require(script.Parent.Anim)
local CounterPlate = require(script.Parent.CounterPlate)
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

local CountRow = {}

export type Row = {
	root: TextButton,
	count: TextLabel, -- "x3"
	note: TextLabel, -- the small line beside the name: a timer, or nothing
	side: Frame, -- where the note is, for other small things (the capsule's dots)
	picture: GuiObject,
	glint: () -> (),
}

-- `face` is a face of Theme.Faces
function CountRow.new(parent: Instance, name: string, title: string, icon: string, face: { Color3 }, width: number, height: number, open: () -> ()): Row
	local root, body = Anim.tile({ Name = name, Size = UDim2.fromOffset(width, height), Parent = parent }, { hover = 1.07, press = 0.92 })
	body.BackgroundTransparency = 1
	root.Activated:Connect(function()
		Ui.onPress()
		open()
	end)
	local small = height < 36
	local plate = CounterPlate.new(body, width, height, height, face)
	local art = math.floor(height * 0.82)
	local picture = Icons.new(icon, art, plate.medal) :: any
	picture.AnchorPoint, picture.Position, picture.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 4
	local left = plate.left + 3
	local count = Ui.text({ Name = "Count", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, if small then -8 else -12, 0, 0),
		Size = UDim2.new(0, if small then 38 else 56, 1, 0), FontFace = Theme.Fonts.value, TextSize = if small then 17 else 27,
		TextColor3 = face[1], TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Right, Text = "x0", Parent = plate.body })
	Theme.outline(count, nil, 0.14)
	local label = Ui.text({ Name = "CountName", Position = UDim2.fromOffset(left, 0), Size = UDim2.new(0, if small then 58 else 82, 1, 0),
		FontFace = Theme.Fonts.button, TextSize = if small then 13 else 18, TextColor3 = Theme.Colors.text, TextWrapped = false,
		TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Text = title, Parent = plate.body })
	Ui.make("UITextSizeConstraint", { MaxTextSize = if small then 13 else 18, Parent = label })
	local from = left + (if small then 60 else 86)
	local side = Ui.clear({ Name = "Side", Position = UDim2.fromOffset(from, 0),
		Size = UDim2.new(1, -from - (if small then 46 else 68), 1, 0), ZIndex = 3, Parent = plate.body })
	local note = Ui.text({ Name = "Next", Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.value, TextSize = if small then 12 else 18,
		TextColor3 = Theme.Colors.soft, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Center, Text = "", Parent = side })
	return { root = root, count = count, note = note, side = side, picture = picture, glint = function()
		if not Anim.reduced() then
			plate.glint()
		end
	end }
end

return CountRow
