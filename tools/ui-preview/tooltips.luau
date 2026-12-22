-- lune run tools/ui-preview/tooltips <out.json> [film]     (from the game folder)
-- Tooltips on a plain ground for render.mjs: every rarity, one of each kind, and the same on a phone.
-- With `film`, one opening, moving on to the next and closing, for popups.mjs. A preview, not Roblox.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("./write")

local out, film = process.args[1], process.args[2] == "film"
local UDim2 = roblox.UDim2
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
for name, entry in load("ParticleIds") do
	entry.id = "rbxassetid://picture_" .. name
	images[entry.id] = `art/particles/png/{name}.png`
end
write.fonts(screen("Theme"))
screen("Fx").play = function() end

local Economy = load("Economy")
local Rules, Rarity, Store, Windows = load("Rules"), load("Rarity"), load("Store"), screen("Windows")
local Tips, TooltipCard, Tooltip = screen("Tips"), screen("TooltipCard"), screen("Tooltip")

local tiers = {}
for i, rarity in Rarity.Order do
	tiers[i] = { rarity = rarity, toys = {}, stage = 1 }
end
for _, module in shared:FindFirstChild("Toys"):GetChildren() do
	local info = Mock.require(module)
	local index = table.find(Rarity.Order, info.rarity)
	if index then
		table.insert(tiers[index].toys, { id = module.Name, name = info.name, won = #tiers[index].toys % 3, bonus = 0.01 * index })
	end
end
local function toy(rarity: number, at: number, trait: string?, size: string?): any
	local info = tiers[rarity].toys[at]
	return { id = info.id, name = info.name, rarity = Rarity.Order[rarity], number = at, left = 620, total = 1000, core = 20, power = 140, mult = 1.1, trait = trait, size = size }
end
local data = Rules.newData()
local state = table.clone(data) :: any
state.upgrades, state.stats = {}, {}
for key, level in data.upgrades do
	state.stats[key] = Rules.stat(data, Economy, key)
	state.upgrades[key] = { level = level, max = #Economy.Upgrades[key].cost, cost = Rules.nextCost(data, Economy, key) }
end
for key, value in { coins = 152480, tier = 4, tiers = tiers, bag = 3, bags = 3, bagVoxels = 410, capacity = 600, bagValue = 5312, bagCores = { Common = 3, Uncommon = 2, Rare = 2, Epic = 1, Legendary = 1, Mythic = 1, Divine = 1 },
	toyBonus = 0.12, tickets = 3, ticketEvery = 180, toy = toy(5, 2, "galaxy", "huge"), stashMax = Rules.StashMax,
	stash = { toy(3, 1, "golden"), toy(2, 2, nil, "huge"), toy(6, 1) }, toolLevels = { hammer = 16, bat = 8, saw = #Economy.Weapon.cost }, tools = { bat = true, saw = true } } do
	state[key] = value
end
Tips.setState(state, { buys = 4, rewards = 2 })

local function room(): any
	local root = Mock.Instance.new("Frame")
	root.Size, root.BackgroundColor3 = UDim2.fromScale(1, 1), roblox.Color3.fromRGB(58, 44, 104)
	return root
end
local screens = {}
-- cards from left to right, a new column when one is full
local function board(name: string, tips: { any }, compact: boolean)
	local root = room()
	local x, y, wide = 14, 14, if compact then 390 else 720
	for _, tip in tips do
		local spot = Mock.Instance.new("Frame", root)
		spot.BackgroundTransparency = 1
		local card = TooltipCard.new(spot, tip, compact, function() end)
		local size = card.size()
		if y + size.Y > wide - 8 then
			x, y = x + size.X + (if compact then 20 else 13), 14
		end
		spot.Position, spot.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(size.X, size.Y)
		card.point("right", 0.5)
		y += size.Y + (if compact then 10 else 16)
	end
	Mock.step(0.5)
	screens[name .. (if compact then "-phone" else "")] = write.gui(root)
end
local function cores(): { any }
	local list = {}
	for _, rarity in Rarity.Order do
		table.insert(list, Tips.core(rarity))
	end
	return list
end
local buttons = Windows.Buttons
local menu, prizes, extras = {}, {}, {}
for _, info in buttons do
	table.insert(menu, Tips.menu(info))
end
for i, tier in tiers do
	table.insert(prizes, Tips.prize(tier.toys[1 + i % 2], tier.rarity))
end
for _, tip in { Tips.coins(), Tips.bag(), Tips.ticket(77), Tips.boost("power", 700, 1800), Tips.weapon("hammer", "1", true), Tips.weapon("saw", "3", false) } do
	table.insert(extras, tip)
end
local more = { Tips.toy(), Tips.queue(), Tips.padVariant(), Tips.variant("trait", "galaxy"), Tips.shelf(tiers[5]), Tips.sprint(), Tips.meter() }
for _, item in Store.All do
	if #more < 9 then
		table.insert(more, Tips.deal(item, Store.contents(item, {}, {}, 1)))
	end
end

local paths = { Tips.play(), Tips.step(1), Tips.step(4), Tips.unlock(), Tips.clawStep(4, 1, nil, true), Tips.clawStep(5, 3, 98500, false), Tips.clawStep(7, 2, 5200000, false) }

if film then
	local root = room()
	local scale = Mock.Instance.new("UIScale", root)
	scale.Scale = 1
	local gui = Mock.Instance.new("ScreenGui")
	root.Parent = gui
	Tooltip.mount(root, scale, function()
		return false
	end)
	local targets = {}
	for i, tip in { "menu", "Rare", "Mythic", "Divine" } do
		local info = buttons[2]
		local face = Mock.Instance.new("TextButton", root)
		face.Text, face.AutoButtonColor = "", false
		face.Size, face.Position, face.BackgroundColor3 = UDim2.fromOffset(64, 64), UDim2.fromOffset(60, 60 + (i - 1) * 160), roblox.Color3.fromRGB(28, 20, 54)
		screen("Icons").new(if i == 1 then info.icon else "core", 60, face)
		rawget(face, "_props").AbsolutePosition, rawget(face, "_props").AbsoluteSize = roblox.Vector2.new(60, 60 + (i - 1) * 160), roblox.Vector2.new(64, 64)
		Tooltip.attach(face, function()
			return if i == 1 then Tips.menu(info) else Tips.core(tip)
		end)
		targets[i] = face
	end
	local frames = {}
	local function run(seconds: number)
		for _ = 1, math.floor(seconds * 30 + 0.5) do
			table.insert(frames, write.gui(root))
			Mock.step(1 / 30, 1 / 30)
		end
	end
	for i, face in targets do
		face.MouseEnter:Fire()
		run(if i == 4 then 2.2 else 1.3)
		face.MouseLeave:Fire()
	end
	run(0.6)
	fs.writeFile(out, serde.encode("json", { images = images, frames = frames, fps = 30, size = { 1280, 720 } }))
else
	for _, compact in { false, true } do
		board("rarities", cores(), compact)
		board("prizes", prizes, compact)
		board("menu", menu, compact)
		board("things", extras, compact)
		board("toys", more, compact)
		board("paths", paths, compact)
	end
	fs.writeFile(out, serde.encode("json", { images = images, screens = screens }))
end
process.exit(0)
