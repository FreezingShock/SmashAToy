-- The play screen's own pieces: the coin counter and the tray of menu buttons (the guide card is Quest.luau).
-- Hud.luau places them with the numbers in shared/HudLayout. Each falls back to plain shapes while
-- its picture has no id (Art.ready).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HudLayout = require(Shared:WaitForChild("HudLayout"))

local Art = require(script.Parent.Art)
local Anim = require(script.Parent.Anim)
local CounterPlate = require(script.Parent.CounterPlate)
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local HudParts = {}

-- The coin counter: a gold plate with the coins in a medallion at its left end and the number
-- filling the rest. It is a button: `open` runs when it is pressed. Returns the counter, the number (set it with Ui.setCoins) and the plate.
function HudParts.wallet(parent: Instance, layout: HudLayout.Layout, open: () -> ()): (TextButton, TextLabel, CounterPlate.Plate)
	local corner = layout.corner
	local width, height = corner.width, corner.height
	local wallet, body = Anim.tile({ Name = "Coins", Size = UDim2.fromOffset(width, height), Parent = parent }, { hover = 1.04, press = 0.95 })
	body.BackgroundTransparency = 1
	wallet.Activated:Connect(function()
		Ui.onPress()
		open()
	end)
	local plate = CounterPlate.new(body, width, height, height, Theme.Faces.yellow)

	-- the coins and the number share a frame, so Ui.setCoins finds the picture to wobble
	local row = Ui.clear({ Name = "Row", Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = body })
	local art = math.floor(height * 0.92)
	local pile = Icons.new("coins", art, row)
	pile.AnchorPoint = Vector2.new(0.5, 0.5)
	pile.Position = UDim2.fromOffset(math.floor(height / 2), math.floor(height / 2) - 1)
	pile.ZIndex = 6
	local size = math.floor(height * 0.6)
	local right = if height < 50 then 9 else 14
	local value = Ui.text({ Name = "Amount", Position = UDim2.fromOffset(plate.left, 1), Size = UDim2.new(1, -plate.left - right, 1, -2),
		FontFace = Theme.Fonts.value, TextSize = size, TextScaled = true, Text = "0", ZIndex = 6,
		TextXAlignment = Enum.TextXAlignment.Right, Parent = row })
	Ui.make("UITextSizeConstraint", { MaxTextSize = Ui.valueSize(size), Parent = value })
	Theme.gradient(value, { Theme.hex("FFFFFF"), Theme.hex("FFF3A6"), Theme.hex("FFC21F") })
	Theme.outline(value, nil, 0.12)
	return wallet, value, plate
end

-- The tray behind the menu buttons, with a rim that runs from pink to cyan.
function HudParts.tray(parent: Instance, props: { [string]: any }): Frame
	local tray = Ui.clear(props)
	tray.Parent = parent
	local back: GuiObject
	if Art.ready("dock") then
		back = Art.new("dock", { Name = "Back", Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = tray })
	else
		back = Ui.box({ Name = "Back", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, ZIndex = 0,
			Parent = tray }, 9)
		back.BackgroundTransparency = 0.25
	end
	local colors = if Art.ready("dock") then { Theme.Faces.pink[2], Theme.Faces.violet[1], Theme.Faces.cyan[1] }
		else { Theme.hex("3D2A6E"), Theme.hex("241B4A"), C.window }
	Theme.gradient(back, colors)
	return tray
end

return HudParts
