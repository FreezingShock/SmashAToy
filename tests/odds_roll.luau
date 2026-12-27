-- lune run tests/odds_roll
-- The "1 in N" count: it passes every size on the way at an even pace, lands on the number the words say, climbs
-- the rarities in order, and a toy is revealed in its own rarity whatever machine it came from.
local Arcade = require("./arcade")
local Mock = require("./mock")
local check = Arcade.check

local storage = Mock.game:GetService("ServerStorage")
storage:SetAttribute("TestSave", "odds_roll")
local game = Arcade.start()
storage:SetAttribute("TestSave", nil)
Mock.step(1)
local shared, client = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("Shared"), Arcade.client
local function load(folder: any, name: string): any
	return Mock.require(folder:FindFirstChild(name))
end
local Roll, Pool, Rarity = load(shared, "OddsRoll"), load(shared, "Pool"), load(shared, "Rarity")

-- the number it lands on is the one in the words
local function plain(n: number): string
	return "1 in " .. (string.gsub(load(client, "Ui").number(n), "%.0$", ""))
end
for _, n in { 10, 14, 65, 999, 1249, 38449, 999499 } do
	check(plain(Roll.goal(1 / n)) == Pool.oneIn(1 / n), `{n} lands on {Pool.oneIn(1 / n)}, not {plain(Roll.goal(1 / n))}`)
end
check(Roll.goal(0.75) == 1.3 and Roll.goal(1) == 1, "common chances keep their decimal")
check(Roll.goal(1 / 2.14e6) == 2.1e6 and Roll.goal(1 / 2.14e8) == 2.1e8 and Roll.goal(1 / 3.98e13) == 4e13, "big ones keep the two figures of their words")

for _, goal in { 14, 1250, 2.1e6, 1e14 } do
	for tier = 1, 7 do
		local seconds = Roll.seconds(goal, tier)
		check(seconds >= 0.6 and seconds <= 3.4, `{goal} takes {seconds} s`)
		local frames = math.floor(seconds * 60)
		local before, rung, sizes = 1, 1, { [0] = 1 }
		for i = 1, frames do
			local value = Roll.value(goal, i / frames)
			check(value >= before, "it only climbs")
			check(value / before < 1.45, `no leap: {before} to {value} of {goal}`)
			local now = Roll.rung(tier, i / frames)
			check(now == rung or now == rung + 1, "one rarity after another")
			before, rung = value, now
			local size = math.floor(math.log10(value) + 1e-9)
			sizes[size] = (sizes[size] or 0) + 1
		end
		check(before == goal and rung == tier, "it ends on the number, in its own rarity")
		for size = 0, math.floor(math.log10(goal) + 1e-9) - 1 do
			check((sizes[size] or 0) >= 6, `{goal}: every size stays for some frames ({size}: {sizes[size] or 0})`)
		end
		check(tier == 1 or Roll.rung(tier, 0.99) < tier, "its own rarity comes only as it lands")
	end
end

-- the wheels
local function read(value: number): string
	local text = ""
	for place = Roll.wheels(value) - 1, 0, -1 do
		local digit, _, roll = Roll.wheel(value, place, 0)
		check(roll == 0, "a landed wheel stands square")
		text ..= tostring(digit)
	end
	return text
end
for _, n in { 7, 100, 1250, 999999, 2100000, 4e13, 1e15 } do
	check(read(n) == string.format("%.0f", n), `the wheels read {n}: {read(n)}`)
end
local ahead = Roll.wheel(95, 2, 1)
check(ahead == nil, "a wheel in front of the number is blank")
check(select(3, Roll.wheel(99.5, 1, 1)) > 0 and select(3, Roll.wheel(42, 1, 1)) == 0, "a wheel turns while the ones behind it come round")

-- a Mythic out of a Common machine shines, climbs and lands as a Mythic, and a skip lands at once
local Reveal, ClawHud, Themes = load(client, "Reveal"), load(client, "ClawHud"), load(shared:FindFirstChild("Models"), "ClawThemes")
local page = Mock.Instance.new("Frame")
page.Parent = game.gui
ClawHud.page = function()
	return page, false, 1
end
ClawHud.cover, ClawHud.tip = function() end, function() end
local grey = load(client, "RarityDress").color(1)
local result = { id = "abyss_angler", chance = 1 / 2.14e6, grade = "Mint", gradeMult = 1.25, gold = 1, bonus = 0.01, value = 500, core = 100, won = 2,
	set = { found = 3, total = 8 }, bests = {}, goal = { name = "Claw Stage 2", share = 0.6 }, hits = { count = 5, tool = "hammer" } }
local function plate(name: string): any
	local found = page:FindFirstChild("Chance", true)
	return found and found:FindFirstChild(name, true)
end
local function rarity(): string
	return page:FindFirstChild("Chance", true):FindFirstChild("Rarity"):FindFirstChild("Word", true).Text
end
Mock.task.spawn(function()
	Reveal.jump(grey, Themes.Common, 1, result)
	Reveal.show(result, false)
end)
local seen, order = {}, {}
for _ = 1, 400 do
	Mock.step(1 / 60)
	if page:FindFirstChild("Chance", true) and page:FindFirstChild("Chance", true).Visible then
		local word = rarity()
		if not seen[word] then
			seen[word] = true
			table.insert(order, word)
		end
		if plate("Value").Visible then
			break
		end
	end
end
local cards = 0
for _, item in page:GetDescendants() do
	cards += if item.Name == "Card" and item.Visible then 1 else 0
end
check(cards == 6, `all six cards are in when the number lands ({cards})`)
check(table.concat(order, " ") == "COMMON UNCOMMON RARE EPIC LEGENDARY MYTHIC", "the plate climbs to the toy's rarity: " .. table.concat(order, " "))
check(plate("Value").Text == "1 in 2.1M" and plate("Whole").Text == "1 in 2,100,000", "it lands on the words, the whole number under them")
Reveal.finish()
check(Reveal.finished(), "a press shows the rest")
Reveal.close()
Mock.task.spawn(function()
	Reveal.jump(grey, Themes.Common, 1, result)
	Reveal.show(result, true)
end)
Mock.step(0.1)
check(Reveal.finished() and plate("Value").Visible and not plate("Wheels").Visible and rarity() == "MYTHIC", "a skip lands it at once")
Reveal.close()
Arcade.done("odds roll")
