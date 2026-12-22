-- lune run tools/machines/sign <out.json>: the claw upgrade board at a few points of the path, each
-- with its claw machine, for tools/machines/sign.mjs to draw.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")

local _, _, shared = Mock.loadProject(".")
local models = shared:FindFirstChild("Models")
local Sign = Mock.run(models:FindFirstChild("Claws"):FindFirstChild("Sign"))
local Catalog = Mock.run(models:FindFirstChild("Catalog"))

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

local out = {}
for _, state in {
	{ "common1", "claw_common_1", { tier = 1, stage = 1, cost = 30, bonus = "Stage 2: toys +5%", afford = true } },
	{ "rare3", "claw_rare_3", { tier = 3, stage = 3, cost = 12500, bonus = "Epic claw", afford = false } },
	{ "max", "claw_divine_3", { tier = 7, stage = 3 } },
} do
	table.insert(out, { name = state[1], sign = solid(Sign.parts(state[3])), claw = solid(Catalog.get(state[2]).parts) })
end
local Board = Mock.run(models:FindFirstChild("UpgradeBoard"))
fs.writeFile(process.args[1] .. ".board", serde.encode("json", solid(Board.parts({ 255, 45, 60 }))))
-- the sign as it was, for a before and after
local old = {}
local function add(x, y, z, w, h, d, color, extra)
	local part = { name = "Old", pos = { x, y, z }, size = { w, h, d }, color = color }
	for key, value in extra or {} do
		part[key] = value
	end
	table.insert(old, part)
end
add(0, 5.5, 0, 10, 7, 0.6, { 30, 26, 56 }, { text = "UPGRADES", textColor = { 255, 45, 60 } })
add(0, 5.5, -0.3, 10.8, 7.8, 0.3, { 255, 45, 60 })
for _, y in { 2.3, 8.7 } do
	add(0, y, 0.34, 9.2, 0.16, 0.12, { 255, 45, 60 }, { material = "Neon" })
end
for _, x in { -4, 4 } do
	add(x, 1, 0, 0.6, 2, 0.6, { 30, 26, 56 })
end
fs.writeFile(process.args[1] .. ".oldboard", serde.encode("json", solid(old)))
fs.writeFile(process.args[1], serde.encode("json", out))
