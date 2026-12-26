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

-- the toys: one on the pad, the rest in the queue, and picking one swaps the two
local function named(name: string)
	for _, object in gui:GetDescendants() do
		if object.ClassName == "TextButton" and object.Name == name then
			return object
		end
	end
	return nil
end
local function byName(name: string): any
	for _, object in gui:GetDescendants() do
		if object.Name == name then
			return object
		end
	end
	return nil
end
local latest: any = nil
local function state(): any
	latest = game.last.state or latest
	return latest
end
local function toyTiles(): { string }
	local found = {}
	for _, object in gui:GetDescendants() do
		if string.find(object.Name, "^Card_toy") then
			table.insert(found, object.Name)
		end
	end
	table.sort(found)
	return found
end
do
	collectAll()
	goTo(padPosition + V.new(0, 0, 9))
	while #state().stash < 2 do
		play(1, true)
	end
	local onPad, second = state().toy, state().stash[1]
	local all = {}
	for _, toy in { onPad, second, state().stash[2] } do
		check(not all[toy.number], "every toy has a number of its own")
		all[toy.number] = toy.id
	end
	click("Side_items")
	Mock.step(0.5)
	check(#toyTiles() == 3, "one tile for each toy")
	-- every item lists its numbers, with a picture beside each
	local function stats(): { [string]: { text: string, icon: boolean } }
		local found = {}
		for _, line in byName("Stats"):GetChildren() do
			if line:IsA("Frame") and line.Visible then
				local text, icon = "", line:FindFirstChild("Well").Visible
				for _, part in line:FindFirstChild("Value"):GetChildren() do
					if part.Name == "Words" then
						text ..= part.Text
					elseif part:IsA("GuiObject") then
						icon = true
					end
				end
				found[line:FindFirstChild("Name").Text] = { text = text, icon = icon }
			end
		end
		return found
	end
	local WANT = {
		toys = { ["Worth about"] = true, ["Its Core"] = true, ["Hits to smash"] = false, Toughness = false, ["Left to smash"] = false, ["Bag space"] = true,
			["Grip bonus"] = false, ["Ticket chance"] = false, ["Sell bonus"] = false, ["Times won"] = false },
		bags = { Holds = true, ["Room left"] = true, ["Full load"] = true, Reach = false, ["With magnet"] = false, Bag = false },
		tools = { Damage = true, ["Per second"] = true, ["Works from"] = false, ["Breaks off"] = false },
	}
	for _, section in { "bags", "tools", "toys" } do
		named("Section_" .. section).Activated:Fire()
		Mock.step(0.3)
		local tiles = {}
		for _, object in gui:GetDescendants() do
			if object.ClassName == "TextButton" and string.find(object.Name, "^Card_") then
				table.insert(tiles, object)
			end
		end
		check(#tiles == ({ bags = #load("Bags").All, tools = #load("Tools").List, toys = 3 })[section], "a tile for every one of the " .. section)
		for _, tile in tiles do
			tile.Activated:Fire()
			Mock.step(0.1)
			local shown = stats()
			for title in WANT[section] do
				local name = string.upper(title)
				check(shown[name] and shown[name].text ~= "" and shown[name].icon, `{tile.Name} shows {name}`)
			end
			check(section == "toys" or shown.PRICE == nil or shown.PRICE.icon, tile.Name .. " has a coin by its price")
		end
	end
	named("Card_toy" .. onPad.number).Activated:Fire()
	Mock.step(0.3)
	check(findButton("SMASH IT"), "it opens on the toy on the pad")
	-- looking at another one changes nothing
	named("Card_toy" .. second.number).Activated:Fire()
	Mock.step(1.5)
	check(state().toy.number == onPad.number and #toyFolder:GetChildren() == 1, "a tile only shows the toy")
	-- pressed twice before the server answers, and once more, late: it moves once
	local before = toyTiles()
	buttonNamed("PUT ON PAD").Activated:Fire()
	toServer:FireServer("placeToy", second.number)
	toServer:FireServer("placeToy", second.number)
	Mock.step(4)
	check(state().toy.number == second.number and #toyFolder:GetChildren() == 1 and toyFolder:GetChildren()[1].Name == second.id, "the chosen toy is on the pad")
	check(#state().stash == 2 and state().stash[1].number == onPad.number, "the toy that was there has its place in the queue")
	check(table.concat(toyTiles(), ",") == table.concat(before, ","), "the same toys, each with the same tile")
	check(findButton("SMASH IT"), "and the window says so")
	for _, wrong in { 0, -1, 1.5, 99999, 0 / 0, "1", {} } :: { any } do
		toServer:FireServer("placeToy", wrong)
	end
	-- back and forth many times
	for i = 1, 12 do
		toServer:FireServer("placeToy", state().stash[i % 2 + 1].number)
		Mock.step(0.3)
	end
	local seen = {}
	for _, toy in { state().toy, state().stash[1], state().stash[2] } do
		check(all[toy.number] == toy.id and not seen[toy.number], "no toy is lost or doubled")
		seen[toy.number] = true
	end
	check(#state().stash == 2, "still three toys")
	buttonNamed("^ X$").Activated:Fire()
	local first = state().toy.id
	players.PlayerRemoving:Fire(player)
	Mock.step(0.5)
	check(#saves.record(42).Data.stash == 2 and saves.record(42).Data.pad.id == first, "stored toys are saved")
	saves.edit(42, function(data)
	data.upgrades.bag = 4
end)
	players.PlayerAdded:Fire(player)
	Mock.step(1)
	click("Side_items")
	named("Section_bags").Activated:Fire()
	Mock.step(0.3)
	check(findButton("WEARING"), "it opens on the bag being worn")
	named("Card_lunchbox").Activated:Fire()
	Mock.step(0.3)
	buttonNamed("^ WEAR$").Activated:Fire()
	Mock.step(0.3)
	check(state().bag == 2 and findButton("WEARING"), "an owned bag can be worn")
	check(character:FindFirstChild("BagOnBack"), "the bag shows on the back")
	-- a frame longer than the fill's longest step (a slow phone, a window being resized) once threw
	local worn = character:FindFirstChild("BagOnBack")
	Mock.workspace.CurrentCamera.CFrame = roblox.CFrame.new(game.rootPart.Position)
	character.PrimaryPart = game.rootPart
	Mock.step(0.2, 0.05) -- it takes the bag up as it is
	local session = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[player]
	local carried = session.data.bagVoxels
	session.data.bagVoxels, session.dirty = 100, true -- then its load changes
	worn:SetAttribute("Fill", 0.5)
	Mock.step(0.5, 0.5) -- the game calls it with the whole frame
	for _, problem in Mock.errors do
		check(false, tostring(problem))
	end
	for _, said in Mock.warnings do
		check(not string.find(said, "clamp") and not string.find(said, "max must"), said)
	end
	session.data.bagVoxels, session.dirty = carried, true
	-- the guide card's step names shrink to fit: beside their pictures they once broke in two
	local names = 0
	for _, d in gui:GetDescendants() do
		if d.Name == "StepName" then
			names += 1
			check(d.TextScaled and not d.TextWrapped, `{d.Text} can break in two`)
		end
	end
	check(names == 8, "the card's steps have their names")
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
	local act, tile = named("Act"), toyTiles()[1]
	local root = named(tile)
	toServer:FireServer("placeToy", state().stash[1].number)
	Mock.step(0.3)
	check(act and named("Act") == act and named(tile) == root, "the buttons are the same after a redraw")
	named("Section_tools").Activated:Fire()
	named("Card_nuke").Activated:Fire()
	Mock.step(0.3)
	buttonNamed("SEE IN UPGRADES").Activated:Fire()
	Mock.step(0.5)
	check(findButton("^ GEAR") and findButton("BUY WEAPON"), "a locked tool leads to it in UPGRADES")
	buttonNamed("^ X$").Activated:Fire()
	Mock.step(0.5)
end

-- every section, opened again from shut, shows every bag and tool once ---------------------------
do
	local Tools, Bags = load("Tools"), load("Bags")
	local camera = Mock.workspace.CurrentCamera
	local function everything(at: string, open: number)
		click("Side_items")
		Mock.step(0.5)
		for _, id in { "tools", "bags", "tools", "toys", "tools" } do
			named("Section_" .. id).Activated:Fire()
			Mock.step(0.3)
			buttonNamed("^ X$").Activated:Fire()
			Mock.step(0.5)
			click("Side_items")
			Mock.step(0.5)
			local count, locks = 0, 0
			for _, object in gui:GetDescendants() do
				if object.ClassName == "TextButton" and string.find(object.Name, "^Card_") then
					count += 1
				elseif object.Name == "Mark" and string.find(object.Parent.Parent.Name, "^Card_") and #object:GetChildren() > 0 then
					locks += 1
				end
			end
			local list = if id == "tools" then Tools.List elseif id == "bags" then Bags.All else { state().toy, table.unpack(state().stash) }
			check(count == #list, `{at}: {count} tiles for {#list} {id}`)
			if id == "tools" then
				check(locks == #Tools.List - open, `{at}: {locks} locked tools, with {open} open`)
			end
			if id == "toys" then
				continue
			end
			-- each one can be looked at, and says what it is
			for _, item in list do
				named("Card_" .. item.id).Activated:Fire()
				Mock.step(0.1)
				local title = gui:FindFirstChild("Title", true)
				check(title and title.Text == item.name, `{at}: {item.name} does not show`)
			end
			Mock.step(2)
		end
		buttonNamed("^ X$").Activated:Fire()
		Mock.step(0.5)
	end
	for _, view in { { "desktop", 1280, 720 }, { "phone", 844, 390 } } do
		camera.ViewportSize = roblox.Vector2.new(view[2], view[3])
		Mock.step(1)
		everything(`{view[1]}, fists and hammer`, 2)
	end
	players.PlayerRemoving:Fire(player)
	Mock.step(0.5)
	saves.edit(42, function(data)
		data.stash, data.pad = {}, nil
		for _, tool in Tools.List do
			data.tools[tool.id] = true
		end
	end)
	players.PlayerAdded:Fire(player)
	Mock.step(1)
	click("Side_items")
	named("Section_tools").Activated:Fire()
	named("Card_bat").Activated:Fire()
	Mock.step(0.3)
	buttonNamed("^ EQUIP$").Activated:Fire()
	Mock.step(3)
	check(findButton("^ IN HAND$"), "a tool can be put in hand")
	-- the bar on the back runs to how full the bag is, for each of the twenty
	local session = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[player]
	local BagModels, Rules, Economy = Mock.require(Arcade.shared:FindFirstChild("Models"):FindFirstChild("BagModels")), Mock.require(Arcade.shared:FindFirstChild("Rules")), load("Economy")
	local pack = Mock.require(Arcade.server:FindFirstChild("Gear"))
	player.Character.PrimaryPart = player.Character:FindFirstChild("HumanoidRootPart")
	camera.CFrame = player.Character.PrimaryPart.CFrame * roblox.CFrame.new(0, 2, 12)
	session.data.upgrades.bag = #Bags.List - 1
	session.passes.vip, session.passes.unlimited_bag = true, true
	player.HasRobloxSubscription = true
	Mock.step(0.3)
	for _, bag in Bags.Special do
		check(Rules.ownsBag(session.data, bag.index), bag.name .. " is lent")
	end
	for _, bag in Bags.All do
		session.data.bag, session.data.bagVoxels = bag.index, 0
		pack.wearBag(session)
		local worn = player.Character:FindFirstChild("BagOnBack")
		check(worn:GetAttribute("Bag") == bag.id and worn:GetAttribute("Fill") == 0, bag.id .. " is worn, and empty")
		local list, bar = BagModels.raw(bag.id)
		local function filled(): number
			local wide = 0
			for _, part in worn:GetChildren() do
				local piece = part:GetAttribute("Piece")
				if piece and list[piece].part == "fill" and part.Transparency < 1 then
					wide += if bar.cells > 1 then 1 / bar.cells else part.Size.X / (bar.w * worn:GetAttribute("Scale"))
				end
			end
			return wide
		end
		-- in the bag's own space, with every Transform back to nothing, as a character's Animator leaves it
		local function edges(): (number, number)
			local low, high = math.huge, -math.huge
			for _, part in worn:GetChildren() do
				local piece = part:GetAttribute("Piece")
				if piece and list[piece].part == "fill" and part.Transparency < 1 then
					local at = worn:GetAttribute("Frame"):Inverse() * part.Joint.C0
					low, high = math.min(low, at.X - part.Size.X / 2), math.max(high, at.X + part.Size.X / 2)
				end
			end
			return low / worn:GetAttribute("Scale"), high / worn:GetAttribute("Scale")
		end
		Mock.step(1.5, 0.05)
		check(filled() < 0.02, `{bag.id}: an empty bar, {filled()}`)
		local room = if bag.endless then 4000 else Rules.stat(session.data, Economy, "bag")
		local last, start = 0, nil
		for _, share in { 0.5, 1 } do
			session.data.bagVoxels = room * share
			pack.fillBag(session)
			Mock.step(1.5, 0.05)
			check(filled() > last + 0.1, `{bag.id}: the bar grows, {last} to {filled()}`)
			last = filled()
			if not bar.pop then
				local low, high = edges()
				local from = if bar.way > 0 then low else high -- the end it fills from
				start = start or from
				check(math.abs(from - start) < 0.05, `{bag.id}: it fills from one end, {start} to {from}`)
			end
		end
		check(bag.endless or last > 0.97 and worn:GetAttribute("Words") == "FULL!", `{bag.id}: full, {last}`)
	end
	session.data.bagVoxels = 0
	-- what turns keeps turning at the time a real server gives: a CFrame loses the turn of a huge angle
	local BagPose = Mock.require(Arcade.shared:FindFirstChild("Models"):FindFirstChild("BagPose"))
	local turning = 0
	for _, bag in Bags.All do
		for _, spec in (BagModels.raw(bag.id)) do
			if spec.anim and spec.anim.kind == "turn" then
				turning += 1
				for i = 0, 4 do
					local t = 1.79e9 + i * 0.37
					local step = BagPose.moved(spec.anim, t, roblox.CFrame.identity).Rotation:Inverse() * BagPose.moved(spec.anim, t + 0.1, roblox.CFrame.identity).Rotation
					local angle = math.deg(math.acos(math.clamp((step.XVector.X + step.YVector.Y + step.ZVector.Z - 1) / 2, -1, 1)))
					check(math.abs(angle - math.abs(spec.anim.speed) * 0.1) < 0.2, `{bag.id}: a piece turns {angle} degrees in a tenth of a second, not {spec.anim.speed * 0.1}`)
				end
			end
		end
	end
	check(turning > 20, "bags have pieces that turn")
	-- nobody who bought bags before 2026-12-24 may hold less than they did then
	for i, held in { 450, 600, 750, 900, 1100, 1350, 1600, 1900, 2300, 2800, 3400 } do
		check(Economy.Upgrades.bag.capacity[i] >= held, `bag {i} holds less than it used to`)
	end
	check(#Mock.errors == 0, "no errors: " .. table.concat(Mock.errors, "; "))
end

Arcade.done("bag")
