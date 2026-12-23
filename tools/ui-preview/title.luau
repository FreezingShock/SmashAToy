-- lune run tools/ui-preview/title <out.json> [phone]     (from the game folder)
-- Films the title screen making way for a window and coming back, for popups.mjs. A preview, not Roblox.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local tweens = require("./tweens")
local write = require("./write")

local out, phone = process.args[1], process.args[2] == "phone"
local FPS = 30
local tick = tweens(Mock)
local _, client, shared = Mock.loadProject(".")
local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local function screen(name: string)
	return Mock.require(client:FindFirstChild(name))
end
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 1
Mock.localPlayer = player
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
local images = write.images(load, true)
rawget(Mock.game:GetService("UserInputService"), "_props").TouchEnabled = phone
screen("Fx").play = function() end
write.fonts(screen("Theme"))

local size = if phone then { 844, 390 } else { 1280, 720 }
Mock.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(size[1], size[2])
local Anim = screen("Anim")
local root = Mock.Instance.new("Frame")
root.BackgroundTransparency, root.Size = 1, roblox.UDim2.fromScale(1, 1)
local nothing = function() end
local _, controls = screen("Menu").build(root, phone, nothing)
controls.update({ coins = 4250 }, 3, 1)
controls.screen.fade.BackgroundTransparency = 1
controls.screen.stop(3, 6, "THE BIG SMASH")

local frames, marks = {}, {}
local function film(seconds: number)
	for _ = 1, math.floor(seconds * FPS + 0.5) do
		table.insert(frames, write.gui(root))
		Mock.step(1 / FPS, 1 / FPS)
		tick()
	end
end
for _ = 1, 90 do -- the title's own entrance
	Mock.step(1 / FPS, 1 / FPS)
	tick()
end
film(0.8)
-- the same calls Hud.open and Hud.closePanel make
marks.open = #frames
controls.show(false)
local panel = screen("TitlePages").howto(root, phone, { close = nothing, open = nothing } :: any)
panel.root.ZIndex = 30
Anim.open(panel.root, { from = 0.6, rise = 60, seconds = 0.34 })
film(1.6)
marks.close = #frames
Anim.close(panel.root)
controls.show(true)
film(1.2)
fs.writeFile(out, serde.encode("json", { images = images, still = { class = "Frame", BackgroundTransparency = 1, Size = { 1, 0, 1, 0 }, children = {} },
	frames = frames, marks = marks, size = size, fps = FPS }))
print(`{#frames} frames`)
