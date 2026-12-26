-- lune run tools/traits/export <out.json>     (from the repo root)
-- Writes painted toys, using the game's own Traits.luau, for tools/traits/preview.html to draw.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")

local _, _, shared = Mock.loadProject(".")
local VoxelGrid = Mock.require(shared:FindFirstChild("VoxelGrid"))
local Traits = Mock.require(shared:FindFirstChild("Traits"))
local Config = Mock.require(shared:FindFirstChild("Config"))
local Toys = shared:FindFirstChild("Toys")

local function export(id: string, traitId: string?, sizeId: string?)
	local toy = Traits.dress(Mock.run(Toys:FindFirstChild(id)), traitId)
	local grid = VoxelGrid.new(toy)
	local trait, size = Traits.get(traitId), Traits.size(sizeId)
	local scale = Traits.scale(toy.grid, Config.voxel(toy.grid), if size then size.scale else 1, Config.MaxToyWidth, Config.MaxToyHeight)
	local boxes = {}
	for _, box in grid:merge(grid:allKeys(), Config.MaxMergeEdge) do
		local entry = toy.palette[box.p]
		local color, material, reflect = entry.color, entry.kind, 0
		if trait then
			local paint = Traits.paint(trait.look, color, entry.kind, (box.x + box.w / 2) / grid.gx, (box.y + box.h / 2) / grid.gy,
				(box.z + box.d / 2) / grid.gz, box.w * box.h * box.d)
			color, material, reflect = paint.color, paint.material, paint.reflect
		end
		table.insert(boxes, { box.x, box.y, box.z, box.w, box.h, box.d, color[1], color[2], color[3], material, reflect, entry.kind })
	end
	return {
		grid = toy.grid,
		scale = scale,
		boxes = boxes,
		title = Traits.title(toy.name, traitId, sizeId),
		prefix = Traits.prefix(traitId, sizeId),
		oneIn = Traits.oneIn(traitId, sizeId),
		value = Traits.value(traitId, sizeId),
		color = Traits.color(traitId, sizeId) or { 255, 255, 255 },
		aura = trait and trait.look.aura,
	}
end

local sheets = { same = {}, mixed = {}, sizes = {} }
for _, trait in Traits.List do
	table.insert(sheets.same, export("boba_axolotl", trait.id, nil))
end
for i, id in { "taco_tumbler", "cauldron_cat", "snowglobe_yeti", "cupcake_pug", "volcano_tortoise", "arcade_ape", "mimic_chest", "sir_quackers",
	"dozer_dino", "geode_dragon", "balloon_fox", "moon_whale", "frost_mammoth", "honey_queen", "wishlight_genie", "gumdrop_hydra",
	"celestial_stag", "moth_empress", "nebula_serpent", "infinity_arcade" } do
	if Traits.List[i] then
		table.insert(sheets.mixed, export(id, Traits.List[i].id, nil))
	end
end
for _, pair in { { nil, "tiny" }, { "frozen", "small" }, { nil, nil }, { "fiery", "large" }, { "golden", "huge" }, { "galaxy", "colossal" } } :: { any } do
	table.insert(sheets.sizes, export("sushi_sumo", pair[1], pair[2]))
end
fs.writeFile(process.args[1], serde.encode("json", sheets))
