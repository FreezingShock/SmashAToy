-- lune run tools/ui-preview/first_round <out folder> [phone]     (from the game folder)
-- A new player's first two rounds, played for real on the test engine, with a picture at every step:
-- ui.json for render.mjs and <step>.world.json for world.mjs, which draws what is behind it.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Arcade = require("../../tests/arcade")
local Mock = require("../../tests/mock")
local write = require("./write")

local out, phone = process.args[1], process.args[2] == "phone"
local V, CF = roblox.Vector3.new, roblox.CFrame
local W, H = if phone then 844 else 1280, if phone then 390 else 720
fs.writeDir(out)

-- a real new player, not the empty one the suites count from
local Economy = Mock.require(Arcade.shared:FindFirstChild("Economy"))
for key, value in Mock.newPlayer do
	Economy.Start[key] = value
end
local Enum = roblox.Enum
local camera = Mock.workspace.CurrentCamera
camera.ViewportSize = roblox.Vector2.new(W, H)
if phone then
	rawget(Mock.game:GetService("UserInputService"), "_props").TouchEnabled = true
end
local images = write.images(function(name)
	return Mock.require(Arcade.shared:FindFirstChild(name))
end, true)

local game = Arcade.start()
game.enter()
Mock.require(Arcade.client:FindFirstChild("Settings")).set("guide", 1)
Mock.step(6, 0.1)
local Hud = Mock.require(Arcade.client:FindFirstChild("Hud"))
local Builds = Arcade.load("Builds")
local Sessions = Mock.require(Arcade.server:FindFirstChild("Sessions"))
local session = Sessions.all[game.player]
local screens = {}

-- the test engine lays nothing out, so the buttons the hand may point at are told where they are
local function place()
	local root, _, scaler = Hud.stage()
	local wide, high = W / scaler.Scale, H / scaler.Scale
	local function box(gui: any): (number, number, number, number)
		if gui == root or not gui or not gui.Parent then
			return 0, 0, wide, high
		end
		if not gui:IsA("GuiObject") then
			return box(gui.Parent)
		end
		local x, y, w, h = box(gui.Parent)
		local size, at, anchor = gui.Size, gui.Position, gui.AnchorPoint
		local width, height = w * size.X.Scale + size.X.Offset, h * size.Y.Scale + size.Y.Offset
		return x + w * at.X.Scale + at.X.Offset - width * anchor.X, y + h * at.Y.Scale + at.Y.Offset - height * anchor.Y, width, height
	end
	for _, d in root:GetDescendants() do
		if d.Name == "QuestButton" or d.Name == "Buy" then
			local x, y, w, h = box(d)
			rawget(d, "_props").AbsolutePosition = roblox.Vector2.new(x * scaler.Scale, y * scaler.Scale)
			rawget(d, "_props").AbsoluteSize = roblox.Vector2.new(w * scaler.Scale, h * scaler.Scale)
		end
	end
end

local function shot(name: string, look: any?)
	local body = game.rootPart.Position
	local goal = Hud.goal()
	local to = look or (goal and goal.spot) or game.find("PadTop").Position
	local flat = V(to.X - body.X, 0, to.Z - body.Z)
	flat = if flat.Magnitude > 1 then flat.Unit else V(0, 0, -1)
	local eye = body - flat * 10 + V(0, 21, 0)
	camera.CFrame = CF.lookAt(eye, body + flat * 8 + V(0, 1, 0))
	Mock.step(1, 0.1)
	place()
	Mock.step(1.5, 0.1)
	place()
	Mock.step(0.1, 0.1)
	local root = Hud.stage()
	local screen = write.gui(root.Parent)
	screen.BackgroundTransparency = 1
	screens[name .. (if phone then "-phone" else "")] = screen
	local lens = write.round({ camera.CFrame:GetComponents() })
	fs.writeFile(`{out}/{name}{if phone then "-phone" else ""}.world.json`, serde.encode("json", {
		parts = write.world(Mock.workspace, { at = body, far = 110 }),
		spots = { { name = name .. (if phone then "-phone" else ""), from = lens, to = lens, fov = 70, view = { W, H } } },
	}))
	local state = game.last.state
	local g = Hud.goal()
	print(name, "coins", state.coins, "goal", g and g.kind, g and g.target)
end

local function walk(to: any)
	game.goTo(to)
	Mock.step(1, 0.1)
end

shot("1-smash")
game.smashAll()
Mock.step(6, 0.1)
shot("2-sell")
walk(game.find("SellPoint").Position)
Mock.step(6, 0.1)
local plot = session.plot.index or game.last.state.plot
shot("3-build")
walk(Builds.spot(game.last.state.plot, "claw"))
Mock.step(8, 0.1)
shot("4-win")
local had = session.data.coins
camera.CameraType = Enum.CameraType.Custom
local played, why = pcall(game.play, 1) -- its own checks are for the suites
if not played then
	print("claw:", why)
end
local purse = had - Economy.ToyTiers[1].playCost
session.data.coins, session.dirty = purse, true -- the test's player tops up the purse
Mock.step(12, 0.1)
for _ = 1, 40 do
	local reveal
	for _, d in game.gui:GetDescendants() do
		if d.Name == "Opening" then
			reveal = d
		end
	end
	if not reveal then
		break
	end
	reveal:FindFirstChild("Dark").Activated:Fire()
	Mock.step(0.5, 0.1)
end
Mock.step(4, 0.1)
shot("5-after-win")
game.smashAll()
Mock.step(6, 0.1)
session.data.coins, session.dirty = purse, true
Mock.step(0.5, 0.1)
shot("6-sell-again")
walk(game.find("SellPoint").Position)
session.data.sold = true
local sell = game.find("SellPoint")
if session.data.bagValue >= 1 then
	Mock.require(Arcade.server:FindFirstChild("Sales")).sell(session, sell.Position)
end
Mock.step(8, 0.1)
shot("7-upgrade")
walk(game.find("ClawStand"):GetPivot().Position + V(0, 0, 4))
Mock.step(1, 0.1)
shot("8-at-sign", game.find("ClawStand"):GetPivot().Position)
for _, d in game.gui:GetDescendants() do
	if d.Name == "QuestButton" then
		d.Activated:Fire()
	end
end
Mock.step(2, 0.1)
shot("9-buy")
fs.writeFile(`{out}/ui{if phone then "-phone" else ""}.json`, serde.encode("json", { images = images, screens = screens }))
for _, warning in Mock.warnings do
	print("warning: " .. warning)
end
for _, err in Mock.errors do
	print("error: " .. tostring(err))
end
process.exit(0)
