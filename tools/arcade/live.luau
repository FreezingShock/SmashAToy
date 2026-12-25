-- lune run tools/arcade/live <out folder> menu [phone]             (from the game folder)
-- lune run tools/arcade/live <out folder> film <part:stage,...>
-- The Arcade's stages as the running game has them, server and client.
--   menu   the ARCADE part of UPGRADES, a picture for some parts at some stages, for
--          node tools/ui-preview/render.mjs <out>/menu.json <out>/menu
--   film   a player buys a part's step to that stage in their own room, the rest one below it, for node tools/arcade/film.mjs (its header says how).
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Arcade = require("../../tests/arcade")
local Mock = require("../../tests/mock")
local write = require("../ui-preview/write")
local V, CF = roblox.Vector3, roblox.CFrame

local out, mode, what = process.args[1], process.args[2], process.args[3]
local FPS = 15
local phone = mode == "menu" and what == "phone"
local camera = Mock.workspace.CurrentCamera
local input = rawget(Mock.game:GetService("UserInputService"), "_props")
camera.ViewportSize = if phone then roblox.Vector2.new(844, 390) else roblox.Vector2.new(1280, 720)
input.TouchEnabled, input.KeyboardEnabled = phone, not phone
local images = write.images(function(name)
	return Mock.require(Arcade.shared:FindFirstChild(name))
end, true)

local game = Arcade.start()
game.enter()
local session = Mock.require(Arcade.server.Sessions).all[game.player]
local plot, saved = session.plot, session.data
local origin = plot.origin
local function client(name: string)
	return Mock.require(Arcade.client:FindFirstChild(name))
end
local function refresh()
	session.dirty = true
	Mock.require(Arcade.server.Room).refresh(session)
end
fs.writeDir(out)

if mode == "menu" then
	saved.coins = 1284000
	saved.arcade = { floor = 3, walls = 2, roof = 2, beams = 4, signs = 2, smash = 4, bench = 1, sell = 5, workers = 3 }
	refresh()
	camera.CFrame = origin * CF.new(0, 14, 30)
	Mock.step(3)
	local Hud = client("Hud")
	local screens = {}
	for _, id in { "sell", "floor", "beams", "decor", "signs", "smash", "workers", "collection", "walls", "roof", "bench" } do
		Hud.open("upgrades", { tab = "arcade", item = id })
		camera.CFrame = origin * CF.new(0, 14, 30)
		Mock.step(2.5)
		screens[`menu-{id}{if phone then "-phone" else ""}`] = write.gui(Hud.stage())
		Hud.closePanel()
		Mock.step(0.5)
	end
	fs.writeFile(out .. "/menu.json", serde.encode("json", { images = images, screens = screens }))
	print("errors", #Mock.errors, Mock.errors[1])
	process.exit(0)
end

client("Settings").set("particles", 1) -- the tests' game starts without them, and then the show is the plain one
local rows: { any }, known: { [string]: number } = {}, {}
local back = origin:Inverse()
local function round(n: number): number
	return math.round(n * 1000) / 1000
end
local function row(d: any): number
	local cf = { (back * d.CFrame):GetComponents() }
	for i, v in cf do
		cf[i] = round(v)
	end
	local shape = if d.ClassName == "WedgePart" then "Wedge" elseif d.ClassName == "CornerWedgePart" then "CornerWedge" else d.Shape.Name
	for _, child in d:GetChildren() do
		if child.ClassName == "SpecialMesh" then
			shape = child.MeshType.Name
		end
	end
	local one = { cf, { round(d.Size.X), round(d.Size.Y), round(d.Size.Z) }, "#" .. d.Color:ToHex(), d.Material.Name, shape, math.round(d.Transparency * 20) / 20, round(d.Reflectance) }
	local key = serde.encode("json", one)
	if not known[key] then
		table.insert(rows, one)
		known[key] = #rows
	end
	return known[key]
end

local STAND = { table = V.new(26, 0, 22), sell = V.new(20, 0, 20), bench = V.new(-22, 0, 27), smash = V.new(3, 0, 27), collection = V.new(28, 0, 4), workers = V.new(-6, 0, -20), decor = V.new(-14, 0, 8) }
local LOOK = { table = V.new(30, 3, 13.5), sell = V.new(38, 4, 38), bench = V.new(-28, 4, 46), smash = V.new(0, 3, 0), collection = V.new(46, 6, -2), workers = V.new(-10, 4, -46), decor = V.new(-38, 3, 14) }
local films = {}
for _, word in string.split(what, ",") do
	local id, to = table.unpack(string.split(word, ":"))
	saved.arcade = {}
	for _, part in { "floor", "walls", "roof", "beams", "signs", "smash", "bench", "sell", "collection", "workers", "decor" } do
		saved.arcade[part] = tonumber(to) :: number - 1
	end
	local stand, look = STAND[id] or V.new(6, 0, 30), LOOK[id] or V.new(-10, 5, -20)
	local flat = V.new(look.X - stand.X, 0, look.Z - stand.Z).Unit
	local eye = CF.lookAt(stand - flat * 12.5 + V.new(0, 8.5, 0), look)
	camera.CFrame = origin * CF.new(4000, 0, 0)
	refresh()
	Mock.step(1)
	camera.CFrame = origin * eye
	game.goTo((origin * CF.new(stand)).Position + V.new(0, 3, 0))
	for _ = 1, 360 do
		Mock.step(1 / 60)
	end
	saved.coins = 1e9
	game.toServer:FireServer("upgradeArcade", id)
	local frames = {}
	for _ = 1, math.floor(3.4 * FPS) do
		for _ = 1, 4 do -- at 15 frames a second the game would think the device is slow, and leave things out
			Mock.step(1 / 60)
		end
		camera.CFrame = origin * eye
		local list = {}
		for _, home in { plot.model, Mock.workspace:FindFirstChild("ArcadeLooks") } do
			for _, d in home:GetDescendants() do
				if d:IsA("BasePart") and math.max(d.Transparency, d.LocalTransparencyModifier) < 0.98 then
					table.insert(list, row(d))
				end
			end
		end
		table.insert(frames, list)
	end
	films[`{id}_{to}`] = { frames = frames, eye = { eye.X, eye.Y, eye.Z }, look = { look.X, look.Y, look.Z }, stand = { stand.X, stand.Y, stand.Z } }
	print(id, to, #frames, "frames", #rows, "rows", #frames[#frames], "parts")
end
fs.writeFile(out .. "/film.json", serde.encode("json", { rows = rows, films = films, fps = FPS }))
print("errors", #Mock.errors, Mock.errors[1])
process.exit(0)
