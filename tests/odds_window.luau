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
local oneIn = Mock.require(Arcade.client:FindFirstChild("OddsWindow")).oneIn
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

-- turns to one of the three pages, and lets everything on it be drawn
local function turn(screen: any, page: string)
	screen:FindFirstChild("Tab_" .. page, true).Activated:Fire()
	Mock.step(1)
end

-- every chance under one heading of a page adds up to 100%
local function whole(screen: any, section: string): number
	local sum = 0
	for _, d in screen:FindFirstChild("Section_" .. section, true):GetDescendants() do
		if d.Name == "ChipPercent" then
			sum += tonumber((string.gsub(d.Text, "%%", ""))) :: number
		end
	end
	return sum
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
	local row = screen:FindFirstChild("Change_" .. state.tiers[5].rarity, true)
	check(row.Now.Text == short(now[5]) and row.After.Text == short(after[5]), `{file}: the next upgrade is counted with the potion`)
	-- the Lucky Play's own list
	for _, line in Odds.rarities(3, 1, true, true) do
		check(words(screen)[Odds.text(line.percent)] and words(screen)[oneIn(line.percent)], `{file}: the Lucky Play's {line.name} is counted with the potion`)
	end
	check(math.abs(whole(screen, "all") - 100) < 0.01 and math.abs(whole(screen, "lucky") - 100) < 0.01, `{file}: the rarities add up to 100%`)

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

	-- the other two pages: one on screen at a time, PLAY always beside it, and all that a roll can be
	for _, page in { "traits", "dice", "rarities", "dice" } do
		turn(screen, page)
		local up = 0
		for _, d in screen:FindFirstChild("Deck", true):GetChildren() do
			up += if string.find(d.Name, "^Page_") and d.Visible then 1 else 0
		end
		check(up == 1 and screen:FindFirstChild("Side", true).Visible, `{file}: {page} is alone beside PLAY`)
	end
	for _, line in Odds.cards({ kind = state.diceKind, worn = if state.diceWorn > 0 then state.diceWorn else state.diceKind, count = state.diceCount }, ({ ClawMenu = "claw", DropMenu = "drop", CannonMenu = "cannon" } :: any)[file]) do
		local card = screen:FindFirstChild(`Entry_face_{line.id}`, true)
		check(card and count(card, Odds.text(line.percent)) > 0, `{file}: the die's {line.name} is on the DICE page`)
	end
	for _, section in { "enchant", "bigbang", "divine", "stars" } do
		check(math.abs(whole(screen, section) - 100) < 0.01, `{file}: {section}'s traits add up to 100%`)
	end
	turn(screen, "traits")
	check(math.abs(whole(screen, "size") - 100) < 0.01 and whole(screen, "plain") >= 99.99, `{file}: sizes and no trait add up to 100%`)
	for _, line in Odds.sizes(1) do
		check(not line.id or count(screen:FindFirstChild(`Entry_size_{line.id}`, true), Odds.text(line.percent)) > 0, `{file}: {line.name} is under SIZES`)
	end
	screen:Destroy()
end

-- the claw's traits follow the player's luck too
local screen = Mock.Instance.new("Frame")
local panel = Mock.require(Arcade.client:FindFirstChild("ClawMenu")).panel(screen, false, actions)
for _, times in { 1, 2 } do
	state.luck = { claw = { trait = times, size = 1 }, other = times }
	panel.draw(state)
	turn(screen, "traits")
	for _, line in Odds.traits(times) do
		if line.id then
			check(words(screen)[Odds.text(line.percent)], `{line.name} at {times} times`)
		end
	end
end

-- the short form for the next upgrade never says a chance is gone or certain when it is not
local about = Mock.require(Arcade.client:FindFirstChild("OddsWindow")).about
check(about(51.997) == "52%" and about(0.00039528) == "0.0004%" and about(99.97) == "99.9%" and about(100) == "100%" and about(0) == "0%", "two digits, honestly")

-- the header's tabs leave the coins their room, however many there are
for _, phone in { false, true } do
	local home = Mock.Instance.new("Frame")
	local window = Mock.require(Arcade.client:FindFirstChild("ClawMenu")).panel(home, phone, actions)
	window.draw(state)
	local right = 0
	for _, d in home:GetDescendants() do
		if string.find(d.Name, "^Tab_") then
			right = math.max(right, d.Position.X.Offset + d.Size.X.Offset)
		end
	end
	-- a box for 999,500,000, against the close button
	local header = if phone then 804 - 32 else 1120 - 56
	local close, box = if phone then 50 else 58, if phone then 170 else 230
	check(right > 0 and right + 10 <= header - close - 18 - box, "a tab lies on the coins")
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

-- the numbers explain themselves, and the button never promises another machine's chances
do
	local home = Mock.Instance.new("Frame")
	local opened = nil
	local act = table.clone(actions) :: any
	act.open = function(name: string)
		opened = name
	end
	local poor = table.clone(state)
	poor.coins, poor.tickets, poor.luck = 5, 0, nil
	poor.tiers = table.clone(state.tiers)
	poor.tiers[1], poor.tiers[3] = table.clone(state.tiers[1]), table.clone(state.tiers[3])
	poor.tiers[1].playCost, poor.tiers[1].ticket = 0, false
	poor.tiers[3].playCost, poor.tiers[3].ticket = 6000, false
	local window = Mock.require(Arcade.client:FindFirstChild("ClawMenu")).panel(home, true, act)
	window.draw(poor)
	Mock.step(1)
	check(words(home)["FREE COMMON"], "too few coins: the button names the machine the free play is on")
	check(math.abs(whole(home, "free") - 100) < 0.01, "and that machine's chances are on show, adding up to 100%")
	home:FindFirstChild("Upgrade", true).Activated:Fire()
	check(opened == "clawpath", "UPGRADE opens the machine's steps")
	local bar, meter = home:FindFirstChild("Shares", true), home:FindFirstChild("Meter", true)
	check(bar and meter and words(home)["5 / 6,000"], "a bar of shares, and how far the coins are")
	local saving = table.clone(poor)
	saving.coins = 1500
	window.draw(saving)
	Mock.step(0.5)
	check(home:FindFirstChild("Meter", true) == meter and words(home)["1,500 / 6,000"] and meter:FindFirstChild("Fill").Size.X.Scale == 0.25, "coins fill the meter without drawing the page again")
	local first, line = bar:FindFirstChild("Share_Common"), nil
	for _, d in home:FindFirstChild("Section_free", true):GetDescendants() do
		if d.Name == "Chip" and words(d)["COMMON"] then
			line = d
		end
	end
	local white, rest: any = Mock.require(Arcade.client:FindFirstChild("Theme")).Colors.text, first:FindFirstChild("Words")
	first.MouseEnter:Fire()
	Mock.step(0.5)
	check(rest.Position.Y.Offset < 0 and line:FindFirstChildOfClass("UIStroke").Color == white, "pointing at a share lights it and its line")
	first.MouseLeave:Fire()
	Mock.step(0.5)
	check(rest.Position.Y.Offset == 0 and line:FindFirstChildOfClass("UIStroke").Color ~= white, "and leaving puts both back")
	line.MouseEnter:Fire()
	Mock.step(0.5)
	check(rest.Position.Y.Offset < 0, "and its line lights it too")
	line.MouseLeave:Fire()
	-- the pieces fill the inside of the border exactly, end to end
	local inside, block, pieces = 0, first.Position.X.Offset // 2, 0
	for _, d in bar:GetChildren() do
		if string.find(d.Name, "^Share_") then
			pieces += 1
			inside += d.Size.X.Offset
			check(d.Position.Y.Offset == block * 2 and d.Size.Y.Offset == -block * 4, `{d.Name}: the same border above and below`)
		end
	end
	local size: number? = nil
	for _, d in bar:GetDescendants() do
		if d.Name == "Picture" then
			size = size or d.Size.X.Offset
			check(d.Size.X.Offset == size, "every rarity's picture is the same size")
		elseif d.Name == "ShareName" then
			check(d.Position.X.Scale == 0.5 and d.Position.X.Offset == 0 and d.AnchorPoint.X == 0.5, "a rarity's name stands in the middle of its piece")
		end
	end
	check(size and first:FindFirstChild("ShareName", true), "the pieces have pictures, and the widest its name")
	check(inside + (pieces - 1) * block == bar.Size.X.Offset - block * 4, "and the same at both ends")
	local widths = Mock.require(Arcade.client:FindFirstChild("OddsShow")).widths({ 61, 22, 11, 5, 1, 0.05, 0.0009 }, 300, 20)
	local sum = 0
	for i, wide in widths do
		sum += wide
		check(wide >= 20 and (i == 1 or wide <= widths[i - 1]), `share {i} is wide enough, and no wider than a likelier one`)
	end
	check(sum == 300, "the shares fill the bar exactly")
	local rich = table.clone(poor)
	rich.coins = 1e6
	window.draw(rich)
	Mock.step(1)
	check(not words(home)["FREE COMMON"] and not home:FindFirstChild("Section_free", true), "with the coins it is this machine again")
	home:Destroy()
end

-- the page stays where the player was reading, whatever the game changes under it
do
	local home = Mock.Instance.new("Frame")
	local window = Mock.require(Arcade.client:FindFirstChild("ClawMenu")).panel(home, true, actions)
	local one = table.clone(state)
	one.tiers = table.clone(state.tiers)
	one.tiers[3] = table.clone(state.tiers[3])
	one.coins, one.tickets, one.toyBonus = 1e6, 0, 0
	one.tiers[3].playCost, one.tiers[3].ticket = 6000, false
	window.draw(one)
	Mock.step(1)
	local list = home:FindFirstChild("Shelves", true)
	list.CanvasPosition = require("@lune/roblox").Vector2.new(0, 700)
	Mock.step(0.5)

	local ticketed = table.clone(one)
	ticketed.tickets, ticketed.tiers = 1, table.clone(one.tiers)
	ticketed.tiers[3] = table.clone(one.tiers[3])
	ticketed.tiers[3].ticket = true
	window.draw(ticketed)
	Mock.step(0.5)
	check(home:FindFirstChild("Shelves", true) == list and list.CanvasPosition.Y == 700, "a ticket arriving leaves the page alone")
	check(words(home)["1 TICKET"] and words(home)["USE TICKET"], "and the plate and the button both say it")

	local function under(): number
		return home:FindFirstChild("Shelves", true).CanvasPosition.Y - home:FindFirstChild("Section_Divine", true).Position.Y.Offset
	end
	local before = under()
	local won = table.clone(ticketed)
	won.toyBonus, won.dry = 0.12, { claw = 4 }
	window.draw(won)
	Mock.step(0.5)
	check(home:FindFirstChild("Shelves", true) ~= list and math.abs(under() - before) <= 1, "a new toy builds the page again, in the same place")
	local lucky = table.clone(won)
	lucky.luck = { claw = { trait = 2, size = 1, rarity = true }, other = 2 }
	window.draw(lucky)
	Mock.step(0.5)
	check(math.abs(under() - before) <= 1, "so does a potion")
	home:Destroy()
end

-- everything that can be pointed at or tapped, on every page of every machine, has something to say
do
	local Tooltip = Mock.require(Arcade.client:FindFirstChild("Tooltip"))
	local Drawn, Sheet = Mock.require(Arcade.client:FindFirstChild("Icons")), Mock.require(Arcade.shared:FindFirstChild("IconSheet")).Icons
	local attach, makes = Tooltip.attach, {}
	Tooltip.attach = function(object: any, make: any, options: any)
		makes[object] = make
		return attach(object, make, options)
	end
	for _, file in { "ClawMenu", "DropMenu", "CannonMenu" } do
		local home = Mock.Instance.new("Frame")
		local window = Mock.require(Arcade.client:FindFirstChild(file)).panel(home, true, actions)
		window.draw(state)
		Mock.step(1)
		for _, page in { "rarities", "traits", "dice" } do
			turn(home, page)
			local told = 0
			for _, d in home:GetDescendants() do
				local make = makes[d]
				local tip = make and make()
				if tip then
					told += 1
					check(tip.title and tip.title ~= "" and (not tip.icon or Sheet[tip.icon] or Drawn.Art[tip.icon]), `{file} {page}: {d.Name} has a title and a picture that exists`)
					if d.Name == "Chip" or string.find(d.Name, "^Benefit_") then
						check(#(tip.text or "") > 10 or #(tip.rows or {}) > 0, `{file} {page}: {d.Name} is explained`)
					end
				end
			end
			check(told >= 8, `{file} {page}: {told} things explain themselves`)
		end
		home:Destroy()
	end
	Tooltip.attach = attach
end

-- a plate that hugs its words settles, whatever a pixel of rounding does while its window is small
do
	local Ui = Mock.require(Arcade.client:FindFirstChild("Ui"))
	local V = require("@lune/roblox").Vector2
	local plate, row = Mock.Instance.new("Frame"), Mock.Instance.new("Frame")
	plate.Size = require("@lune/roblox").UDim2.new()
	row.AbsoluteSize = V.new(20, 3)
	Ui.hug(plate, row, 40)
	local asked, small = 0, true
	plate:GetPropertyChangedSignal("Size"):Connect(function()
		asked += 1
		if small and asked < 200 then
			row.AbsoluteSize = V.new(if asked % 2 == 0 then 20 else 23, 3)
		end
	end)
	row.AbsoluteSize = V.new(23, 3)
	check(asked < 10, `it answers a few times a frame, not {asked}`)
	Mock.step(0.5)
	small = false
	row.AbsoluteSize = V.new(100, 40)
	Mock.step(0.2)
	check(plate.Size.X.Offset == 100, "and still ends as wide as its words")
end

Arcade.done("odds window")
