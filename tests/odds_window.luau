-- lune run tests/odds_window            (from the game folder)
-- The ODDS window of the three toy machines: every chance on it is the one the player has right now,
-- so a Lucky Potion changes every number that it changes in the game.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local check = Arcade.check
local game = Arcade.start()
game.enter()
local Economy, Odds, Pool = Arcade.load("Economy"), Arcade.load("Odds"), Arcade.load("Pool")
local nothing = function() end
local said = Mock.require(Arcade.client:FindFirstChild("OddsWindow")).said
local actions = { send = nothing, close = nothing, open = nothing, warn = nothing, play = nothing }

local state = table.clone(game.last.state)
state.tier, state.clawStage, state.dropTier, state.dropStage, state.cannonTier, state.cannonStage = 3, 1, 3, 1, 3, 1
state.tiers[3].stage = 1

local function words(screen: any): { [string]: number }
	local out = {}
	for _, d in screen:GetDescendants() do
		if d.ClassName == "TextLabel" then
			out[d.Text] = (out[d.Text] or 0) + 1
		end
	end
	return out
end

-- how many labels say exactly this somewhere in them
local function count(screen: any, part: string): number
	local found = 0
	for text, times in words(screen) do
		found += if string.find(text, part, 1, true) then times else 0
	end
	return found
end

local function entry(screen: any, rarity: number): any
	local name = "Entry_" .. state.tiers[rarity].toys[1].id
	for _, d in screen:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	error("no card " .. name)
end

for _, file in { "ClawMenu", "DropMenu", "CannonMenu" } do
	local screen = Mock.Instance.new("Frame")
	local panel = Mock.require(Arcade.client:FindFirstChild(file)).panel(screen, false, actions)
	local function show(potion: number)
		state.luck = { claw = { trait = potion, size = 1 }, other = potion }
		panel.draw(state)
		Mock.step(1)
	end

	-- the chance of one toy of a rarity, as its title bar and its card say it
	local function expect(rarity: number, stage: number, lucky: boolean): (string, string)
		local each = Pool.odds(Economy, 3, stage, { luck = lucky })[rarity] / #state.tiers[rarity].toys
		return `{Odds.text(each)} EACH`, Odds.text(each)
	end

	show(1)
	local plain = words(screen)
	for rarity, percent in Pool.odds(Economy, 3, 1) do
		if percent > 0 then
			check(plain[(expect(rarity, 1, false))], `{file}: rarity {rarity} has its usual percentage`)
		end
	end
	entry(screen, 5).Activated:Fire()
	Mock.step(1)
	local _, usual = expect(5, 1, false)
	local _, raised = expect(5, 1, true)
	check(usual ~= raised, "the potion raises a rarity above the machine's own")
	local before = count(screen, usual)

	show(2)
	for rarity, percent in Pool.odds(Economy, 3, 1, { luck = true }) do
		if percent > 0 then
			check(words(screen)[(expect(rarity, 1, true))], `{file}: rarity {rarity}'s title bar shows the potion's percentage`)
		end
	end
	-- the toy's card and the open side panel
	check(count(screen, raised) > 0 and count(screen, usual) < before, `{file}: the cards and the open toy show the potion's "1 in N"`)
	-- the next upgrade's rows
	local short = function(percent: number): string
		return Mock.require(Arcade.client:FindFirstChild("OddsWindow")).about(percent)
	end
	local now, after = Pool.odds(Economy, 3, 1, { luck = true }), Pool.odds(Economy, 3, 2, { luck = true })
	check(words(screen)[`{short(now[5])} > {short(after[5])}`], `{file}: the next upgrade is counted with the potion`)
	-- the Lucky Play's own list
	for _, line in Odds.rarities(3, 1, true, true) do
		check(words(screen)[said(line.percent)], `{file}: the Lucky Play's {line.name} is counted with the potion`)
	end

	-- Roblox wants a percentage: no chance is written as "1 in N" alone, and every rarity is named
	for i, tier in state.tiers do
		check(count(screen, tier.rarity) > 0 or count(screen, string.upper(tier.rarity)) > 0, `{file}: rarity {i} is listed, at 0% if the machine has none`)
	end
	for _, card in screen:GetDescendants() do
		if string.find(card.Name, "^Entry_") and count(card, "1 in ") > 0 then
			check(count(card, "%") > 0, `{file}: {card.Name} has no percentage`)
		end
	end
	-- a redraw with a toy open leaves the list where the player put it
	local list = screen:FindFirstChild("Shelves", true)
	list.CanvasPosition = roblox.Vector2.new(0, 3000)
	panel.draw(state)
	Mock.step(1)
	check(list.CanvasPosition.Y == 3000, `{file}: a redraw does not scroll back to the open toy`)

	show(1)
	check(words(screen)[(expect(5, 1, false))], `{file}: and they come back when it runs out`)
	screen:Destroy()
end

-- the claw's traits follow the player's luck too
local screen = Mock.Instance.new("Frame")
local panel = Mock.require(Arcade.client:FindFirstChild("ClawMenu")).panel(screen, false, actions)
for _, times in { 1, 2 } do
	state.luck = { claw = { trait = times, size = 1 }, other = times }
	panel.draw(state)
	Mock.step(1)
	for _, line in Odds.traits(times) do
		if line.id then
			check(words(screen)[Odds.text(line.percent)], `{line.name} at {times} times`)
		end
	end
end

-- the short form for the next upgrade never says a chance is gone or certain when it is not
local about = Mock.require(Arcade.client:FindFirstChild("OddsWindow")).about
check(about(51.997) == "52%" and about(0.00039528) == "0.0004%" and about(99.97) == "99.9%" and about(100) == "100%" and about(0) == "0%", "two digits, honestly")

-- the header's pills leave the coins their room, however many there are
for _, phone in { false, true } do
	local home = Mock.Instance.new("Frame")
	local window = Mock.require(Arcade.client:FindFirstChild("ClawMenu")).panel(home, phone, actions)
	window.draw(state)
	local right = 0
	for _, d in home:GetDescendants() do
		if d.Name == "Pill" then
			right = math.max(right, d.Position.X.Offset + d.Size.X.Offset)
		end
	end
	-- a box for 999,500,000, against the close button
	local header = if phone then 804 - 32 else 1120 - 56
	local close, box = if phone then 50 else 58, if phone then 170 else 230
	check(right > 0 and right + 10 <= header - close - 18 - box, "a pill lies on the coins")
	home:Destroy()
end

-- a phone's screen is scaled, and CanvasPosition is in real pixels there: a side button lands on the same
-- place, with the cards there drawn
for _, scale in { 0.5, 0.92 } do
	local home = Mock.Instance.new("Frame")
	local window = Mock.require(Arcade.client:FindFirstChild("ClawMenu")).panel(home, true, actions)
	window.draw(state)
	local list = home:FindFirstChild("Shelves", true)
	local function press(name: string): number
		home:FindFirstChild(name, true).Activated:Fire()
		Mock.step(2)
		return list.CanvasPosition.Y
	end
	local names = {}
	for _, d in home:GetDescendants() do
		if string.find(d.Name, "^Set_") then
			table.insert(names, d.Name)
		end
	end
	local whole = {}
	for _, name in names do
		whole[name] = press(name)
	end
	press(names[1])
	list.AbsoluteSize = roblox.Vector2.new(list.Size.X.Offset * scale, list.Size.Y.Offset * scale)
	local furthest = 0
	for _, name in names do
		check(math.abs(press(name) - whole[name] * scale) <= 1, `{name} lands on its section at {scale} of the size`)
		furthest = math.max(furthest, whole[name])
	end
	check(furthest > 1000, "a side button goes far down")
	home:Destroy()
end

Arcade.done("odds window")
