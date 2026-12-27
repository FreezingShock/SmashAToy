-- lune run tools/tycoon/live <out folder> [phone]     (from the game folder)
-- The build buttons as the game itself runs them, server and client, seen by a player: the three states of
-- a button, a new player's arrival and a machine building itself. Then
--   node tools/ui-preview/trail.mjs <out> 0,1,2 (any numbers it printed)    the Arcade
--   (phone: for f in <out>/f-*.jpg; do mv $f ${f%.jpg}-phone.jpg; done)
--   node tools/ui-preview/render.mjs <out>/screens.json <out>/seen "" <out> 1    with the screen over it
-- Signs on the walls and Roblox's own shadows are left out.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local Arcade = require("../../tests/arcade")
local write = require("../ui-preview/write")
local V, CF = roblox.Vector3, roblox.CFrame

local out, phone = process.args[1], process.args[2] == "phone"
local size = if phone then { 844, 390 } else { 1280, 720 }
local input = rawget(Mock.game:GetService("UserInputService"), "_props")
Mock.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(size[1], size[2])
input.TouchEnabled, input.KeyboardEnabled = phone, not phone
local function load(name: string)
	return Mock.require(Arcade.shared:FindFirstChild(name))
end
local images = write.images(load, true)
load("Economy").Start.built = Mock.newPlayer.built
load("Economy").Start.coins = 50
local Builds, BuildIcons = load("Builds"), load("BuildIcons")

local game = Arcade.start()
local plot, session = game.plot, Mock.require(Arcade.server:FindFirstChild("Sessions")).all[game.player]
local Hud = Mock.require(Arcade.client:FindFirstChild("Hud"))
local origin, camera = session.plot.origin, Mock.workspace.CurrentCamera

local function number(c: any): { number }
	return write.round({ c.R * 255, c.G * 255, c.B * 255 })
end
local function add(parts: { any }, at: any, big: any, color: { number }, material: string, shape: string?, t: number?)
	table.insert(parts, { cf = write.round({ at:GetComponents() }), size = write.round({ big.X, big.Y, big.Z }), color = color, m = material, s = shape, t = t })
end
local function collect(parts: { any }, from: any)
	for _, d in from:GetDescendants() do
		if d:IsA("BasePart") and d.Color and math.max(d.Transparency or 0, d.LocalTransparencyModifier or 0) < 0.9 then
			add(parts, d.CFrame, d.Size, number(d.Color), d.Material.Name, d.Shape and d.Shape.Name, d.Transparency)
		elseif d.Name == "Picture" and d.ClassName == "SurfaceGui" then
			-- the white picture on a cap, as the thin blocks it looks like
			local face = d.Parent
			local cell = face.Size.X / 14
			for layer, grow in { 1, 0 } do
				for _, run in BuildIcons.runs(d:GetAttribute("Icon")) do
					add(parts, face.CFrame * CF.new((run.x + run.wide / 2 - 6) * cell, layer * 0.02, (run.y - 5.5) * cell),
						V.new((run.wide + grow) * cell, 0.02, (1 + grow) * cell), if layer == 1 then { 14, 11, 31 } else { 255, 255, 255 }, "Neon")
				end
			end
		end
	end
end
-- who is looking
local function player(parts: { any }, at: any)
	for _, one in { { 0, 2, 0, 2, 2, 1, 60, 120, 220 }, { -0.5, 0, 0, 0.95, 2, 1, 40, 52, 90 }, { 0.5, 0, 0, 0.95, 2, 1, 40, 52, 90 }, { -1.5, 2, 0, 0.95, 2, 1, 240, 200, 160 },
		{ 1.5, 2, 0, 0.95, 2, 1, 240, 200, 160 }, { 0, 3.6, 0, 1.2, 1.2, 1.2, 240, 200, 160 } } do
		add(parts, at * CF.new(one[1], one[2] + 1, one[3]), V.new(one[4], one[5], one[6]), { one[7], one[8], one[9] }, "Plastic")
	end
end

local frames, screens = {}, {}
local function shoot(name: string, eye: any, stand: any)
	camera.CFrame = eye
	Mock.step(1 / 60) -- the signs are sized for this view
	camera.CFrame = eye
	local parts = {}
	collect(parts, plot)
	local folder = Mock.workspace:FindFirstChild("BuildButtons")
	if folder then
		collect(parts, folder)
	end
	player(parts, stand)
	table.insert(frames, { parts = parts, camera = write.round({ eye:GetComponents() }), fov = 70 })
	local root = Hud.stage()
	local node = write.gui(root)
	local slope = math.tan(math.rad(35))
	for _, gui in game.gui:GetChildren() do
		if gui.Name == "BuildSign" and gui.Enabled then
			local p = eye:PointToObjectSpace(gui.Adornee.Position + gui.StudsOffsetWorldSpace)
			if p.Z < 0 then
				local x, y = size[1] / 2 + p.X / -p.Z / slope * size[2] / 2, size[2] / 2 - p.Y / -p.Z / slope * size[2] / 2
				table.insert(node.children, 1, { class = "Frame", BackgroundTransparency = 1, Size = { 0, 324, 0, 260 }, Position = { 0, x - 162, 0, y - 260 * (gui.SizeOffset.Y + 0.5) }, ZIndex = -5,
					children = { write.gui(gui:FindFirstChild("Card")) } })
			end
		end
	end
	screens[`f-{string.format("%03d", #frames - 1)}{if phone then "-phone" else ""}`] = node
	print(#frames - 1, name, #parts)
end

-- stands `back` studs in front of a button, looking over its shoulder at it
local function view(id: string, back: number, side: number, up: number, off: number?): (any, any)
	local at = Builds.get(id).at
	local spot = V.new(at[1], 0, at[2])
	local away = (V.new(0, 0, 4) - spot).Unit
	local across = V.new(-away.Z, 0, away.X)
	local stand = spot + away * (off or 6) - across * 4.5
	local eye = spot + away * back + across * side + V.new(0, up, 0)
	return origin * CF.lookAt(eye, spot + V.new(0, 3, 0)), origin * CF.lookAt(stand, spot)
end
local function go(stand: any)
	game.goTo(stand.Position + V.new(0, 1, 0))
end
local function have(...: string)
	for _, id in { ... } do
		session.data.built[id] = true
	end
	Mock.require(Arcade.server:FindFirstChild("Room")).refresh(session)
	session.dirty = true
end
local function coins(n: number)
	session.data.coins = n
	session.dirty = true
	Mock.step(1)
end

game.buttonNamed("^ PLAY$").Activated:Fire()
local wide = origin * CF.lookAt(V.new(20, 17, -22), V.new(-4, 2, 26))
local home = origin * CF.new(0, 0, 4)
go(home)
Mock.step(1.9)
shoot("arrival, the smash zone going up", wide, home)
Mock.step(7)
shoot("arrival, the first button", wide, home)

local eye, stand = view("claw", 15, 3, 8)
go(stand)
Mock.step(1)
shoot("claw, ready", eye, stand)
go(origin * CF.new(-33.5, 1, 27))
Mock.step(0.35)
shoot("claw, pressed", eye, origin * CF.new(-33.5, 1.2, 27))
for _, t in { 1.4, 0.9, 0.9, 0.6, 1.2 } do
	Mock.step(t)
	shoot("claw, building", eye, stand)
end
go(stand)
Mock.step(4)

eye = origin * CF.lookAt(V.new(-18, 9, -10), V.new(-24.5, 3, 36.5))
go(origin * CF.new(-16, 0, -2))
Mock.step(1.5)
shoot("two in line", eye, origin * CF.new(-16, 0, -2))
have("rail", "bench", "bags", "buyer")
coins(500)
Mock.step(7)
eye, stand = view("shelves", 16, 3, 8)
go(stand)
Mock.step(1)
shoot("green", eye, stand)
for _, one in { { "far", 44 }, { "closer", 24 }, { "right by it", 9 } } do
	local at, by = view("shelves", one[2] + 6, 1, 9, one[2])
	go(by)
	Mock.step(1.5)
	shoot(`green, {one[1]}`, at, by)
end
coins(24)
for _, one in { { "far", 44 }, { "closer", 24 }, { "right by it", 9 } } do
	local at, by = view("shelves", one[2] + 6, 1, 9, one[2])
	go(by)
	Mock.step(1.5)
	shoot(`red, {one[1]}`, at, by)
end
go(stand)
Mock.step(1)
shoot("red", eye, stand)
have("shelves", "drop", "plants", "chute", "charms", "art", "trim", "zone1")
coins(2000)
go(home)
Mock.step(9)
eye, stand = view("arch", 15, -3, 8)
go(stand)
Mock.step(1)
eye = eye * CF.new(0, 1.5, 0)
shoot("gold", eye, stand)
-- one billboard at its three sizes
for _, one in { { "far", 44 }, { "closer", 24 }, { "right by it", 10 } } do
	eye, stand = view("arch", one[2] + 6, -1, 9, one[2])
	go(stand)
	Mock.step(1.5)
	shoot(`arch, {one[1]}`, eye, stand)
end
local overview = origin * CF.lookAt(V.new(26, 22, -34), V.new(-6, 0, 14))
shoot("everything on the floor", overview, stand)

local hall = {}
for _, p in Mock.workspace.Factories:GetChildren() do
	if not string.match(p.Name, "^Plot") then
		for _, one in write.world(p) do
			table.insert(hall, one)
		end
	end
end
fs.writeDir(out)
fs.writeFile(out .. "/film.json", serde.encode("json", { frames = frames, fps = 1, view = size }))
fs.writeFile(out .. "/world.json", serde.encode("json", { parts = hall, spots = {} }))
fs.writeFile(out .. "/screens.json", serde.encode("json", { images = images, screens = screens }))
print(#Mock.errors, Mock.errors[1])
process.exit(0)
