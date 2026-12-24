-- Stepped (pixel) shapes drawn from plain frames, for pieces too small for the drawn pictures.
local Ui = require(script.Parent.Ui)

local Pixel = {}

Pixel.Corner = { 2, 1 } -- blocks missing from each row of a corner, outside in
Pixel.Round = { 4, 2, 1, 1 }

-- A box whose corners go in steps of `block` pixels. Returns it and a setter for its color.
function Pixel.box(props: { [string]: any }, color: Color3, block: number, steps: { number }?): (Frame, (Color3) -> ())
	local box = Ui.clear(props)
	local parts = {}
	local shape = steps or Pixel.Corner
	for row = 1, #shape + 1 do
		local inset, down = (shape[row] or 0) * block, (row - 1) * block
		table.insert(
			parts,
			Ui.box({
				Position = UDim2.fromOffset(inset, down),
				Size = UDim2.new(1, -2 * inset, 1, -2 * down),
				BackgroundColor3 = color,
				ZIndex = box.ZIndex,
				Parent = box,
			})
		)
	end
	return box, function(value: Color3)
		for _, part in parts do
			part.BackgroundColor3 = value
		end
	end
end

-- The dark bar along the bottom of a stepped plate, `height` tall: square on top, and stepped at its bottom
-- corners like the plate, so it never covers the border's steps there. Returns it and a setter for its color.
function Pixel.foot(props: { [string]: any }, height: number, block: number, steps: { number }?): (Frame, (Color3) -> ())
	local box = Ui.clear(props)
	local parts = {}
	local shape = steps or Pixel.Corner
	-- row by row up from the bottom; the last part is everything above the corners
	for row = 1, #shape + 1 do
		local inset, up = (shape[row] or 0) * block, (row - 1) * block
		local tall = if shape[row] then math.min(block, height - up) else height - up
		if tall > 0 then
			table.insert(
				parts,
				Ui.box({
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.new(0, inset, 1, -up),
					Size = UDim2.new(1, -2 * inset, 0, tall),
					ZIndex = box.ZIndex,
					Parent = box,
				})
			)
		end
	end
	return box, function(value: Color3)
		for _, part in parts do
			part.BackgroundColor3 = value
		end
	end
end

return Pixel
