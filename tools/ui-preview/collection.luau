-- lune run tools/ui-preview/collection <out.json>     (from the game folder)
-- A room's toy collection shelves with most of it won, some in traits and sizes. Draw it with world.mjs.
-- A second argument is the page.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Arcade = require("../../tests/arcade")
local Mock = require("../../tests/mock")
local write = require("./write")

local CFrame, V = roblox.CFrame, roblox.Vector3
local game = Arcade.start()
game.enter()
local plot = game.plot

local finds = { "golden:huge", "diamond:", ":tiny", "galaxy:", "frozen:large", "rainbow:colossal" }
local ids = {}
for _, module in Arcade.shared:FindFirstChild("Toys"):GetChildren() do
	table.insert(ids, Mock.require(module).id)
end
table.sort(ids)
game.rejoin(function(data)
	table.clear(data.won)
	for i, id in ids do
		if i % 4 ~= 0 then
			data.won[id] = 1
			if i % 6 == 1 then
				data.finds[id] = { [finds[i // 6 % #finds + 1]] = 1 }
			end
		end
	end
end)

local Layout = Arcade.load("MapLayout")
local centre: any
for _, spec in Layout.items do
	if spec.id == "trophies" then
		local room = Layout.rooms[tonumber(string.match(plot.Name, "%d+"))]
		centre = CFrame.new(room.x, 0, room.z) * CFrame.Angles(0, math.rad(room.yaw), 0)
			* CFrame.new(spec.x, 0, spec.z) * CFrame.Angles(0, math.rad(spec.yaw), 0)
	end
end
game.goTo((centre * CFrame.new(0, 1, 5)).Position)
Mock.step(6)
for _ = 2, tonumber(process.args[2]) or 1 do
	Mock.workspace.CollectionView.Arrows.Next.ClickDetector.MouseClick:Fire(game.player)
	Mock.step(6)
end

local spots = {}
local function shot(name: string, from: any, at: any, view: { number }?, fov: number?)
	local c = write.round({ CFrame.lookAt((centre * from).Position, (centre * at).Position):GetComponents() })
	table.insert(spots, { name = name, from = c, to = c, view = view, fov = fov or 70 })
end
shot("wall", CFrame.new(0, 11, 36), CFrame.new(0, 11, 0))
shot("angle", CFrame.new(-28, 12, 24), CFrame.new(-2, 8, 0))
shot("close", CFrame.new(-6, 7, 13), CFrame.new(-6, 5, 0))
shot("phone", CFrame.new(5, 8, 17), CFrame.new(3, 7, 0), { 844, 390 })

local parts = {}
for _, p in write.world(Mock.workspace) do
	local at = centre:PointToObjectSpace(V.new(p.cf[1], p.cf[2], p.cf[3]))
	if math.abs(at.X) < 50 and at.Z > -6 and at.Z < 96 and p.cf[2] < 30 and (p.t or 0) < 1 then
		table.insert(parts, p)
	end
end
fs.writeFile(process.args[1], serde.encode("json", { parts = parts, spots = spots }))
print(#parts, "parts")
local n = 0
for _, d in Mock.workspace.CollectionView:GetDescendants() do
	n += if d.ClassName == "Part" then 1 else 0
end
print(n, "parts stood on the shelves")
process.exit(0)
