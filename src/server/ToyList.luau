-- Every toy that loads, ready to look up, and the collection book made from them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Catalog = require(Shared.Models.Catalog)
local Codex = require(Shared.Codex)
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)
local Tools = require(Shared.Tools)
local VoxelGrid = require(Shared.VoxelGrid)

local ToyList = {}

local toys: { [string]: any } = {}
local toyVoxels: { [string]: number } = {} -- solid voxels that can be smashed off
local toysByTier: { { any } } = {}
for i = 1, #Economy.ToyTiers + #Economy.Beyond do
	toysByTier[i] = {}
end
for _, module in Shared.Toys:GetChildren() do
	local ok, result = pcall(function()
		local toy = require(module) :: any
		assert(toy.format == 1, "unknown toy format")
		local rarity = assert(Config.Rarity[toy.rarity], "unknown rarity")
		local grid = VoxelGrid.new(toy)
		assert(grid.total > 0, "toy is empty")
		toys[toy.id] = toy
		toyVoxels[toy.id] = math.max(1, grid.total - grid.coreTotal)
		table.insert(toysByTier[rarity.tier], toy)
		return true
	end)
	if not ok then
		warn(`[Toys] skipped {module.Name}: {result}`)
	end
end
for tier, list in toysByTier do
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	if #list == 0 then
		warn(`[Toys] no toys for tier {tier}: its shelf stays shut`)
	end
end

local allToys = {}
for _, toy in toys do
	table.insert(allToys, toy)
end
local book = Codex.build(Economy, allToys, Tools.List, Catalog.List)

-- Keepers are kept apart: no machine may hold one, and the book does not ask for one
local keepers: { [string]: any } = {}
for _, module in Shared.KeeperToys:GetChildren() do
	local toy = require(module) :: any
	keepers[toy.id] = toy
end

ToyList.keepers = keepers
ToyList.byId = toys
ToyList.voxels = toyVoxels -- solid voxels that can be smashed off
ToyList.byTier = toysByTier
ToyList.all = allToys
ToyList.book = book

return ToyList
