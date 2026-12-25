-- lune run tools/winter/props <out.json> [fine] [prop id ...]     (all of them without ids)
-- Stands winter props in a row on snow, as the game builds them (or with `fine` as the mesh recipe has
-- them), for tools/ui-preview/world.mjs. Prints each one's parts.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("../ui-preview/write")
local CF, V = roblox.CFrame, roblox.Vector3

local server, _, shared = Mock.loadProject(".")
local ModelLoader = Mock.require(server:FindFirstChild("ModelLoader"))
local WinterProps = Mock.require(shared.Models:FindFirstChild("WinterProps"))

local args = table.clone(process.args)
local out = table.remove(args, 1)
local fine = args[1] == "fine"
if fine then
	table.remove(args, 1)
end
local spots, x = {}, 0
local floor = Mock.Instance.new("Part", Mock.workspace)
floor.Size, floor.CFrame, floor.Color, floor.Transparency, floor.Anchored = V.new(600, 1, 80), CF.new(100, -0.5, 0), roblox.Color3.fromRGB(70, 56, 120), 0, true
for _, prop in WinterProps.list(fine) do
	if #args > 0 and not table.find(args, prop.id) then
		continue
	end
	local low, high, wide, deep = math.huge, 0, 0, 0
	for _, p in prop.parts do
		local far = math.max(p.size[1], p.size[3]) / 2
		low, high = math.min(low, p.pos[2]), math.max(high, p.pos[2] + p.size[2] / 2)
		wide, deep = math.max(wide, math.abs(p.pos[1]) + far), math.max(deep, math.abs(p.pos[3]) + far)
	end
	x += wide + 2
	local model = Mock.Instance.new("Model", Mock.workspace)
	ModelLoader.dress(model, prop.parts, CF.new(x, 0, 0))
	local size = math.max(high, wide * 1.7, deep * 1.7)
	local at, eye = V.new(x, high * 0.5, 0), V.new(x + size * 0.4, high * 0.6 + size * 0.1, size * 0.72 + deep * 0.4)
	local to = at - eye
	local flat = math.sqrt(to.X ^ 2 + to.Z ^ 2)
	local view = write.round({ (CF.new(eye) * CF.Angles(0, math.atan2(-to.X, -to.Z), 0) * CF.Angles(math.atan2(to.Y, flat), 0, 0)):GetComponents() })
	table.insert(spots, { name = prop.id, from = view, to = view, fov = 62 })
	x += wide + 2
	local live = 0
	for _, p in prop.parts do
		live += if p.material == "Neon" or p.anim or p.text or p.light then 1 else 0
	end
	print(prop.id, #prop.parts, "parts", live, "live")
end
fs.writeFile(out, serde.encode("json", { parts = write.world(Mock.workspace), spots = spots }))
