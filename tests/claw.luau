-- lune run tests/claw            (from the game folder)
-- The claw machine: its pure rules on every toy, then whole games on the mock engine.
local process = require("@lune/process")
local fs = require("@lune/fs")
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

math.randomseed(11)
local server, client, shared = Mock.loadProject(root)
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
	local function shapes(pit)
		local out = {}
		for i, prize in pit do
			out[i] = Claw.shape(K, all[prize.id], prize.size)
		end
		return out
	end
	for rarity, pool in byRarity do
		for _ = 1, 10 do
			local pit = Claw.stock(K, pool, math.random)
			local present, kinds = {}, 0
			for _, prize in pit do
				if not present[prize.id] then
					present[prize.id] = true
					kinds += 1
				end
			end
			check(#pit == #K.Cells and kinds == math.min(#pool, #pit), rarity .. " pit is full and shows as many toys as fit")
			local sizes = shapes(pit)
			for i, prize in pit do
				local x, z = Claw.limit(K, prize.x, prize.z)
				local touched, off = Claw.touch(K, pit, sizes, x, z)
				check(touched == i and off < 1e-9, `{rarity} toy {i} can be grabbed dead centre`)
				check(sizes[i].height <= K.ToyMax + 1e-9, "toys stay clear of the hanging claw")
				check(Claw.reach(K, sizes[i].height) > K.AimLower, "the claw always comes down to a toy")
			end
			check(Claw.catch(K, pit, sizes, K.Start.x, K.Start.z), "a grab right at the start takes a toy")
			-- away from the shaft there is no gap to fall into
			for gx = -16, 16 do
				for gz = -10, 10 do
					local x, z = Claw.limit(K, gx / 3, gz / 3)
					local shaft = math.abs(x - K.Hole.x) <= K.Hole.w / 2 and math.abs(z - K.Hole.z) <= K.Hole.d / 2
					check(shaft or Claw.catch(K, pit, sizes, x, z), "nothing to grab away from the shaft")
				end
			end
			local index = math.random(#pit)
			local before = table.clone(pit)
			Claw.refill(K, pit, index, pool, math.random, Economy.Qte.freshToys)
			for i, prize in before do
				check(i == index or pit[i] == prize or not (prize.trait or prize.size), "a special toy stays until it is won")
			end
			check(#pit == #K.Cells and pit[index].id ~= nil, "a won toy's spot is filled again")
		end
	end
	local pit = Claw.stock(K, byRarity.Common, math.random)
	check(Claw.touch(K, pit, shapes(pit), K.Hole.x, K.Hole.z + 0.4) == nil, "over the hole there is nothing to grab")
	-- the biggest sizes still leave their neighbours alone
	for _, toy in all do
		for _, size in Traits.Sizes do
			check(Claw.shape(K, toy, size.id).radius * 2 <= K.ToyMax + 1e-9, `{size.id} {toy.id} keeps to its own spot`)
		end
	end
	check(Claw.aim(Economy, 0, 0) == "Perfect" and Claw.aim(Economy, 0.5, 0) == "Good" and Claw.aim(Economy, 1.1, 0) == "Miss", "aim quality")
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
	check(#Odds.traits() == #Traits.List + 1 and #Odds.sizes() == #Traits.Sizes + 1, "none is left out")
	-- Roblox: rounded no shorter than four places past the first digit that is not zero
	check(Odds.text(10) == "10%" and Odds.text(100 / 60) == "1.6667%" and Odds.text(100 / 3000) == "0.033333%" and Odds.text(100 / 7) == "14.286%" and Odds.text(100) == "100%", "chances are rounded far enough")
end

-- the timing games' rules ------------------------------------------------------
do
	local Grip = load("Grip")
	local K, Qte = Config.Claw, Economy.Qte
	local seen, last = {}, nil
	for _ = 1, 200 do
		local kind = Grip.pick(last, math.random)
		check(kind ~= last, "never the same game twice in a row")
		seen[kind], last = true, kind
	end
	check(seen.rings and seen.dots and seen.path, "all three games come up")
	for _, tier in Economy.ToyTiers do
		local count = Grip.count(Economy, "dots", tier.squeezes)
		for _ = 1, 30 do
			local dots = Grip.dots(K, count, math.random)
			for i, dot in dots do
				check(math.abs(dot[1]) <= K.Board.x and math.abs(dot[2]) <= K.Board.y, "circles stay on the board")
				for j = 1, i - 1 do
					local gap = math.sqrt((dot[1] - dots[j][1]) ^ 2 + (dot[2] - dots[j][2]) ^ 2)
					check(gap >= K.DotSize * 2, "circles never touch")
				end
			end
		end
	end
	check(Grip.judgeDot(Economy, Qte.dots.perfect, 0, false) == "Perfect", "a quick circle is perfect")
	check(Grip.judgeDot(Economy, Qte.dots.perfect, 0, true) == "Good", "but not after a wrong one")
	check(Grip.judgeDot(Economy, Qte.dots.good + 0.01, 0, false) == "Miss" and Grip.judgeDot(Economy, Qte.dots.good + 0.01, 6, false) == "Good",
		"claw upgrades give more time")
	for _, name in Grip.Shapes do
		for _, flip in { true, false } do
			local path = Grip.measure(Grip.path(K, name, flip))
			for _, point in path.points do
				check(math.abs(point[1]) <= K.Board.x and math.abs(point[2]) <= K.Board.y + 0.08, name .. " fits the board")
			end
			check(path.length > 2.5 and path.length < 8, `{name} is a fair length ({path.length})`)
			-- a drag along it, `off` units beside the line
			local function drag(off: number, speed: number)
				local trace = Grip.trace(path, 5, 0)
				local t, along = 0.3, 0
				while not Grip.traced(trace) and t < 20 do
					local x, y, turn = Grip.along(path, along)
					Grip.follow(K, Economy, trace, 0, x - math.sin(turn) * off, y + math.cos(turn) * off, t)
					along += speed / 60
					t += 1 / 60
				end
				return trace
			end
			local clean = drag(0, 2.2)
			check(#clean.results == 5 and not table.find(clean.results, "Good") and not table.find(clean.results, "Miss"), name .. " can be done perfectly")
			check(not table.find(drag(0.3, 2.2).results, "Perfect"), name .. " off the line is not perfect")
			check(drag(0, 0.5).burned, name .. " burns when too slow")
			local jump = Grip.trace(path, 5, 0)
			local x, y = Grip.along(path, path.length)
			Grip.follow(K, Economy, jump, 0, x, y, 0.5)
			check(#jump.results == 0, name .. " cannot be skipped to the end")
		end
	end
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
saves.put(9, { Data = { version = load("Rules").VERSION, coins = 100, starter = true, tier = 2, won = {}, upgrades = {} }, MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
player.Parent = players
players.PlayerAdded:Fire(player)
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

-- an empty grab goes on with the same play, and leaving gives the fee back
claw:start()
Mock.step(0.3)
local cost = Economy.ToyTiers[claw.pit.tier].playCost
check(coins() == 100 - cost, "the fee is taken up front")
Mock.step(1)
do
	local at = plot:FindFirstChild("ClawMachine"):GetAttribute("Origin"):PointToObjectSpace(claw:find("Trolley").Position)
	local start = Config.Claw.Start
	check(math.abs(at.X - start.x) < 0.15 and math.abs(at.Z - start.z) < 0.15, "the claw glides in over the toys by itself")
end
claw:steer(Config.Claw.Hole.x, Config.Claw.Hole.z)
claw:press()
Mock.step(0.3)
check(claw.last.empty and not claw.last.grab, "over the hole the claw comes up empty")
Mock.step(2)
check(not claw.last.result and claw:playing(), "and the same play goes on")
local spot = claw.pit.toys[6]
claw:steer(spot.x, spot.z)
claw:drop()
check(claw.last.grab and claw.last.grab.index == 6, "the second try takes a toy")
rejoin()
check(saves.record(9).Data.coins == 100, "leaving mid-game gives the fee back")
check(not claw:playing() and humanoid.WalkSpeed == 16, "the client puts everything back")

-- the room loads in after the server has said what is in the machine (seen in Studio: the game never opened)
do
	local machine = plot:FindFirstChild("ClawMachine")
	check(machine.ModelStreamingMode == roblox.Enum.ModelStreamingMode.PersistentPerPlayer
		and table.find(machine:GetPersistentPlayers(), player) and #machine:GetPersistentPlayers() == 1,
		"the machine stays loaded for its owner, and only its owner")
	local point = machine:FindFirstChild("PromptPoint", true)
	local function toys(): number
		local pitToys = Mock.workspace:FindFirstChild("ClawToys")
		return if pitToys then #pitToys:GetChildren() else 0
	end
	machine.Parent = nil
	rejoin()
	rootPart.CFrame = roblox.CFrame.new(point.Position)
	Mock.step(1)
	check(toys() == 0, "no toys float where the machine is not loaded")
	-- a play that reaches the server anyway is called off, and the fee comes back
	claw.last = {}
	toServer:FireServer("play", 1)
	Mock.step(1)
	check(claw.last.aim and not claw:playing(), "the game waits for the machine")
	Mock.step(2)
	check(coins() == 100 and claw.last.toast and not claw:playing(), "a game that cannot be shown costs nothing")
	-- the machine turns up while the paid game waits
	toServer:FireServer("play", 1)
	Mock.step(1)
	machine.Parent = plot
	Mock.step(0.3)
	check(claw:playing() and toys() > 5, "it opens as soon as the machine is there")
	rejoin()
	-- some of the claw is still on its way, as after an upgrade
	local cable = claw:find("Cable")
	local group = cable.Parent
	cable.Parent = nil
	rootPart.CFrame = roblox.CFrame.new(point.Position)
	claw.last.aim = nil
	point:FindFirstChild("Claw").Triggered:Fire(player)
	Mock.step(0.3)
	claw:gui("Shelf1").Activated:Fire()
	Mock.step(0.1)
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
	toServer:FireServer("play", 1)
	Mock.step(0.5)
	check(claw.pit.tier == 1 and claw.last.aim.fee == Economy.ToyTiers[1].playCost, "a Common game refills the machine")
	rejoin(function(save)
		save.tier, save.coins = 1, 3
	end)
end

-- the server lets go by itself while the screen still aims (a phone in the background): the screen goes
-- along with it and does not get stuck
claw:start()
Mock.step(0.5)
table.clear(claw.last)
do
	local sessions = Mock.require(server:FindFirstChild("Sessions")).all
	local spot_ = claw.pit.toys[6]
	Mock.require(server:FindFirstChild("ClawGame")).drop(sessions[player], { x = spot_.x, z = spot_.z, time = Mock.now })
	Mock.step(0.8)
	check(claw.last.drift, "the arrows are out")
	claw:press("F")
	Mock.step(1)
	check(claw.last.grab and claw.last.grab.index == 6, "and can be skipped")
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
rejoin(function(data)
	data.coins, data.pad, data.stash, data.won = 3, nil, {}, {}
end)

-- broke: the Common play is free, and the clock running out drops the claw
claw:start()
check(coins() == 3 and claw.last.aim.fee == 0, "a broke player plays for free")
spot = claw.pit.toys[4]
claw:steer(spot.x, spot.z)
Mock.step(Economy.Qte.aimTime + 4)
check(claw.last.grab and claw.last.grab.index == 4, "the clock running out drops the claw")
-- nobody presses anything: the whole show plays, waits, then closes by itself
local lighting = Mock.game:GetService("Lighting") :: any
local arcade = { lighting.Brightness, lighting.Ambient, lighting:FindFirstChild("ArcadeBloom").Enabled }
Mock.step(12)
check(lighting.Brightness == 0 and lighting:FindFirstChild("ArcadeBloom").Enabled == false and lighting:FindFirstChild("SceneBloomEffect"), "the reveal is lit by its own lamps alone")
check(claw.last.result.grade == "Win" and claw:playing(), "the reveal waits to be read")
check(string.find(claw:texts(), "CLICK", 1, true) and string.find(claw:texts(), "TO CONTINUE", 1, true), "and says how to go on")
do
	-- the panel follows the controls in use
	local input = Mock.game:GetService("UserInputService")
	input.LastInputTypeChanged:Fire(roblox.Enum.UserInputType.Gamepad1)
	local panel = player:FindFirstChild("PlayerGui"):FindFirstChild("Continue", true)
	local key = panel:FindFirstChild("Key", true)
	check(key.Text == "A", "a gamepad is told to press A")
	input.LastInputTypeChanged:Fire(roblox.Enum.UserInputType.Touch)
	check(key.Text == "TAP", "a finger to tap")
	input.LastInputTypeChanged:Fire(roblox.Enum.UserInputType.MouseMovement)
	check(key.Text == "CLICK", "and a mouse to click")
end
Mock.step(Config.Claw.AutoClose + 4)
check(not claw:playing() and humanoid.WalkSpeed == 16, "and closes by itself")
check(lighting.Brightness == arcade[1] and lighting.Ambient == arcade[2]
	and lighting:FindFirstChild("ArcadeBloom").Enabled == true and not lighting:FindFirstChild("SceneBloomEffect"),
	"and gives the arcade its lighting back")
check(claw.last.state.toy, "the toy is on the pad")
local stored = claw:play(1, true)
check(stored.stored and #claw.last.state.stash == 1 and claw.last.state.stash[1].id == stored.id,
	"with the pad taken, the next toy goes to the inventory")

-- the reveal is told when a win is a first, for its label
rejoin(function(save)
	save.won, save.pad, save.coins, save.stash = {}, nil, 100, {}
end)
check(claw:play(1, true).first == "ever", "a player's first toy ever is a first")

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
check(label and label.Enabled and string.find(label.TextLabel.Text, "HUGE\nGOLDEN"), "the toy in the machine names its roll")
spot = claw.pit.toys[8]
claw:steer(spot.x, spot.z)
check(string.find(claw:texts(), "Huge Golden", 1, true) and string.find(claw:texts(), "1 in 32,000", 1, true),
	"the screen names it with its odds before the claw drops")
claw:drop()
check(not label.Enabled, "the labels get out of the claw's way")
claw:squeeze(true)
check(claw.last.result.grade == "Mint", "pressing on every target is Mint")
Mock.step(12)
check(string.find(claw:texts(), "Huge Golden", 1, true) and string.find(claw:texts(), "GOLDEN", 1, true) and string.find(claw:texts(), "1 IN 400", 1, true), "the reveal names it with its odds")
local worth = Economy.ToyTiers[1].value * Economy.Worth * 1.25 * Traits.value("golden", "huge")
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
	check(claw:play(1, true).grade == "Mint", "and it still plays")
	local pitToys = Mock.workspace:FindFirstChild("ClawToys"):GetChildren()
	for _, toy in pitToys do
		if toy.ClassName == "Model" then
			check((toy:GetPivot().Position - claw.pit.origin.Position).Magnitude < 14, "its toys moved with it")
		end
	end
end

-- the arrows that push the claw ------------------------------------------------
do
	local Drift, Claw, Odds = load("Drift"), load("Claw"), load("Odds")
	local K, rules = Config.Claw, Economy.Drift
	local total = 0
	for _, line in Odds.arrows() do
		total += math.round(line.percent * 1000)
	end
	check(total == 100000, "the card chances add up to 100%")
	local function card(way: string, gold: boolean?)
		return { way = way, gold = gold == true }
	end
	local function land(cards, results, tier, level, x, z)
		return Drift.land(K, Economy, cards, results, #cards, tier or 1, level or 0, x or 0, z or 0)
	end
	local x, z = land({ card("right"), card("up"), card("none"), card("right") }, {})
	check(math.abs(x - 2 * rules.push) < 1e-9 and math.abs(z + rules.push) < 1e-9, "arrows push their own way and an X does nothing")
	check(Drift.push(Economy, card("up", true), 1, 0) > Drift.push(Economy, card("up"), 1, 0), "gold pushes further")
	check(Drift.push(Economy, card("up"), 7, 0) > Drift.push(Economy, card("up"), 1, 0), "rarer machines push further")
	check(Drift.push(Economy, card("up"), 1, 6) < Drift.push(Economy, card("up"), 1, 0), "claw upgrades steady the claw")
	local perfect, good = Drift.push(Economy, card("up"), 1, 0, "Perfect"), Drift.push(Economy, card("up"), 1, 0, "Good")
	check(perfect > 0 and perfect < good and good < rules.push, "bracing takes away part of a push")
	x, z = land({ card("left", true), card("left", true), card("left", true), card("left", true) }, {}, 7)
	check(x == -K.Range.x and z == 0, "the rails stop the claw")
	check(Drift.judge(Economy, 0.01, 0) == "Perfect" and Drift.judge(Economy, -0.15, 0) == "Good" and Drift.judge(Economy, 0.25, 0) == nil
		and Drift.judge(Economy, 0.25, 6) == "Good", "how a brace is judged")
	check(Drift.value(Economy, { card("up", true), card("none"), card("up", true) }) == 1 + 2 * rules.goldValue, "gold arrows add up")

	-- the real roll, which the player in these tests replaces
	local fresh = Mock.run(shared:FindFirstChild("Drift"))
	local seen = { blank = 0, gold = 0 }
	for _ = 1, 5000 do
		local cards = fresh.roll(Economy, math.random)
		check(#cards == rules.cards, "always the same number of cards")
		for _, c in cards do
			seen[c.way] = (seen[c.way] or 0) + 1
			seen.gold += if c.gold then 1 else 0
		end
	end
	for _, way in Drift.Ways do
		check(math.abs(seen[way] / 20000 - (1 - rules.blank) / 4) < 0.015, way .. " comes up as often as the others")
	end
	check(math.abs(seen.none / 20000 - rules.blank) < 0.015 and math.abs(seen.gold / 20000 - rules.gold) < 0.01, "X and gold come up as often as shown")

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

	roll = {}
	-- whole games: thrown off, braced, skipped, and a client that makes things up
	local function round(cards, how: string?, spot_: number?)
		rejoin(function(save)
			save.coins, save.pad, save.stash = 1e6, nil, {}
		end)
		claw.cards = cards
		claw:start(1)
		local at = claw.pit.toys[spot_ or 8]
		claw:steer(at.x, at.z)
		claw:drop(how)
		return claw.last.grab
	end
	local two = { card("right"), card("none"), card("right"), card("none") }
	check(round(two).index == 9, "two pushes right end on the next toy")
	claw:squeeze(true)
	check(claw.last.result.gold == 1, "and it is won")
	check(round(two, "brace").index == 8, "bracing both keeps the toy")
	local grab = round(two, "skip")
	check(grab.index == 9 and grab.begins < claw.last.drift.hits[4] + 0.5, "skipping is quicker and changes nothing")
	-- off the right-hand toy the claw is over a gap or a neighbour, but it always takes one
	check(round({ card("down"), card("down", true), card("left"), card("left") }, nil, 6).index, "a push over the hole still ends on a toy")
	local gold = { card("up", true), card("none"), card("none"), card("none") }
	round(gold, "brace")
	claw:squeeze(true)
	local result = claw.last.result
	check(result.gold == 1 + rules.goldValue and math.abs(result.mult - result.gradeMult * result.gold) < 1e-9, "a gold arrow raises the worth")
	local worth = Economy.ToyTiers[1].value * Economy.Worth * result.mult
	check(math.abs(result.value - worth) <= worth * 0.02 + 1, "and the reveal shows it")
	rejoin()
	check(math.abs(saves.record(9).Data.pad.mult - result.mult) < 1e-9, "the raise is saved with the toy")

	rejoin(function(save)
		save.coins, save.pad, save.stash = 1e6, nil, {}
	end)
	claw.cards = two
	claw:start(1)
	claw:steer(claw.pit.toys[8].x, claw.pit.toys[8].z)
	claw:press()
	Mock.step(0.2)
	toServer:FireServer("settle", "nonsense")
	toServer:FireServer("settle", { time = Mock.now + 5, braces = {} })
	check(not claw.last.grab, "bad settles are ignored")
	local hits = claw.last.drift.hits
	toServer:FireServer("settle", { time = Mock.now, braces = { hits[1], 0, hits[3], "x" } })
	Mock.step(0.1)
	check(claw.last.grab.index == 9, "braces from the future do not count")
	claw:squeeze(false)
	claw.cards = nil
end

-- each timing game, played well, slowly, not at all, and by a liar
do
	local Grip = load("Grip")
	local kind = "rings"
	Grip.pick = function()
		return kind
	end
	local function round(skill: boolean, pace: number?, before: ((any) -> ())?)
		rejoin(function(save)
			save.coins, save.pad, save.stash = 1e6, nil, {}
		end)
		claw:start(1)
		claw:steer(claw.pit.toys[8].x, claw.pit.toys[8].z)
		claw:drop()
		check(claw.last.grab.kind == kind, kind .. " was picked")
		if before then
			before(claw.last.grab)
		end
		claw:squeeze(skill, pace)
		return claw.last.result
	end
	for _, name in Grip.Kinds do
		kind = name
		check(round(true).grade == "Mint", name .. " played well is Mint")
		check(round(false).grade == "Win", name .. " left alone still wins")
	end
	kind = "dots"
	check(round(true, 0.9).grade == "Clean", "slow circles are Clean")
	kind = "path"
	check(round(true, 0.5).grade == "Win", "the fuse catches a slow drag")
	check(round(false, nil, function(grab)
		local points = {}
		for i, point in grab.path do
			table.insert(points, point[1])
			table.insert(points, point[2])
			table.insert(points, Mock.now + i)
		end
		toServer:FireServer("press", { index = 1, time = Mock.now, points = points })
		toServer:FireServer("press", { index = 1, time = Mock.now, points = { "x", 1, {} } })
	end).grade == "Win", "a drag from the future counts for nothing")
	-- a gamepad has a button for each circle
	kind = "dots"
	Mock.lastInput = roblox.Enum.UserInputType.Gamepad1
	rejoin()
	claw:start(1)
	claw:steer(claw.pit.toys[8].x, claw.pit.toys[8].z)
	claw:drop()
	while Mock.now < claw.last.aim.deadline and not (claw.last.grab and Mock.now > claw.last.grab.begins + 0.1) do
		Mock.step(1 / 60)
	end
	local LETTERS = { X = "ButtonX", Y = "ButtonY", B = "ButtonB", A = "ButtonA" }
	for i = 1, claw.last.grab.count do
		Mock.step(0.4)
		for _, d in claw:gui("Dot" .. i):GetDescendants() do
			if d.ClassName == "TextLabel" and LETTERS[d.Text] then
				Mock.bound.Claw("Claw", roblox.Enum.UserInputState.Begin, { KeyCode = roblox.Enum.KeyCode[LETTERS[d.Text]] })
			end
		end
	end
	Mock.step(1.6)
	check(claw.last.result and claw.last.result.grade == "Mint", "circles work on a gamepad")
	Mock.lastInput = nil
	-- and a stick can steer the knob
	kind = "path"
	rejoin()
	claw:start(1)
	claw:steer(claw.pit.toys[8].x, claw.pit.toys[8].z)
	claw:drop()
	local grab = claw.last.grab
	while Mock.now < grab.begins + 0.1 do
		Mock.step(1 / 60)
	end
	local path = Grip.measure(grab.path)
	local home, unit = claw:gui("Knob").Position, Config.Claw.BoardUnit.wide
	local along = 0
	for _ = 1, 400 do
		if claw.last.result or not claw.player.PlayerGui then
			break
		end
		local ok, knob = pcall(claw.gui, claw, "Knob")
		if not ok then
			break
		end
		local x = grab.path[1][1] + (knob.Position.X.Offset - home.X.Offset) / unit
		local y = grab.path[1][2] + (knob.Position.Y.Offset - home.Y.Offset) / unit
		along += 1.9 / 60
		local tx, ty = Grip.along(path, along + 0.1)
		Mock.keys = { D = tx - x > 0.03, A = tx - x < -0.03, S = ty - y > 0.03, W = ty - y < -0.03 }
		Mock.step(1 / 60)
	end
	Mock.keys = {}
	Mock.step(1.6)
	check(claw.last.result and claw.last.result.grade ~= "Win", "the drag works with keys or a stick")
end
check(#Mock.errors == 0, "no script errors: " .. (Mock.errors[1] or ""))

for _, warning in Mock.warnings do
	print("warning: " .. warning)
end
print(`OK: {passed} claw checks passed`)
process.exit(0)
