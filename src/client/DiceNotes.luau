-- What each die did to the toy in the claw, as a column of plates down the right side of the screen: one bursts out of the toy
-- as its die goes in, flies to its place and is stamped on there. They stay until the reveal, so all of them can be read
-- (Nate: every pop-up at the sides, none over the toy). client/Drift says when.
local Anim = require(script.Parent.Anim)
local Icons = require(script.Parent.Icons)
local Particles = require(script.Parent.Particles)
local Shine = require(script.Parent.Shine)
local StatRow = require(script.Parent.StatRow)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local DiceNotes = {}

export type Note = { icon: string, kind: string, value: string, color: Color3, rare: boolean? }
export type Notes = {
	add: (note: Note, from: Vector2) -> (), -- `from` is where the toy is on the page
	visible: (on: boolean) -> (),
	leave: () -> (),
}

local WIDE = { size = Vector2.new(272, 66), gap = 10, edge = 50, kind = 17, value = 36, block = 3, glow = 22 }
local PHONE = { size = Vector2.new(168, 38), gap = 5, edge = 26, kind = 10, value = 20, block = 2, glow = 12 }
local FLY = 0.26 -- seconds from the toy to its place

-- `count` is how many there will be at most: the column stands in the middle of the side from the first one on
function DiceNotes.new(page: Frame, compact: boolean, count: number): Notes
	local L = if compact then PHONE else WIDE
	local root = Ui.clear({ Name = "DiceNotes", Size = UDim2.fromScale(1, 1), ZIndex = 7, Parent = page })
	local plates, gone = {}, false
	local self = {}

	function self.add(note: Note, from: Vector2)
		if gone then
			return
		end
		local i = #plates + 1
		local home = UDim2.new(1, -L.edge - L.size.X / 2, 0.5, (i - (math.max(count, i) + 1) / 2) * (L.size.Y + L.gap))
		local plate, paint = StatRow.frame({ Name = "Note", AnchorPoint = Vector2.new(0.5, 0.5), Position = home, Size = UDim2.fromOffset(L.size.X, L.size.Y), Parent = root },
			note.color, L.block)
		paint(note.color)
		plates[i] = plate
		Theme.glow(plate, note.color, L.glow, if note.rare then 0.2 else 0.45)
		-- its color runs out to the right, so the words stand on the dark
		local high = L.size.Y
		local wash = Ui.box({ Name = "Wash", Position = UDim2.fromOffset(L.block * 2, L.block * 2), Size = UDim2.new(1, -L.block * 4, 1, -L.block * 4), BackgroundColor3 = note.color, Parent = plate }, 0)
		Ui.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.55, 0.85), NumberSequenceKeypoint.new(1, 1) }), Parent = wash })
		local icon = Icons.new(note.icon, math.floor(high * 0.92), plate)
		icon.AnchorPoint, icon.Position, icon.ZIndex = Vector2.new(0.5, 0.5), UDim2.new(0, math.floor(high * 0.52), 0.5, 0), 4
		local left = math.floor(high * 1.06)
		local function text(name: string, y: number, share: number, size: number, color: Color3, font: Font, said: string): TextLabel
			local label = Ui.text({ Name = name, Position = UDim2.new(0, left, y, 0), Size = UDim2.new(1, -left - L.block * 4, share, 0), FontFace = font, TextScaled = true, TextWrapped = false,
				TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = color, Text = said, ZIndex = 4, Parent = plate })
			Ui.make("UITextSizeConstraint", { MaxTextSize = size, Parent = label })
			return label
		end
		Theme.outline(text("Kind", 0.1, 0.28, L.kind, C.soft, Theme.Fonts.button, note.kind), nil, 0.12)
		local value = text("Value", 0.36, 0.56, L.value, C.text, Theme.Fonts.hit, note.value)
		Theme.gradient(value, { note.color:Lerp(C.text, 0.75), note.color:Lerp(C.text, 0.2) }, 90)
		Theme.outline(value, nil, 0.1)

		local function arrive()
			if gone or not plate.Parent then
				return
			end
			Anim.punch(icon, 1.45)
			Anim.punch(plate, 1.12)
			-- a streak of light runs over it once
			local clip = Ui.clear({ Name = "Clip", Size = UDim2.fromScale(1, 1), ClipsDescendants = true, ZIndex = 5, Parent = plate })
			local streak = Ui.box({ Name = "Streak", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(-0.2, 0.5), Size = UDim2.new(0, high * 0.5, 2, 0), Rotation = 20, BackgroundColor3 = C.text, Parent = clip }, 0)
			Ui.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.45), NumberSequenceKeypoint.new(1, 1) }), Parent = streak })
			if Shine.on() then
				Anim.tween(streak, 0.4, { Position = UDim2.fromScale(1.2, 0.5) })
			else
				streak.Visible = false
			end
			Particles.screen(if note.rare then "perfect" else "good", root, home, { color = note.color, scale = if compact then 0.5 else 0.85 })
		end
		if Anim.reduced() then
			arrive()
			return
		end
		local grow = Ui.make("UIScale", { Scale = 0.35, Parent = plate }) :: UIScale
		grow.Name = "Grow"
		plate.Position, plate.Rotation = UDim2.fromOffset(from.X, from.Y), if i % 2 == 0 then 14 else -14
		Anim.tween(grow, FLY, { Scale = 1 }, Enum.EasingStyle.Back)
		Anim.tween(plate, FLY, { Position = home, Rotation = 0 }, Enum.EasingStyle.Quint)
		task.delay(FLY, function()
			grow:Destroy() -- Anim scales it from here
			arrive()
		end)
	end

	function self.visible(on: boolean)
		root.Visible = on
	end

	-- off the side they came to, one right after another
	function self.leave()
		if gone then
			return
		end
		gone = true
		for i, plate in plates do
			task.delay((i - 1) * 0.03, function()
				if plate.Parent then
					Anim.tween(plate, 0.2, { Position = plate.Position + UDim2.fromOffset(L.size.X + L.edge * 2, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				end
			end)
		end
		task.delay(0.24 + #plates * 0.03, function()
			root:Destroy()
		end)
	end
	return self :: any
end

return DiceNotes
