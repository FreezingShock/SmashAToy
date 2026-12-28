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
	face: (color: Color3) -> (), -- the disk in the middle
	toward: (way: Vector2?) -> (), -- lights only the side that `way` points to, y down; none of it for nil
}

-- cells across the ring, how thick it is, and the dark edge around it
local CELLS, THICK = 14, 2.2 -- a small ring's; a big one asks for more, finer cells

-- one frame for each run of cells inside `radius` (in cells), so a disk costs a frame a row
local function disk(parent: Instance, name: string, cell: number, cells: number, radius: number, color: Color3, layer: number)
	local middle = cells / 2
	for row = -1, cells do
		local y = row + 0.5 - middle
		if math.abs(y) < radius then
			local half = math.floor(math.sqrt(radius * radius - y * y) + 0.5)
			Ui.box({ Name = name, Position = UDim2.fromOffset((middle - half) * cell, row * cell),
				Size = UDim2.fromOffset(half * 2 * cell, cell), BackgroundColor3 = color, ZIndex = layer, Parent = parent })
		end
	end
end

function Ring.new(parent: Instance, size: number, color: Color3, cells: number?, thick: number?): Ring
	local count, width = cells or CELLS, thick or THICK
	local cell = math.max(2, math.floor(size / count))
	local side = cell * count
	local root = Ui.clear({ Name = "Ring", Size = UDim2.fromOffset(side, side), Parent = parent })
	local middle = count / 2
	disk(root, "Edge", cell, count, middle + 0.9, C.ink, 1)
	if cells then -- fine cells leave pinholes where the ring meets the disk; this is under them
		disk(root, "Face", cell, count, middle - width + 1, C.well, 1)
	end
	disk(root, "Face", cell, count, middle - width, C.well, 3)

	local blocks: { { frame: Frame, at: number } } = {}
	for row = 0, count - 1 do
		for column = 0, count - 1 do
			local x, y = column + 0.5 - middle, row + 0.5 - middle
			local reach = math.sqrt(x * x + y * y)
			if reach <= middle + 0.1 and reach > middle - width then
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
		local now = 0
		for _, block in blocks do
			if block.at < share then
				now += 1
			end
		end
		if now == lit then
			return -- this runs every frame
		end
		lit = now
		for _, block in blocks do
			local on = block.at < share
			block.frame.Name = if on then "Lit" else "Block"
			block.frame.BackgroundColor3 = if on then color else empty
		end
	end
	set(1)
	local function face(tint: Color3)
		for _, row in root:GetChildren() do
			if row.Name == "Face" then
				(row :: Frame).BackgroundColor3 = tint
			end
		end
	end
	local function toward(way: Vector2?)
		lit = -1
		local at = if way then (math.atan2(way.X, -way.Y) / (math.pi * 2)) % 1 else 0
		for _, block in blocks do
			local off = math.abs(block.at - at)
			block.frame.BackgroundColor3 = if way and math.min(off, 1 - off) < 0.13 then color else empty
		end
	end
	return { root = root, set = set, face = face, toward = toward }
end

return Ring
