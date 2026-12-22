-- lune run tools/ui-preview/shop <out.json> [phone]     (from the game folder)
-- Films the Robux shop as if it were open, for popups.mjs: the shine, the scrolling, a card's page and a gift.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("./write")

local out, phone = process.args[1], process.args[2] == "phone"
local FPS = 20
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

local Store, StoreIds = load("Store"), load("StoreIds")
Store.Open = true
for _, group in { StoreIds.passes, StoreIds.products, StoreIds.members, StoreIds.gifts } do
	for id in group do
		group[id] = 1
	end
end
local nothing = function() end
screen("Prices").load = nothing -- the test engine's own prices are made up
local state = { coins = 4250, tools = { bat = true }, store = { boosts = {}, passes = {}, purchases = {}, member = false, restricted = false, testing = false, earned = 24310, scale = 2 } }

local root = Mock.Instance.new("Frame")
root.BackgroundTransparency, root.Size = 1, roblox.UDim2.fromScale(1, 1)
local panel = screen("Shop").panel(root, phone, { send = nothing, equip = nothing, held = nothing, play = nothing, close = nothing, menu = nothing, open = nothing, warn = nothing })
panel.draw(state)
Mock.step(2)

local frames = {}
local function film(seconds: number, each: (() -> ())?)
	for _ = 1, math.floor(seconds * FPS + 0.5) do
		table.insert(frames, write.gui(root))
		if each then
			each()
		end
		Mock.step(1 / FPS, 1 / FPS)
	end
end
local function named(name: string): any
	for _, d in root:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	error("no " .. name)
end
local function press(name: string)
	named(name).Activated:Fire()
end
film(2.6)
local page = named("Page")
film(3.2, function()
	page.CanvasPosition += roblox.Vector2.new(0, if phone then 14 else 22)
end)
press("Cart_boost_buffet")
film(0.5)
press("PageCart")
film(0.9)
press("PageBack")
film(0.3)
press("Deal_boom_box")
film(2)
press("ForFriend")
local tools = { {}, { rocket = true }, {} }
local list = {}
for i, name in { "Blockbeater", "Mina", "Claw Queen" } do
	local contents, swapped = Store.contents(Store.get("boom_box"), tools[i], {}, i, true)
	table.insert(list, { id = 10 + i, name = string.gsub(string.lower(name), " ", ""), display = name, can = "ok", contents = contents, swapped = swapped })
end
screen("Shop").friends({ id = "boom_box", list = list })
film(0.8)
press("Friend_12")
film(1.6)
fs.writeFile(out, serde.encode("json", { images = images, still = { class = "Frame", BackgroundTransparency = 1, Size = { 1, 0, 1, 0 }, children = {} },
	frames = frames, marks = {}, size = if phone then { 844, 390 } else { 1280, 720 }, fps = FPS }))
print(`{#frames} frames`)
