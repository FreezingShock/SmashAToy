-- lune run tools/machines/drops <out.json>: every Toy Drop machine and its upgrade board at a few points
-- of the path, for tools/machines/drops.mjs to draw.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")

local _, _, shared = Mock.loadProject(".")
local models = shared:FindFirstChild("Models")
local Drops = Mock.run(models:FindFirstChild("DropMachines"))
local Sign = Mock.run(models:FindFirstChild("Drops"):FindFirstChild("Sign"))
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

local machines, signs = {}, {}
for _, rarity in Rarity.Order do
	for stage = 1, Drops.MaxStage do
		local parts = Drops.parts(rarity, stage)
		print(rarity, stage, #parts)
		table.insert(machines, { name = Drops.id(rarity, stage), stage = stage, parts = solid(parts) })
	end
end
for name, state in
	{
		common1 = { tier = 1, stage = 1, claw = 2, cost = 12, bonus = "+1 GOLD PEG" },
		locked = { tier = 3, stage = 3, claw = 3 },
		max = { tier = 7, stage = 3, claw = 7 },
	} :: { [string]: any }
do
	table.insert(signs, { name = name, parts = solid(Sign.parts(state)) })
end
fs.writeFile(process.args[1], serde.encode("json", { machines = machines, signs = signs }))
