--!strict
-- A pointing hand that taps where a new player should press, with a ring under its fingertip.
-- Drawn from blocks, so it needs no picture. It only shows the way: presses go through it.
local TweenService = game:GetService("TweenService")

local Anim = require(script.Parent.Anim)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local TapHand = {}

-- # outline, o glove, - its shade, = cuff. The fingertip is the top of the first finger.
local SHAPE = {
	"....##........",
	"...#oo#.......",
	"...#oo#.......",
	"...#oo#.......",
	"...#oo###.....",
	"...#oo#oo###..",
	"...#oo#oo#oo#.",
	"##.#oo#oo#oo#.",
	"#o##ooooooooo#",
	"#oo#ooooooooo#",
	".#ooooooooooo#",
	"..#oooooooooo#",
	"..#-oooooooo-#",
	"...#-oooooo-#.",
	"...##########.",
	"...#========#.",
	"...##########.",
}
local TIP = Vector2.new(5, 0) -- in blocks
local FILL: { [string]: Color3 } = { ["#"] = C.ink, o = C.text, ["-"] = C.cream, ["="] = C.pink }

local BOB = 0.34 -- seconds down, and the same back up
local REACH = 3 -- blocks the hand draws back between taps

-- A hand whose fingertip sits where the returned frame is placed (its Position), `block` pixels to a block.
function TapHand.new(parent: Instance, block: number): Frame
	local root = Ui.clear({ Name = "TapHand", Size = UDim2.fromOffset(0, 0), ZIndex = 20, Parent = parent })

	local ring = Ui.clear({ Name = "Ring", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(block * 5, block * 5), ZIndex = 1,
		Parent = root })
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness = C.gold, block
	stroke.Parent = ring

	local hand = Ui.clear({ Name = "Hand", Position = UDim2.fromOffset(-TIP.X * block, -TIP.Y * block),
		Size = UDim2.fromOffset(#SHAPE[1] * block, #SHAPE * block), ZIndex = 2, Parent = root })
	for row, line in SHAPE do
		local from = 1
		while from <= #line do
			local mark = string.sub(line, from, from)
			local to = from
			while to < #line and string.sub(line, to + 1, to + 1) == mark do
				to += 1
			end
			local color = FILL[mark]
			if color then
				Ui.box({ Position = UDim2.fromOffset((from - 1) * block, (row - 1) * block),
					Size = UDim2.fromOffset((to - from + 1) * block, block), BackgroundColor3 = color, ZIndex = 2, Parent = hand })
			end
			from = to + 1
		end
	end

	if not Anim.reduced() then
		local press = TweenInfo.new(BOB, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		local tweens = {
			TweenService:Create(hand, press, { Position = UDim2.fromOffset((-TIP.X + REACH) * block, (-TIP.Y + REACH) * block) }),
			TweenService:Create(ring, press, { Size = UDim2.fromOffset(block * 9, block * 9) }),
			TweenService:Create(stroke, press, { Transparency = 0.85 }),
		}
		for _, tween in tweens do
			tween:Play()
		end
		-- an endless tween would otherwise keep a destroyed screen alive
		root.Destroying:Connect(function()
			for _, tween in tweens do
				tween:Cancel()
			end
		end)
	end
	return root
end

return TapHand
