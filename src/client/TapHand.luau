--!strict
-- A pointing hand that taps where a new player should press, with a ring under its fingertip.
-- Drawn from blocks, so it needs no picture. It only shows the way: presses go through it.
--
-- A pointer never draws over a prompt, a pop-up, a card or a window (Nate). `TapHand.point` keeps to that for
-- both kinds of target: on a button the hand is the button's own child, so whatever covers the button covers it;
-- at a place in the world it is a billboard far off along the sight line, behind every other billboard and
-- every screen.
local TweenService = game:GetService("TweenService")

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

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

local drawn: { [Frame]: boolean } = {}
local hidden = false

-- Out of sight for a recording (Film), the ones that come later too.
function TapHand.setHidden(on: boolean)
	hidden = on
	for root in drawn do
		root.Visible = not on
	end
end

-- A hand whose fingertip sits where the returned frame is placed (its Position), `block` pixels to a block.
function TapHand.new(parent: Instance, block: number): Frame
	local root = Ui.clear({ Name = "TapHand", Size = UDim2.fromOffset(0, 0), ZIndex = 20, Visible = not hidden, Parent = parent })
	drawn[root] = true
	root.Destroying:Connect(function()
		drawn[root] = nil
	end)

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

local FAR = 600 -- studs out: billboards on top of the world are drawn farthest first
-- where on a button the fingertip goes: low and to the right, so the hand is clear of the words in its middle
local ON = Vector2.new(0.86, 0.66)

export type Pointer = { point: (target: GuiObject | Vector3) -> (), stop: () -> () }

-- One hand of `block` pixels to a block, moved from target to target. A button carries the screen's scale
-- already; in the world the hand is given it (`scale`).
function TapHand.pointer(block: number, scale: number): Pointer
	local far = math.max(1, math.round(block * scale)) -- the block in the world
	local hand: Frame? = nil
	local billboard: BillboardGui? = nil
	local anchor: Part? = nil

	local function stop()
		if hand then
			hand:Destroy()
		end
		if billboard then
			billboard:Destroy()
		end
		if anchor then
			anchor:Destroy()
		end
		hand, billboard, anchor = nil, nil, nil
	end

	local function point(target: GuiObject | Vector3)
		local world = typeof(target) == "Vector3"
		-- a target of the other kind, or a hand that went with the button it was on: start again
		if hand and (not hand.Parent or world ~= (billboard ~= nil)) then
			stop()
		end
		if not world then
			local button = target :: GuiObject
			local shown = hand or TapHand.new(button, block)
			hand = shown
			shown.Parent, shown.Position = button, UDim2.fromScale(ON.X, ON.Y)
			return
		end
		if not billboard then
			local part = Instance.new("Part")
			part.Name, part.Size = "HandAt", Vector3.one * 0.1
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Transparency = true, false, false, false, 1
			part.Parent = Workspace.CurrentCamera
			local gui = Instance.new("BillboardGui")
			gui.Name, gui.Adornee, gui.AlwaysOnTop, gui.LightInfluence, gui.ResetOnSpawn = "HandBillboard", part, true, 0, false
			gui.Size = UDim2.fromOffset(far * 36, far * 44) -- the fingertip in its middle, the hand below and right
			gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
			gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
			local shown = TapHand.new(gui, far)
			shown.Position = UDim2.fromScale(0.5, 0.5)
			hand, billboard, anchor = shown, gui, part
		end
		local eye = Workspace.CurrentCamera.CFrame.Position
		local way = (target :: Vector3) - eye
		if way.Magnitude > 0.1 then
			(anchor :: Part).CFrame = CFrame.new(eye + way.Unit * FAR)
		end
	end

	return { point = point, stop = stop }
end

return TapHand
