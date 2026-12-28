-- lune run tools/winter/kit <out.json>     then: node tools/ui-preview/world.mjs <out.json> <folder>
-- Every shape of shared/WinterKit on dark blocks, to look at closely.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("../ui-preview/write")
local V, CF, C = roblox.Vector3, roblox.CFrame, roblox.Color3

local server, _, shared = Mock.loadProject(".")
local Kit = Mock.require(shared:FindFirstChild("WinterKit"))
local Shell = Mock.require(server:FindFirstChild("WinterShell"))
local out = {}
local function block(size, at, color)
	table.insert(out, { size = size, at = at, color = C.fromRGB(color[1], color[2], color[3]), material = "SmoothPlastic", kind = "base" })
end
block(V.new(60, 1, 40), CF.new(0, -0.5, 0), { 70, 62, 120 })
block(V.new(60, 14, 1), CF.new(0, 7, -12), { 50, 42, 92 })
Kit.drift(out, CF.new(-14, 0, -11.5), 26, 3, { seed = 2 })
Kit.drift(out, CF.new(13, 0, -11.5), 22, 2.2, { seed = 5 })
block(V.new(10, 2, 3), CF.new(-14, 1, 3), { 110, 72, 52 })
Kit.snowCap(out, CF.new(-14, 2, 3), 10, 3, { seed = 3 })
block(V.new(12, 6, 6), CF.new(6, 3, 1), { 255, 122, 61 })
Kit.snowCap(out, CF.new(6, 6, 1), 12, 6, { seed = 4, thick = 0.7 })
block(V.new(50, 0.8, 0.8), CF.new(0, 12.4, -4), { 74, 55, 128 })
Kit.icicles(out, V.new(-25, 12, -4), V.new(25, 12, -4), { seed = 6, long = 3 })
Kit.lights(out, V.new(-24, 11.6, 0), V.new(0, 11.6, 0), 2.4, { seed = 1 })
Kit.lights(out, V.new(0, 11.6, 0), V.new(24, 11.6, 0), 2.4, { seed = 2 })
Kit.lantern(out, CF.new(-5, 6.5, 6), { hang = 5, size = 4.5 })
Kit.lantern(out, CF.new(16, 7, 3) * CF.Angles(0, 0.6, 0), { hang = 4 })
local folder = Mock.Instance.new("Folder", Mock.workspace)
Shell.place(folder, out)
local parts = write.world(folder)
local function spot(name, from, to)
	return { name = name, from = { CF.lookAt(from, to):GetComponents() }, to = { CF.lookAt(from, to):GetComponents() } }
end
fs.writeFile(process.args[1], serde.encode("json", { parts = parts, seconds = 1, fade = 0, spots = {
	spot("kit", V.new(0, 7.5, 24), V.new(0, 5.5, 0)), spot("close", V.new(-8, 6, 13), V.new(-13, 3, -4)),
} }))
print(#out, "pieces")
