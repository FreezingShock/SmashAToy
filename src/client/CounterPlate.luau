-- The frame the two counters in the top right share: a stepped plate with a rim in the counter's
-- color, a square medallion standing proud of its left end for the picture, and a light that runs
-- across the plate when the number moves. The coins (HudParts.luau) and the bag (BagMeter.luau)
-- are both built on it, so they read as one pair.
local Anim = require(script.Parent.Anim)
local Pixel = require(script.Parent.Pixel)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local CounterPlate = {}

export type Plate = {
	left: number, -- where the plate's own room starts, clear of the medallion
	medal: Frame, -- put the picture in it
	body: Frame, -- put numbers and bars on it, at ZIndex 3 or more
	recolor: (face: { Color3 }) -> (), -- a face of Theme.Faces
	glint: () -> (),
}

local function deep(face: { Color3 }): ColorSequence
	return ColorSequence.new(face[3]:Lerp(C.ink, 0.45), C.well)
end

-- `width` by `height` in `parent`; `medal` is how big the medallion is
function CounterPlate.new(parent: Instance, width: number, height: number, medal: number, face: { Color3 }): Plate
	local block = if height < 50 then 2 else 3
	local inset = if height < 50 then 2 else 3
	local from = math.floor(medal * 0.45)

	-- the plate: ink, the colored rim, ink again, then the deep fill
	local plate = Ui.clear({ Name = "Plate", Position = UDim2.fromOffset(from, inset), Size = UDim2.fromOffset(width - from, height - inset * 2),
		Parent = parent })
	Pixel.box({ Size = UDim2.fromScale(1, 1), Parent = plate }, C.ink, block)
	local _, setRim = Pixel.box({ Position = UDim2.fromOffset(block, block), Size = UDim2.new(1, -block * 2, 1, -block * 2),
		Parent = plate }, face[1], block)
	Ui.box({ Name = "Lit", Position = UDim2.fromOffset(block * 3, block), Size = UDim2.new(1, -block * 6, 0, block - 1),
		BackgroundColor3 = C.text, BackgroundTransparency = 0.35, ZIndex = 2, Parent = plate }, 0)
	local edge = block * 3 - 1
	local fill = Ui.box({ Name = "Face", Position = UDim2.fromOffset(edge, edge), Size = UDim2.new(1, -edge * 2, 1, -edge * 2),
		BackgroundColor3 = C.text, ZIndex = 2, Parent = plate }, 2)
	local fillColor = Theme.gradient(fill, { C.well, C.well })
	fillColor.Color = deep(face)
	local glow = Theme.glow(fill, face[1], 16, 0.5)

	local shine = Ui.box({ Name = "Sweep", Position = fill.Position, Size = fill.Size, BackgroundColor3 = C.text, ZIndex = 4,
		Visible = false, Parent = plate }, 2)
	local sweep = Instance.new("UIGradient")
	sweep.Rotation = 20
	sweep.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 1),
		NumberSequenceKeypoint.new(0.5, 0.6), NumberSequenceKeypoint.new(0.6, 1), NumberSequenceKeypoint.new(1, 1) })
	sweep.Parent = shine

	local body = Ui.clear({ Name = "On", Size = UDim2.fromOffset(width, height), ZIndex = 3, Parent = parent })

	-- the medallion, over everything on the left
	local root = Ui.clear({ Name = "Medal", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(medal, medal), ZIndex = 5, Parent = parent })
	local steps = { 2, 1 }
	local out = block + 1
	Pixel.box({ Size = UDim2.fromScale(1, 1), Parent = root }, C.ink, out, steps)
	local _, setRing = Pixel.box({ Position = UDim2.fromOffset(block, block), Size = UDim2.new(1, -block * 2, 1, -block * 2),
		Parent = root }, face[1], out, steps)
	local _, setIn = Pixel.box({ Position = UDim2.fromOffset(block * 3, block * 3), Size = UDim2.new(1, -block * 6, 1, -block * 6),
		Parent = root }, face[3]:Lerp(C.ink, 0.4), block, steps)

	local turn = 0
	return {
		left = medal + 2,
		medal = root,
		body = body,
		recolor = function(new)
			setRim(new[1])
			setRing(new[1])
			setIn(new[3]:Lerp(C.ink, 0.4))
			fillColor.Color = deep(new)
			if glow then
				glow.Color = new[1]
			end
		end,
		glint = function()
			if Anim.reduced() then
				return
			end
			turn += 1
			local latest = turn
			shine.Visible = true
			sweep.Offset = Vector2.new(-0.8, 0)
			Anim.drift(sweep, 0.5, { Offset = Vector2.new(0.8, 0) })
			task.delay(0.52, function()
				if turn == latest then
					shine.Visible = false
				end
			end)
		end,
	}
end

return CounterPlate
