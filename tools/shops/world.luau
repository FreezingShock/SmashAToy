-- lune run tools/shops/world <out folder> [winter] [coins=500]     then:
--   node tools/ui-preview/render.mjs <out>/sign.json <out>/signs
--   node tools/ui-preview/trail.mjs <out>
-- The two walk-in shops as a player with those coins sees them, signs and price boards included, one
-- picture a camera in the printed order. `winter` turns the season on. W and H size the pictures.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Arcade = require("../../tests/arcade")
local Mock = require("../../tests/mock")
local write = require("../ui-preview/write")
local V, CF = roblox.Vector3, roblox.CFrame

local out = process.args[1]
local winter, coins = false, 500
for _, flag in process.args do
	winter = winter or flag == "winter"
	coins = tonumber(string.match(flag, "^coins=(%d+)$") or "") or coins
end
Mock.require(Arcade.shared:FindFirstChild("Winter")).enabled = winter
local game = Arcade.start()
game.enter()
local session = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[game.player]
session.data.coins = coins
session.data.tools.nunchucks, session.data.tools.bat = true, true
session.data.toolLevels.bat = 3
session.data.upgrades.bag = 2
Mock.game:GetService("ReplicatedStorage").ToServer:FireServer("sync")
Mock.step(2)

local hall = Mock.workspace:FindFirstChild("Hall", true)
local tools, bags = hall:FindFirstChild("shop-tools"), hall:FindFirstChild("shop-bags")
local world = write.world(tools)
local function more(list)
	for _, part in list do
		table.insert(world, part)
	end
end
more(write.world(bags))
local floor = Mock.Instance.new("Folder", Mock.workspace)
local slab = Mock.Instance.new("Part", floor)
slab.Size, slab.CFrame, slab.Color = V.new(90, 1, 80), CF.new(-73, -0.55, 0), roblox.Color3.fromRGB(58, 52, 96)
more(write.world(floor))
local season = hall:FindFirstChild("Winter")
if season then
	more(write.world(season:FindFirstChild("floor")))
end
local screens = write.signs({ tools, bags }, world)

local x = -73
local frames = {}
for _, view in {
	{ "weapons front", V.new(x + 4, 13, 48), V.new(x, 9, 8) },
	{ "weapons walk", V.new(x, 14, 27), V.new(x, 2.5, 3) },
	{ "weapons stands", V.new(x + 1, 9, 8), V.new(x - 15, 3.5, 1) },
	{ "backpacks front", V.new(x - 4, 13, -48), V.new(x, 9, -8) },
	{ "backpacks walk", V.new(x, 14, -27), V.new(x, 2.5, -3) },
	{ "roof edge", V.new(x + 26, 15, 27), V.new(x + 15, 15, 10) },
} do
	table.insert(frames, { camera = write.round({ CF.lookAt(view[2], view[3]):GetComponents() }), parts = {} })
	print(#frames - 1, view[1])
end
local images = write.images(function(name)
	return Mock.require(Arcade.shared:FindFirstChild(name))
end, true)
fs.writeDir(out)
fs.writeFile(out .. "/sign.json", serde.encode("json", { images = images, screens = screens }))
fs.writeFile(out .. "/world.json", serde.encode("json", { parts = world, spots = {} }))
fs.writeFile(out .. "/film.json", serde.encode("json", { frames = frames, fps = 1, view = { tonumber(process.env.W) or 1280, tonumber(process.env.H) or 720 } }))
process.exit(0)
