-- lune run tools/ui-preview/reveal <out.json> [phone] [item id] [from=NAME] [to=NAME] [more=item id]     (from the game folder)
-- Films a purchase being revealed over the open shop, for popups.mjs. `from` is a gift that is unwrapped, `to` one
-- that was sent, `more` a second thing right behind it. A preview, not Roblox.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("./write")

local out = process.args[1]
local phone, wanted, from, to, more = false, "arcade_mogul", nil, nil, nil
for i = 2, #process.args do
	local word = process.args[i]
	if word == "phone" then
		phone = true
	elseif string.sub(word, 1, 5) == "from=" then
		from = string.sub(word, 6)
	elseif string.sub(word, 1, 3) == "to=" then
		to = string.sub(word, 4)
	elseif string.sub(word, 1, 5) == "more=" then
		more = string.sub(word, 6)
	else
		wanted = word
	end
end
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
local Store, StoreIds, Hud = load("Store"), load("StoreIds"), screen("Hud")
Store.Open = true
for _, group in { StoreIds.passes, StoreIds.products, StoreIds.members, StoreIds.gifts } do
	for id in group do
		group[id] = 1
	end
end
local nothing = function() end
screen("Prices").load = nothing

local root = Mock.Instance.new("Frame")
root.BackgroundTransparency, root.Size = 1, roblox.UDim2.fromScale(1, 1)
local shop = screen("Shop").panel(root, phone, { send = nothing, equip = nothing, held = nothing, play = nothing, close = nothing, menu = nothing, open = nothing, warn = nothing })
shop.draw({ coins = 4250, tools = {}, store = { boosts = {}, passes = {}, purchases = {}, member = false, restricted = false, testing = false, earned = 24310, scale = 2 } })
-- the reveal over it, without the rest of the game
Hud.stage = function()
	return root, phone, nil
end
Hud.canCover = function()
	return true
end
Hud.cover, Hud.fighting = nothing, function()
	return false
end
local Reveal = screen("PurchaseReveal")
Mock.step(2)

local frames = {}
local function film(seconds: number)
	for _ = 1, math.floor(seconds * FPS + 0.5) do
		table.insert(frames, write.gui(root))
		Reveal.update(1 / FPS)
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
local function buy(id: string)
	local item = Store.get(id)
	local contents, swapped = Store.contents(item, {}, { [id] = 1 }, 2)
	Reveal.add({ id = id, name = item.name, contents = if #contents > 0 and not to then contents else nil, swapped = swapped, from = from, to = to })
end
film(0.4)
buy(wanted)
if more then
	buy(more)
end
film(if from then 2.4 else 1)
if from then
	press("Dark")
end
film(6.4)
press("TakeReward")
film(if more then 5 else 0.6)
fs.writeFile(out, serde.encode("json", { images = images, still = { class = "Frame", BackgroundTransparency = 1, Size = { 1, 0, 1, 0 }, children = {} },
	frames = frames, marks = {}, size = if phone then { 844, 390 } else { 1280, 720 }, fps = FPS }))
print(`{#frames} frames`)
