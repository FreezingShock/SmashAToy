-- The play screen's own pieces: the coin counter, the tray of menu buttons and the next-step card.
-- Hud.luau places them with the numbers in shared/HudLayout. Each falls back to plain shapes while
-- its picture has no id (Art.ready).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HudLayout = require(Shared:WaitForChild("HudLayout"))

local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local Icons = require(script.Parent.Icons)
local Preload = require(script.Parent.Preload)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local HudParts = {}

-- The coin counter: a gold frame around a gradient, block coins poking out of its left side.
-- Returns the counter and the number; set it with Ui.setCoins.
function HudParts.wallet(parent: Instance, layout: HudLayout.Layout): (Frame, TextLabel)
	local corner = layout.corner
	local width, height = corner.width, corner.height
	local wallet = Ui.clear({ Name = "Coins", Size = UDim2.fromOffset(width, height), Parent = parent })
	local back = Ui.box({ Name = "Back", Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -12),
		BackgroundColor3 = C.text, Parent = wallet }, 4)
	Theme.gradient(back, { Theme.hex("6A2F8F"), Theme.hex("2A1B52"), C.well })
	Theme.glow(back, C.gold, 16, 0.55)

	local row = Ui.clear({ Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = wallet })
	-- made first, so Ui.setCoins finds it to wobble
	local art = math.floor(height * 1.12)
	local pile = if Art.ready("coinpile") then Art.new("coinpile", { Size = UDim2.fromOffset(art, art), Parent = row })
		else Icons.new("coin", art, row)
	if Art.ready("coinpile") then
		Preload.cover(pile :: ImageLabel, function(label)
			return Icons.new("coin", art, label)
		end)
	end
	pile.Position = UDim2.fromOffset(-math.floor(art * 0.08), math.floor((height - art) / 2) - 1)
	local left = math.floor(art * 0.94)
	local size = math.floor(height * 0.56)
	local value = Ui.text({ Name = "Amount", Position = UDim2.fromOffset(left, 2), Size = UDim2.new(1, -left - 16, 1, -2),
		FontFace = Theme.Fonts.button, TextSize = size, TextScaled = true, Text = "0",
		TextXAlignment = Enum.TextXAlignment.Right, Parent = row })
	Ui.make("UITextSizeConstraint", { MaxTextSize = size, Parent = value })
	Theme.gradient(value, { Theme.hex("FFFFFF"), Theme.hex("FFF3A6"), Theme.hex("FFC21F") })
	Theme.outline(value, nil, 0.12)

	if Art.ready("wallet") then
		Art.new("wallet", { Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = wallet }, if height < 50 then 0.75 else 1)
	else
		Ui.rim(back, C.gold)
	end
	return wallet, value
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

-- The card that says what to do next. Returns the card and a function that fills it: the words,
-- and the picture of the place they point to.
function HudParts.nextStep(parent: Instance, layout: HudLayout.Layout): (Frame, (string, string?) -> ())
	local height = layout.hint.height
	local card, row = Ui.pill({ Name = "Next", AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -layout.hint.bottom), Visible = false, Parent = parent }, height, C.gold, C.window)
	local plate = card:FindFirstChild("Plate") :: Frame
	Theme.gradient(plate, { Theme.hex("FFFFFF"), Theme.hex("A99BE8") })
	local rim = plate:FindFirstChild("Art_card")
	if rim then
		Theme.gradient(rim :: GuiObject, { Theme.hex("FFFFFF"), Theme.hex("FFB53D") })
	end
	local arrowSize = height - (if layout.compact then 10 else 16)
	-- the slot is what the row lays out, so the arrow inside can pulse
	local slot = Ui.clear({ Name = "Pointer", Size = UDim2.fromOffset(arrowSize, arrowSize), LayoutOrder = 1, Parent = row })
	if Art.ready("chevron") then
		local arrow = Art.new("chevron", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1), ImageColor3 = C.gold, Parent = slot })
		Anim.breathe(arrow, 1.25, 0.8)
	else
		slot.Visible = false
	end
	local picture = Ui.clear({ Name = "Picture", Size = UDim2.fromOffset(height - 8, height - 8), LayoutOrder = 2, Parent = row })
	local words = Ui.text({ Name = "Words", Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X,
		TextWrapped = false, TextSize = if layout.compact then 14 else 20, Text = "", LayoutOrder = 3, Parent = row })
	Theme.outline(words, nil, 0.14)
	return card, function(text: string, icon: string?)
		words.Text = text
		picture:ClearAllChildren()
		if icon then
			Icons.new(icon, picture.Size.X.Offset, picture)
		end
	end
end

return HudParts
