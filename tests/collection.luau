-- lune run tests/collection     (from the game folder)
-- The toy collection cabinet: a place for every toy, what has been won marked on it, the toys and
-- prompts a client stands there, and the BOOK opening on the toy that was asked about.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local V = roblox.Vector3
local check, load = Arcade.check, Arcade.load
local Collection, Economy, Layout = load("Collection"), load("Economy"), load("MapLayout")

local toys = {}
for _, module in Arcade.shared:FindFirstChild("Toys"):GetChildren() do
	table.insert(toys, Mock.require(module))
end
table.sort(toys, function(a, b)
	return a.id < b.id
end)

-- the shelves ----------------------------------------------------------------
local counts = table.create(#Economy.ToyTiers, 0)
for _, toy in toys do
	for tier, info in Economy.ToyTiers do
		if info.rarity == toy.rarity then
			counts[tier] += 1
		end
	end
end
-- every toy of every rarity gets one place on some page, however many there are
local function fits(counts: { number }, what: string): { any }
	local pages = Collection.pages(counts)
	local placed = table.create(#counts, 0)
	for n, page in pages do
		check(#page >= 1 and #page <= Collection.ROWS, `{what}: page {n} has room for its shelves`)
		for row, shelf in page do
			check(shelf.count >= 1 and shelf.count <= Collection.ACROSS, `{what}: no shelf is over full`)
			check(shelf.first == placed[shelf.tier] + 1, `{what}: toys follow on`)
			placed[shelf.tier] += shelf.count
			local x, y = Collection.slot(row, #page, shelf.count, shelf.count)
			check(x + 1.75 <= Collection.WIDTH / 2 + 0.3, `{what}: a shelf fits between the pillars`)
			check(y + Collection.side(#page, shelf.count) * 1.12 < Collection.BASE + Collection.HEIGHT + 0.6,
				`{what}: the top toy is under the cornice`)
		end
	end
	for tier, count in counts do
		check(placed[tier] == count, `{what}: every toy of tier {tier} has a place`)
	end
	return pages
end
local pages = fits(counts, "today")
check(#pages == 2 and pages[2][1].tier == Collection.RARE, "Legendary and up have a page of their own")
check(#fits({ 10, 10, 10, 9, 14, 12, 10 }, "more rare toys") == 2, "two pages hold many more rare ones")
fits({ 30, 30, 30, 30, 70, 40, 25 }, "far more")
fits({ 10, 0, 23, 0, 0, 0, 1 }, "gaps")
check(Collection.BASE + Collection.HEIGHT + 3 < Layout.wall.height, "the cabinet is under the roof")
check(Collection.value(1) == math.floor(Economy.ToyTiers[1].value * Economy.Worth + 0.5), "a plain toy is worth its parts")
check(Collection.value(1, "golden", "huge") > Collection.value(1, "golden"), "a bigger one is worth more")

-- in the game ----------------------------------------------------------------
local game = Arcade.start()
game.enter()
local plot = game.plot
local cabinet = plot.Shelves

local common, rare = {}, {}
for _, toy in toys do
	if toy.rarity == "Common" then
		table.insert(common, toy)
	elseif toy.rarity == "Divine" then
		table.insert(rare, toy)
	end
end
local won, other, divine = common[1], common[2], rare[1]
game.rejoin(function(data)
	table.clear(data.won)
	data.won[won.id], data.won[divine.id] = 2, 1
	data.finds[won.id] = { ["golden:huge"] = 1 }
end)
check(cabinet:GetAttribute("Find_" .. won.id) == "golden:huge", "a won toy is marked with its best find")
check(cabinet:GetAttribute("Find_" .. other.id) == nil, "the rest are not")

local function view(): any
	return Mock.workspace.CollectionView
end
local function stand(id: string): any
	return view():FindFirstChild("Stand_" .. id)
end
local middle = cabinet.Middle.CFrame
game.goTo((middle * roblox.CFrame.new(0, 3, 6)).Position - V.new(0, 2, 0))
Mock.step(4)
local mine = stand(won.id)
check(mine and mine:FindFirstChild(won.id), "the won toy stands there")
check(stand(other.id) and not stand(other.id):FindFirstChild(other.id), "one not won is a question mark")
check(not stand(divine.id), "the rare ones are a page away")
local prompt = mine.PromptPoint.Collection
check(prompt.ObjectText == won.name, "the prompt names the toy")
check(string.find(prompt.ActionText, "worth", 1, true), "and says what it is worth")

local arrows = view().Arrows
local nextPrompt = arrows.Next.CollectionPage
check(nextPrompt.Enabled and arrows.Back.CollectionPage.Enabled, "both buttons answer from the middle")
check(nextPrompt.GamepadKeyCode ~= arrows.Back.CollectionPage.GamepadKeyCode, "each with a button of its own")
local cap = arrows.NextCap
local rest = cap.Position
nextPrompt.Triggered:Fire(game.player)
Mock.step(0.08)
check((cap.Position - rest).Magnitude > 0.15, "the pressed button goes in")
Mock.step(4)
check((cap.Position - rest).Magnitude < 0.01, "and comes back out")
check(not view():FindFirstChild("Wipe"), "the bar of light has left")
check(stand(divine.id) and stand(divine.id):FindFirstChild(divine.id), "the next page shows the rare ones")
check(not stand(won.id), "and takes the first page down")
arrows.Back.ClickDetector.MouseClick:Fire(game.player)
Mock.step(4)
check(stand(won.id), "a click turns back")

-- hammering the buttons leaves one page, whole, with nothing behind
for i = 1, 9 do
	(if i % 3 == 0 then arrows.Back else arrows.Next).ClickDetector.MouseClick:Fire(game.player)
	Mock.step(0.05)
end
Mock.step(4)
local stands, pagesUp = 0, 0
local names = {}
for _, child in view():GetChildren() do
	if string.match(child.Name, "^Stand_") then
		stands += 1
		check(not names[child.Name], "no toy is stood twice")
		names[child.Name] = true
	elseif child.Name == "Page" then
		pagesUp += 1
	end
end
local sizes = {}
for _, page in pages do
	local n = 0
	for _, shelf in page do
		n += shelf.count
	end
	sizes[n] = true
end
check(pagesUp == 1 and sizes[stands] and not view():FindFirstChild("Wipe"), "spamming ends on one whole page")

local seen = {}
for page = 1, #pages do
	for _, toy in toys do
		local found = stand(toy.id)
		if found then
			seen[toy.id] = found.PromptPoint.Collection ~= nil
		end
	end
	view().Arrows.Next.ClickDetector.MouseClick:Fire(game.player)
	Mock.step(4)
end
for _, toy in toys do
	check(seen[toy.id], `{toy.id} is on a page, with a prompt`)
end

while not stand(won.id) do
	view().Arrows.Next.ClickDetector.MouseClick:Fire(game.player)
	Mock.step(4)
end
stand(won.id).PromptPoint.Collection.Triggered:Fire(game.player)
Mock.step(1)
check(string.find(game.texts(), won.name, 1, true), "the prompt opens the BOOK on that toy")

game.goTo(V.new(2000, 5, 2000))
Mock.step(2)
check(#view():GetChildren() == 0, "far away, nothing is kept")

Arcade.done("toy collection")
