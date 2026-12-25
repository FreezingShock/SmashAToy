-- lune run tools/machines/drops <out.json>: every Toy Drop machine,
-- for tools/machines/drops.mjs to draw.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")

local _, _, shared = Mock.loadProject(".")
local models = shared:FindFirstChild("Models")
local Drops = Mock.run(models:FindFirstChild("DropMachines"))
local Rarity = Mock.run(shared:FindFirstChild("Rarity"))

local function solid(parts: { any }): { any }
	local out = {}
	for _, part in parts do
		local copy = table.clone(part)
		local rot = part.rot or { 0, 0, 0 }
		local cf = roblox.CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
		copy.matrix = { select(4, cf:GetComponents()) }
		table.insert(out, copy)
	end
	return out
end

local machines = {}
for _, rarity in Rarity.Order do
	for stage = 1, Drops.MaxStage do
		local parts = Drops.parts(rarity, stage)
		print(rarity, stage, #parts)
		table.insert(machines, { name = Drops.id(rarity, stage), stage = stage, parts = solid(parts) })
	end
end
fs.writeFile(process.args[1], serde.encode("json", { machines = machines }))
