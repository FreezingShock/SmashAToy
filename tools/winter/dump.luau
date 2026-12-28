-- lune run tools/winter/dump <out.json>: every winter prop's detailed recipe, less the parts that stay parts
-- (Frost.live), after Flush has pushed level faces apart. Then `python3 tools/winter/bake.py`.
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Mock = require("../../tests/mock")
local pieces = require("./pieces")

local server, _, shared = Mock.loadProject(".")
local ModelLoader = Mock.require(server:FindFirstChild("ModelLoader"))
local Frost = Mock.require(shared.Models.Props:FindFirstChild("Frost"))
local out = {}
for _, prop in Mock.require(shared.Models:FindFirstChild("WinterProps")).list(true) do
	local still = {}
	for _, spec in prop.parts do
		if not Frost.live(spec) then
			table.insert(still, spec)
		end
	end
	local model = Mock.Instance.new("Model", Mock.workspace)
	ModelLoader.dress(model, still, roblox.CFrame.new())
	table.insert(out, { name = prop.id, parts = model:GetChildren() })
end
pieces.write(process.args[1], out)
