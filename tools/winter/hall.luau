-- lune run tools/winter/hall <out.json> [off|fine]     (fine: as it looks once the meshes are in)
-- The real hall on the test engine with winter switched on (or off), seen from where players stand, for
-- tools/ui-preview/world.mjs. Prints how many parts the hall has.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("../ui-preview/write")
local CF, V = roblox.CFrame, roblox.Vector3

local server, _, shared = Mock.loadProject(".")
Mock.require(shared:FindFirstChild("Winter")).enabled = process.args[2] ~= "off"
if process.args[2] == "fine" then
	local Catalog = Mock.require(shared.Models:FindFirstChild("Catalog"))
	for _, prop in Mock.require(shared.Models:FindFirstChild("WinterProps")).list(true) do
		Catalog.get(prop.id).parts = prop.parts
	end
end
Mock.run(server)
Mock.step(0.5)

local function look(name: string, eye: any, at: any, fov: number?)
	local to = at - eye
	local view = write.round({ (CF.new(eye) * CF.Angles(0, math.atan2(-to.X, -to.Z), 0) * CF.Angles(math.atan2(to.Y, math.sqrt(to.X ^ 2 + to.Z ^ 2)), 0, 0)):GetComponents() })
	return { name = name, from = view, to = view, fov = fov or 70 }
end
local spots = {
	look("spawn", V.new(-14, 8, 0), V.new(20, 6, 0)),
	look("tree", V.new(17, 8, 3), V.new(47, 10.5, 0), 62),
	look("tree_close", V.new(27, 6, 15), V.new(47, 10, 0)),
	look("smash", V.new(66, 9, 14), V.new(94, 8, 0)),
	look("pond", V.new(106, 9, -6), V.new(134, 1, 2)),
	look("lounge", V.new(-128, 8, 4), V.new(-150, 4, -14)),
	look("walkway", V.new(20, 8, 42), V.new(80, 5, 46)),
	look("shops", V.new(-28, 8, 6), V.new(-70, 6, 0)),
	look("door", V.new(0, 8, 18), V.new(0, 7, 50)),
	look("above", V.new(-10, 21, 24), V.new(60, 0, -4), 80),
	look("east", V.new(152, 9, -6), V.new(196, 7, 2)),
	look("wall", V.new(54, 6, 34), V.new(48, 9, 51)),
	look("west", V.new(-150, 8, -14), V.new(-212, 10, 2)),
	look("ceiling", V.new(88, 8, 40), V.new(60, 18, 10)),
	look("back", V.new(64, 8, 6), V.new(0, 6, 0)),
}
local count = 0
for _, d in Mock.workspace.Factories.Hall:GetDescendants() do
	count += if d:IsA("BasePart") then 1 else 0
end
print("hall parts", count)
if Mock.workspace.Factories.Hall:FindFirstChild("Winter") then
	for _, group in Mock.workspace.Factories.Hall.Winter:GetChildren() do
		print("snow and lights:", group.Name, #group:GetChildren())
	end
end
local own = {}
for _, m in Mock.workspace.Factories.Hall.Decor:GetChildren() do
	local n = 0
	for _, d in m:GetDescendants() do
		n += if d:IsA("BasePart") then 1 else 0
	end
	own[m.Name] = (own[m.Name] or 0) + n
end
local sum = 0
for name, n in own do
	if n > 150 then
		print(name, n)
	end
	sum += n
end
print("decor parts", sum)
fs.writeFile(process.args[1], serde.encode("json", { parts = write.world(Mock.workspace), spots = spots }))
