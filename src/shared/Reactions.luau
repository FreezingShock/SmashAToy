--!strict
-- How a toy feels about being smashed: its mood, and where its eyes are so they can change.
-- Pure logic (no Roblox types), so it can be tested outside Studio.

local Reactions = {}

Reactions.Scared = 0.55 -- share of the toy left at which it starts to worry
Reactions.Panic = 0.25

export type Eyes = { x: number, mirror: number, y: number, z: number, keys: { number } }

-- drawn over each eye, top row first: k is ink, w is white, . keeps the toy's own skin
Reactions.Art = {
	ouch = { left = { "k.", ".k", "k." }, right = { ".k", "k.", ".k" } },
	scared = { left = { "ww", "wk", "ww" }, right = { "ww", "kw", "ww" } },
	panic = { left = { "ww", "kk", "ww" }, right = { "ww", "kk", "ww" } },
}

function Reactions.mood(left: number): string
	if left <= Reactions.Panic then
		return "panic"
	elseif left <= Reactions.Scared then
		return "scared"
	end
	return "happy"
end

-- the frontmost voxel of a column (toys face -Z)
local function front(grid: any, x: number, y: number): (any, number)
	for z = 0, grid.gz - 1 do
		local key = grid:key(x, y, z)
		if grid.cells[key] then
			return grid.cells[key], key
		end
	end
	return nil, 0
end

local function shade(palette: any, v: any): number
	local c = palette[v.p].color
	return c[1] + c[2] + c[3]
end

-- one eye of the shared toy face: 2 x 3 of ink with a white glint in its top left
local function eye(grid: any, palette: any, x: number, y: number): (number?, { number })
	local keys, depth = {}, nil
	for dy = 0, 2 do
		for dx = 0, 1 do
			local v, key = front(grid, x + dx, y + dy)
			if not v or (depth and math.abs(v.z - depth) > 1) then
				return nil, keys
			end
			depth = v.z
			local total = shade(palette, v)
			local glint = dx == 0 and dy == 2
			if (glint and total < 600) or (not glint and total > 260) then
				return nil, keys
			end
			table.insert(keys, key)
		end
	end
	return depth, keys
end

-- the toy's pair of eyes, if it has the shared face (the highest pair when there are more)
function Reactions.eyes(grid: any, palette: any): Eyes?
	for y = grid.gy - 3, 0, -1 do
		for x = 0, grid.gx // 2 - 2 do
			local mirror = grid.gx - 2 - x
			local z, keys = eye(grid, palette, x, y)
			local otherZ, others = eye(grid, palette, mirror, y)
			if z and otherZ == z then
				for _, key in others do
					table.insert(keys, key)
				end
				return { x = x, mirror = mirror, y = y, z = z, keys = keys }
			end
		end
	end
	return nil
end

return Reactions
