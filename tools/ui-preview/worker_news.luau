-- lune run tools/ui-preview/worker_news <out.json> [phone] [chat]     ("chat" films it with the chat open)     (from the game folder)
-- Films a worker's sale (on screen) and toy win (out of sight) flying to the counter and ITEMS, for popups.mjs.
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

write.fonts(Mock.require(client:FindFirstChild("Theme")), if table.find({ "phone", "chat" }, process.args[#process.args]) or #process.args < 2 then nil else process.args[#process.args])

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


local News = Mock.require(client:FindFirstChild("WorkerNews"))
Hud.plot = function()
	return 1
end
local Layout = load("HudLayout").get(size[1], size[2], phone)
local gui = player:FindFirstChildOfClass("PlayerGui"):FindFirstChildOfClass("ScreenGui"):FindFirstChild("Root")
local function find(name: string): any
	for _, d in gui:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	error("no " .. name)
end
local function place(object: any, x: number, y: number, w: number, h: number)
	rawget(object, "_props").AbsolutePosition = roblox.Vector2.new(x, y)
	rawget(object, "_props").AbsoluteSize = roblox.Vector2.new(w, h)
end
-- the test engine lays nothing out, so say where the counter and ITEMS are drawn
local scale = 1
for _, d in gui.Parent:GetDescendants() do
	if d.ClassName == "UIScale" and d.Parent == gui then
		scale = d.Scale
	end
end
local corner, dock = Layout.corner, Layout.dock
local columns = math.max(1, math.floor((dock.width - dock.pad * 2 + dock.gap) / (dock.button + dock.gap)))
local row, column = math.floor(5 / columns), 5 % columns
local left = dock.left + dock.pad + column * (dock.button + dock.gap)
local top = (if phone then dock.top else size[2] / scale / 2 - dock.height / 2) + dock.pad + row * (dock.button + dock.gap)
place(find("Under"), 0, 0, size[1], size[2])
place(find("Coins"), (size[1] / scale - corner.right - corner.gear - corner.gap - corner.width) * scale, corner.top * scale, corner.width * scale, corner.height * scale)
place(find("Side_items"), left * scale, top * scale, dock.button * scale, dock.button * scale)

local states = Mock.Instance.new("Folder")
states.Name = "WorkerState"
states.Parent = Mock.game:GetService("ReplicatedStorage")
local room = Mock.Instance.new("Folder")
room.Name = "Plot1"
room.Parent = states
local function bot(at: any): any
	local state = Mock.Instance.new("Configuration")
	state:SetAttribute("To", at)
	state.Parent = room
	return state
end
Mock.workspace.CurrentCamera.CFrame = roblox.CFrame.new()
local behind = table.find(process.args, "chat") ~= nil
local near, far = bot(roblox.Vector3.new(7, -8, -28)), bot(roblox.Vector3.new(if behind then -60 else 60, -4, 10))

local frames, marks = {}, {}
local function film(seconds: number)
	for _ = 1, math.floor(seconds * FPS + 0.5) do
		stepTweens()
		Mock.workspace.CurrentCamera.CFrame = roblox.CFrame.new()
		News.update()
		table.insert(frames, write.gui(gui))
		Mock.step(1 / FPS, 1 / FPS)
	end
end
for _ = 1, 40 do
	stepTweens()
	Mock.step(0.1)
end
Hud.setBusy(true)
Hud.setBusy(false)
if table.find(process.args, "chat") then
	local Chat = Mock.require(client:FindFirstChild("Chat"))
	Chat.init()
	Chat.setVisible(true)
	for _ = 1, 10 do
		stepTweens()
		Mock.step(0.1)
	end
	Chat.toggle("chat")
	for _ = 1, 20 do
		stepTweens()
		Mock.step(0.1)
	end
	-- and where the open chat and the tray under it are
	local function laid(object: any)
		local anchor, at, wide = object.AnchorPoint, object.Position, object.Size
		local w = (wide.X.Scale * size[1] / scale + wide.X.Offset) * scale
		local h = (wide.Y.Scale * size[2] / scale + wide.Y.Offset) * scale
		place(object, (at.X.Scale * size[1] / scale + at.X.Offset) * scale - anchor.X * w,
			(at.Y.Scale * size[2] / scale + at.Y.Offset) * scale - anchor.Y * h, w, h)
	end
	laid(assert(Chat.panel(), "the chat did not open"))
	laid(find("Side"))
end

film(0.6)
marks.sale = #frames
near:SetAttribute("Sold", 1250)
near:SetAttribute("SaleSeq", 1)
film(2.4)
marks.toy = #frames
far:SetAttribute("PrizeToy", "biscuit_bot")
far:SetAttribute("PrizeRarity", "Rare")
far:SetAttribute("PrizeSeq", 1)
film(3.2)
fs.writeFile(out, serde.encode("json", { images = images, still = nil, frames = frames, marks = marks, size = size, fps = FPS }))
print(`{#frames} frames`)
