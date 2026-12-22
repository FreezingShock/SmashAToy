-- Every shipped toy: one connected body, and every tool cuts it.
local Arcade = require("./arcade")
local Mock = require("./mock")

local shared, check, load = Arcade.shared, Arcade.check, Arcade.load
local VoxelGrid = load("VoxelGrid")
local Config = load("Config")

-- voxel grid on every shipped toy ------------------------------------------
local toyCount = 0
for _, module in shared:FindFirstChild("Toys"):GetChildren() do
	local toy = Mock.run(module)
	toyCount += 1
	local grid = VoxelGrid.new(toy)
	check(#grid:floating() == 0, toy.id .. " is one connected body")
	local seen, total = {}, 0
	for _, box in grid:merge(grid:allKeys(), Config.MaxMergeEdge) do
		for _, key in box.keys do
			check(not seen[key], toy.id .. " merge overlaps")
			seen[key] = true
			total += 1
		end
	end
	check(total == grid.total, toy.id .. " merge covers every voxel")
	local removed = grid:remove(grid:nearest(0, 0, 0, 60))
	local pieces, voxels = VoxelGrid.chunk(removed, 10), 0
	for _, piece in pieces do
		voxels += piece.voxels
	end
	check(#pieces <= 10 and voxels == #removed, toy.id .. " chunking keeps every voxel")
end

-- every tool's cut, on every shipped toy ------------------------------------
do
	local Cuts, Tools = load("Cuts"), load("Tools")
	local function random(n: number): number
		return math.random(n)
	end
	for _, tool in Tools.List do
		check(Cuts.Patterns[tool.cut or "ball"], tool.id .. " names a cut that exists")
	end
	for _, module in shared:FindFirstChild("Toys"):GetChildren() do
		local toy = Mock.run(module)
		local grid = VoxelGrid.new(toy)
		local aim = { x = grid.gx / 2, y = grid.gy / 2, z = 0, fromX = grid.gx / 2, fromZ = -20 }
		for cut in Cuts.Patterns do
			local keys = Cuts.pick(grid, cut, aim, 40, { 1, 1, 1 }, random)
			local seen, distinct = {}, true
			for _, key in keys do
				distinct = distinct and not seen[key] and grid.cells[key] ~= nil and not grid.cells[key].core
				seen[key] = true
			end
			check(distinct and #keys == math.min(40, grid.count - grid.coreCount), `{toy.id} {cut} takes what it should`)
		end
	end
	-- on a solid block, each cut leaves its own shape
	local block = VoxelGrid.new({
		id = "block", name = "Block", rarity = "Common", grid = { 9, 9, 9 },
		palette = { { color = { 1, 1, 1 }, kind = "Plastic" } }, blocks = { { 0, 0, 0, 9, 9, 9, 1 } },
	})
	local aim = { x = 4.5, y = 4.5, z = 0, fromX = 4.5, fromZ = -20 }
	local function spread(cut: string, n: number)
		local low, high = { 9, 9, 9 }, { 0, 0, 0 }
		for _, key in Cuts.pick(block, cut, aim, n, { 1, 1, 1 }, random) do
			local v = block.cells[key]
			for i, value in { v.x, v.y, v.z } do
				low[i], high[i] = math.min(low[i], value), math.max(high[i], value)
			end
		end
		return low, high
	end
	local low, high = spread("tunnel", 9)
	check(high[1] - low[1] <= 1 and high[2] - low[2] <= 1 and high[3] == 8, "tunnel goes right through")
	low, high = spread("layer", 81)
	check(low[2] == 4 and high[2] == 4, "layer is one level slice")
	low, high = spread("crush", 40)
	check(low[2] >= 6 and high[2] == 8, "crush flattens from the top")
	low, high = spread("pair", 20)
	check(low[3] == 0 and high[3] == 8, "pair bites both sides")
	low, high = spread("scatter", 35)
	check(high[1] - low[1] >= 4, "scatter is spread out")
end

Arcade.done("toy")
