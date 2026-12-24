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
		return `{Pool.oneIn(each / 100)} EACH`, Pool.oneIn(each / 100)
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
		return Pool.oneIn(percent / 100)
	end
	local now, after = Pool.odds(Economy, 3, 1, { luck = true }), Pool.odds(Economy, 3, 2, { luck = true })
	check(words(screen)[`{short(now[5])} > {short(after[5])}`], `{file}: the next upgrade is counted with the potion`)
	-- the Lucky Play's own list
	for _, line in Odds.rarities(3, 1, true, true) do
		check(words(screen)[Pool.oneIn(line.percent / 100)], `{file}: the Lucky Play's {line.name} is counted with the potion`)
	end

	-- one way of writing a chance, everywhere on the window
	for text in words(screen) do
		check(text == "0%" or not string.find(text, "%d%% EACH") and not string.find(text, "^[%d%.]+%%$") and not string.find(text, "1:%d"), `{file}: "{text}" is not "1 in N"`)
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
			check(words(screen)[Pool.oneIn(line.percent / 100)], `{line.name} at {times} times`)
		end
	end
end

Arcade.done("odds window")
