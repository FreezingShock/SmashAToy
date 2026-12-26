-- Makes a list look like it scrolls: a wide square bar in a dark groove beside it, and an arrow button above and
-- below it, never over it, lit while there is more that way. An arrow pressed goes most of a screen on.
local Anim = require(script.Parent.Anim)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local ScrollCue = {}

local BLOCK = "rbxasset://textures/ui/Scroll/scroll-middle.png" -- the middle of Roblox's own bar: square ends
ScrollCue.Bar = { desktop = 10, phone = 7 }

-- `list` is `Panels.scroller`'s, already in its place and with its CanvasSize; `tall` is everything in it
function ScrollCue.new(list: ScrollingFrame, compact: boolean, color: Color3, tall: number)
	local parent = list.Parent :: Instance
	local bar = if compact then ScrollCue.Bar.phone else ScrollCue.Bar.desktop
	local x, y = list.Position.X.Offset, list.Position.Y.Offset
	local thick, apart = if compact then 18 else 22, if compact then 2 else 4
	local wide, high = list.Size.X.Offset, list.Size.Y.Offset - (thick + apart) * 2
	local top = y
	y += thick + apart
	list.Position, list.Size = UDim2.new(list.Position.X, UDim.new(0, y)), UDim2.fromOffset(wide, high)
	list.ScrollBarThickness = bar
	list.ScrollBarImageColor3 = color:Lerp(C.text, 0.25)
	list.TopImage, list.MidImage, list.BottomImage = BLOCK, BLOCK, BLOCK
	local groove = Ui.box({ Name = "Groove", Position = UDim2.fromOffset(x + wide - bar - 2, y), Size = UDim2.fromOffset(bar + 4, high), BackgroundColor3 = C.well, Parent = parent })
	Ui.border(groove, 2, C.edge)
	list.ZIndex = 2

	local function pixels(): number
		local real = list.AbsoluteSize.X
		return if real > 0 then real / wide else 1
	end
	local most = math.max(0, tall - high)
	local function finish(down: boolean): (boolean) -> ()
		local button, body = Anim.tile({ Name = if down then "ScrollDown" else "ScrollUp", Position = UDim2.fromOffset(x + 8, if down then y + high + apart else top),
			Size = UDim2.fromOffset(wide - 10, thick), ZIndex = 6, Parent = parent }, { hover = 1.03, press = 0.94 })
		local rim = Ui.border(body, 2, C.edge)
		-- three steps to a point
		local sign = Ui.clear({ Name = "Arrow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(18, 9), ZIndex = 7, Parent = body })
		local steps = {}
		for row = 0, 2 do
			steps[row + 1] = Ui.box({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, (if down then row else 2 - row) * 3), Size = UDim2.fromOffset(18 - row * 6, 3), BackgroundColor3 = C.text, ZIndex = 7, Parent = sign })
		end
		button.Activated:Connect(function()
			Ui.onPress()
			local at = list.CanvasPosition.Y / pixels()
			local goal = math.clamp(at + (if down then 1 else -1) * high * 0.7, 0, most)
			Anim.tween(list, 0.3, { CanvasPosition = Vector2.new(0, goal * pixels()) }, Enum.EasingStyle.Quint)
		end)
		local on: boolean? = nil
		return function(more: boolean)
			if on ~= more then
				on = more
				body.BackgroundColor3 = if more then color:Lerp(C.ink, 0.35) else C.well
				rim.Color = if more then color:Lerp(C.text, 0.25) else C.edge
				for _, step in steps do
					step.BackgroundColor3 = if more then C.text else C.edge
				end
				if more then
					Anim.breathe(sign, 1.3)
				else
					Anim.stop(sign)
				end
			end
		end
	end
	local up, down = finish(false), finish(true)
	local function update()
		local at = list.CanvasPosition.Y / pixels()
		up(at > 6)
		down(at < most - 6)
	end
	list:GetPropertyChangedSignal("CanvasPosition"):Connect(update)
	update()
end

return ScrollCue
