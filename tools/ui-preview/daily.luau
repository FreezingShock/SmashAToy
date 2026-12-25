-- lune run tools/ui-preview/daily <out.json> [phone] [day 1-7] [done]     (from the game folder)
-- The DAILY CHESTS window with that day ready, its chest opened and the way back, filmed for popups.mjs.
-- "done" stops at the page as it looks after that day's chest. Marks: page, open, charge, burst, prizes, back.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("./write")

local phone, day, done = false, 7, false
for i = 2, #process.args do
	local word = process.args[i]
	if word == "phone" then
		phone = true
	elseif word == "done" then
		done = true
	else
		day = tonumber(word) :: number
	end
end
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
write.fonts(screen("Theme"))
local Daily, Rewards = load("Daily"), load("Rewards")
local UDim2 = roblox.UDim2

-- the toys of a row, as the server picks them
local Rarity, Traits = load("Rarity"), load("Traits")
local pools, names = {}, {}
for tier = 1, #Rarity.Order do
	pools[tier] = {}
end
for _, module in shared:FindFirstChild("Toys"):GetChildren() do
	local toy = Mock.require(module)
	names[toy.id] = toy.name
	local tier = table.find(Rarity.Order, toy.rarity)
	if tier then
		table.insert(pools[tier], toy.id)
	end
end
for _, pool in pools do
	table.sort(pool)
end
local toys = Daily.toys(load("Rules").newData(), 1, 11, pools)

local FPS = 30
local state = { coins = 4250, tier = 4, rewards = { ready = 1, daily = { ready = not done, opened = if done then day else day - 1, toys = toys } } }
local root = Mock.Instance.new("Frame")
root.BackgroundTransparency, root.Size = 1, UDim2.fromScale(1, 1)
local nothing = function() end
local Window = screen("DailyWindow")
local shut = false
local panel = Window.panel(root, phone, { send = nothing, open = nothing, warn = nothing, close = function()
	shut = true
end })
panel.draw(state)
local frames, marks = {}, {}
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
marks.page = 0
film(2)
if not done then
	marks.open = #frames
	press("OpenDaily")
	film(0.45)
	marks.charge = #frames
	local toy = toys[day]
	Window.opened({ day = day, rows = Rewards.rows(Daily.Days[day].contents, state.tier),
		toy = if toy then { id = toy.id, name = Traits.title(names[toy.id], toy.trait), rarity = Daily.Days[day].toy, trait = toy.trait } else nil })
	film(if day == 7 then 1 else 0.15)
	marks.burst = #frames
	state = table.clone(state)
	state.rewards = { ready = 0, daily = { ready = false, opened = day, toys = toys } }
	panel.draw(state)
	local at = #frames
	while Window.opening() do
		film(1 / FPS)
		assert(#frames - at < 9 * FPS, "it goes by itself")
	end
	marks.prizes = #frames - math.floor(0.4 * FPS)
	marks.back = #frames
	film(0.9)
	Mock.step(1)
	assert(shut, "it shuts by itself")
	print(`from the press to the game: {(#frames - marks.open) / FPS} s`)
end
fs.writeFile(process.args[1], serde.encode("json", { images = images, still = { class = "Frame", BackgroundTransparency = 1, Size = { 1, 0, 1, 0 }, children = {} },
	frames = frames, marks = marks, size = if phone then { 844, 390 } else { 1280, 720 }, fps = FPS }))
print(`{#frames} frames`)
