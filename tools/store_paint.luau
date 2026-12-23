-- lune run tools/store_paint <out.json> <toy id> <trait id>     (from the repo root)
-- A toy JSON repainted by the game's own Traits.luau, for art/source/store_concepts.py.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Mock = require("../tests/mock")

local _, _, shared = Mock.loadProject(".")
local VoxelGrid = Mock.require(shared:FindFirstChild("VoxelGrid"))
local Traits = Mock.require(shared:FindFirstChild("Traits"))
local Config = Mock.require(shared:FindFirstChild("Config"))

local out, id, traitId = process.args[1], process.args[2], process.args[3]
local toy = Mock.run(shared:FindFirstChild("Toys"):FindFirstChild(id))
local grid = VoxelGrid.new(toy)
local trait = assert(Traits.get(traitId), "no such trait")
local palette, seen, blocks = {}, {}, {}
for _, box in grid:merge(grid:allKeys(), Config.MaxMergeEdge) do
	local entry = toy.palette[box.p]
	local paint = Traits.paint(trait.look, entry.color, entry.kind, (box.x + box.w / 2) / grid.gx,
		(box.y + box.h / 2) / grid.gy, (box.z + box.d / 2) / grid.gz, box.w * box.h * box.d)
	local key = `{paint.color[1]},{paint.color[2]},{paint.color[3]},{paint.material}`
	if not seen[key] then
		table.insert(palette, { color = paint.color, kind = if paint.material == "Neon" then "Gem" else entry.kind })
		seen[key] = #palette
	end
	table.insert(blocks, { box.x, box.y, box.z, box.w, box.h, box.d, seen[key] })
end
fs.writeFile(out, serde.encode("json", { grid = toy.grid, palette = palette, blocks = blocks }))
