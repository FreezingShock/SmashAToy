-- lune run tools/dump_models <out.json>: every catalogued model as plain parts with their
-- rotation matrices, for art/source/machines.py to render exactly what the game builds.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../tests/mock")

local _, _, shared = Mock.loadProject(".")
local Catalog = Mock.run(shared:FindFirstChild("Models"):FindFirstChild("Catalog"))
local out = {}
for _, entry in Catalog.List do
	local parts = {}
	for _, part in entry.parts do
		local copy = table.clone(part)
		local rot = part.rot or { 0, 0, 0 }
		local cf = roblox.CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
		copy.matrix = { select(4, cf:GetComponents()) }
		table.insert(parts, copy)
	end
	table.insert(out, { id = entry.id, name = entry.name, rarity = entry.rarity, parts = parts })
end
fs.writeFile(process.args[1], serde.encode("json", out))
