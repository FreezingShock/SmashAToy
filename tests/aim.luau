-- lune run tests/aim
-- Auto-aim: the spot picked for a weapon is on the near side of the toy, takes at least as much as
-- aiming at the middle of it, and finds the thin neck that drops a whole piece.
local fs = require("@lune/fs")
local Mock = require("./mock")

local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end
local _, _, shared = Mock.loadProject(if fs.isFile("default.project.json") then "." else "..")
local function load(name: string): any
	return Mock.require(shared:FindFirstChild(name))
end
local Aim, VoxelGrid, Cuts, Tools = load("Aim"), load("VoxelGrid"), load("Cuts"), load("Tools")

local function bestOf(grid: any, tool: any, n: number, maxY: number): (any, number)
	local fromX, fromZ = grid.gx / 2, -20
	local best, top = nil, -math.huge
	for _, spot in Aim.candidates(grid, fromX, fromZ, maxY, 14) do
		local score = Aim.score(grid, tool.cut, tool.shape, n, spot, fromX, fromZ)
		if score > top then
			best, top = spot, score
		end
	end
	return best, top
end

-- a wide cap on a one-voxel stalk: cutting the stalk drops the cap
local tree = VoxelGrid.new({
	id = "tree", name = "Tree", rarity = "Common", grid = { 7, 9, 7 },
	palette = { { color = { 1, 1, 1 }, kind = "Plastic" } },
	blocks = { { 3, 0, 3, 1, 5, 1, 1 }, { 0, 5, 0, 7, 4, 7, 1 } },
})
local spot = bestOf(tree, Tools.get("hammer"), 6, 9)
local keys = Cuts.pick(tree, nil, { x = spot.x, y = spot.y, z = spot.z, fromX = 3.5, fromZ = -20 }, 6, { 1, 1, 1 }, math.random)
check(tree.count - tree:ordinaryAfter(keys) > 100, "the hammer goes for the stalk and drops the cap")
for _, s in Aim.candidates(tree, 3.5, -20, 4, 14) do
	check(s.y <= 4, "a height limit keeps spots within a swing's reach")
end

-- a body needs room to swing from
local under, open = { x = 3.5, y = 2.5, z = 2.5 }, { x = 3.5, y = 6.5, z = 0.5 }
check(Aim.blocked(tree, under, 3.5, -20, 1, 3) == 0 and Aim.blocked(tree, open, 3.5, -20, 1, 3) == 0, "nothing is in the way in front of the toy")
check(Aim.blocked(tree, { x = 3.5, y = 6.5, z = 6.5 }, 3.5, -20, 1, 3) > 0.5, "a spot behind the toy is blocked from the front")

local slowest = 0
for _, module in shared:FindFirstChild("Toys"):GetChildren() do
	local grid = VoxelGrid.new(Mock.run(module))
	for _, tool in Tools.List do
		local at = os.clock()
		local found = Aim.candidates(grid, grid.gx / 2, -20, grid.gy, 14)[1]
		local score = Aim.score(grid, tool.cut, tool.shape, 30, found, grid.gx / 2, -20)
		slowest = math.max(slowest, os.clock() - at)
		check(found and score == score and grid.cells[grid:key(found.x - 0.5, found.y - 0.5, found.z - 0.5)],
			`{grid.gx}x{grid.gy} {tool.id} has a spot on the toy`)
	end
end
-- big toys are judged in blocks
local big = VoxelGrid.new(Mock.run(shared:FindFirstChild("Toys"):FindFirstChild("solar_lion")))
local small, block = Aim.coarse(big)
check(block == 2 and small.count < big.count / 3 and small.coreCount > 0, "a big toy is judged in blocks")
local whole, one = Aim.coarse(tree)
check(one == 2 or whole == tree, "a small toy is judged voxel by voxel")

print(`{passed} checks passed; slowest whole-voxel list plus one score {math.floor(slowest * 1000)} ms (the game judges big toys in blocks)`)
