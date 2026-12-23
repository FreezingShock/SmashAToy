-- lune run tools/ui-preview/rewards <out.json> [open]     (from the game folder)
-- Every timed reward's model, shut above and open below, for render.mjs. The window's own screens are in dump
-- (ONLY=rewards), and "film" here records a chest being opened, for popups.mjs:
--   lune run tools/ui-preview/rewards <out.json> film [phone] [stage id]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("./write")

local out, mode = process.args[1], process.args[2]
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
local Rewards = load("Rewards")
local UDim2, Color3 = roblox.UDim2, roblox.Color3

if mode ~= "film" then
	local Stage = screen("RewardStage")
	local screens = {}
	local root = Mock.Instance.new("Frame")
	root.Size, root.BackgroundColor3 = UDim2.fromScale(1, 1), Color3.fromRGB(42, 35, 82)
	for i, stage in Rewards.Stages do
		local column, row = (i - 1) % 6, math.floor((i - 1) / 6)
		for _, share in { 0, 1 } do
			Stage.new(root, { Position = UDim2.fromOffset(column * 212, (row * 2 + share) * 178), Size = UDim2.fromOffset(208, 176) }, stage.id,
				{ open = share, room = if share == 1 then 1.2 else nil })
		end
	end
	screens.models = write.gui(root)
	fs.writeFile(out, serde.encode("json", { images = images, screens = screens }))
	process.exit(0)
end

-- the window with one waiting, its chest pressed, the server's answer, and the rain
local FPS = 20
local phone, wanted = false, "legendary"
for i = 3, #process.args do
	if process.args[i] == "phone" then
		phone = true
	else
		wanted = process.args[i]
	end
end
local stage, place = Rewards.get(wanted)
assert(stage, "no stage " .. wanted)
local claimed = {}
for i = 1, place - 1 do
	claimed[Rewards.Stages[i].id] = true
end
local nothing = function() end
local state = { coins = 4250, tier = 4, tools = {}, store = { boosts = {}, passes = {}, purchases = {}, member = false },
	rewards = { clock = stage.minutes * 60 + 4, claimed = claimed, ready = 1, played = 45240, brought = 2, friends = {} } }
local root = Mock.Instance.new("Frame")
root.BackgroundTransparency, root.Size = 1, UDim2.fromScale(1, 1)
local Window = screen("RewardsWindow")
local panel = Window.panel(root, phone, { send = nothing, equip = nothing, held = nothing, play = nothing, close = nothing, menu = nothing, open = nothing, warn = nothing }, "timed")
panel.draw(state)
Mock.step(2)
local frames = {}
local function film(seconds: number)
	for _ = 1, math.floor(seconds * FPS + 0.5) do
		table.insert(frames, write.gui(root))
		Mock.step(1 / FPS, 1 / FPS)
	end
end
local function press(name: string)
	for _, d in root:GetDescendants() do
		if d.Name == name then
			d.Activated:Fire()
			return
		end
	end
	error("no " .. name)
end
film(1.2)
press("Timed_" .. wanted)
film(1.4)
press("Dark")
film(0.1)
Window.opened(wanted, Rewards.rows(stage.contents, state.tier))
film(5.5)
press("TakeReward")
film(0.6)
fs.writeFile(out, serde.encode("json", { images = images, still = { class = "Frame", BackgroundTransparency = 1, Size = { 1, 0, 1, 0 }, children = {} },
	frames = frames, marks = {}, size = if phone then { 844, 390 } else { 1280, 720 }, fps = FPS }))
print(`{#frames} frames`)
