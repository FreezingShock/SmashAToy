-- lune run tools/ui-preview/healthbar <out.json> [phone] [plain] [font set]     (from the game folder)
-- Films the toy's health bar arriving, taking a hit and leaving, for popups.mjs. A preview, not Roblox.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("./write")

local out = process.args[1]
local phone, plain = table.find(process.args, "phone") ~= nil, table.find(process.args, "plain") ~= nil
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
if plain then
	for _, name in { "notice", "stripes", "seal", "badges", "badges_face", "marquee", "marquee_a", "marquee_b" } do
		load("ArtIds")[name] = 0
	end
end
for name, entry in load("ParticleIds") do
	entry.id = "rbxassetid://picture_" .. name
	images[entry.id] = `art/particles/png/{name}.png`
end

write.fonts(Mock.require(client:FindFirstChild("Theme")), if table.find({ "phone", "plain" }, process.args[#process.args]) or #process.args < 2 then nil else process.args[#process.args])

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
local state = { coins = 6200, bagValue = 312, toyBonus = 0, bagVoxels = 60, capacity = stats.bag, tier = 1, upgrades = costs, stats = stats, tiers = {},
	bag = 3, bags = 3, stash = {}, stashMax = 9, tools = { nunchucks = true, bat = true }, diceKind = 1, diceWorn = 1, diceCount = 3, toolLevels = {}, settings = {}, won = {}, seen = {}, claimed = {}, grabs = 3, keepers = {}, expansion = 0, plot = 1, clawStage = 0,
	workers = {}, crew = {}, workerRoom = 0, workerTickets = 2, workerSince = 3, workerRolls = 4, loose = 0, playing = false, toy = { id = "biscuit_bot", name = "Biscuit Bot", rarity = "Common", left = 600, total = 1000 },
	store = { boosts = {}, passes = {}, purchases = {}, member = false, restricted = false, testing = false } }
for i, info in Economy.ToyTiers do
	state.tiers[i] = { rarity = info.rarity, value = info.value, playCost = 10, toys = {} }
end
Hud.setState(state)
Hud.setTool(Tools.List[1])
Hud.open("items")
Hud.closePanel()

local gui = player:FindFirstChildOfClass("PlayerGui"):FindFirstChildOfClass("ScreenGui"):FindFirstChild("Root")
local holder = gui:FindFirstChild("NearPad", true)
local frames, marks = {}, {}
local function film(seconds: number)
	for _ = 1, math.floor(seconds * FPS + 0.5) do
		stepTweens()
		table.insert(frames, write.gui(holder))
		Mock.step(1 / FPS, 1 / FPS)
	end
end
local function mark(name: string)
	marks[name] = #frames
end
local toy = state.toy
toy.trait, toy.size, toy.power, toy.rarity = "golden", "huge", 1250, "Legendary"
local function show(on: boolean)
	state.toy = if on then toy else nil
	state.stash = { table.clone(toy), table.clone(toy) }
	Hud.setState(state)
end
show(false)
for _ = 1, 40 do
	stepTweens()
	Mock.step(0.1)
end
local still = write.gui(gui)
mark("in")
show(true)
Hud.meter(0.62)
film(1.6)
mark("hit")
toy.left = 380
show(true)
film(0.9)
-- broken, with the next toy landing right after
local function breaks(name: string)
	Hud.smashed({ sub = `{name}: grab the Core`, core = true, toy = toy.id, name = name, rarity = toy.rarity, trait = toy.trait, size = toy.size })
end
mark("smash")
breaks(toy.name)
film(0.3)
mark("next")
toy = table.clone(toy)
toy.id, toy.name, toy.rarity, toy.trait, toy.size, toy.left = "burger_frog", "Burger Frog", "Rare", nil, nil, 1000
show(true)
film(1.6)
-- broken again, with nothing waiting
mark("last")
breaks(toy.name)
state.toy, state.stash = nil, {}
Hud.setState(state)
film(3.6)
mark("out")
fs.writeFile(out, serde.encode("json", { images = images, still = still, frames = frames, marks = marks, size = size, fps = FPS }))
print(`{#frames} frames`)
