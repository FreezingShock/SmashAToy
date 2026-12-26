-- lune run tools/machines/chute <out.json>: the Worker Chute, for tools/machines/chute.mjs to draw.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")

local _, _, shared = Mock.loadProject(".")
local out = {}
for _, part in Mock.run(shared:FindFirstChild("Models"):FindFirstChild("WorkerChute")).parts() do
	local copy = table.clone(part)
	local rot = part.rot or { 0, 0, 0 }
	copy.matrix = { select(4, roblox.CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3])):GetComponents()) }
	table.insert(out, copy)
end
print(#out, "parts")
fs.writeFile(process.args[1], serde.encode("json", out))
