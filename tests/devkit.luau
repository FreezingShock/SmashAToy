-- lune run tests/devkit
-- Studio's test kit: the switches, the presets, the commands, and that none of it works without a test save.
local Arcade = require("./arcade")
local Mock = require("./mock")
local check, load = Arcade.check, Arcade.load

local Economy = load("Economy")
local Rules = load("Rules")
local DevPresets = load("DevPresets")
local Tools = load("Tools")

for name, tier in DevPresets.Named do
	local data = DevPresets.build(name)
	check(data.tier == tier, `preset {name} stands on rarity {tier}`)
	local same = Rules.sanitize(data, Economy)
	check(same.coins == data.coins and same.upgrades.bag == data.upgrades.bag, `preset {name} is a save the game accepts`)
end
check(DevPresets.build("tier3").tier == 3 and not DevPresets.build("tier9") and not DevPresets.build("nope"), "tierN works, others do not")
local max = DevPresets.build("max")
check(max.toolLevels[Tools.List[#Tools.List].id] == #Economy.Weapon.cost, "max has every weapon at the top")

local storage = Mock.game:GetService("ServerStorage")
storage:SetAttribute("TestSave", "devkit")
storage:SetAttribute("Dev", "menu cutscenes preset=mid")
local game = Arcade.start()
storage:SetAttribute("TestSave", nil) -- as a tester does: the running session keeps both
storage:SetAttribute("Dev", nil)
Mock.step(1)

local server = storage:FindFirstChild("DevBridge")
local client = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("DevClientBridge")
check(server and client, "both bridges exist in Studio")
local function run(bridge: any, name: string, argument: any): any
	local out
	Mock.task.spawn(function()
		out = bridge:Invoke(name, argument)
	end)
	for _ = 1, 600 do
		if out ~= nil then
			break
		end
		Mock.step(0.05)
	end
	assert(out ~= nil, `{name} did not answer`)
	assert(not (type(out) == "string" and string.find(out, "^ERROR")), tostring(out))
	return out
end

check(not string.find(game.texts(), "NOW SHOWING", 1, true), "the title screen is skipped")
check(run(server, "state").tier == 4, "the preset was applied on joining")

run(server, "preset", "early")
Mock.step(0.5)
check(run(server, "state").tier == 2, "a preset can be changed while playing")
check(run(server, "give", 500) > 500, "coins are given")
check(run(server, "set", { coins = 7, upgrades = { bag = 3 } }).coins == 7, "set changes the save")

local id = run(server, "toy", { trait = "golden" })
check(string.find(run(server, "state").pad, id, 1, true), "a toy goes straight to the pad")
check(math.abs(run(server, "pad").gap) < 0.6, "and stands on it")
run(server, "queue", { id, id })
check(run(server, "state").stash == 2, "toys queue")

run(server, "smash", 0.5)
check(run(server, "state").loose > 0, "smashing drops parts")
run(server, "smash", 1)
check(run(server, "state").pad == "empty" or run(server, "state").stash < 2, "a finished toy leaves the pad")
check(run(server, "collect") > 0, "parts go into the bag")
check(run(server, "sell") > 0, "and sell")

run(server, "preset", "max")
Mock.step(0.5)
run(server, "autosmash", { tool = "hammer", seconds = 2 })
Mock.step(3)
local report = run(server, "report")
check(report.done and not string.find(report.broke, "^0/"), "autosmash hits with a real weapon: " .. report.broke)

run(server, "preset", "fresh")
Mock.step(0.5)
local log = run(server, "advance", { toys = 6 })
check(string.find(log, "toy 6:", 1, true) and not string.find(log, "did nothing", 1, true), log)
check(run(server, "state").coins >= 0, "advance keeps the books straight")

for _, day in { 3, 7 } do
	run(server, "daily", day)
	Mock.step(0.3)
	local chests = game.last.state.rewards.daily
	check(chests.ready and chests.opened == day - 1, `daily {day} makes that day's chest the next to open`)
end

run(server, "win", {})
run(server, "goto", "pad")
run(server, "goto", "hall")

run(client, "light", { look = "lantern", light = { Brightness = 2.1 } })
local lighting = Mock.game:GetService("Lighting")
check(lighting.Brightness == 2.1 and lighting.ArcadeRays.Enabled, "a look can be tried on, with a number changed")
local slab, looks = Mock.workspace.Factories:FindFirstChild("Slab", true), Mock.require(Mock.game.ReplicatedStorage.Shared.LightLooks).Looks
check(slab.Color:ToHex() == looks.lantern.paint.slab:ToHex(), "paint and all")
run(client, "light", "moonlight")
run(client, "light", "before")
check(slab.Color:ToHex() == looks.before.paint.slab:ToHex(), "and the old paint comes back")
check(lighting.ArcadeRays.Enabled == false and lighting.DepthOfField.Enabled, "and changed for another")

run(client, "open", "upgrades")
check(game.findButton("^ GEAR"), "a window opens by name")
check(string.find(run(client, "where", "GEAR"), "@", 1, true), "buttons can be found on screen")
run(client, "close")
Mock.step(0.5)
check(not game.findButton("^ GEAR"), "and closes")
-- every tab of every window opens on that tab, not on the first
local Windows = Mock.require(Arcade.client:FindFirstChild("Windows"))
local function words(name: string, tab: string): string
	run(client, "open", { name = name, tab = tab })
	Mock.step(0.5)
	local out = game.texts()
	run(client, "close")
	Mock.step(0.5)
	return out
end
for _, name in { "upgrades", "book", "items", "shop" } do
	local tabs = Windows.tabs(name)
	check(#tabs > 1, name .. " has tabs")
	local first = words(name, tabs[1])
	for i = 2, #tabs do
		check(words(name, tabs[i]) ~= first, `{name} opens on {tabs[i]}`)
	end
end
check(table.find(Windows.tabs("book"), "traits") and string.find(words("book", "traits"), "SIZES", 1, true), "the Book opens on TRAITS")
local refused
Mock.task.spawn(function()
	refused = client:Invoke("open", { name = "book", tab = "nope" })
end)
Mock.step(0.2)
check(string.find(refused, "toys, tools, machines, charms, traits", 1, true), "a wrong tab says which there are")

local timed = run(client, "windows")
for _, name in { "upgrades", "settings", "bags" } do
	check(string.find(timed, name .. ":", 1, true) and not string.find(timed, name .. ": ERROR", 1, true), name .. " can be timed")
end
run(client, "hud", false)
run(client, "hud", true)
run(client, "shot", { view = "pad", cut = 20 })
run(client, "free")
run(client, "input", true)

-- StudioKit: the one entry point Studio's Luau calls
local Kit = Mock.require(Arcade.shared:FindFirstChild("StudioKit"))
local function kit(steps: any): string
	local out
	Mock.task.spawn(function()
		out = Kit.run(steps)
	end)
	for _ = 1, 200 do
		if out then
			break
		end
		Mock.step(0.05)
	end
	return out
end
check(string.find(kit({ { "give", 5 }, { "wait", 0.2 }, { "state" } }), "state:", 1, true), "Kit.run batches commands on the server")
Mock.serverSide = false
check(string.find(kit({ { "help" } }), "shot", 1, true), "and talks to the screen from the client")
Mock.serverSide = true
local devices = {}
Mock.service("StudioDeviceSimulatorService", {
	SetDeviceAsync = function(_, id)
		table.insert(devices, id)
	end,
	StopSimulationAsync = function()
		table.insert(devices, "off")
	end,
})
Mock.serverSide = false
check(string.find(kit({ { "phone" }, { "wait", 0.1 }, { "phone", false } }), "phone: desktop", 1, true), "Kit.run switches the phone preview itself")
Mock.serverSide = true
check(table.concat(devices, " ") == "iphone_14 off", "the phone preview goes on and off")
Kit.arm({ save = "again", skip = "cutscenes", preset = "late" })
check(storage:GetAttribute("TestSave") == "again" and storage:GetAttribute("Dev") == "cutscenes preset=late", "arm sets both")
check(storage:GetAttribute("NoPasses") == nil, "passes count unless asked")
Kit.arm({ passes = false, live = true })
check(storage:GetAttribute("LiveShop") == true, "arm can show the shop as a live player sees it")
check(storage:GetAttribute("NoPasses") == true, "arm can take the passes away")
local replicated = Mock.game:GetService("ReplicatedStorage")
check(not replicated:GetAttribute("PlusTest"), "nobody is a pretend member unless asked")
Kit.arm({ plus = true })
check(replicated:GetAttribute("PlusTest") == true, "arm can make one")
Kit.disarm()
check(storage:GetAttribute("NoPasses") == nil and storage:GetAttribute("LiveShop") == nil and storage:GetAttribute("TestSave") == nil and storage:GetAttribute("Dev") == nil and not replicated:GetAttribute("PlusTest"), "disarm clears all")
for _, what in { { kind = "toy", id = id, trait = "golden" }, { kind = "tool", id = "hammer" }, { kind = "model", id = "claw_machine" } } do
	check(string.find(Kit.render(what), "studs", 1, true), `render shows a {what.kind}`)
end
Kit.render()
check(not Mock.workspace:FindFirstChild("LineUp"), "and takes it away")

-- the fight camera's recorder: a line for every frame, and why things happened
do
	check(string.find(run(client, "camtrace", "start"), "recording", 1, true), "the camera recorder starts")
	local Cam = Mock.require(Arcade.client:FindFirstChild("CombatCam"))
	check(Cam.trace ~= nil, "and listens to the fight camera")
	Mock.step(0.5, 1 / 60)
	local told = run(client, "camtrace", "stop")
	check(Cam.trace == nil and string.find(told, "writer", 1, true), `it counts who moved the camera, {told}`)
	check(string.find(run(client, "camtrace", { from = 1, count = 50 }), "F,", 1, true), "and reads out its lines")
end

-- without a test save, nothing that changes anything answers
local Join = Mock.require(Arcade.server:FindFirstChild("Join"))
local Dev = Mock.require(Arcade.server:FindFirstChild("Dev"))
Join.testName = nil
check(string.find(Dev.run("give", 5), "not on a test save", 1, true), "the Studio save is refused")
check(type(Dev.run("state")) == "table", "looking is still allowed")

-- and outside Studio the switches are dead
local DevFlags = Mock.require(Arcade.shared:FindFirstChild("DevFlags"))
check(DevFlags.skip("cutscenes"), "the switch is on in Studio")
Mock.studio = false
check(not DevFlags.skip("cutscenes"), "and off outside it")
Mock.studio = true

Arcade.done("Studio test kit")
