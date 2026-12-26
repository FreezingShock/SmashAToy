-- lune run tests/pass_effects     (from the game folder)
-- What each pass promises in the words players read, measured one promise at a time by playing: every way to sell,
-- the sign, the confetti and the claw. Hits, recharges and range: tests/pass_hits.luau. Buying: tests/passes.luau.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local saves = require("./saves")

local V, CF = roblox.Vector3, roblox.CFrame
local check, server, client = Arcade.check, Arcade.server, Arcade.client
local function shared(name: string): any
	return Mock.require(Arcade.shared:FindFirstChild(name))
end
local function game_(name: string): any
	return Mock.require(server:FindFirstChild(name))
end
local Tools, Rules, Store, Prestige = shared("Tools"), shared("Rules"), shared("Store"), shared("Prestige")

-- Whoever changes the words of a pass has to look at what is measured below.
local PROMISES = {
	double_coins = "x2 coins on every sale",
	vip = "+50% coins, +50% power. Bigger bag, gold sign and arch",
	titan_arms = "x2 power on every hit",
	quick_fuse = "70% faster recharge for big tools",
	mega_magnet = "x5 reach for picking up parts",
	confetti_smash = "Confetti on every toy you finish",
	unlimited_bag = "No limit. A bag that never fills up",
	rainbow_claw = "Rainbow claw that changes color as it moves",
	roll_anywhere = "Play anywhere on all your machines", -- measured in tests/roll_anywhere
	sell_instantly = "Auto sell when you walk up", -- measured in tests/instant_sell
}
-- as the shop writes it: the amounts, then the words after them
local DealFacts = shared("DealFacts")
local function promise(pass: any): string
	local parts = {}
	for _, fact in DealFacts.short(pass, {}) do
		table.insert(parts, DealFacts.say(fact))
	end
	return table.concat(parts, ", ") .. (if string.match(pass.about, "^%l") then " " else ". ") .. pass.about
end
local sold = 0
for _, pass in Store.Passes do
	if not pass.soon then
		sold += 1
		check(PROMISES[pass.id] == promise(pass), `{pass.id} now says "{promise(pass)}": measure that here, then write it down`)
	end
end
check(sold == 10, "ten passes promise something")

local owned = {}
for _, tool in Tools.List do
	owned[tool.id] = true
end
saves.put(Arcade.USER, { Data = { version = Rules.VERSION, coins = 0, starter = true, tier = 3, won = {}, upgrades = {}, tools = owned, charges = { nuke = 9 },
	pad = { id = "world_tree", mult = 1, removed = 0 } },
	MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
local crewHooks: any
local Crew = game_("Crew")
local init = Crew.init
Crew.init = function(hooks)
	crewHooks = hooks
	return init(hooks)
end
local game = Arcade.start()
game.enter()
Mock.step(6, 0.1)
local Sessions, Sales, ToyPad, Room = game_("Sessions"), game_("Sales"), game_("ToyPad"), game_("Room")
local me = Sessions.all[game.player]
local data = me.data
local home = me.plot.padPosition
local function own(...: string?)
	table.clear(me.passes)
	for _, id in { ... } do
		if id then
			me.passes[id] = true
		end
	end
	Room.paintSign(me)
end
local heard: { { to: any, kind: string, data: any } } = {}
local pass = Mock.onSent
Mock.onSent = function(to, kind, what)
	table.insert(heard, { to = to, kind = kind, data = what })
	if pass then
		pass(to, kind, what)
	end
end
local function count(kind: string, to: any): number
	local n = 0
	for _, one in heard do
		n += if one.kind == kind and one.to == to then 1 else 0
	end
	return n
end
local function near(got: number, want: number, about: string, slack: number?)
	check(math.abs(got - want) <= (slack or 0.01), `{about}: {got}, not {want}`)
end

-- every sale ----------------------------------------------------------------------------------
local function bag()
	data.bagVoxels, data.bagValue, data.coins = 10, 1e6, 0
end
local ways: { [string]: () -> number } = {
	counter = function()
		bag()
		local point = game.find("SellPoint")
		game.goTo(point.Position)
		point:FindFirstChild("Sell").Triggered:Fire(game.player)
		Mock.step(0.3)
		return data.coins
	end,
	["a worker at the counter"] = function()
		bag()
		crewHooks.sell(me, "Bo")
		return data.coins
	end,
	["workers smashing"] = function()
		return crewHooks.rate(me)
	end,
	["workers while away"] = function()
		data.workers = { t1 = { kind = "basher", name = "Bo", level = 5, stars = 1, look = 1, job = "smash" } }
		data.crew, data.coins, data.lastSeen = { "t1" }, 0, 1 -- long ago: the two hours that count
		me.awayIn = 0
		game_("Away").step(me, 1)
		data.workers, data.crew = {}, {}
		return data.coins
	end,
}
for way, measure in ways do
	own()
	local plain = measure()
	check(plain > 0, way .. " pays something")
	for id, times in { double_coins = 2, vip = 1.5, titan_arms = 1 } do
		own(id)
		near(measure() / plain, times, `{id}, {way}`)
	end
end

-- the sign -----------------------------------------------------------------------------------------
own()
local sign = me.plot.sign
local text, color = sign.Text, sign.TextColor3
own("vip")
check(sign.Text ~= text and string.find(sign.Text, "★", 1, true), "vip: the sign has stars")
check(sign.TextColor3 ~= color and sign.TextColor3.R > 0.9 and sign.TextColor3.B < 0.3, "and is gold")

-- the golden arch: a button in the Arcade that costs a VIP nothing and gives anybody else nothing ------
do
	local BuildPads = game_("BuildPads")
	local function arches(name: string?): number
		local n, gold = 0, 0
		local model = me.plot.decor:FindFirstChild(name or "Arch")
		for _, part in if model then model:GetDescendants() else {} do
			if part:IsA("BasePart") and part.Transparency < 0.98 then
				n += 1
				gold += if part.Color.R > 0.6 and part.Color.B < 0.4 then 1 else 0
			end
		end
		check(n == 0 or gold > n * 0.6, `the {name or "arch"} is gold`)
		return n
	end
	data.built.trim, data.built.arch = true, nil
	Room.refresh(me)
	data.coins = 1e9
	own()
	check(not BuildPads.buy(me, "arch") and arches() == 0 and data.coins == 1e9, "no arch without VIP, for any coins")
	own("vip")
	check(BuildPads.buy(me, "arch") and arches() > 0 and data.coins == 1e9, "vip: the golden arch, for nothing")
	Mock.step(8, 0.1) -- it builds itself, with confetti that is not counted below

	-- and after it the golden stand, round their own statue across the belt
	local pedestal = Mock.workspace.Factories.Hall.Pedestals["Pedestal" .. me.plot.index]
	local plain = pedestal.Column.Color
	check(arches("GoldStand") == 0, "no stand yet")
	check(BuildPads.buy(me, "stand") and arches("GoldStand") > 0 and data.coins == 1e9, "vip: the golden stand, for nothing")
	check(pedestal.Column.Color ~= plain and pedestal.Column.Color.R > 0.6 and pedestal.Column.Color.B < 0.2, "the pedestal is gilded")
	game_("Statues").gild(me.plot.index, false)
	check(pedestal.Column.Color == plain, "and goes back when the room is free")
	game_("Statues").gild(me.plot.index, true)
	Mock.step(8, 0.1)
end

-- the bags ------------------------------------------------------------------------------------------
do
	local Economy = shared("Economy")
	data.upgrades.bag, data.bag, data.bagVoxels, data.bagValue = 3, 0, 0, 0
	local function room(): number
		Mock.step(0.3)
		return Rules.stat(data, Economy, "bag")
	end
	local function worn(): any
		return Mock.workspace:FindFirstChild("BagOnBack", true) or game.character:FindFirstChild("BagOnBack")
	end
	own()
	local plain = room()
	near(plain, Economy.Upgrades.bag.capacity[4], "the fourth bag")
	own("vip")
	near(room() / plain, 1.25, "vip: the Velvet Vault, put on by itself, against the best bag bought")
	check(worn():GetAttribute("Bag") == "vip", "and it is on their back")
	data.upgrades.bag = 5
	near(room() / Economy.Upgrades.bag.capacity[6], 1.25, "and it grows with the next bag")
	own()
	near(room(), Economy.Upgrades.bag.capacity[6], "without VIP the best bag bought is back on")
	check(worn():GetAttribute("Bag") == "duffel", "on their back too")
	own("unlimited_bag")
	room()
	local taken = Rules.collect(data, Economy, 5e6, 5e6)
	check(taken == 5e6 and data.bagVoxels == 5e6, "unlimited_bag: five million parts go in")
	Mock.step(0.3)
	check(worn():GetAttribute("Words") == "5M PARTS" and worn():GetAttribute("Fill") < 1, "its bar counts them and is never full: " .. worn():GetAttribute("Words"))
	-- the pass ends (a free trial): nothing in it is lost, and it sells
	own()
	Mock.step(0.3)
	check(data.bagVoxels == 5e6 and data.bagValue == 5e6 and worn():GetAttribute("Words") == "FULL!", "a lost bag loses no parts")
	check(Rules.collect(data, Economy, 10, 10) == 0 and data.bagValue == 5e6, "but takes no more")
	data.coins = 0
	check(Rules.sell(data, Economy) >= 5e6 and data.bagVoxels == 0, "and they sell")
	data.upgrades.bag, data.bag = 0, 0
	Mock.step(0.3)
end

-- confetti, for whoever stands near ------------------------------------------------------------------
do
	local friend = Mock.Instance.new("Player")
	rawget(friend, "_props").UserId = 7
	friend.Name, friend.DisplayName = "Mia", "Mia"
	Mock.Instance.new("PlayerGui", friend)
	Mock.Instance.new("Backpack", friend)
	local body = Mock.Instance.new("Model", Mock.workspace)
	Mock.Instance.new("Part", body).Name = "HumanoidRootPart"
	Mock.Instance.new("Humanoid", body)
	friend.Character = body
	friend.Parent = game.players
	game.players.PlayerAdded:Fire(friend)
	Mock.step(1)
	body.HumanoidRootPart.CFrame = CF.new(home + V.new(8, 3, 14))
	local Particles = Mock.require(client:FindFirstChild("Particles"))
	local drawn, play = 0, Particles.play
	Particles.play = function(name, ...)
		drawn += if name == "confetti" then 1 else 0
		return play(name, ...)
	end
	local endings: { [string]: () -> () } = {
		["the last hit"] = function()
			while me.pad.grid.count - me.pad.grid.coreCount > 1 do
				me.pad:remove(me.pad.grid:nearest(me.pad.grid.gx / 2, me.pad.grid.gy, me.pad.grid.gz / 2, 1))
			end
			game.backpack:FindFirstChild("Hammer").Parent = game.character
			game.toServer:FireServer("swing", { tool = "hammer", aim = home + V.new(0, 4, 3) })
		end,
		["a Mini Nuke"] = function()
			game.toServer:FireServer("useCharge", "nuke")
		end,
		["the free burst"] = function()
			Mock.require(server:FindFirstChild("Features"):FindFirstChild("Smash")).burst(me)
		end,
	}
	for _, with in { false, true } do
		for how, finish in endings do
			own(if with then "confetti_smash" else "titan_arms")
			table.clear(data.stash)
			ToyPad.set(me, game_("ToyList").byId.burger_frog, 1, 0)
			me.padInfo.first, me.padInfo.pace, me.risingUntil, me.busyUntil, me.unseen = false, nil, 0, 0, nil
			game.humanoid:UnequipTools()
			game.rootPart.CFrame = CF.new(home + V.new(0, 3, 9))
			table.clear(heard)
			drawn = 0
			finish()
			Mock.step(4, 0.1)
			check(count("core", game.player) >= 1, how .. " finishes the toy")
			local times = if with then 1 else 0
			check(count("confetti", game.player) == times and count("confetti", friend) == times, `{how}: confetti {times} times, for the owner and a friend`)
			if with or how ~= "a Mini Nuke" then -- a nuke throws some of its own
				check((drawn > 0) == with, `{how}: and it is drawn`)
			end
		end
	end
	Particles.play = play
	game.players.PlayerRemoving:Fire(friend)
	Mock.step(0.5)
end

-- the claw ---------------------------------------------------------------------------------------------
do
	local World, Rainbow = game_("World"), Mock.require(client:FindFirstChild("RainbowClaw"))
	local machine = me.plot.machine
	Mock.workspace.CurrentCamera.CFrame = CF.new(machine:GetAttribute("Origin").Position + V.new(0, 5, 10))
	local function hues(): { number }
		local out = {}
		for _ = 1, 8 do -- one round of the colors
			Mock.step(1, 0.1)
			Rainbow.update()
			for _, part in machine:FindFirstChild("Claw"):GetDescendants() do
				if part:IsA("BasePart") and part.Color:ToHSV() then
					table.insert(out, (part.Color:ToHSV()))
					break
				end
			end
		end
		return out
	end
	local function spread(list: { number }): number
		local seen = {}
		for _, hue in list do
			seen[math.floor(hue * 6)] = true
		end
		local kinds = 0
		for _ in seen do
			kinds += 1
		end
		return kinds
	end
	own()
	check(spread(hues()) == 1, "a plain claw keeps its color")
	own("rainbow_claw")
	for _, look in { { "Common", 1 }, { "Divine", 1 } } do -- an upgrade builds the claw again
		World.skinClaw(me.plot, look[1], look[2])
		check(spread(hues()) >= 5, `rainbow_claw: the {look[1]} machine's claw goes through all the colors`)
	end
end

-- rebirth sells the bag as well: last, since it starts the run over
do
	own("double_coins")
	data.tier, data.run, data.bagVoxels, data.bagValue = Prestige.Tier, Prestige.goal(data.rebirths), 10, 1e6
	local want, got = nil, nil
	local sell = Rules.sell
	Rules.sell = function(one, economy, bonus, ...)
		if not got then
			-- read at the sale: a toy can join the collection just before it, and adds to the bonus
			got, want = bonus, Sales.saleBonus(me)
		end
		return sell(one, economy, bonus, ...)
	end
	game.goTo(me.plot.prompts.rebirth.Parent.Position)
	game.toServer:FireServer("rebirthAsk")
	Mock.step(0.3)
	game.toServer:FireServer("rebirth")
	Mock.step(1)
	Rules.sell = sell
	check(data.rebirths == 1 and got ~= nil and got == want, "double_coins, the bag sold by a rebirth")
	check(me.passes.double_coins and game_("Checkout").perk(me, "sell") == 2, "and the pass outlives it")
end

check(#Mock.errors == 0, "no errors: " .. table.concat(Mock.errors, " | "))
Arcade.done("pass promise")
