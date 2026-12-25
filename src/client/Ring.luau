--!strict
-- A limit drawn as a ring of square blocks: the lit part is what is left of the whole, and it empties
-- clockwise from the top. Cut in steps like the rest of the UI, and made of frames, so it needs no
-- picture. Use it for anything that runs out: a boost, a cooldown, a daily cap.
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

local C = Theme.Colors

local Ring = {}

export type Ring = {
	root: Frame, -- `size` square, with the middle free for an icon or a number
	set: (share: number, tint: Color3?) -> (), -- 0 to 1, and another color for the lit part from now on
}

-- cells across the ring, how thick it is, and the dark edge around it
local CELLS, THICK = 14, 2.2

-- one frame for each run of cells inside `radius` (in cells), so a disk costs a frame a row
local function disk(parent: Instance, name: string, cell: number, radius: number, color: Color3, layer: number)
	local middle = CELLS / 2
	for row = -1, CELLS do
		local y = row + 0.5 - middle
		if math.abs(y) < radius then
			local half = math.floor(math.sqrt(radius * radius - y * y) + 0.5)
			Ui.box({ Name = name, Position = UDim2.fromOffset((middle - half) * cell, row * cell),
				Size = UDim2.fromOffset(half * 2 * cell, cell), BackgroundColor3 = color, ZIndex = layer, Parent = parent })
		end
	end
end

function Ring.new(parent: Instance, size: number, color: Color3): Ring
	local cell = math.max(2, math.floor(size / CELLS))
	local side = cell * CELLS
	local root = Ui.clear({ Name = "Ring", Size = UDim2.fromOffset(side, side), Parent = parent })
	local middle = CELLS / 2
	disk(root, "Edge", cell, middle + 0.9, C.ink, 1)
	disk(root, "Face", cell, middle - THICK, C.well, 3)

	local blocks: { { frame: Frame, at: number } } = {}
	for row = 0, CELLS - 1 do
		for column = 0, CELLS - 1 do
			local x, y = column + 0.5 - middle, row + 0.5 - middle
			local reach = math.sqrt(x * x + y * y)
			if reach <= middle + 0.1 and reach > middle - THICK then
				table.insert(blocks, {
					-- how far round from the top, clockwise, 0 to 1
					at = (math.atan2(x, -y) / (math.pi * 2)) % 1,
					frame = Ui.box({ Name = "Block", Position = UDim2.fromOffset(column * cell, row * cell),
						Size = UDim2.fromOffset(cell, cell), ZIndex = 2, Parent = root }),
				})
			end
		end
	end

	local empty = color:Lerp(C.ink, 0.78)
	local lit = -1
	local function set(share: number, tint: Color3?)
		share = math.clamp(share, 0, 1)
		if tint and tint ~= color then
			color, empty, lit = tint, tint:Lerp(C.ink, 0.78), -1
		end
		local count = 0
		for _, block in blocks do
			if block.at < share then
				count += 1
			end
		end
		if count == lit then
			return -- this runs every frame
		end
		lit = count
		for _, block in blocks do
			local on = block.at < share
			block.frame.Name = if on then "Lit" else "Block"
			block.frame.BackgroundColor3 = if on then color else empty
		end
	end
	set(1)
	return { root = root, set = set }
end

return Ring
