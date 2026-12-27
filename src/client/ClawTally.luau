-- The one number of a claw win: what the toy in the claw pays, on a card at the left of the screen. It climbs with every die
-- that hits the toy, with coins and the gain in the die's color. When the dice are done the same card takes its place as the
-- first card of the reveal (client/RevealCards), so the number is never gone. What the toy has become by then stands over the
-- toy as labels, where the reveal's own will be.

local Anim = require(script.Parent.Anim)
local Particles = require(script.Parent.Particles)
local RevealCards = require(script.Parent.RevealCards)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local ClawTally = {}

local BIG = 1.28 -- times the reveal card's size while the dice are at it
local SEAT = 0.3 -- seconds to its place among the reveal's cards
local STEPS = 10

export type Tally = {
	set: (worth: number, color: Color3?) -> (), -- the number climbs there with a punch
	wear: (look: { trait: string?, size: string? }) -> (), -- the labels of what it has by now
	visible: (on: boolean) -> (),
	seat: () -> (), -- the dice are done: it goes to its place in the reveal
	destroy: () -> (),
}

-- `goal` is what the number ends on: its letters are sized for that one from the start
function ClawTally.new(page: Frame, compact: boolean, worth: number, goal: number): Tally
	local root = Ui.clear({ Name = "Tally", Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = page })
	local at = RevealCards.places(compact)
	-- the seat grows and moves, the card in it is what Anim punches: a frame can have one UIScale only
	local seat = Ui.clear({ Name = "Seat", AnchorPoint = Vector2.new(0, 0.5), Position = at.middle, Size = UDim2.fromOffset(at.wide, at.wide), Parent = root })
	local size = Ui.make("UIScale", { Scale = BIG, Parent = seat }) :: UIScale
	local frame, badge, label = RevealCards.worth(seat, compact, math.max(goal, worth))
	frame.AnchorPoint, frame.Position, frame.Visible = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), true
	label.Text = Ui.coinText(worth)
	Theme.glow(frame, C.gold, if compact then 14 else 28, 0.45)
	Anim.slide(frame, Vector2.new(-340, 0))
	local tags = Ui.clear({ Name = "Tags", AnchorPoint = Vector2.new(0.5, 0), Position = at.labels, Size = UDim2.new(1, 0, 0, at.high), Parent = root })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, if compact then 6 else 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = tags })
	local now, token = worth, 0
	local self = {}

	-- what a die added, thrown up off the card
	local last: TextLabel? = nil
	local function gain(by: number, color: Color3)
		if last then
			last:Destroy() -- the next die is quicker than the words
		end
		local up = if compact then 54 else 90
		local text = Ui.text({ Name = "Gain", AnchorPoint = Vector2.new(0.5, 0.5), Position = at.middle + UDim2.fromOffset(at.wide * BIG * 0.56, -up),
			Size = UDim2.fromOffset(300, if compact then 26 else 46), FontFace = Theme.Fonts.hit, TextSize = if compact then 22 else 38, TextWrapped = false,
			TextColor3 = C.text, Text = "+" .. Ui.coinText(by), ZIndex = 9, Parent = root })
		last = text
		Theme.gradient(text, { color:Lerp(C.text, 0.8), color:Lerp(C.text, 0.25) }, 90)
		Theme.outline(text, nil, 0.12)
		Anim.stamp(text, 1.8, -7)
		task.delay(0.42, function()
			if text.Parent then
				Anim.tween(text, 0.25, { Position = text.Position - UDim2.fromOffset(0, up * 0.5), TextTransparency = 1 })
				local line = text:FindFirstChildWhichIsA("UIStroke")
				if line then
					Anim.tween(line, 0.25, { Transparency = 1 })
				end
				task.delay(0.26, function()
					text:Destroy()
				end)
			end
		end)
	end

	function self.set(to: number, color: Color3?)
		token += 1
		local mine, from = token, now
		now = to
		if to == from then
			return
		end
		local tint = color or C.gold
		label.TextColor3 = tint:Lerp(C.text, 0.4)
		Anim.punch(label, 1.3)
		Anim.punch(badge, 1.35)
		Anim.punch(frame, 1.08)
		if to > from then
			gain(to - from, tint)
			Particles.screen("coins", frame, UDim2.fromScale(0.62, 0.62), { amount = 0.8, scale = if compact then 0.6 else 1 })
			Particles.screen("good", frame, UDim2.fromScale(0.1, 0.5), { color = tint, scale = if compact then 0.45 else 0.8 })
		end
		task.spawn(function()
			for i = 1, STEPS do
				if token ~= mine or not label.Parent then
					return
				end
				label.Text = Ui.coinText(math.floor(from + (to - from) * (1 - (1 - i / STEPS) ^ 2) + 0.5))
				task.wait(0.025)
			end
			label.TextColor3 = C.cream
		end)
	end
	function self.wear(look: { trait: string?, size: string? })
		for _, one in tags:GetChildren() do
			if one:IsA("GuiObject") then
				one:Destroy()
			end
		end
		for i, spec in { Tag.trait(look.trait) or false, Tag.size(look.size) or false } :: { any } do
			if spec then
				Tag.new(tags, spec, at.label, at.high).LayoutOrder = i
			end
		end
		Anim.show(tags, { from = 1.5, rise = 0, seconds = 0.22 })
	end
	function self.visible(on: boolean)
		root.Visible = on
	end
	function self.seat()
		token += 1
		root.Visible = true
		label.Text, label.TextColor3 = Ui.coinText(now), C.cream
		if last then
			last:Destroy()
		end
		Anim.close(tags)
		Anim.rest(frame)
		Anim.tween(seat, SEAT, { Position = at.first }, Enum.EasingStyle.Quart)
		Anim.tween(size, SEAT, { Scale = 1 })
	end
	function self.destroy()
		token += 1
		root:Destroy()
	end
	return self :: any
end

return ClawTally
