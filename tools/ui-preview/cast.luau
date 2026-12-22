-- lune run tools/ui-preview/cast <out.json> [tier]     (from the game folder)
-- Every character on a plain floor, one shot each from the front and from behind, for world.mjs.
-- `tier` dresses the workers in what that tier wears.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("./write")

local _, _, shared = Mock.loadProject(".")
local Cast = Mock.require(shared:FindFirstChild("Cast"))
local Outfit = Mock.require(shared:FindFirstChild("Outfit"))
local V, CF = roblox.Vector3, roblox.CFrame
local tier = tonumber(process.args[2]) or 0

local ids = {}
for id in Cast.List do
	table.insert(ids, id)
end
table.sort(ids)

local spots = {}
for i, id in ids do
	local x = i * 40
	local floor = CF.new(x, 0, 0)
	if Cast.List[id].role == "worker" then
		Outfit.build(id, tier, floor).Parent = Mock.workspace
	else
		Cast.build(id, Mock.workspace, floor)
	end
	local ground = Mock.Instance.new("Part", Mock.workspace)
	ground.Size, ground.CFrame, ground.Color = V.new(30, 1, 30), CF.new(x, -0.5, 0), roblox.Color3.fromRGB(70, 62, 104)
	for _, shot in { { "front", -28 }, { "back", 152 } } do
		local turn = math.rad(shot[2])
		local eye = V.new(x + math.sin(turn) * 13, 4.8, -math.cos(turn) * 13)
		local from = write.round({ CF.lookAt(eye, V.new(x, 2.9, 0)):GetComponents() })
		table.insert(spots, { name = `{id}-{shot[1]}`, from = from, to = from, fov = 33, view = { 520, 720 } })
	end
end
fs.writeFile(process.args[1], serde.encode("json", { parts = write.world(Mock.workspace), spots = spots }))
print(#spots, "shots")
