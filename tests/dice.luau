-- lune run tests/dice            (from the game folder)
-- The kinds of dice and the rare rolls: true chances, what each roll makes of a toy, buying, old saves,
-- the models' budgets, and whole games in which every rare roll plays its scene.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local ClawPlayer = require("./claw_player")
local Mock = require("./mock")
local saves = require("./saves")

local root = if fs.isFile("default.project.json") then "." else ".."
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

local server, client, shared = Mock.loadProject(root)
local function load(name)
	return Mock.require(shared:FindFirstChild(name))
end
local Config, Economy, DiceKinds, Drift, Odds = load("Config"), load("Economy"), load("DiceKinds"), load("Drift"), load("Odds")
local Rules, Traits, RollScenes, Rarity, Effects = load("Rules"), load("Traits"), load("RollScenes"), load("Rarity"), load("Effects")
local DiceModels = Mock.require(shared:FindFirstChild("Models"):FindFirstChild("DiceModels"))
local Pool = load("Pool")
local realRoll = Drift.roll
local K, D = Config.Claw, Economy.Drift
local MOST = D.start + #D.slots

local function set(kind: number, count: number): any
	return { kind = kind, worn = kind, count = count }
end
local new, best = set(1, D.start), set(#DiceKinds.List, MOST)

-- the chances --------------------------------------------------------------------
check(D.start == 3 and MOST == 7, "three dice to start with, seven at the most")
check(#D.cost == #DiceKinds.List and #DiceKinds.List >= 8, "every kind has a price")
for i = 2, #D.cost do
	check(D.cost[i] > D.cost[i - 1], "each kind costs more than the one before")
end
for kind = 1, #DiceKinds.List do
	local total = 0
	for _, machine in { "claw", "drop", "cannon" } do
		total = 0
		for _, line in Odds.cards(set(kind, 5), machine) do
			check(line.percent > 0, `{line.name} can come up on kind {kind}`)
			total += line.percent
		end
		check(math.abs(total - 100) < 1e-6, `the faces of kind {kind} add up to 100% at the {machine}`)
		for _, rare in D.rare do
			local claw, here = Drift.often(Economy, set(kind, 5), rare.id), Drift.often(Economy, set(kind, 5), rare.id, machine)
			check(if table.find(D.ups, rare.id) then claw >= here else claw == here, "a rare roll is as likely at every machine, a power-up more so at the claw")
		end
	end
end
local function group(dice: any, name: string): number
	local sum = 0
	for _, one in Drift.chances(Economy, dice, "drop") do
		sum += if DiceKinds.roll(one.id).group == name then one.chance else 0
	end
	return sum
end
for kind = 2, #DiceKinds.List do
	check(group(set(kind, 3), "bad") < group(set(kind - 1, 3), "bad"), "a better kind rolls less that is bad")
	check(group(set(kind, 3), "rare") > group(set(kind - 1, 3), "rare"), "and more that is rare")
end
check(Drift.often(Economy, new, "divine") < 1 / 900000, "a DIVINE ROLL is one in about a million plays at first")
check(Drift.often(Economy, best, "divine") > 1 / 1100, "and one in about a thousand at the end")
for i, rare in D.rare do
	check(DiceKinds.roll(rare.id).rank == i, "rare rolls are in the order of their rank")
	check(i == 1 or rare.from > D.rare[i - 1].from and rare.to > D.rare[i - 1].to, "each rarer than the one before")
	check(Drift.often(Economy, best, rare.id, "drop") > Drift.often(Economy, new, rare.id, "drop"), "and all come more often on better dice")
	check(RollScenes.get(rare.id, "golden"), `{rare.id} has a scene`)
end
for _, id in { "enchant", "bigbang", "divine" } do
	local total = 0
	for _, line in Odds.rollTraits(best, id) do
		total += line.percent
	end
	check(math.abs(total - 100) < 1e-6, `{id}: the traits add up to 100%`)
end
for i, kind in DiceKinds.List do
	check(Traits.get(kind.trait), kind.id .. " favors a real trait")
	check(Effects.List["dice_" .. kind.id], kind.id .. " has particles of its own")
	local mine = set(i, 3)
	local own, usual = 0, 0
	for _, line in Drift.traits(Economy, mine, "enchant") do
		own = if line.trait.id == kind.trait then line.share else own
	end
	for _, line in Drift.traits(Economy, set(if i == 1 then 2 else 1, 3), "enchant") do
		usual = if line.trait.id == kind.trait then line.share else usual
	end
	check(own > usual * 2, `{kind.name} dice enchant with their own trait far more often`)
end

-- many real throws come out as often as said
math.randomseed(11)
local lucky = set(9, 7)
for machine, toys in { claw = #K.Cells, drop = 7, cannon = 23 } do
	local counts, throws = {}, 30000
	for _ = 1, throws do
		local cards = realRoll(K, Economy, toys, math.random, lucky, machine)
		assert(#cards == 7, "seven dice")
		local last = 0
		for _, card in cards do
			local rank = Drift.rank(card)
			assert(rank >= last, "rare rolls come last, the rarest at the end")
			last = rank
			local face = if card.star then "star" elseif card.id == "none" then "hold" else card.id
			counts[face] = (counts[face] or 0) + 1
			assert(rank == 0 or (card.trait ~= nil) == (card.id == "enchant" or card.id == "bigbang" or card.id == "divine"), "the right rolls bring a trait")
		end
	end
	for _, one in Drift.chances(Economy, lucky, machine) do
		local expected = one.chance * throws * 7
		check(math.abs((counts[one.id] or 0) - expected) < 5 * math.sqrt(expected) + 1, `{machine}, {one.id}: {counts[one.id]} thrown, {expected} said`)
	end
end

-- what a roll makes of a toy ------------------------------------------------------
local function pick(tier: number): string
	return "toy of " .. tier
end
local function become(cards: { any }, prize: any, tier: number): any
	return Drift.become(cards, prize, tier, pick)
end
local plain = { id = "duck" }
local made = become({ { id = "divine", trait = "golden" } }, plain, 1)
check(made.tier == Drift.Divine and Rarity.Order[made.tier] == "Divine" and made.id == "toy of 7", "a DIVINE ROLL always makes a Divine")
check(made.trait == "golden" and made.size == "large", "with a trait, and bigger")
check(Drift.value(Economy, { { id = "divine" } }, 0, 1) == D.divineValue, "and worth more")
made = become({ { id = "rankup" }, { id = "rankup" } }, plain, 2)
check(made.tier == 4 and made.lifted == 2, "two rank ups are two rarities")
check(become({ { id = "rankup" } }, plain, 7).tier == 7 and Drift.value(Economy, { { id = "rankup" } }, 0, 7) == D.divineValue, "a Divine that ranks up is worth more instead")
for _, id in { "rankup", "mythic", "divine" } do
	made = become({ { id = id } }, plain, 12)
	check(made.tier == 12 and made.id == "duck" and Drift.value(Economy, { { id = id } }, 0, 12) == D.divineValue, "a toy past Divine stays what it is, and pays more")
end
check(become({ { id = "mythic" } }, plain, 7).id == "duck", "a MYTHIC ROLL never makes a toy worse")
made = become({ { id = "bigbang", trait = "galaxy" } }, { id = "duck", trait = "wooden" }, 3)
check(made.size == "colossal" and made.trait == "galaxy" and made.id == "duck", "a Big Bang: Colossal, with a rare trait, and the same toy")
check(become({ { id = "enchant", trait = "wooden" } }, { id = "duck", trait = "rainbow" }, 3).trait == "rainbow", "an enchantment never takes a better trait away")
check(Drift.value(Economy, { { id = "jackpot" } }) == 10 and Drift.value(Economy, { { id = "vault" } }) == 100, "x10 and x100")
check(Drift.value(Economy, { { id = "vault" }, { id = "vault" } }) == D.cap, "with a limit on one play")
check(Drift.value(Economy, { { id = "change" }, { id = "none" } }) == 1 + D.changeValue, "pocket change adds a little")

-- at Toy Drop and the Toy Cannon a rare roll changes every toy on show
do
	local toys = { { id = "a", rarity = 1, new = true }, { id = "b", rarity = 6, trait = "wooden" }, { id = "c", rarity = 7 } }
	local cards: { any } = { { id = "none" }, { id = "rankup" }, { id = "sweet" } }
	check(Drift.turnsAt(cards) == 2 and Drift.turnsAt({ { id = "jackpot" } }) == nil, "a roll that only pays more changes no toy")
	local turned = Drift.turn(cards, toys, pick)
	check(turned[1].rarity == 2 and turned[2].rarity == 7 and turned[3].rarity == 7, "each goes up from its own rarity")
	check(turned[1].was == 1 and turned[1].id == "toy of 2" and not turned[1].new and turned[2].trait == "wooden" and turned[3].id == "c", "and remembers it")
	check(cards[2].tier == nil and toys[1].id == "a", "the card names no rarity, and the machine keeps its own toys")
	cards = { { id = "divine", trait = "galaxy" } }
	for _, toy in Drift.turn(cards, toys, pick) do
		check(toy.rarity == Drift.Divine and toy.trait == "galaxy" and toy.gift and toy.size == "large", "a DIVINE ROLL makes all of them Divine")
	end
	check(cards[1].tier == Drift.Divine, "and says so")
end

-- the saves -------------------------------------------------------------------------
local fresh = Rules.newData()
check(fresh.diceKind == 1 and fresh.diceCount == 3, "a new player starts with three Lucky Oak dice")
local old = Rules.load({ version = 2, grabs = 40, upgrades = { claw = 11 } }, Economy)
check(old.diceCount == 5 and old.diceKind == 5, "a player from before keeps five dice, as good as they were")
-- the claw gear ("Dice polish") is gone, and what it cost comes back once
do
	local costs = { 1000, 1500, 3000, 6000, 10000, 20000, 50000, 100000, 250000, 600000, 1200000, 2500000, 5000000, 9000000, 16000000 }
	for level = 0, #costs do
		local sum = 0
		for i = 1, level do
			sum += costs[i]
		end
		local saved = { version = 3, grabs = 40, coins = 500, paidCoins = 900, earned = 7000, run = 6000, diceKind = 4, diceCount = 6, upgrades = { claw = level, bag = 2 } }
		local data: any = Rules.load(saved, Economy)
		check(data.coins == 500 + sum and data.gearBack == sum, `level {level} pays back {sum}`)
		check(data.earned == 7000 and data.run == 6000 and data.paidCoins == 500, "and counts as no earnings and no bought coins")
		check(data.upgrades.claw == nil and data.upgrades.bag == 2 and data.diceKind == 4 and data.diceCount == 6, "the rest stays")
		local again: any = Rules.load(data, Economy)
		check(again.coins == data.coins and again.version == Rules.VERSION, "a second visit pays nothing")
		check(saved.upgrades.claw == level, "the save it came from is left alone")
	end
	local most: any = Rules.load({ version = 3, grabs = 1, upgrades = { claw = 99 } }, Economy)
	check(most.gearBack == 34741500 and most.oldClaw == nil, "never more than its top level, and nothing is left behind")
	local older: any = Rules.load({ version = 2, grabs = 1, coins = 100, earned = 100, upgrades = { claw = 2 } }, Economy)
	check(older.coins == 1000 + 2500 and older.earned == 1000, "a save from before the rebalance grows its coins tenfold, and what comes back is not grown again")
	check(Rules.newData().gearBack == 0, "a new player is owed nothing")
end
check(Rules.sanitize({ version = Rules.VERSION, grabs = 40, diceKind = 99, diceCount = -4, diceWorn = 50 }, Economy).diceKind == #DiceKinds.List, "nonsense is cut to what exists")
fresh.coins = 0
check(not Rules.buyDice(fresh, Economy, "kind") and not Rules.buyDice(fresh, Economy, "slot"), "dice cost coins")
fresh.coins = 1e12
for _ = 1, 20 do
	Rules.buyDice(fresh, Economy, "kind")
	Rules.buyDice(fresh, Economy, "slot")
end
check(fresh.diceKind == #DiceKinds.List and fresh.diceCount == 7, "and end at the last kind and seven")
local spent = 0
for _, list in { D.cost, D.slots } do
	for _, cost in list do
		spent += cost
	end
end
check(1e12 - fresh.coins == spent, "each paid once")

-- the models ------------------------------------------------------------------------
check(DiceModels.Most <= 18, `a picture takes {DiceModels.Most} boxes at the most`)
for _, roll in DiceKinds.Rolls do
	local rows = DiceModels.Pictures[roll.id]
	check(rows and #rows == 7, roll.id .. " has a picture")
	local lit, boxed = 0, 0
	for _, line in rows do
		check(#line == 7, roll.id .. " is seven wide")
		lit += #string.gsub(line, "%.", "")
	end
	for _, box in DiceModels.Boxes[roll.id] do
		boxed += box.w * box.h
	end
	check(lit == boxed, roll.id .. ": the boxes cover the picture once")
end
for _, kind in DiceKinds.List do
	local all, phone = 0, 0
	for _, part in DiceModels.parts(kind.id) do
		all += 1
		phone += if part.extra then 0 else 1
		check((roblox.Enum.Material :: any)[part.material], part.material)
	end
	check(all <= 84 and phone <= 66, `{kind.name}: {all} parts, {phone} on a phone`)
end
for id, scene in RollScenes.List do
	local show = K.Drift.Show[id]
	check(show and show > scene.burst + 0.6, id .. " has time to be read")
	check(scene.voxels <= 90, id .. " keeps to its voxels")
	for i = 1, scene.voxels do
		for _, t in { 0, 0.3, scene.burst - 0.01, scene.burst, scene.burst + 0.5, show } do
			local spot = scene.place(i, scene.voxels, t, scene.burst)
			check(not spot or spot.x == spot.x and math.abs(spot.x) < 6 and math.abs(spot.y) < 6 and spot.size >= 0 and spot.size < 0.4 and spot.color % 1 == 0, `{id}: voxel {i} at {t}`)
		end
	end
end
-- the whole throw is a cutscene of about 2 to 3 seconds, with any number of dice and any ordinary special
for count = D.start, D.start + #D.slots do
	for _, special in { "change", "gold", "star", "twin", "trait" } do
		local cards: { any } = { { id = special } }
		for i = 2, count do
			cards[i] = { id = if i % 2 == 0 then "gold" else "change" }
		end
		local hits = Drift.hits(K, cards, 0, K.Chase.Rush)
		local took = hits[count] + Drift.show(K, cards[count]) + K.Drift.Settle
		check(took >= 1.7 and took <= 3, `{count} dice with {special} take {took} s`)
		for i = 2, count do
			check(hits[i] > hits[i - 1], "one after another")
		end
	end
end
for _, trait in Traits.Always do
	check(RollScenes.Motifs[trait.id], trait.id .. " has a motif")
end

-- in the game: the shop, then every rare roll ------------------------------------------
Mock.run(server)
local players = Mock.game:GetService("Players")
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 9
player.Name, player.DisplayName = "Player", "Player"
Mock.Instance.new("PlayerGui", player)
Mock.Instance.new("Backpack", player)
Mock.localPlayer = player
rawget(players, "_props").LocalPlayer = player
Mock.mouse = { Hit = roblox.CFrame.new() }
local character = Mock.Instance.new("Model", Mock.workspace)
local rootPart = Mock.Instance.new("Part", character)
rootPart.Name = "HumanoidRootPart"
Mock.Instance.new("Attachment", rootPart).Name = "RootAttachment"
Mock.Instance.new("Humanoid", character)
player.Character = character
saves.put(9, { Data = { version = Rules.VERSION, coins = 1e7, starter = true, tier = 3, clawStage = 3, tickets = 60, grabs = 1, diceKind = 2, diceCount = 3 },
	MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
player.Parent = players
players.PlayerAdded:Fire(player)
Mock.run(client)
Mock.step(1)
local plot
for _, model in Mock.workspace.Factories:GetChildren() do
	plot = if model:GetAttribute("Owner") == 9 then model else plot
end
local claw = ClawPlayer.new(player, plot)
Mock.step(1)
local function state(): any
	return Mock.state
end
check(state().diceKind == 2 and state().diceCount == 3, "the screen knows the dice")
claw.toServer:FireServer("wearDice", 5)
claw.toServer:FireServer("wearDice", "x")
Mock.step(0.3)
check(state().diceWorn == 0, "only an owned kind can be put on")
claw.toServer:FireServer("buyDice")
Mock.step(0.5)
claw.toServer:FireServer("buyDie")
Mock.step(0.3)
check(state().diceKind == 3 and state().diceCount == 4 and state().coins < 1e7, `bought from the menu: kind {state().diceKind}, {state().diceCount} dice`)
claw.toServer:FireServer("wearDice", 1)
Mock.step(0.3)
check(state().diceWorn == 1, "an old kind can be rolled for its looks and its trait")

local function errors()
	check(#Mock.errors == 0, "no script errors: " .. (Mock.errors[1] or ""))
end
-- through the reveal and back to the room
local function leave()
	for _ = 1, 400 do
		if not claw:playing() then
			return
		end
		claw:press()
		Mock.step(0.1)
	end
	error("the game never ends")
end
-- a whole game each: one that may be skipped, one that may not, and the ones that change the toy
for _, case in { { "sweet", "skip" }, { "vault", "skip" }, { "bigbang", "watch" }, { "divine", "watch" } } do
	local how = case[2]
	for _, rare in D.rare do
		if rare.id ~= case[1] then
			continue
		end
		local card: any = { id = rare.id }
		if rare.id == "enchant" or rare.id == "bigbang" or rare.id == "divine" then
			card.trait = "galaxy"
		end
		claw.cards = { card }
		claw:start(3)
		local at = claw.pit.toys[8]
		claw:steer(at.x, at.z)
		local before = Mock.now
		claw:drop(if how == "skip" then "skip" else nil)
		errors()
		local took = Mock.now - before
		local big = DiceKinds.roll(rare.id).big
		if how == "watch" or big then
			check(took > K.Drift.Show[rare.id], `{rare.id}, {how}: its scene is seen`)
		else
			check(took < K.Drift.Show[rare.id] + 3, `{rare.id} can be skipped`)
		end
		check(not Mock.workspace:FindFirstChild("ClawDice"), "and nothing of it is left")
		claw:lift()
		local result = claw.last.result
		check(result and math.abs(result.gold - Drift.value(Economy, claw.last.drift.cards, 0, at.rarity or 1)) < 1e-6 * result.gold, `{rare.id}: the worth`)
		if rare.id == "divine" then
			check(result.tier == 7 and result.trait ~= nil and result.size ~= nil, "a Divine, with a trait and a size")
		elseif rare.id == "bigbang" then
			check(result.size == "colossal", "Colossal")
		elseif rare.id == "mythic" then
			check(result.tier >= 6, "Mythic or better")
		end
		errors()
		leave()
	end
end

-- every scene drawn from start to end, and cleaned up. Enchantments: one trait of each motif
do
	local RollShow, Dice, ClawHud = Mock.require(client:FindFirstChild("RollShow")), Mock.require(client:FindFirstChild("Dice")), Mock.require(client:FindFirstChild("ClawHud"))
	local layer = Mock.Instance.new("Frame", player:FindFirstChild("PlayerGui"))
	ClawHud.cover = function() end -- there is no claw page here
	local cases = {}
	for _, rare in D.rare do
		if rare.id == "enchant" then
			for _, trait in { "fiery", "frozen", "electric", "golden", "rainbow", "galaxy" } do
				table.insert(cases, { id = "enchant", trait = trait })
			end
		else
			table.insert(cases, { id = rare.id, trait = if rare.id == "bigbang" or rare.id == "divine" then "aurora" else nil, tier = if rare.id == "rankup" then 4 elseif rare.id == "mythic" then 6 elseif rare.id == "divine" then 7 else nil })
		end
	end
	for i, card in cases do
		local folder = Mock.Instance.new("Folder", Mock.workspace)
		local die = Dice.new((i - 1) % #DiceKinds.List + 1, { "gold", "star" }, folder)
		local seconds = K.Drift.Show[card.id]
		local show = RollShow.start({ card = card, chance = 1 / 5000, seconds = seconds, die = die, from = roblox.CFrame.new(0, 5, 0), size = 0.9,
			turn = die.turn(1), claw = function()
				return roblox.Vector3.new(0, 8, 0)
			end, layer = layer, folder = folder, compact = i % 2 == 0 })
		local seen = 0
		for t = 0, seconds, 1 / 12 do
			show.step(t)
			Dice.flush()
			for _, part in folder.Show:GetChildren() do
				seen = math.max(seen, if part.Name == "Voxel" and part.Transparency < 1 then 1 else 0)
			end
		end
		check(seen == 1, card.id .. " shows its voxels")
		local words = {}
		for _, label in layer:GetDescendants() do
			if label.ClassName == "TextLabel" then
				table.insert(words, label.Text)
			end
		end
		check(string.find(table.concat(words, " "), DiceKinds.roll(card.id).title, 1, true), `{card.id} says its name: {table.concat(words, " | ")}`)
		check(table.find(words, Pool.oneIn(1 / 5000)), `{card.id} counts up to its odds on the plate`)
		show.stop()
		check(not folder:FindFirstChild("Show") and #layer:GetChildren() == 0, card.id .. " cleans up")
		folder:Destroy()
	end
	errors()
end
do -- a DIVINE ROLL is the color of a Divine everywhere (Nate)
	local roll, aqua = DiceKinds.roll("divine"), Rarity.Info.Divine.color
	for i = 1, 3 do
		check(roll.color[i] == aqua[i] and RollScenes.List.divine.colors[1][i] == aqua[i], "a DIVINE ROLL is Divine's own color")
	end
	check(DiceKinds.bright(roll) == roll.color and DiceKinds.bright(DiceKinds.roll("rankup")) == DiceKinds.roll("rankup").ink, "words take the lighter color")
end
print(`OK: {passed} dice checks passed`)
process.exit(0)
