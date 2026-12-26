-- lune run tools/ui-preview/upgraded <out.json> [phone]     (from the game folder)
-- Films the window after a new rarity (UpgradeResult) for popups.mjs: the claw to Legendary, Toy Drop to
-- Epic, the Cannon and the claw to Divine. A preview, not Roblox.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("./write")

local out = process.args[1]
local phone = table.find(process.args, "phone") ~= nil
local FPS = 30
local _, client, shared = Mock.loadProject(".")
local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 1
Mock.localPlayer = player
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
local images = write.images(load, true)
for name, entry in load("ParticleIds") do
	entry.id = "rbxassetid://picture_" .. name
	images[entry.id] = `art/particles/png/{name}.png`
end
write.fonts(Mock.require(client:FindFirstChild("Theme")))
local stepTweens = require("./tweens")(Mock)

local size = if phone then { 844, 390 } else { 1280, 720 }
Mock.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(size[1], size[2])
rawget(Mock.game:GetService("UserInputService"), "_props").TouchEnabled = phone
local Hud, Tools = Mock.require(client:FindFirstChild("Hud")), load("Tools")
Mock.require(client:FindFirstChild("Fx")).play = function() end
Mock.Instance.new("PlayerGui", player)
Hud.init(function() end, function() end)
local Economy, Rules = load("Economy"), load("Rules")
local data = Rules.newData()
local stats, costs = {}, {}
for key, upgrade in Economy.Upgrades do
	stats[key] = Rules.stat(data, Economy, key)
	costs[key] = { level = 0, max = #upgrade.cost, cost = upgrade.cost[1] }
end
local state = { coins = 18358, bagValue = 312, toyBonus = 0, bagVoxels = 60, capacity = stats.bag, tier = 5, upgrades = costs, stats = stats, tiers = {},
	clawStage = 1, bag = 3, bags = 3, stash = {}, stashMax = 9, tools = {}, diceKind = 1, diceWorn = 1, diceCount = 3, plot = 1, expansion = 0, toolLevels = {}, settings = {}, won = {}, seen = {}, claimed = {}, grabs = 3,
	keepers = {}, workers = {}, crew = {}, workerRoom = 0, workerTickets = 2, workerSince = 3, workerRolls = 4, loose = 0, playing = false, toy = nil,
	store = { boosts = {}, passes = {}, purchases = {}, member = false, restricted = false, testing = false } }
for i, info in Economy.ToyTiers do
	state.tiers[i] = { rarity = info.rarity, value = info.value, playCost = 10, toys = {} }
end
Hud.setState(state)
Hud.setTool(Tools.List[1])

local gui = player:FindFirstChildOfClass("PlayerGui"):FindFirstChildOfClass("ScreenGui"):FindFirstChild("Root")
for _ = 1, 40 do
	stepTweens()
	Mock.step(0.1)
end
local frames, marks = {}, {}
local function film(seconds: number)
	for _ = 1, math.floor(seconds * FPS + 0.5) do
		stepTweens()
		-- the root's own scale is applied by popups.mjs from `still`
		local all = write.gui(gui)
		local kept = {}
		for _, child in all.children do
			if child.class ~= "UIScale" then
				table.insert(kept, child)
			end
		end
		all.children = kept
		table.insert(frames, all)
		Mock.step(1 / FPS, 1 / FPS)
	end
end
-- popups.mjs takes only the scale from `still` and draws it under the frames
local whole = write.gui(gui)
local still = { class = "Frame", BackgroundTransparency = 1, Size = { 1, 0, 1, 0 }, children = {} }
for _, child in whole.children do
	if child.class == "UIScale" then
		table.insert(still.children, child)
	end
end
for _, one in { { "claw", "claw", "4 3 5" }, { "drop", "drop", "3 3 4" }, { "cannon", "cannon", "6 3 7" }, { "divine", "claw", "6 3 7" } } do
	marks[one[1]] = #frames
	Hud.open("upgraded", { tab = one[2], item = one[3] })
	film(3)
	Hud.closePanel()
	for _ = 1, 40 do
		stepTweens()
		Mock.step(0.05)
	end
end
fs.writeFile(out, serde.encode("json", { images = images, still = still, frames = frames, marks = marks, size = size, fps = FPS }))
print(`{#frames} frames`)
