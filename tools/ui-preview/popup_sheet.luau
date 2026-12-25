-- lune run tools/ui-preview/popup_sheet <out.json> [phone] [plain] [font set]     (from the game folder)
-- "plain" leaves the pop-ups' own pictures out, as before their upload.
-- Films the pop-ups over the HUD, from the game's own code, for popups.mjs: one still of each pop-up. A preview, not Roblox.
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
	bag = 3, bags = 3, stash = {}, stashMax = 9, tools = { nunchucks = true, bat = true }, diceKind = 1, diceWorn = 1, diceCount = 3, toolLevels = {}, settings = {}, won = {}, seen = {}, claimed = {}, grabs = 3,
	workers = {}, crew = {}, workerRoom = 0, workerTickets = 2, workerSince = 3, workerRolls = 4, loose = 0, keepers = {}, expansion = 0, clawStage = 1, playing = false, toy = { id = "biscuit_bot", name = "Biscuit Bot", rarity = "Common", left = 600, total = 1000 },
	store = { boosts = {}, passes = {}, purchases = {}, member = false, restricted = false, testing = false } }
for i, info in Economy.ToyTiers do
	state.tiers[i] = { rarity = info.rarity, value = info.value, playCost = 10, toys = {} }
end
Hud.setState(state)
Hud.setTool(Tools.List[1])
Hud.open("items")
Hud.closePanel()
Hud.closeMenu()

local frames, marks, still = {}, {}, nil
local gui = player:FindFirstChildOfClass("PlayerGui"):FindFirstChildOfClass("ScreenGui"):FindFirstChild("Root")
local Popups = Mock.require(client:FindFirstChild("Popups"))
local function layer(): any
	for _, d in gui:GetDescendants() do
		if d.Name == "Popups" then
			return d
		end
	end
	error("no pop-up layer")
end
local function run(seconds: number)
	for _ = 1, math.floor(seconds * FPS + 0.5) do
		stepTweens()
		Mock.step(1 / FPS, 1 / FPS)
	end
end
for _ = 1, 40 do
	stepTweens()
	Mock.step(0.1)
end
still = write.gui(gui)

local function shot(name: string, send: () -> ())
	run(12) -- the one before has left
	send()
	run(1.6)
	marks[name] = #frames
	table.insert(frames, write.gui(layer()))
end
local T, B = Hud.toast, Hud.banner
shot("t-found", function() T("Sprout Claw", "good", { kind = "found", machine = "claw_common_1" }) end)
shot("t-found-long", function() T("Celestial Claw Machine", "good", { kind = "found", machine = "claw_divine_1" }) end)
shot("t-tool", function() T("Laser Blaster", "good", { kind = "tool", tool = "blaster" }) end)
shot("t-room", function() T("60 x 48", "good", { kind = "room" }) end)
shot("t-hired", function() T("Sweeper", "good", { kind = "hired", worker = "sweeper" }) end)
shot("t-save", function() T("Saving failed, shop closed. Rejoin.", "warn", { kind = "save" }) end)
shot("t-broke", function() T("Need", "warn", { kind = "broke", amount = 1250 }) end)
shot("t-bagFull", function() T("Go sell your parts", "warn", { kind = "bagFull", bag = 3 }) end)
shot("t-fuse", function() T("Smash nonstop for a fuse", "warn", { kind = "fuse" }) end)
shot("t-letGo", function() T("Bye, Dealer", "good", { kind = "letGo", amount = 310 }) end)
shot("t-lucky", function() T("Player won a Golden Biscuit Bot!", "good", { kind = "luckyWin", toy = "biscuit_bot", trait = "golden", rarity = "Legendary" }) end)
shot("t-stack", function()
	T("Laser Blaster", "good", { kind = "tool", tool = "blaster" })
	T("Go sell your parts", "warn", { kind = "bagFull", bag = 3 })
end)
shot("b-sold", function() B({ kind = "sold", amount = 4366, sub = "coins for your parts" }) end)
shot("b-upgraded", function() B({ kind = "upgraded", machine = "claw_epic_1", rarity = "Epic", level = 3, text = "EPIC TOYS!", sub = "Claw machine upgraded" }) end)
shot("b-smashIt", function() B({ kind = "smashIt", sub = "Click or tap your toy", seconds = 1.6 }) end)
shot("b-charm", function() B({ kind = "charm", charm = "lucky_die", rarity = "Rare", text = "Lucky Die", sub = "New charm", level = 2 }) end)

fs.writeFile(out, serde.encode("json", { images = images, still = still, frames = frames, marks = marks, size = size, fps = FPS }))
print(`{#frames} shots`)
