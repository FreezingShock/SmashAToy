-- lune run tools/ui-preview/signs <out folder>     (from the game folder)
-- Every sign of the hall and one Arcade, each from the front and the ones you can walk behind from
-- the back. Draw it with
--   node tools/ui-preview/render.mjs <out>/sign.json <out>/signs
--   node tools/ui-preview/trail.mjs <out> <frame numbers, as printed>
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Arcade = require("../../tests/arcade")
local Mock = require("../../tests/mock")
local write = require("./write")
local V, CF = roblox.Vector3, roblox.CFrame

local out = process.args[1]
local game = Arcade.start()
game.enter()
Mock.step(3)
local plot = game.plot
local hall = Mock.workspace:FindFirstChild("Hall", true)
local images = write.images(function(name)
	return Mock.require(Arcade.shared:FindFirstChild(name))
end, true)

-- what to look at: a part's name, how far off, and from where in the part's own frame
local LIST = {
	{ "TOY LINE", plot.Conveyor, "Screen", 6, 0.35 },
	{ "TOY LINE back", plot.Conveyor, "Screen", 6, 0.35, true },
	{ "SMASH ZONE", plot, "Banner", 15, 0.1 },
	{ "SMASH ZONE back", plot, "Banner", 15, 0.1, true },
	{ "TOY COLLECTION", plot, "ShelfSign", 15, 0.1 },
	{ "WORKER 1", plot.Stations, "Sign", 5, 0.2 },
	{ "SELL PARTS", plot, "SellSign", 12, 0.15 },
	{ "WORKBENCH", plot.WallSigns.workbench, "WallSign", 16, 0 },
	{ "BAGS", plot.WallSigns.bags, "WallSign", 12, 0 },
	{ "WORKERS", plot.WallSigns.workers, "WallSign", 15, 0 },
	{ "REBIRTH gate", plot.Bay, "Screen", 9, 0.2 },
	{ "gear", plot, "Plate", 3.4, 0.2 },
	{ "shop", hall, "ShopSign", 13, 0.1 },
	{ "shop back", hall, "ShopSign", 13, 0.1, true },
	{ "shop side", hall, "SideSign", 10, 0.1 },
	{ "shop stand", hall, "NameTag", 3, 0.2 },
	{ "PARTS BOUGHT", hall, "CartSign", 6, 0.2 },
	{ "entrance", hall, "Welcome", 40, 0 },
	{ "NEXT", plot.Conveyor, "NextSign", 5, 0.2 },
	{ "stall", hall, "Marquee", 9, 0.2 },
	{ "stall back", hall, "Marquee", 9, 0.2, true },
	{ "richest", hall, "Leaderboard", 45, 0 },
}
local world = write.world(Mock.workspace)
local screens = write.signs({ plot, hall }, world)
local frames = {}
for _, look in LIST do
	local part
	for _, d in look[2]:GetDescendants() do
		if d.Name == look[3] and d:IsA("BasePart") then
			part = d
			break
		end
	end
	if part then
		local at = part.CFrame * CF.Angles(0, (if look[6] then math.pi else 0) + look[5], 0)
			local camera = CF.lookAt((at * CF.new(0, -look[4] * 0.12, look[4])).Position, part.Position)
		table.insert(frames, { camera = write.round({ camera:GetComponents() }), parts = {} })
		print(#frames - 1, look[1])
	end
end
fs.writeDir(out)
fs.writeFile(out .. "/sign.json", serde.encode("json", { images = images, screens = screens }))
fs.writeFile(out .. "/world.json", serde.encode("json", { parts = world, spots = {} }))
fs.writeFile(out .. "/film.json", serde.encode("json", { frames = frames, fps = 1, view = { 1280, 720 } }))
process.exit(0)
