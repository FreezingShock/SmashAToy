-- lune run tools/ui-preview/loading <out.json> [phone|desktop|tablet|tall|WxH] [slow|empty] [still]     (from the game folder)
-- Films the loading screen from the first frame until it is gone, for popups.mjs. A preview, not Roblox.
-- "slow" makes each step of the loading arrive late; "empty" never sends a save.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local tweens = require("./tweens")
local write = require("./write")

local SIZES = { phone = { 844, 390 }, desktop = { 1280, 720 }, tablet = { 1024, 768 }, tall = { 390, 844 } }
local FPS = 30
local out = process.args[1]
local size, slow, empty = SIZES.desktop, false, false
for _, word in process.args do
	local w, h = word:match("^(%d+)x(%d+)$")
	size = SIZES[word] or (w and { tonumber(w), tonumber(h) }) or size
	slow, empty = slow or word == "slow", empty or word == "empty"
	if word == "still" then
		rawget(Mock.game:GetService("GuiService"), "_props").ReducedMotionEnabled = true
	end
end
local tick = tweens(Mock)
Mock.loadProject(".")
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 1
Mock.localPlayer = player
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
local screens = Mock.Instance.new("PlayerGui")
screens.Name, screens.Parent = "PlayerGui", player
Mock.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(size[1], size[2])

local storage = Mock.game:GetService("ReplicatedStorage")
local shared = storage:FindFirstChild("Shared")
local loaded = not (slow or empty)
rawget(Mock.game, "_props").IsLoaded = function()
	return loaded
end
if not loaded then
	shared.Parent = nil
end
-- seconds in, what arrives
local arrivals = if slow then { { 2, "shared" }, { 5, "loaded" }, { 9.5, "hud" }, { 11, "save" } }
	elseif empty then { { 2, "shared" }, { 5, "loaded" } }
	else { { 0.7, "hud" }, { 1, "save" } }

Mock.run(Mock.game:GetService("ReplicatedFirst"):FindFirstChild("Loading"))
local gui = screens:FindFirstChild("Loading")
local frames, marks, time = {}, {}, 0
while gui.Parent and #frames < 40 * FPS do
	for i = #arrivals, 1, -1 do
		if time >= arrivals[i][1] then
			local what = table.remove(arrivals, i)[2]
			marks[what] = #frames
			if what == "shared" then
				shared.Parent = storage
			elseif what == "loaded" then
				loaded = true
			elseif what == "hud" then
				local hud = Mock.Instance.new("ScreenGui")
				hud.Name, hud.Parent = "FactoryHud", screens
			else
				player:SetAttribute("TitleReady", true)
			end
		end
	end
	Mock.step(1 / FPS, 1 / FPS)
	tick()
	time += 1 / FPS
	if gui.Parent then
		local drawn = write.gui(gui)
		drawn.class, drawn.Size, drawn.BackgroundTransparency = "Frame", { 1, 0, 1, 0 }, 1
		for _, node in drawn.children[1].children do
			if node.class == "ViewportFrame" then
				local view = gui:FindFirstChild("Back"):FindFirstChild(node.Name)
				local a, l, d = view.Ambient, view.LightColor, view.LightDirection.Unit
				node.lamp = { { a.R, a.G, a.B }, { l.R, l.G, l.B }, { d.X, d.Y, d.Z } }
			end
		end
		table.insert(frames, drawn)
	end
end
fs.writeFile(out, serde.encode("json", { images = {}, still = { class = "Frame", BackgroundTransparency = 1, Size = { 1, 0, 1, 0 }, children = {} },
	frames = frames, marks = marks, size = size, fps = FPS }))
print(`{#frames} frames, {time} seconds`)
