-- lune run tools/ui-preview/spectate <out folder>
-- Another player's plays as a visitor in their Arcade sees them, from the running game: the claw, Toy Drop, Toy
-- Cannon, and each prize held up. Then
--   node tools/ui-preview/trail.mjs <out> 0,1,2,3,4,5
--   node tools/ui-preview/render.mjs <out>/screens.json <out>/seen "" <out> 1    with the sign over the head
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Arcade = require("../../tests/arcade")
local Mock = require("../../tests/mock")
local saves = require("../../tests/saves")
local write = require("./write")
local V, CF = roblox.Vector3, roblox.CFrame

local out = process.args[1]
local size = { 1280, 720 }
local camera = Mock.workspace.CurrentCamera
camera.ViewportSize = roblox.Vector2.new(size[1], size[2])
local images = write.images(Arcade.load, true)
local Rules, Config = Arcade.load("Rules"), Arcade.load("Config")
saves.put(7, { Data = { version = Rules.VERSION, coins = 1e9, starter = true, tier = 7, dropTier = 3, cannonTier = 5, grabs = 9, wins = 9, won = { burger_frog = 1 }, upgrades = {}, tools = {}, capsules = 3, fuses = 3 },
	MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
local game = Arcade.start()
game.enter()
Mock.require(Arcade.client:FindFirstChild("Pace")).light = function()
	return false
end
local Spectate = Mock.require(Arcade.client:FindFirstChild("Spectate"))

local mia = Mock.Instance.new("Player")
rawget(mia, "_props").UserId = 7
mia.Name, mia.DisplayName = "Mia", "Mia"
Mock.Instance.new("PlayerGui", mia)
Mock.Instance.new("Backpack", mia)
local body = Mock.Instance.new("Model", Mock.workspace)
local root = Mock.Instance.new("Part", body)
root.Name = "HumanoidRootPart"
Mock.Instance.new("Part", body).Name = "Head"
Mock.Instance.new("Humanoid", body)
mia.Character = body
mia.Parent = game.players
game.players.PlayerAdded:Fire(mia)
Mock.step(1)
local her = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[mia]
local plot = her.plot
local function says(kind: string, payload: any?)
	game.toServer.OnServerEvent:Fire(mia, kind, payload)
end
local function shown(): any
	return Spectate.drawn()[1]
end

local frames, screens = {}, {}
local function add(parts: { any }, at: any, big: any, color: { number }, material: string, shape: string?, t: number?)
	table.insert(parts, { cf = write.round({ at:GetComponents() }), size = write.round({ big.X, big.Y, big.Z }), color = color, m = material, s = shape, t = t })
end
local function collect(parts: { any }, from: any)
	for _, d in from:GetDescendants() do
		if d:IsA("BasePart") and d.Color and math.max(d.Transparency or 0, d.LocalTransparencyModifier or 0) < 0.9 then
			add(parts, d.CFrame, d.Size, write.round({ d.Color.R * 255, d.Color.G * 255, d.Color.B * 255 }), d.Material.Name, d.Shape and d.Shape.Name, d.Transparency)
		end
	end
end
-- a stand-in for Mia, her arms up while she holds a prize
local function person(parts: { any }, up: boolean)
	local at = root.CFrame * CF.new(0, -3, 0)
	local arm = if up then 4.6 else 3
	for _, one in { { 0, 3, 2, 2, 1, 230, 80, 150 }, { -0.5, 1, 0.95, 2, 1, 60, 60, 110 }, { 0.5, 1, 0.95, 2, 1, 60, 60, 110 }, { -1.5, arm, 0.95, 2, 1, 240, 200, 160 },
		{ 1.5, arm, 0.95, 2, 1, 240, 200, 160 }, { 0, 4.6, 1.2, 1.2, 1.2, 240, 200, 160 } } do
		add(parts, at * CF.new(one[1], one[2], 0), V.new(one[3], one[4], one[5]), { one[6], one[7], one[8] }, "Plastic")
	end
end
local eye
local function shoot(name: string)
	camera.CFrame = eye
	Mock.step(1 / 60)
	local parts = {}
	collect(parts, plot.model)
	collect(parts, Mock.workspace:FindFirstChild("Spectate"))
	person(parts, shown() ~= nil and shown().prize ~= nil)
	table.insert(frames, { parts = parts, camera = write.round({ eye:GetComponents() }), fov = 70 })
	local node = { class = "Frame", BackgroundTransparency = 1, Size = { 1, 0, 1, 0 }, Position = { 0, 0, 0, 0 }, children = {} }
	local slope = math.tan(math.rad(35))
	for _, gui in Mock.workspace:GetDescendants() do
		if gui.Name == "ShowSign" then
			local p = eye:PointToObjectSpace(gui.Parent.Position + gui.StudsOffsetWorldSpace)
			local one = size[2] / 2 / slope / -p.Z -- pixels in a stud there
			local wide, high = gui.Size.X.Scale * one + gui.Size.X.Offset, gui.Size.Y.Scale * one + gui.Size.Y.Offset
			gui.Page.UIScale.Scale = high / gui.Page.Size.Y.Offset
			local children = {}
			for _, child in gui:GetChildren() do
				table.insert(children, write.gui(child))
			end
			table.insert(node.children, { class = "Frame", BackgroundTransparency = 1, Size = { 0, wide, 0, high },
				Position = { 0, size[1] / 2 + p.X * one - wide / 2, 0, size[2] / 2 - p.Y * one - high / 2 }, children = children })
		end
	end
	screens[`f-{string.format("%03d", #frames - 1)}`] = node
	print(#frames - 1, name, #parts)
end
local function visit(model: any)
	local at = model:GetAttribute("Origin")
	root.CFrame = at * CF.new(5, 3, 9)
	game.rootPart.CFrame = at * CF.new(9, 3, 19)
	eye = CF.lookAt(at * V.new(11, 9, 25), at * V.new(1, 7, 2))
	camera.CFrame = eye
	her.data.stash, her.game = {}, nil
	Mock.step(1.5)
end
local function prize(name: string)
	local finish = Mock.now + 10
	while not (shown() and shown().prize) and Mock.now < finish do
		Mock.step(1 / 30)
	end
	Mock.step(Config.Spectate.Hold + 0.5)
	shoot(name)
	says("seen")
	Mock.step(4)
end

visit(plot.machine)
says("play", her.data.tier)
Mock.step(1)
says("peek", { toy = 6 })
Mock.step(1.5)
says("drop", { toy = 6, time = Mock.workspace:GetServerTimeNow() })
Mock.step(1.2)
says("settle")
while not shown().g.held do
	Mock.step(1 / 30)
end
Mock.step(1.1)
shoot("the claw lifts her toy")
prize("she holds it up")

visit(plot.drop)
says("dropPlay")
Mock.step(1)
says("dropStop", { time = Mock.workspace:GetServerTimeNow() })
Mock.step(4)
says("dropLand", { nudges = { 0, 0, 0, 0, 0, 0, 0, 0 } })
Mock.step(1.2)
shoot("the capsule falls")
prize("its toy")

visit(plot.cannon)
says("cannonPlay")
Mock.step(1)
says("cannonRoll")
Mock.step(4.5)
says("peek", { yaw = 0.25 })
Mock.step(1)
says("cannonFire", { time = Mock.workspace:GetServerTimeNow(), yaw = 0.25, held = 0.5 })
Mock.step(0.45)
shoot("a shot")

local ground = {}
add(ground, CF.new(0, -30, 0), V.new(1, 1, 1), { 20, 20, 40 }, "Plastic") -- a list may not be empty
fs.writeDir(out)
fs.writeFile(out .. "/film.json", serde.encode("json", { frames = frames, fps = 1, view = size }))
fs.writeFile(out .. "/world.json", serde.encode("json", { parts = ground, spots = {} }))
fs.writeFile(out .. "/screens.json", serde.encode("json", { images = images, screens = screens }))
print(#Mock.errors, Mock.errors[1])
process.exit(0)
