-- lune run tools/ui-preview/sell_sign <out folder> [phone]     then: node tools/ui-preview/world.mjs <out>/world.json <out>
-- and node tools/ui-preview/render.mjs <out>/ui.json <out>/ui "" <out> 1, which lays the screen over the places (W=844 H=390
-- in front of the first for a phone). The sign over the sell stand (client/SellSign) from across the Arcade to right at it:
-- with free instant sells left, unrolling, with the pass, when they have just run out, and plain.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Arcade = require("../../tests/arcade")
local Mock = require("../../tests/mock")
local write = require("./write")
local V, CF, V2, UDim2 = roblox.Vector3, roblox.CFrame, roblox.Vector2, roblox.UDim2

local folder, phone = process.args[1], process.args[2] == "phone"
local images = write.images(function(name)
	return Mock.require(Arcade.shared:FindFirstChild(name))
end, true)
local game = Arcade.start()
game.enter()
local client = Arcade.client
local Hud, Camera = Mock.require(client:FindFirstChild("Hud")), Mock.workspace.CurrentCamera
local service = Mock.game:GetService("ProximityPromptService")
local size = if phone then V2.new(844, 390) else V2.new(1280, 720)
local device = rawget(Mock.game:GetService("UserInputService"), "_props")
device.TouchEnabled, device.KeyboardEnabled = phone, not phone
Camera.ViewportSize = V2.new(1000, 500)
Hud.resize()
Camera.ViewportSize = size
Hud.resize()

local session: any = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[game.player]
session.data.sold, session.data.grabs, session.data.won = true, 6, { sir_quackers = 6 }
session.filming = true -- the walk up sells nothing, so the pictures stay as they are set
local point = game.find("SellPoint")
local out = point.Parent:GetAttribute("Origin"):VectorToWorldSpace(V.new(0, 0, 1))
local screenRoot = game.gui.FactoryHud.Root
local factor = screenRoot:FindFirstChildOfClass("UIScale").Scale
local TALL = 2 * math.tan(math.rad(35))

local screens, spots = {}, {}
local function shoot(name: string, studs: number, seconds: number, inReach: boolean, beside: number?)
	local away = CF.fromAxisAngle(V.yAxis, math.rad(beside or 0)):VectorToWorldSpace(out) -- round the smash pad
	local body = V.new(point.Position.X, 3, point.Position.Z) + away * studs
	game.rootPart.CFrame = CF.new(body)
	local eye = body + away * 12.5 + V.new(0, 7, 0)
	Camera.CFrame = CF.lookAt(eye, eye - away * 14 - V.new(0, 3, 0))
	for _, prompt in { point.Talk, point.Sell } do
		local kind = roblox.Enum.ProximityPromptInputType[if phone then "Touch" else "Keyboard"]
		if inReach then
			service.PromptShown:Fire(prompt, kind)
		else
			service.PromptHidden:Fire(prompt)
		end
	end
	for _ = 1, math.round(seconds * 60) do
		Mock.step(1 / 60, 1 / 60)
	end
	local key = if phone then name .. "-phone" else name
	local screen = write.gui(screenRoot)
	for _, view in game.gui:GetChildren() do
		if view.Name == "Prompt" and view.Adornee == point and view.Card.Visible then
			local at = Camera.CFrame:PointToObjectSpace(point.Position + view.StudsOffsetWorldSpace)
			local x, y = size.X / 2 + at.X / -at.Z * size.Y / TALL, size.Y / 2 - at.Y / -at.Z * size.Y / TALL
			local spot = Mock.Instance.new("Frame")
			spot.BackgroundTransparency, spot.AnchorPoint, spot.ZIndex = 1, V2.new(0.5, 0.5), -5
			spot.Position, spot.Size = UDim2.fromOffset(x / factor, y / factor), UDim2.fromOffset(620, 620)
			local scale = Mock.Instance.new("UIScale", spot)
			scale.Scale = 1 / factor
			local node, inner = write.gui(spot), write.gui(view)
			inner.class, inner.Size, inner.Position, inner.BackgroundTransparency = "Frame", { 1, 0, 1, 0 }, { 0, 0, 0, 0 }, 1
			table.insert(node.children, inner)
			table.insert(screen.children, 1, node)
		end
	end
	screens[key] = screen
	local at = write.round({ Camera.CFrame:GetComponents() })
	table.insert(spots, { name = key, from = at, to = at, fov = 70, view = { size.X, size.Y } })
end
local function set(used: number, pass: boolean, taught: boolean)
	session.data.instantSells, session.data.soldByHand = used, taught
	session.passes.sell_instantly = pass or nil
	session.dirty = true
	Mock.step(0.4)
end

session.data.offered.sell_instantly = nil
Mock.step(8, 0.1) -- the welcome is over
set(3, false, false)
shoot("1-far", 36, 1.5, false, -30)
shoot("2-middle", 20, 1.5, false)
shoot("3-opening", 8.5, 0.18, true)
shoot("4-near", 7, 1.5, true)
set(10, false, false)
shoot("5-used-up", 20, 3, false)
Mock.step(0.5)
Hud.closePanel()
session.data.offered.sell_instantly = true
for _, button in game.gui:GetDescendants() do
	if button.ClassName == "TextButton" and button:FindFirstChild("Label", true) and button:FindFirstChild("Label", true).Text == "NO THANKS" then
		button.Activated:Fire()
	end
end
shoot("5b-press", 20, 1.5, false)
set(10, false, true)
shoot("6-plain", 20, 1.5, false)
shoot("7-plain-near", 7, 1.5, true)
set(10, true, true)
shoot("8-pass-near", 7, 1.5, true)
fs.writeDir(folder)
fs.writeFile(folder .. "/ui.json", serde.encode("json", { images = images, screens = screens }))
fs.writeFile(folder .. "/world.json", serde.encode("json", { parts = write.world(Mock.workspace), spots = spots }))
print(#spots, "pictures")
process.exit(0)
