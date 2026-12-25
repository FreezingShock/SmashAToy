-- lune run tools/winter/hall <out.json> [off]     then: node tools/ui-preview/world.mjs <out.json> <folder> 1 [stops, like 1,3]
-- The hall in winter, from where players stand, and how many parts each group has.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("../ui-preview/write")
local V, CF = roblox.Vector3, roblox.CFrame

local server, _, shared = Mock.loadProject(".")
Mock.require(shared:FindFirstChild("Winter")).enabled = process.args[2] ~= "off"
Mock.run(server)
Mock.step(0.5)
local hall = Mock.workspace.Factories.Hall
local function parts(root): number
	local n = 0
	for _, d in root:GetDescendants() do
		n += if d:IsA("BasePart") then 1 else 0
	end
	return n
end
print(parts(hall), "parts in the hall")
for _, group in if hall:FindFirstChild("Winter") then hall.Winter:GetChildren() else {} do
	print(" ", group.Name, parts(group))
end
local spots = {}
for _, s in {
	{ "spawn", V.new(-8, 8, 0), V.new(40, 7, 0) }, { "shops", V.new(-34, 9, 25), V.new(-72, 8, 4) }, { "walkway", V.new(-60, 7, 45), V.new(10, 7, 40) },
	{ "wall", V.new(54, 6, 34), V.new(48, 9, 51) }, { "east", V.new(150, 8, 14), V.new(212, 9, -4) }, { "west", V.new(-150, 8, -14), V.new(-212, 10, 2) },
	{ "entrance", V.new(16, 8, 4), V.new(-1, 11, 51) }, { "door", V.new(24, 9, 20), V.new(0, 8, 51) }, { "ceiling", V.new(88, 8, 40), V.new(60, 18, 10) }, { "above", V.new(-40, 22, 30), V.new(30, 0, -10) },
} do
	local frame = { CF.lookAt(s[2], s[3]):GetComponents() }
	table.insert(spots, { name = s[1], from = frame, to = frame, fov = 70 })
end
fs.writeFile(process.args[1], serde.encode("json", { parts = write.world(Mock.workspace), spots = spots, seconds = 1, fade = 0 }))
