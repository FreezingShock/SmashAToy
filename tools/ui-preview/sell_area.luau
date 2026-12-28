-- lune run tools/ui-preview/sell_area <out folder>     then: node tools/ui-preview/world.mjs <out>/<name>.json <out>/<name>
-- The glowing sell area (client/SellArea) before the counter and Rusty's cart, from many sides: `on` with free sales left,
-- `off` when they are used up, and `stage2` to `stage5` with the Arcade's other looks.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Arcade = require("../../tests/arcade")
local Mock = require("../../tests/mock")
local write = require("./write")
local V, CF = roblox.Vector3, roblox.CFrame

local folder = process.args[1]
local game = Arcade.start()
game.enter()
local Look = Mock.require(Arcade.shared:FindFirstChild("InstantSell"))
local session: any = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[game.player]
session.filming = true
session.data.sold = true
local home = Look.place(game.find("SellPoint").CFrame, Look.Areas.SellPoint)
local cart = Look.place(Mock.workspace:FindFirstChild("CartPoint", true).CFrame, Look.Areas.CartPoint)
cart *= CF.Angles(0, math.pi, 0) -- its front, like the counter's, on +Z

local spots = {}
local function look(name: string, place: any, eye: any, at: any, fov: number?)
	local view = write.round({ CF.lookAt(place * eye, place * at):GetComponents() })
	table.insert(spots, { name = name, from = view, to = view, fov = fov or 70, view = { 1280, 720 } })
end
for name, place in { counter = home, cart = cart } do
	look(name .. "-front", place, V.new(0, 9, 19), V.new(0, 3, -2))
	look(name .. "-left", place, V.new(-15, 6, 9), V.new(0, 2, 0))
	look(name .. "-right", place, V.new(15, 6, 9), V.new(0, 2, 0))
	look(name .. "-top", place, V.new(0, 20, 3), V.new(0, 0, 0))
	look(name .. "-corner", place, V.new(9, 3, 7), V.new(3, 0.5, 1), 50)
	look(name .. "-inside", place, V.new(0, 5, 1.5), V.new(0, 2, 20))
end
local function save(name: string)
	Mock.workspace.CurrentCamera.CFrame = CF.new((home.Position + cart.Position) / 2 + V.new(0, 30, 0))
	Mock.step(1.5, 1 / 30)
	local parts = {}
	for _, p in write.world(Mock.workspace) do
		local at = V.new(p.cf[1], p.cf[2], p.cf[3])
		if at.Y < 40 and ((at - home.Position).Magnitude < 75 or (at - cart.Position).Magnitude < 60) then
			table.insert(parts, p)
		end
	end
	fs.writeFile(`{folder}/{name}.json`, serde.encode("json", { parts = parts, beams = write.beams(Mock.workspace), spots = spots }))
	print(name, #parts)
end
fs.writeDir(folder)
save("on")
for stage = 2, 5 do
	for _, id in { "floor", "walls", "sell", "beams", "collection" } do
		session.data.arcade[id] = stage
	end
	session.dirty = true
	Mock.require(Arcade.server:FindFirstChild("Room")).refresh(session)
	Mock.step(12, 1 / 20)
	save("stage" .. stage)
end
session.data.instantSells = 10
session.dirty = true
save("off")
process.exit(0)
