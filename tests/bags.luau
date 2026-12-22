-- Bags and the inventory, as rules and on screen.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local saves = require("./saves")

local V = roblox.Vector3
local check, load = Arcade.check, Arcade.load

local game = Arcade.start()
game.enter()
local players, player, gui, character, toServer = game.players, game.player, game.gui, game.character, game.toServer
local goTo, findButton, buttonNamed, click, play, collectAll = game.goTo, game.findButton, game.buttonNamed, game.click, game.play, game.collectAll
local toyFolder, padPosition = game.toyFolder, game.padPosition

-- bags and the inventory
do
	local Bags = load("Bags")
	local Rules = load("Rules")
	local Economy = load("Economy")
	local data = Rules.newData()
	check(Rules.equippedBag(data) == 1 and Rules.stat(data, Economy, "bag") == Bags.List[1].capacity, "starts with the sack")
	check(not Rules.equipBag(data, Economy, 2), "cannot wear a bag that is not bought")
	for tier, fits in { 1, 2, 3, 5, 7, 9, 11 } do
		check(Bags.List[fits].capacity >= Economy.ToyTiers[tier].voxels, "a whole toy of tier " .. tier .. " fits bag " .. fits)
	end
	check(Bags.List[1].capacity < Economy.ToyTiers[1].voxels * Economy.ColossalBulk, "a Colossal toy overflows the first bag")
	data.coins = 100000
	for _ = 1, 3 do
		check(Rules.buy(data, Economy, "bag"), "buys bags in order")
	end
	check(Rules.equippedBag(data) == 4 and Bags.List[4].reach > Bags.List[5].reach, "a new bag is put on; magnet reaches far")
	data.bagVoxels = Bags.List[2].capacity + 20 -- fits bag 3, not bag 2
	check(not Rules.equipBag(data, Economy, 2), "a bag too small for the load is refused")
	check(Rules.equipBag(data, Economy, 3) and Rules.stat(data, Economy, "bag") == Bags.List[3].capacity, "swaps back")
	local back = Rules.sanitize({ upgrades = { bag = 1 }, bag = 9, stash = { { id = "biscuit_bot", mult = 1.1, removed = 4 }, "junk", { mult = 1 } } }, Economy)
	check(back.bag == 0 and #back.stash == 1 and back.stash[1].removed == 4, "bad saved bags and toys are dropped")
	local kept = Rules.sanitize({ stash = { { id = "biscuit_bot", mult = 1, removed = 0, trait = "golden", size = "huge" } } }, Economy)
	check(kept.stash[1].trait == "golden" and kept.stash[1].size == "huge", "a stored toy keeps its trait and size")
	local full = {}
	for i = 1, 30 do
		full[i] = { id = "biscuit_bot", mult = 1, removed = 0 }
	end
	check(#Rules.sanitize({ stash = full }, Economy).stash == Rules.StashMax, "the shelf of stored toys is capped")
end

-- the inventory on screen: put the toy away, win another, swap, and wear an old bag
do
	collectAll()
	goTo(padPosition + V.new(0, 0, 9))
	if #toyFolder:GetChildren() == 0 then
		play(1, true)
	end
	local first = toyFolder:GetChildren()[1].Name
	click("Side_items")
	check(findButton("PUT AWAY"), "the inventory shows the toy on the pad")
	buttonNamed("PUT AWAY").Activated:Fire()
	Mock.step(0.3)
	check(#toyFolder:GetChildren() == 0 and findButton("^ SMASH$"), "the toy moves to the inventory")
	buttonNamed("^ X$").Activated:Fire()
	play(1, true)
	check(#toyFolder:GetChildren() == 1, "an empty pad takes the next win")
	play(1, true) -- with the pad busy, this win goes to the inventory
	toServer:FireServer("placeToy", 1)
	Mock.step(0.3)
	check(toyFolder:GetChildren()[1].Name == first, "a stored toy goes back on the pad")
	players.PlayerRemoving:Fire(player)
	Mock.step(0.5)
	check(#saves.record(42).Data.stash == 2 and saves.record(42).Data.pad.id == first, "stored toys are saved")
	saves.edit(42, function(data)
	data.upgrades.bag = 4
end)
	players.PlayerAdded:Fire(player)
	Mock.step(1)
	click("Side_items")
	buttonNamed("BAGS").Activated:Fire()
	check(findButton("WEAR"), "owned bags can be worn")
	toServer:FireServer("equipBag", 2)
	Mock.step(0.3)
	check(character:FindFirstChild("BagOnBack"), "the bag shows on the back")
	for _, name in { "TOOLS", "TOYS" } do
		buttonNamed(name).Activated:Fire()
	end
	buttonNamed("^ X$").Activated:Fire()
	-- the backpack opens and shuts from the keyboard and from the bag meter
	local input = Mock.game:GetService("UserInputService")
	local function press(name: string)
		input.InputBegan:Fire({ KeyCode = roblox.Enum.KeyCode[name] }, false)
		Mock.step(0.5)
	end
	press("B")
	check(findButton("BAGS"), "B opens the backpack")
	press("B")
	check(not findButton("BAGS"), "B shuts it again")
	for _, object in gui:GetDescendants() do
		if object.Name == "BagMeter" then
			object.Activated:Fire()
		end
	end
	Mock.step(0.5)
	check(findButton("BAGS"), "the bag meter opens the backpack")
	-- a worker sweeping redraws the open backpack all the time: the buttons must outlive it
	local function named(name: string)
		for _, object in gui:GetDescendants() do
			if object.ClassName == "TextButton" and object.Name == name then
				return object
			end
		end
		return nil
	end
	local bigger, shelf = named("BiggerBag"), findButton("^ SMASH$") or findButton("^ SWAP IN$")
	toServer:FireServer("placeToy", 1) -- changes what the backpack shows
	Mock.step(0.3)
	check(bigger and named("BiggerBag") == bigger, "BIGGER BAG is the same button after a redraw")
	check(shelf and shelf.Parent, "a toy's button is the same after a redraw")
	buttonNamed("TOOLS").Activated:Fire()
	buttonNamed("IN SHOP").Activated:Fire()
	Mock.step(0.5)
	check(findButton("^ GEAR") and findButton("NEED "), "a locked weapon in the backpack leads to it in UPGRADES")
	buttonNamed("^ X$").Activated:Fire()
	Mock.step(0.5)
end

-- every tab, opened again from shut: the grid is there and each thing has one card -------------
do
	local Tools = load("Tools")
	local camera = Mock.workspace.CurrentCamera
	local function cards(): ({ any }, any)
		local found, grid = {}, nil
		for _, object in gui:GetDescendants() do
			if string.find(object.Name, "^Item_") and object.Parent.ClassName == "ScrollingFrame" then
				table.insert(found, object)
				grid = grid or object.Parent:FindFirstChildOfClass("UIGridLayout")
			end
		end
		return found, grid
	end
	local function named(card: any): boolean
		for _, object in card:GetDescendants() do
			if object.ClassName == "TextLabel" then
				for _, tool in Tools.List do
					if object.Text == tool.name then
						return true
					end
				end
			end
		end
		return false
	end
	-- `open` is how many of the tools are not locked behind the shop
	local function tools(at: string, open: number)
		local found, grid = cards()
		check(grid ~= nil, `{at}: the tool cards have no grid`)
		check(#found == #Tools.List, `{at}: {#found} cards for {#Tools.List} tools`)
		local shop = 0
		for _, card in found do
			check(named(card), `{at}: a card without a tool on it`)
			for _, object in card:GetDescendants() do
				if object.ClassName == "TextLabel" and object.Text == "IN SHOP" then
					shop += 1
				end
			end
		end
		check(shop == #Tools.List - open, `{at}: {shop} locked tools, with {open} open`)
	end
	local function reopen(name: string)
		buttonNamed(name).Activated:Fire()
		Mock.step(0.5)
		buttonNamed("^ X$").Activated:Fire()
		Mock.step(0.5)
		click("Side_items")
		Mock.step(0.5)
	end
	local function everyTab(at: string, open: number)
		click("Side_items")
		Mock.step(0.5)
		for _, name in { "TOOLS", "BAGS", "TOOLS", "TOYS", "TOOLS" } do
			reopen(name)
			local found, grid = cards()
			check(#found > 0 and grid, `{at}: {name} is empty when opened again`)
			if name == "TOOLS" then
				tools(at, open)
			end
		end
		buttonNamed("^ X$").Activated:Fire()
		Mock.step(0.5)
	end
	for _, view in { { "desktop", 1280, 720 }, { "phone", 844, 390 } } do
		camera.ViewportSize = roblox.Vector2.new(view[2], view[3])
		Mock.step(1)
		everyTab(`{view[1]}, one tool`, 1)
	end
	players.PlayerRemoving:Fire(player)
	Mock.step(0.5)
	saves.edit(42, function(data)
		for _, tool in Tools.List do
			data.tools[tool.id] = true
		end
	end)
	players.PlayerAdded:Fire(player)
	Mock.step(1)
	for _, view in { { "desktop", 1280, 720 }, { "phone", 844, 390 } } do
		camera.ViewportSize = roblox.Vector2.new(view[2], view[3])
		Mock.step(1)
		everyTab(`{view[1]}, every tool`, #Tools.List)
	end
end

Arcade.done("bag")
