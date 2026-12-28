-- lune run tools/dump_props <out.json> [toy:trait ...]
-- What art/source/storefront.py needs besides the machines: every weapon and pair of gloves at every tier as plain
-- parts, and the named toys painted voxel by voxel with the game's own Traits.paint.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../tests/mock")

local _, _, shared = Mock.loadProject(".")
local Models = shared:FindFirstChild("Models")
local ToolModels = Mock.require(Models:FindFirstChild("ToolModels"))
local Gloves = Mock.require(Models:FindFirstChild("Gloves"))
local Tools = Mock.require(shared:FindFirstChild("Tools"))
local Traits = Mock.require(shared:FindFirstChild("Traits"))
local VoxelGrid = Mock.require(shared:FindFirstChild("VoxelGrid"))
local TOP_TIER = 5

local function plain(specs: { any }): { any }
	local parts = {}
	for _, spec in specs do
		local rot = spec.rot or { 0, 0, 0 }
		local cf = roblox.CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
		table.insert(parts, { name = spec.name or "Part", size = spec[1], pos = spec[2], color = spec[3], material = spec[4], shape = spec[5],
			transparency = spec.clear, matrix = { select(4, cf:GetComponents()) } })
	end
	return parts
end

local out = { tools = {}, toys = {} }
for _, tool in Tools.List do
	local id = if tool.id == "fists" then "glove" else tool.id
	out.tools[id] = {}
	for tier = 0, TOP_TIER do
		table.insert(out.tools[id], plain(if id == "glove" then Gloves.get(tier) else ToolModels.dressed(id, tier)))
	end
end
for i = 2, #process.args do
	local id, traitId = string.match(process.args[i], "^([^:]+):(.+)$")
	local toy = Mock.run(shared:FindFirstChild("Toys"):FindFirstChild(id))
	toy = Traits.dress(toy, traitId)
	local grid, look = VoxelGrid.new(toy), Traits.get(traitId).look
	local cells = {}
	for _, box in grid:merge(grid:allKeys(), 1) do
		local entry = toy.palette[box.p]
		local paint = Traits.paint(look, entry.color, entry.kind, (box.x + 0.5) / grid.gx, (box.y + 0.5) / grid.gy, (box.z + 0.5) / grid.gz, 1)
		cells[`{box.x},{box.y},{box.z}`] = { paint.color[1], paint.color[2], paint.color[3], paint.material or entry.kind }
	end
	out.toys[process.args[i]] = cells
end
fs.writeFile(process.args[1], serde.encode("json", out))
