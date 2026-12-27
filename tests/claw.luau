-- lune run tests/claw            (from the game folder)
-- The claw machine: its pure rules on every toy, then whole games on the mock engine.
local process = require("@lune/process")
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local ClawPlayer = require("./claw_player")
local Mock = require("./mock")
local runs = require("./part")
local saves = require("./saves")

local root = if fs.isFile("default.project.json") then "." else ".."
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

math.randomseed(11)
local server, client, shared = Mock.loadProject(root)
Mock.workspace:SetAttribute("DayHour", 12) -- always noon, so the light a reveal gives back is the light it took
local function load(name)
	return Mock.require(shared:FindFirstChild(name))
end
local Config, Economy, Traits = load("Config"), load("Economy"), load("Traits")

-- every toy can actually be won ---------------------------------------------
do
	local Claw = load("Claw")
	local K = Config.Claw
	local byRarity, all = {}, {}
	for _, module in shared:FindFirstChild("Toys"):GetChildren() do
		local toy = Mock.run(module)
		all[toy.id] = toy
		byRarity[toy.rarity] = byRarity[toy.rarity] or {}
		table.insert(byRarity[toy.rarity], toy.id)
	end
	-- a draw from one rarity's toys, as Pool.draw makes one
	local function from(pool: { string })
		return function(cell: number)
			local prize = Claw.place(K, cell, pool[math.random(#pool)], math.random)
			prize.rarity = 1
			return prize
		end
	end
	for rarity, pool in byRarity do
		for _ = 1, 10 do
			local draw = from(pool)
			local pit = Claw.stock(K, draw)
			check(#pit == #K.Cells, rarity .. " pit is full")
			for i, prize in pit do
				local x, z = Claw.limit(K, prize.x, prize.z)
				check(x == prize.x and z == prize.z, `the claw reaches {rarity} toy {i}`)
				local tall = Claw.shape(K, all[prize.id], prize.size).height
				check(tall <= K.ToyMax + 1e-9, "toys stay clear of the hanging claw")
				check(Claw.reach(K, tall) > K.AimLower, "the claw always comes down to a toy")
			end
			-- keys and a gamepad reach every toy from any toy, one step at a time
			local reached, open = { [1] = true }, { 1 }
			while #open > 0 do
				local from_ = table.remove(open) :: number
				for _, way in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
					local to = Claw.step(pit, from_, way[1], way[2])
					if not reached[to] then
						reached[to] = true
						table.insert(open, to)
					end
				end
			end
			for i = 1, #pit do
				check(reached[i], `toy {i} can be stepped to`)
			end
			local want = math.random(#pit)
			local rarity_, trait = pit[want].rarity, pit[want].trait
			pit[want].rarity, pit[want].trait = 7, "rainbow"
			check(pit[Claw.favorite(Economy, pit, 1)].rarity == 7, "the one that pays the most is lit first")
			pit[want].rarity, pit[want].trait = rarity_, trait
			local index = math.random(#pit)
			local before = table.clone(pit)
			Claw.refill(K, pit, index, draw, math.random, Economy.Qte.freshToys, 1)
			for i, prize in before do
				check(i == index or pit[i] == prize or not (prize.trait or prize.size), "a special toy stays until it is won")
			end
			check(#pit == #K.Cells and pit[index].id ~= nil, "a won toy's spot is filled again")
		end
	end
	-- the biggest sizes still leave their neighbours alone
	for _, toy in all do
		for _, size in Traits.Sizes do
			check(Claw.shape(K, toy, size.id).radius * 2 <= K.ToyMax + 1e-9, `{size.id} {toy.id} keeps to its own spot`)
		end
	end
end

-- the odds on show add up ---------------------------------------------------------
do
	local Odds = load("Odds")
	local function total(lines)
		local steps = 0
		for _, line in lines do
			steps += line.percent
			check(string.match(Odds.text(line.percent), "^%d+%.?%d*%%$"), "a chance reads as a percentage")
		end
		return math.round(steps * 1e9) / 1e9
	end
	for count = 1, 12 do
		check(total(Odds.toys(table.create(count, "toy"))) == 100, count .. " toys add up to 100%")
	end
	check(total(Odds.traits()) == 100 and total(Odds.sizes()) == 100, "traits and sizes add up to 100%")
	check(total(Odds.traits(2)) == 100 and total(Odds.traits(3)) == 100 and total(Odds.rowTraits(1, 2)) > total(Odds.rowTraits(1)), "also with luck")
	check(math.abs(Odds.traits(2)[2].percent - 2 * Odds.traits()[2].percent) < 1e-9, "a potion shows twice the chance")
	check(#Odds.traits() == #Traits.live() + 1 and #Odds.sizes() == #Traits.Sizes + 1, "none is left out")
	-- Roblox: rounded no shorter than four places past the first digit that is not zero
	check(Odds.text(10) == "10%" and Odds.text(100 / 60) == "1.6667%" and Odds.text(100 / 3000) == "0.033333%" and Odds.text(100 / 7) == "14.286%" and Odds.text(100) == "100%", "chances are rounded far enough")
end

-- whole games -----------------------------------------------------------------
local roll: { string? } = {}
Traits.roll = function()
	return roll[1], roll[2]
end
Mock.run(server)
local players = Mock.game:GetService("Players")
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 9
player.Name, player.DisplayName = "Tester", "Tester"
Mock.Instance.new("PlayerGui", player)
Mock.Instance.new("Backpack", player)
Mock.localPlayer = player
rawget(players, "_props").LocalPlayer = player
Mock.mouse = { Hit = roblox.CFrame.new() }
local character = Mock.Instance.new("Model", Mock.workspace)
local rootPart = Mock.Instance.new("Part", character)
rootPart.Name = "HumanoidRootPart"
Mock.Instance.new("Attachment", rootPart).Name = "RootAttachment"
local humanoid = Mock.Instance.new("Humanoid", character)
player.Character = character
-- the starter toy is long gone, so the pad is free
saves.put(9, { Data = { version = load("Rules").VERSION, coins = 100, starter = true, tier = 2, grabs = 1, won = {}, upgrades = {} }, MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
player.Parent = players
players.PlayerAdded:Fire(player)
Mock.game:GetService("ReplicatedStorage"):SetAttribute("DevFlags", "movein") -- moving in: tests/moving_in
Mock.run(client)
Mock.step(1)
local plot
for _, model in Mock.workspace.Factories:GetChildren() do
	if model:GetAttribute("Owner") == 9 then
		plot = model
	end
end
local claw = ClawPlayer.new(player, plot)
local toServer = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToServer")
local function coins(): number
	return claw.last.state.coins
end
local function rejoin(change: ((any) -> ())?)
	-- a person who rejoins gets a fresh client; this one is told to put the game away first
	Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToClient").OnClientEvent:Fire("cancel")
	players.PlayerRemoving:Fire(player)
	Mock.step(0.5)
	if change then
		saves.edit(9, change)
	end
	players.PlayerAdded:Fire(player)
	Mock.step(1)
	toServer:FireServer("ready")
	Mock.step(0.3)
end

-- three parts for tools/test.sh (tests/part.luau), not indented so that branches still merge
local spot
if runs(1) then
-- an empty grab goes on with the same play, and leaving gives the fee back
claw:start()
Mock.step(0.3)
local cost = claw.last.aim.fee
check(coins() == 100, "nothing is taken before a toy is grabbed")
Mock.step(1)
do
	-- the real claw hangs over whichever toy is lit, and is still by the time it can be judged
	local origin = plot:FindFirstChild("ClawMachine"):GetAttribute("Origin")
	local toys = claw.pit.toys
	local function over(toy: any): boolean
		local at = origin:PointToObjectSpace(claw:find("Trolley").Position)
		return math.abs(at.X - toy.x) < 0.1 and math.abs(at.Z - toy.z) < 0.1
	end
	local lit = load("Claw").favorite(Economy, toys, 2)
	check(over(toys[lit]), "the claw glides over the lit toy by itself")
	for _, index in { 1, 13, 6 } do
		claw:steer(toys[index].x, toys[index].z)
		Mock.step(1)
		check(over(toys[index]), "and goes along to another")
	end
	claw:steer(toys[lit].x, toys[lit].z)
	Mock.step(1)
end
-- nothing can be picked that is not a toy of the machine
for _, bad in { 0, 99, 1.5, "1" } do
	toServer:FireServer("drop", { toy = bad, time = Mock.now })
	Mock.step(0.1)
end
check(not claw.last.drift and claw:playing(), "a pick that is no toy does nothing")
spot = claw.pit.toys[6]
do
	local origin = plot:FindFirstChild("ClawMachine"):GetAttribute("Origin")
	Mock.step(1)
	local at = origin * roblox.Vector3.new(spot.x, Config.Claw.Floor + 0.8, spot.z)
	claw:ready()
	claw:click(at)
	Mock.step(0.3)
	check(not claw.last.drift and coins() == 100, "the first click on a toy only picks it")
	claw:ready()
	local said = claw:texts()
	check(string.find(said, "TO GRAB IT", 1, true), "the picked toy says how likely it is")
	do -- every toy has its own chance at its feet before anything is paid, and they are the ones the server rolls
		local shown = 0
		for i, share in load("Claw").call(Config.Claw, Economy, claw.pit.toys, claw.pit.tier, 6, 0) do
			local text = claw:gui("Chance" .. i).Text
			check(tonumber((string.gsub(text, "%%", ""))) == math.round(share * 1000) / 10, `toy {i}'s own chance is on screen: {text}`)
			shown += math.round(share * 1000)
		end
		check(shown == 1000, "and they add up to exactly 100%")
	end
	claw:click(at)
end
Mock.step(0.3)
check(claw.last.drift.toy == 6, "the claw goes to the toy the mouse was on")
check(claw.last.state.coins == 100 - cost, "the grab is what costs")
rejoin()
check(saves.record(9).Data.coins == 100, "leaving mid-game gives the fee back")
check(not claw:playing() and humanoid.WalkSpeed == 16, "the client puts everything back")

-- the room loads in after the server has said what is in the machine (seen in Studio: the game never opened)
do
	local machine = plot:FindFirstChild("ClawMachine")
	check(machine.ModelStreamingMode == roblox.Enum.ModelStreamingMode.PersistentPerPlayer
		and table.find(machine:GetPersistentPlayers(), player) and #machine:GetPersistentPlayers() == 1,
		"the machine stays loaded for its owner, and only its owner")
	local point = plot:FindFirstChild("ClawMachine"):FindFirstChild("PromptPoint", true)
	local function toys(): number
		local pitToys = Mock.workspace:FindFirstChild("ClawToys")
		return if pitToys then #pitToys:GetChildren() else 0
	end
	rejoin()
	machine = plot:FindFirstChild("ClawMachine") -- the room emptied and was built again
	point = machine:FindFirstChild("PromptPoint", true)
	machine.Parent = nil
	rootPart.CFrame = roblox.CFrame.new(point.Position)
	Mock.step(1)
	check(toys() == 0, "no toys float where the machine is not loaded")
	-- a play that reaches the server anyway is called off, and the fee comes back
	claw.last = {}
	toServer:FireServer("play", 2)
	Mock.step(1)
	check(claw.last.aim and not claw:playing(), "the game waits for the machine")
	Mock.step(2)
	check(coins() == 100 and claw.last.toast and not claw:playing(), "a game that cannot be shown costs nothing")
	-- the machine turns up while the paid game waits
	toServer:FireServer("play", 2)
	Mock.step(1)
	machine.Parent = plot
	Mock.step(0.3)
	check(claw:playing() and toys() > 5, "it opens as soon as the machine is there")
	rejoin()
	point = plot:FindFirstChild("ClawMachine"):FindFirstChild("PromptPoint", true)
	-- some of the claw is still on its way, as after an upgrade
	local cable = claw:find("Cable")
	local group = cable.Parent
	cable.Parent = nil
	rootPart.CFrame = roblox.CFrame.new(point.Position)
	claw.last.aim = nil
	point:FindFirstChild("ClawOdds").Triggered:Fire(player)
	Mock.step(0.3)
	claw:gui("Play").Activated:Fire()
	Mock.step(0.5)
	check(not claw.last.aim and coins() == 100 and string.find(claw:texts(), "still loading", 1, true), "the menu does not send a play that cannot be shown")
	cable.Parent = group
	claw:start()
	check(claw:playing(), "and plays once it is whole")
	rejoin()
end

-- the title screen flies the camera to the machine while the player stands far away
do
	local camera, folder = Mock.workspace.CurrentCamera, Mock.workspace:FindFirstChild("ClawToys")
	local at, body, view = claw.pit.origin.Position, rootPart.CFrame, camera.CFrame
	local away = roblox.CFrame.new(at + roblox.Vector3.new(400, 0, 0))
	rootPart.CFrame, camera.CFrame = away, away
	Mock.step(0.2)
	check(#folder:GetChildren() == 0, "far from the machine its toys are not drawn")
	camera.CFrame = roblox.CFrame.new(at + roblox.Vector3.new(0, 9, 34))
	Mock.step(0.3)
	check(#folder:GetChildren() == #claw.pit.toys, "a camera near the machine sees it full, before the title screen's fade lifts")
	rootPart.CFrame, camera.CFrame = body, view
end

-- switching rarity never rerolls a machine
do
	local before = claw.pit
	check(before.tier == 2, "the machine opens on the best rarity")
	rootPart.CFrame = roblox.CFrame.new(claw.pit.origin.Position) -- play is refused from the spawn spot
	claw.last = { state = claw.last.state }
	toServer:FireServer("play", 1)
	Mock.step(0.5)
	check(claw.pit.tier == 2 and not claw.last.aim, "a player who can pay plays their own machine")
	rejoin(function(save)
		save.tier, save.coins = 1, 3
	end)
end

end
if runs(2) then
-- a player's first claw play explains the cards and cannot skip them
rejoin(function(save)
	save.coins, save.grabs, save.pad, save.stash = 100, 0, nil, {}
end)
claw:start()
Mock.step(1)
do
	local text = claw:texts() -- all labels, the chat's WELCOME BACK! card too: BACK has to be a whole one
	check(string.find(text, "GRAB!", 1, true) and not string.find(` | {text} | `, " | BACK | ", 1, true) and not string.find(text, "Where this grab", 1, true),
		"and shows only GRAB!: no odds and no way back")
	check(player:FindFirstChild("PlayerGui"):FindFirstChild("TapHand", true), "with a hand tapping it")
end
claw:press()
Mock.step(3.4) -- the light, the claw, then the dice
check(not string.find(claw:texts(), "SKIP", 1, true), "nothing on the first play offers to skip the dice")
claw:press("F")
claw:press()
Mock.step(0.05)
check(not claw.last.grab, "and they are not skipped")
Mock.step(30)
for _ = 1, 40 do
	if not claw:playing() then
		break
	end
	claw:press()
	Mock.step(0.5)
end
rejoin(function(save)
	save.coins, save.grabs = 100, 1
end)

-- the server lets go by itself while the screen still aims (a phone in the background): the screen goes
-- along with it and does not get stuck
claw:start()
Mock.step(0.5)
table.clear(claw.last)
do
	local sessions = Mock.require(server:FindFirstChild("Sessions")).all
	Mock.require(server:FindFirstChild("ClawGame")).drop(sessions[player], { toy = 6, time = Mock.now })
	Mock.step(0.8)
	check(claw.last.drift, "the cards are out")
	claw:press("F")
	Mock.step(1)
	claw:press("F")
	Mock.step(0.5)
	check(claw.last.grab and claw.last.grab.index == 6, "and two presses are through them")
	Mock.step(25)
	check(claw.last.result, "the round ends")
	for _ = 1, 40 do
		if not claw:playing() then
			break
		end
		claw:press()
		Mock.step(0.5)
	end
	check(not claw:playing(), "and closes")
end
-- a play that costs something buys nothing when the clock runs out
rejoin(function(data)
	data.coins, data.tickets, data.pad, data.stash = 100, 2, nil, {}
end)
claw:start()
Mock.step(Economy.Qte.aimTime + 4)
check(not claw:playing() and not claw.last.grab and claw.last.state.tickets == 2 and coins() == 100, "time running out spends no ticket")
rejoin(function(data)
	data.coins, data.tickets, data.pad, data.stash, data.won = 3, 0, nil, {}, {}
end)

-- broke: the Common play is free, and the clock running out drops the claw
claw:start()
local lighting = Mock.game:GetService("Lighting") :: any
local arcade = { lighting.Brightness, lighting.Ambient, lighting:FindFirstChild("ArcadeBloom").Enabled }
check(coins() == 3 and claw.last.aim.fee == 0, "a broke player plays for free")
spot = claw.pit.toys[4]
claw:steer(spot.x, spot.z)
Mock.step(Economy.Qte.aimTime)
-- nobody presses anything: the whole show plays, and goes on to the pad by itself
do
	local Game, waited = claw:game(), 0
	while claw:playing() and not Game.revealed() and waited < 16 do
		Mock.step(0.05)
		waited += 0.05
	end
	check(Game.revealed() and claw.last.result, "the toy is revealed in the claw's hand")
	check(claw.last.grab and claw.last.grab.index == 4, "the clock running out drops the claw")
	for _, words in { "Smash Value", "Core Value", "1 in" } do
		check(string.find(claw:texts(), words, 1, true), `with {words}`)
	end
	check(not string.find(claw:texts(), "TO CONTINUE", 1, true), "and nothing waits for a press")
end
Mock.step(5)
check(not claw:playing() and humanoid.WalkSpeed == 16, "and it closes by itself")
check(lighting.Brightness == arcade[1] and lighting.Ambient == arcade[2]
	and lighting:FindFirstChild("ArcadeBloom").Enabled == true and not lighting:FindFirstChild("SceneBloomEffect"),
	"with the arcade's lighting as it was")
check(claw.last.state.toy, "the toy is on the pad")
local stored = claw:play(1)
check(stored.stored and #claw.last.state.stash == 1 and claw.last.state.stash[1].id == stored.id,
	"with the pad taken, the next toy goes to the inventory")

-- the reveal is told when a win is a first, for its label
rejoin(function(save)
	save.won, save.pad, save.coins, save.stash = {}, nil, 100, {}
end)
check(claw:play(1).first == "ever", "a player's first toy ever is a first")

-- a rare roll shows on the toy in the machine and in the reveal
roll = { "golden", "huge" }
rejoin(function(save)
	save.pad, save.coins, save.stash = nil, 100, {} -- no line waiting, so the win goes to the pad
end)
claw:start()
local label
for _, d in Mock.workspace:FindFirstChild("ClawToys"):GetDescendants() do
	label = label or (d.Name == "Label" and d)
end
check(label and string.find(label.TextLabel.Text, "HUGE\nGOLDEN"), "the toy in the machine names its roll")
check(not label.Enabled, "but not while the plates over the toys show it")
spot = claw.pit.toys[8]
claw:steer(spot.x, spot.z)
check(string.find(claw:texts(), "Huge Golden", 1, true), "the panel names it before the claw drops")
claw:drop()
check(not label.Enabled, "the labels get out of the claw's way")
claw:shown()
check(claw.last.result.grade == "Mint", "the middle of a toy is Mint")
check(string.find(claw:texts(), "Huge Golden", 1, true) and string.find(claw:texts(), "GOLDEN", 1, true) and string.find(claw:texts(), "1 IN 400", 1, true), "the reveal names it with its odds")
-- the spot may hold a rarer toy than the machine's own (the mixed pool)
local worth = Economy.ToyTiers[claw.last.result.tier].value * Economy.Worth * 1.25 * Traits.value("golden", "huge")
check(math.abs(claw.last.result.value - worth) <= worth * 0.02 + 1, "the reveal's worth counts the roll")
local finds = 0
for _, found in saves.record(9).Data.finds or {} do
	finds += found["golden:huge"] or 0
end
rejoin()
for _, found in saves.record(9).Data.finds do
	finds += found["golden:huge"] or 0
end
check(finds >= 1 and saves.record(9).Data.pad.trait == "golden", "the find is saved with the toy")

-- a bigger room moves the machine, and the toys and the game move with it
do
	rejoin(function(save)
		save.coins = 1e6
	end)
	local before = claw.pit.origin
	Economy.RoomExpansions.open = true -- switched off in play for now
	toServer:FireServer("expand")
	Mock.step(0.5)
	check((claw.pit.origin.Position - before.Position).Magnitude > 1, "expanding moves the machine")
	check(claw:play(1).grade == "Mint", "and it still plays")
	local pitToys = Mock.workspace:FindFirstChild("ClawToys"):GetChildren()
	for _, toy in pitToys do
		if toy.ClassName == "Model" then
			check((toy:GetPivot().Position - claw.pit.origin.Position).Magnitude < 14, "its toys moved with it")
		end
	end
end

end
if runs(3) then
-- as the pieces before leave the save: on a Common machine
rejoin(function(save)
	save.tier = 1
end)
-- the dice ------------------------------------------------------------------------
do
	local Drift, Claw = load("Drift"), load("Claw")
	local K, rules = Config.Claw, Economy.Drift
	local five = { kind = 5, worn = 5, count = 5 }
	local function card(id: string, more: { [string]: any }?): any
		local out: any = { id = id }
		for key, value in more or {} :: any do
			out[key] = value
		end
		return out
	end
	local pool = {}
	for _, prize in claw.pit.toys do
		table.insert(pool, prize.id)
	end
	roll = {}
	local toys = Claw.stock(K, function(cell: number)
		return Claw.place(K, cell, pool[math.random(#pool)], math.random)
	end)
	local function play(cards)
		return Drift.play(cards, #cards, toys)
	end
	local state = play({ card("change"), card("gold") })
	check(state.toys == toys and not state.twin, "dice that only pay leave the toys alone")
	check(math.abs(Drift.value(Economy, { card("gold"), card("change"), card("gold") }) - 1 - 2 * rules.goldValue - rules.changeValue) < 1e-9, "and add up")
	check(play({ card("twin") }).twin, "a twin grab brings a second toy")
	local second = Drift.beside(toys, 8)
	local function off(i: number): number -- toys do not stand quite straight, so the nearest can be in the next row
		return math.sqrt((toys[i].x - toys[8].x) ^ 2 + (toys[i].z - toys[8].z) ^ 2)
	end
	check(second ~= 8, "the second toy is another one")
	for i in toys do
		check(i == 8 or off(second) <= off(i), "the second toy is the nearest one")
	end
	-- a trait for all never makes a toy worse
	toys[2].trait, toys[3].trait = "wooden", "rainbow"
	local best = Traits.value("golden")
	for i, prize in play({ card("trait", { trait = "golden" }) }).toys do
		check(Traits.value(prize.trait) >= math.max(best, Traits.value(toys[i].trait)), "every toy gets the trait, or keeps a better one")
	end
	check(toys[1].trait ~= "golden", "but only for this play")

	-- the real roll, which the player in these tests replaces
	local fresh = Mock.run(shared:FindFirstChild("Drift"))
	for _ = 1, 20000 do
		local cards = fresh.roll(K, Economy, #toys, math.random, five)
		assert(#cards == 5, "always the same number of dice")
		local stars = 0
		for _, c in cards do
			stars += if c.star then 1 else 0
			assert(c.id ~= "none" and c.id ~= "scramble", "every die at the claw adds something")
			if c.id == "trait" then
				assert(stars >= 3 and Traits.get(c.trait), "a real trait, from the third star on")
			end
		end
	end

	-- shuffling keeps the toys and the spots
	local pit = table.clone(claw.pit.toys)
	local before = {}
	for i, prize in pit do
		prize = table.clone(prize)
		pit[i], before[i] = prize, prize.x
	end
	pit[3].id = "marked"
	Claw.shuffle(pit, math.random)
	local marked = 0
	for i, prize in pit do
		check(prize.x == before[i], "spots stay where they are")
		marked += if prize.id == "marked" then 1 else 0
	end
	check(marked == 1, "no toy is lost in a shuffle")

	-- whole games with each card, watched and skipped
	local function round(cards, how: string?, spot_: number?)
		rejoin(function(save)
			save.coins, save.pad, save.stash, save.grabs, save.diceCount = 1e6, nil, {}, 1, 5
		end)
		while #cards < 5 do
			table.insert(cards, card("change"))
		end
		claw.cards = cards
		claw:start(1)
		local at = claw.pit.toys[spot_ or 8]
		claw:steer(at.x, at.z)
		local toysBefore = claw.pit.toys
		claw:drop(how)
		return claw.last.grab, toysBefore
	end
	local two = { card("change"), card("change"), card("change") }
	claw.light = 9 -- the light stops on the toy next to the pick
	check(round(two).index == 9, "the toy the light stops on is the one that is taken")
	do
		local drift, near = claw.last.drift, Claw.beside(K)
		check(drift.toy == 8 and drift.lit == 9 and drift.path[#drift.path] == 9, "the client hears where it goes")
		local at = 8
		for _, to in drift.path do
			check(table.find(near[at], to), `the light hops from {at} to a neighbor`)
			at = to
		end
	end
	local watched = Mock.now - claw.last.drift.hits[1]
	claw:lift()
	check(claw.last.result.grade ~= "Mint" and math.abs(claw.last.result.gold - 1 - 5 * rules.changeValue) < 1e-9, "and it is won, without the pick's bonus")
	check(round(two, "skip").index == 9 and Mock.now - claw.last.drift.hits[1] < watched - 0.5, "hurrying is quicker and changes nothing")
	claw.light = nil

	round({ card("gold") })
	claw:lift()
	local result = claw.last.result
	check(math.abs(result.gold - 1 - rules.goldValue - 4 * rules.changeValue) < 1e-9 and math.abs(result.mult - result.gradeMult * result.gold) < 1e-9, "a gold face raises the worth")
	-- the mixed pool can draw any rarity here, and the sell bonus of the toys won so far is part of it
	local worth_ = Economy.ToyTiers[result.tier].value * Economy.Worth * result.mult * Mock.state.sellRate
	check(math.abs(result.value - worth_) <= worth_ * 0.02 + 1, "and the reveal shows it")
	rejoin()
	check(math.abs(saves.record(9).Data.pad.mult - result.mult) < 1e-9, "the raise is saved with the toy")

	for _, how in { "watch", "skip" } do
		local grab, was = nil, nil
		grab, was = round({ card("trait", { trait = "golden" }) }, how)
		claw:lift()
		check(claw.last.result.trait == "golden" and claw.last.result.id == was[8].id, "a trait for all is on the toy that is won")
		local golden = 0
		for _, prize in claw.pit.toys do
			golden += if prize.trait == "golden" then 1 else 0
		end
		check(golden == 0, "and gone from the machine after")

		grab, was = round({ card("twin") }, how)
		check(grab.second and grab.second ~= grab.index, "a twin grab names the second toy")
		claw:lift()
		local stash = claw.last.state.stash
		check(claw.last.result.id == was[8].id and #stash == 1 and stash[1].id == was[grab.second].id, "both are won")
	end
	rejoin(function(save)
		save.coins, save.pad, save.stash, save.diceCount = 1e6, nil, {}, 5
	end)
	claw.cards, claw.light = two, 9
	claw:start(1)
	claw:steer(claw.pit.toys[8].x, claw.pit.toys[8].z)
	toServer:FireServer("settle")
	Mock.step(0.1)
	check(not claw.last.grab, "nothing is taken while still aiming")
	claw:press()
	Mock.step(0.2)
	toServer:FireServer("settle", "nonsense")
	Mock.step(0.1)
	check(claw.last.grab.index == 9, "what a client says cannot change where the claw lands")
	local wins = claw.last.state.wins
	toServer:FireServer("settle")
	Mock.step(0.3)
	check(claw.last.state.wins == wins, "and one drop wins once")
	claw.cards, claw.light = nil, nil
end
do
	-- five gold faces add up to 1.7499999999999996, which the reveal once printed in full
	rejoin(function(save)
		save.coins, save.pad, save.stash, save.upgrades, save.diceCount, save.won = 100, nil, {}, {}, 5, {}
	end)
	local gold = { id = "gold" }
	claw.cards = { gold, gold, gold, gold, gold }
	claw:start()
	claw:steer(claw.pit.toys[8].x, claw.pit.toys[8].z)
	claw:drop()
	claw:shown()
	check(math.abs(claw.last.result.gold - 1.75) < 1e-9, "five gold faces are on the toy")
	local number = Mock.require(client:FindFirstChild("Ui")).number
	local worth, long = false, nil
	while claw:playing() do
		local words = claw:texts()
		worth = worth or string.find(words, number(claw.last.result.value), 1, true) ~= nil
		long = long or string.match(words, "%d+%.%d%d%d+")
		Mock.step(0.1)
	end
	check(worth, "the raised worth is on the screen")
	check(not long, `and no number there has a long fraction: {long}`)
	claw.cards = nil
end
end
check(#Mock.errors == 0, "no script errors: " .. (Mock.errors[1] or ""))

for _, warning in Mock.warnings do
	print("warning: " .. warning)
end
print(`OK: {passed} claw checks passed`)
process.exit(0)
