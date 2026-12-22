-- lune run tests/collection     (from the game folder)
-- The toy collection cabinet: a place for every toy, what has been won marked on it, the toys and
-- prompts a client stands there, and the BOOK opening on the toy that was asked about.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local V = roblox.Vector3
local check, load = Arcade.check, Arcade.load
local Collection, Economy, Rooms, Layout = load("Collection"), load("Economy"), load("Rooms"), load("MapLayout")

local toys = {}
for _, module in Arcade.shared:FindFirstChild("Toys"):GetChildren() do
	table.insert(toys, Mock.require(module))
end
table.sort(toys, function(a, b)
	return a.id < b.id
end)

-- the shelves ----------------------------------------------------------------
local counts = table.create(#Economy.ToyTiers, 0)
local tierOf = {}
for _, toy in toys do
	for tier, info in Economy.ToyTiers do
		if info.rarity == toy.rarity then
			counts[tier] += 1
			tierOf[toy.id] = tier
		end
	end
end
local shelves = Collection.shelves(counts)
local placed = 0
local width = Rooms.shelfWidth({ w = 48 }, 0)
for row, shelf in shelves do
	check(shelf.count <= Collection.ACROSS, `shelf {row} is not over full`)
	placed += shelf.count
	local x, y = Collection.slot(row, shelf.count, shelf.count)
	check(x + Collection.PITCH / 2 <= width / 2, `shelf {row} fits between the pillars`)
	check(y + 2.9 < Layout.wall.height - 3, `shelf {row} is under the roof`)
end
check(placed == #toys, "every toy has a place")
check(Collection.value(1) == math.floor(Economy.ToyTiers[1].value * Economy.Worth + 0.5), "a plain toy is worth its parts")
check(Collection.value(1, "golden", "huge") > Collection.value(1, "golden"), "a bigger one is worth more")

-- in the game ----------------------------------------------------------------
local game = Arcade.start()
game.enter()
local plot = game.plot
local cabinet = plot.Shelves

local places = {}
for _, part in cabinet:GetChildren() do
	if part:GetAttribute("Toy") then
		places[part:GetAttribute("Toy")] = part
	end
end
for _, toy in toys do
	check(places[toy.id], `{toy.id} has a place in the room`)
end

local won, other = toys[1], toys[2]
game.rejoin(function(data)
	table.clear(data.won)
	data.won[won.id] = 2
	data.finds[won.id] = { ["golden:huge"] = 1 }
end)
check(places[won.id]:GetAttribute("Find") == "golden:huge", "a won toy is marked with its best find")
check(places[other.id]:GetAttribute("Find") == nil, "the rest are not")

local function stand(id: string): any
	return Mock.workspace.CollectionView:FindFirstChild("Stand_" .. id)
end
game.goTo(places[won.id].Position + (places[won.id].CFrame.LookVector * -4) - V.new(0, places[won.id].Position.Y - 3, 0))
Mock.step(4)
check(#Mock.workspace.CollectionView:GetChildren() >= #toys, "standing near fills the shelves")
local mine = stand(won.id)
check(mine and mine:FindFirstChild(won.id), "the won toy stands there")
check(not stand(other.id):FindFirstChild(other.id), "one not won is a question mark")
local prompt = mine.PromptPoint.Collection
check(prompt.ObjectText == won.name, "the prompt names the toy")
check(string.find(prompt.ActionText, "worth", 1, true), "and says what it is worth")
for _, toy in toys do
	check(stand(toy.id).PromptPoint.Collection, `{toy.id} has a prompt`)
end

prompt.Triggered:Fire(game.player)
Mock.step(1)
check(string.find(game.texts(), won.name, 1, true), "the prompt opens the BOOK on that toy")

game.goTo(V.new(2000, 5, 2000))
Mock.step(2)
check(#Mock.workspace.CollectionView:GetChildren() == 0, "far away, nothing is kept")

Arcade.done("toy collection")
