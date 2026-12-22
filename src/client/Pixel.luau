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

return Pixel
