-- lune run tools/ui-preview/popups <out.json> [phone] [plain] [font set]     (from the game folder)
-- "plain" leaves the pop-ups' own pictures out, as before their upload.
-- Films the pop-ups over the HUD, from the game's own code, for popups.mjs. A preview, not Roblox.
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

-- tweens that really move, unlike the test engine's
local tweens: { [any]: any } = {}
rawget(Mock.game:GetService("TweenService"), "_props").Create = function(_, object, info, goal)
	local mine = {}
	return {
		Cancel = function()
			tweens[mine] = nil
		end,
		Play = function()
			local from = {}
			for key in goal do
				from[key] = if object[key] == nil then 0 else object[key]
			end
			-- a newer tween of the same property wins
			for other, tween in tweens do
				if tween.object == object then
					for key in goal do
						tween.goal[key] = nil
					end
					if not next(tween.goal) then
						tweens[other] = nil
					end
				end
			end
			tweens[mine] = { object = object, from = from, goal = table.clone(goal), start = Mock.now, info = info }
		end,
	}
end
local function ease(info: any, t: number): number
	local style = if info.EasingStyle then info.EasingStyle.Name else "Quad"
	local function into(x: number): number
		return if style == "Linear" then x elseif style == "Back" then x * x * (2.7 * x - 1.7) elseif style == "Quart" then x ^ 4 else x * x
	end
	return if info.EasingDirection and info.EasingDirection.Name == "In" then into(t) else 1 - into(1 - t)
end
local function stepTweens()
	for id, tween in tweens do
		local t = math.clamp((Mock.now - tween.start) / math.max(tween.info.Time, 1e-3), 0, 1)
		local f = ease(tween.info, t)
		for key, goal in tween.goal do
			local from = tween.from[key]
			tween.object[key] = if type(goal) == "number" then from + (goal - from) * f else from:Lerp(goal, f)
		end
		if t >= 1 then
			tweens[id] = nil
		end
	end
end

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
costs.room = { level = 0, max = 3, cost = 100 }
local state = { coins = 6200, bagValue = 312, toyBonus = 0, bagVoxels = 60, capacity = stats.bag, tier = 1, upgrades = costs, stats = stats, tiers = {},
	bag = 3, bags = 3, stash = {}, stashMax = 9, tools = { nunchucks = true, bat = true }, settings = {}, won = {}, seen = {}, claimed = {}, grabs = 3,
	workers = {}, resting = {}, loose = 0, playing = false, toy = { id = "biscuit_bot", name = "Biscuit Bot", rarity = "Common", left = 600, total = 1000 },
	store = { boosts = {}, passes = {}, purchases = {}, member = false, restricted = false, testing = false } }
for i, info in Economy.ToyTiers do
	state.tiers[i] = { rarity = info.rarity, value = info.value, playCost = 10, toys = {} }
end
Hud.setState(state)
Hud.setTool(Tools.List[1])
Hud.open("items")
Hud.closePanel()

local frames, marks, still = {}, {}, nil
local gui = player:FindFirstChildOfClass("PlayerGui"):FindFirstChildOfClass("ScreenGui"):FindFirstChild("Root")
local function layer(): any
	for _, d in gui:GetDescendants() do
		if d.Name == "Popups" then
			return d
		end
	end
	error("no pop-up layer")
end
local function film(seconds: number)
	for _ = 1, math.floor(seconds * FPS + 0.5) do
		stepTweens()
		table.insert(frames, write.gui(layer()))
		Mock.step(1 / FPS, 1 / FPS)
	end
end
for _ = 1, 40 do
	stepTweens()
	Mock.step(0.1)
end
still = write.gui(gui)
local function mark(name: string)
	marks[name] = #frames
end

film(0.3)
mark("small-sale")
Hud.banner({ kind = "sold", amount = 48, sub = "coins for your parts" })
film(2.8)
mark("huge-sale")
Hud.banner({ kind = "sold", amount = 4366, sub = "coins for your parts" })
film(3.6)
mark("smashed")
Hud.banner({ kind = "smashed", toy = "biscuit_bot", trait = "golden", rarity = "Legendary", sub = "Golden Biscuit Bot: grab the Core" })
film(2.9)
mark("frenzy")
Hud.banner({ kind = "frenzy", sub = "Smash faster!" })
film(2.8)
mark("upgraded")
Hud.banner({ kind = "upgraded", machine = "claw_epic_1", rarity = "Epic", level = 3, text = "EPIC TOYS!", sub = "Claw machine upgraded" })
film(3.4)
mark("top")
for _ = 1, 3 do
	Hud.toast("Your claw machine is at the very top!", "good", { kind = "top", machine = "claw_divine_1" })
	film(0.6)
end
Hud.toast("Sell your parts at the counter.", "warn", { kind = "bagFull", bag = 3 })
film(2.6)
mark("sale")
for _, amount in { 120, 85, 310 } do
	Hud.toast("Dealer sold your bag", "good", { kind = "sale", amount = amount })
	film(0.7)
end
Hud.toast("You still need", "warn", { kind = "broke", amount = 1250 })
film(2.2)
mark("tool")
Hud.toast("Laser Blaster unlocked!", "good", { kind = "tool", tool = "blaster" })
film(1.2)
Hud.toast("Claw Machine", "good", { kind = "found", machine = "claw_common_1" })
film(1.4)
mark("room")
Hud.toast("Room expanded to 60 x 48!", "good", { kind = "room" })
film(1.3)
Hud.toast("Sweeper joined your crew!", "good", { kind = "hired", worker = "sweeper" })
film(1.4)
mark("bought")
Hud.toast("Greedy Chest is yours!", "good", { kind = "bought", item = "coins_4" })
film(1.3)
Hud.toast("Your progress can't be saved right now, so the shop is closed. Please rejoin.", "warn", { kind = "save" })
film(1.3)
mark("lucky")
Hud.toast("Player won a Golden Biscuit Bot!", "good", { kind = "luckyWin", toy = "biscuit_bot", trait = "golden", rarity = "Legendary" })
film(4.5)
fs.writeFile(out, serde.encode("json", { images = images, still = still, frames = frames, marks = marks, size = size, fps = FPS }))
print(`{#frames} frames`)
