-- Save checks: what is kept, and what two servers, outages and shutdowns do to it.
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local Mock = require("./mock")

local saves = {}

-- the mock is Studio, so this is the save the suites play on
local STORE = "SmashAToy_Studio"

local function key(userId: number): string
	return `{STORE}/player_{userId}`
end

function saves.record(userId: number): any
	local text = Mock.saved[key(userId)]
	return if text then serde.decode("json", text) else nil
end

function saves.put(userId: number, record: any)
	Mock.saved[key(userId)] = serde.encode("json", record)
end

-- changes the stored data of a player who is not playing
function saves.edit(userId: number, change: (any) -> ())
	local record = saves.record(userId)
	change(record.Data)
	saves.put(userId, record)
end

-- Saves as version 2 wrote them. Later versions cannot be rolled back, so each has to come
-- through the step once, be kept, and read back the same.
local VERSION_2 = {
	new = { version = 2, coins = 50, tier = 1, clawStage = 1, tickets = 3, toolLevels = { hammer = 4 },
		upgrades = { claw = 0, bag = 0, buyer = 0, magnet = 3, core = 0, frenzy = 0 }, won = {}, finds = {}, receipts = {},
		paidCoins = 0, earned = 0, run = 0, rebirths = 0 },
	middle = { version = 2, coins = 41230, earned = 188400, run = 188400, rebirths = 0, tier = 4, clawStage = 2,
		bagValue = 5120.5, bagVoxels = 380, bestPayout = 9300, bestOdds = 4200, grabs = 210, starter = true, sold = true,
		toolLevels = { hammer = 9, bat = 4, drill = 2 }, tools = { bat = true, drill = true },
		upgrades = { claw = 6, bag = 3, buyer = 2, magnet = 5, core = 1, frenzy = 2 },
		won = { sir_quackers = 40 }, finds = { sir_quackers = { ["gold:big"] = 1 } }, pad = { id = "sir_quackers", mult = 1.5, removed = 12 },
		stash = { { id = "sir_quackers", mult = 2, removed = 0 } }, built = { claw = true }, paidCoins = 0 },
	reborn = { version = 2, coins = 2750000, earned = 141000000, run = 8400000, rebirths = 4, stars = 17, tier = 2, clawStage = 3,
		tree = { root = true }, kept = { nuke = true }, tools = { nuke = true }, bestPayout = 1900000, keepers = {}, charms = {},
		vault = { { id = "sir_quackers", mult = 3, removed = 0 } }, gifted = { vip = true }, purchases = { coins_2 = 2 }, paidCoins = 0 },
	paid = { version = 2, coins = 66000, earned = 20000, run = 20000, rebirths = 0, tier = 3, clawStage = 1, paidCoins = 60000,
		purchases = { coins_2 = 1 }, receipts = { "bought-1" }, charges = { nuke = 2 }, boosts = { double = 900 }, boostFull = { double = 1800 } },
	-- a gift paid for and not yet sent, and a receipt Roblox will bring again
	owed = { version = 2, coins = 900, earned = 2400, run = 2400, rebirths = 0, tier = 2, clawStage = 1, paidCoins = 750,
		receipts = { "bought-1" }, gifting = { coins_1 = { to = 7, name = "Ana", paid = true } } },
}
-- what each holds in coins once loaded: coins (six levels of claw gear come back), paid ones
local VERSION_2_COINS = { new = { 500, 0 }, middle = { 412300 + 41500, 0 }, reborn = { 27500000, 0 },
	paid = { 66000 * 10 + 60000 * 25, 60000 * 35 }, owed = { 900 * 10 + 750 * 28, 750 * 38 } }

local function same(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for key, value in a do
		if not same(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

function saves.fromVersion2(check, Rules, Economy)
	-- through the text a data store keeps, as a save and the next join do
	local function keep(data: any): any
		return serde.decode("json", serde.encode("json", data))
	end
	for name, old in VERSION_2 do
		local first = Rules.load(keep(old), Economy)
		check(first and first.version == Rules.VERSION, `version 2, {name}: loads`)
		local want = VERSION_2_COINS[name]
		check(first.coins == want[1] and first.paidCoins == want[2], `version 2, {name}: {first.coins} coins, {first.paidCoins} bought`)
		local second = Rules.load(keep(first), Economy)
		check(second and same(keep(first), keep(second)), `version 2, {name}: the same after saving and loading again`)
		check(second.tier == old.tier and second.rebirths == old.rebirths, `version 2, {name}: keeps its machine and rebirths`)
		for id in old.tools or {} do
			check(second.tools[id], `version 2, {name}: keeps the {id}`)
		end
	end

	-- the receipt that was paid before is still known, and a new one is granted once
	local owed = Rules.load(keep(VERSION_2.owed), Economy)
	check(table.find(owed.receipts, "bought-1") and owed.gifting.coins_1.paid, "what was granted and what is owed are both kept")
	Rules.give(owed, { coins = 1000 })
	Rules.recordReceipt(owed, "bought-2")
	local after = Rules.load(keep(owed), Economy)
	check(after.coins == owed.coins and after.paidCoins == owed.paidCoins and table.find(after.receipts, "bought-2"), "and is not multiplied again")
end

function saves.rules(check, Rules, Economy)
	local part = Rules.load({ version = 1, coins = 50, won = { sir_quackers = 2 } }, Economy)
	check(part.version == Rules.VERSION and part.coins == 500 and part.won.sir_quackers == 2, "a partial save loads")
	-- version 3: every price went up ten times, and so do the coins a save holds
	local rich = Rules.load({ version = 2, coins = 7, earned = 8, run = 9, paidCoins = 2, bagValue = 3, bestPayout = 4 }, Economy)
	check(rich.coins == 122 and rich.earned == 80 and rich.run == 90 and rich.paidCoins == 72 and rich.bagValue == 30 and rich.bestPayout == 40, "coins grew with the prices, and bought ones with a minute of play")
	local divine = Rules.load({ version = 2, coins = 100, paidCoins = 100, tier = 7 }, Economy)
	check(divine.coins == 4200 and divine.paidCoins == 4200, "bought coins grow as this machine's income did")
	local again = Rules.load(divine, Economy)
	check(again.coins == 4200 and again.paidCoins == 4200, "and only once")
	check(Rules.load(rich, Economy).coins == 122, "once only")
	check(next(part.seen) == nil and next(part.claimed) == nil, "missing fields get their defaults")
	saves.fromVersion2(check, Rules, Economy)

	-- a plain new field needs only newData: it is kept, and a wrong type falls back to the default
	local newData = Rules.newData
	Rules.newData = function()
		local data = newData()
		data.pets = {}
		data.gems = 0
		return data
	end
	local added = Rules.load({ version = 1, pets = { "cat" }, gems = "lots" }, Economy)
	check(added.pets[1] == "cat" and added.gems == 0, "a new field is kept, and checked for type")
	check(next(Rules.load({ version = 1, coins = 1 }, Economy).pets) == nil, "and an older save gets its default")
	Rules.newData = newData

	-- versions upgrade one step at a time
	local version = Rules.VERSION
	Rules.VERSION = version + 2
	Rules.MIGRATIONS[version] = function(saved)
		saved.gold, saved.coins = saved.coins, nil
	end
	Rules.MIGRATIONS[version + 1] = function(saved)
		saved.coins, saved.gold = saved.gold * 2, nil
	end
	local stepped = Rules.load({ version = version, coins = 21 }, Economy)
	check(stepped.version == version + 2 and stepped.coins == 42, "each step runs in order")
	Rules.VERSION = version
	Rules.MIGRATIONS[version], Rules.MIGRATIONS[version + 1] = nil, nil
	for step = 1, Rules.VERSION - 1 do
		check(Rules.MIGRATIONS[step], `version {step} has a way up`)
	end
	check(Rules.load(nil, Economy).coins == 0, "a new player starts fresh")
	check(Rules.load({ version = Rules.VERSION + 1, coins = 5 }, Economy) == nil, "a newer save is refused")
	local kept = Rules.load({
		version = 1,
		coins = 1e305,
		pets = { { id = "cat", level = 3 } },
		upgrades = { hammer = 2, magnet = 4 },
		won = { from_the_future = 1 },
		tools = { laser = true },
		seen = { claw_machine = true },
		claimed = { ["toys:Common:half"] = true },
		pad = { id = "from_the_future", mult = 2, removed = 9, skin = "gold" },
	}, Economy)
	check(kept.coins == Rules.MOST, "a huge number is capped, not wiped")
	check(kept.pets[1].id == "cat" and kept.upgrades.magnet == 4, "unknown fields and upgrades are kept")
	check(kept.won.from_the_future == 1 and kept.tools.laser, "unknown ids are kept")
	check(kept.seen.claw_machine and kept.claimed["toys:Common:half"], "codex progress is kept")
	check(Rules.storeStage(kept, { 1 }) == 1, "an unknown upgrade does not break the store")

	local full = Rules.load({ bagVoxels = 400, bagValue = 10, upgrades = { bag = 0 } }, Economy)
	Rules.bank(full, Economy, 167, 25)
	check(full.bagVoxels == Economy.Upgrades.bag.capacity[1], "leaving never overfills the bag")
	check(full.bagValue == 125, "and loses no money") -- the 10 it held grew with the prices
	Rules.bank(full, Economy, 0, 0)
	full.bagVoxels = 517
	Rules.bank(full, Economy, 10, 1)
	check(full.bagVoxels == 517, "an older overfull load is not cut")
	local big = Rules.load({ bagVoxels = 317, upgrades = { bag = 3 } }, Economy)
	check(Rules.stat(big, Economy, "bag") == Economy.Upgrades.bag.capacity[4], "a bought bag is there as soon as the save loads")

	Rules.restorePad(kept, function()
		return false
	end)
	check(kept.pad == nil and kept.shelved.from_the_future.skin == "gold", "an unknown toy is set aside")
	Rules.restorePad(kept, function()
		return true
	end)
	check(kept.pad and kept.pad.id == "from_the_future" and next(kept.shelved) == nil, "and comes back")
end

function saves.servers(check, world)
	local player, shared = world.player, world.shared
	local players = Mock.game:GetService("Players")
	local Rules = Mock.run(shared:FindFirstChild("Rules"))
	local Config = Mock.run(shared:FindFirstChild("Config"))
	local kicks = {}
	Mock.onKick = function(who, reason)
		table.insert(kicks, { who = who, reason = reason })
	end
	local function plots(): number
		local n = 0
		for _, model in Mock.workspace.Factories:GetChildren() do
			if model:GetAttribute("Owner") then
				n += 1
			end
		end
		return n
	end

	-- autosave, without anybody leaving
	local before = saves.record(42).MetaData.LastUpdate
	Mock.step(Config.Save.AutoSavePeriod * 1.6, 0.5)
	check(saves.record(42).MetaData.LastUpdate > before, "the save is written while playing")

	-- another server takes the player over, with and without cross-server messages
	local modules = world.server
	local function otherServer(job: string)
		rawget(Mock.game, "_props").JobId = job
		local library = Mock.run(modules:FindFirstChild("Vendor"):FindFirstChild("ProfileStore"))
		rawget(Mock.game, "_props").JobId = "server-A"
		return Mock.run(modules:FindFirstChild("Save")).new(library)
	end
	local function openOn(server, who)
		local out = {}
		Mock.task.spawn(function()
			out.session, out.problem = server.open(who, { onClosing = function() end, onLost = function() out.lost = true end })
			out.done = true
		end)
		for _ = 1, 200 do
			if out.done then
				break
			end
			Mock.step(1, 0.25)
		end
		check(out.done, "a load always finishes")
		return out
	end

	for i, messaging in { true, false } do
		Mock.messaging = messaging
		check(plots() == 1, "the player is on server A")
		kicks = {}
		local second = otherServer(`server-B{i}`)
		local out = openOn(second, player)
		check(out.session, `server B takes over (messages: {messaging})`)
		check(out.session.data.version == Rules.VERSION and out.session.data.tools.nuke, "server B has the progress")
		if messaging then
			check(plots() == 0 and #kicks == 1, "server A lets go at once and asks the player to rejoin")
		end
		out.session.data.coins += 7
		local coins = out.session.data.coins
		out.session.close()
		-- without messages, server A only finds out at its next write, which must be refused
		Mock.step(Config.Save.AutoSavePeriod * 1.6, 0.5)
		check(plots() == 0 and #kicks == 1, `server A lets go (messages: {messaging})`)
		check(saves.record(42).Data.coins == coins, "server A never writes over server B")
		check(saves.record(42).MetaData.ActiveSession == nil, "and the lock is released")
		players.PlayerAdded:Fire(player)
		Mock.step(2)
		check(plots() == 1, "the player can come back to server A")
	end
	Mock.messaging = true

	-- shutdown writes everyone, with the parts still on the floor
	players.PlayerRemoving:Fire(player)
	Mock.step(1)

	-- a failed load changes nothing
	kicks = {}
	local stored = Mock.saved[key(42)]
	Mock.outage = "502: mock outage"
	players.PlayerAdded:Fire(player)
	Mock.step(Config.Save.LoadTimeout + 30, 0.5)
	Mock.outage = nil
	check(#kicks == 1 and string.find(kicks[1].reason, "could not be loaded", 1, true), "a failed load asks to rejoin")
	check(plots() == 0, "nobody plays on a save that did not load")
	check(Mock.saved[key(42)] == stored, "and the stored save is untouched")

	-- a save from a newer version is left alone
	kicks = {}
	local record = saves.record(42)
	record.Data.version = Rules.VERSION + 1
	record.Data.newThing = { 1, 2, 3 }
	saves.put(42, record)
	players.PlayerAdded:Fire(player)
	Mock.step(2)
	check(#kicks == 1 and string.find(kicks[1].reason, "newer version", 1, true), "an old server turns the player away")
	local after = saves.record(42)
	check(after.Data.version == Rules.VERSION + 1 and #after.Data.newThing == 3, "newer data is not rewritten")
	check(after.Data.coins == record.Data.coins and after.MetaData.ActiveSession == nil, "and is not left locked")

	-- a lock left by a crashed server is taken over within the load timeout
	for _, age in { 3600, 0 } do
		record.Data.version = Rules.VERSION
		record.MetaData.ActiveSession = { 1, "crashed", "gone" }
		record.MetaData.LastUpdate = 1800000000 + math.floor(Mock.now) - age
		saves.put(42, record)
		local third = otherServer(`server-C{age}`)
		local started = Mock.now
		local out = openOn(third, player)
		check(out.session, `a crashed server's lock clears (last written {age}s ago)`)
		check(Mock.now - started <= (if age > 0 then 5 else 60), "quickly enough")
		out.session.close()
		Mock.step(1)
		record = saves.record(42)
	end

	-- Studio's own save, the throwaway test saves, and the live one stay apart
	local storage = Mock.game:GetService("ServerStorage")
	local studioSave = Mock.saved[key(42)]
	storage:SetAttribute("TestSave", "run1")
	local testing = otherServer("test")
	check(testing.test == "run1", "Studio picks up the test save")
	local trial = openOn(testing, player)
	check(trial.session and trial.session.data.coins == 0, "a test save starts fresh")
	trial.session.data.coins = 12345
	trial.session.close()
	Mock.step(1)
	check(Mock.saved["SmashAToy_Test_run1/player_42"], "and is kept apart")
	check(Mock.saved[key(42)] == studioSave, "the Studio save is not touched")
	Mock.studio = false
	local live = otherServer("live")
	Mock.studio = true
	check(live.test == nil, "a live server ignores the test switch")
	local normal = openOn(live, player)
	check(normal.session and normal.session.data.coins == 0, "and does not open a Studio or test save")
	normal.session.data.coins = 777
	normal.session.close()
	Mock.step(1)
	local liveSave = Mock.saved["SmashAToy_Progress/player_42"]
	check(liveSave, "it writes the live save")
	check(Mock.saved[key(42)] == studioSave, "and leaves Studio's alone")
	storage:SetAttribute("TestSave", nil)
	local back = openOn(otherServer("studio-again"), player)
	check(back.session and back.session.data.coins ~= 777, "Studio never opens the live save")
	back.session.close()
	Mock.step(1)
	check(Mock.saved["SmashAToy_Progress/player_42"] == liveSave, "nor writes it")
	record = saves.record(42)

	-- shutdown
	players.PlayerAdded:Fire(player)
	Mock.step(2)
	check(plots() == 1, "back on server A")
	local bagBefore = saves.record(42).Data.bagValue
	local hammer = world.character:FindFirstChild("Hammer")
		or player:FindFirstChildOfClass("Backpack"):FindFirstChild("Hammer")
	world.character:FindFirstChildOfClass("Humanoid"):EquipTool(hammer)
	local pad
	for _, model in Mock.workspace.Factories:GetChildren() do
		if model:GetAttribute("Owner") then
			for _, d in model:GetDescendants() do
				if d.Name == "PadTop" then
					pad = d
				end
			end
		end
	end
	world.character.HumanoidRootPart.CFrame = roblox.CFrame.new(pad.Position + roblox.Vector3.new(0, 2, 9))
	Mock.step(1)
	Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToServer"):FireServer("swing", { tool = "hammer", aim = pad.Position })
	Mock.step(0.3)
	kicks = {}
	Mock.shutdown()
	Mock.step(3)
	local closed = saves.record(42)
	check(closed.MetaData.ActiveSession == nil, "shutdown releases the lock")
	check(closed.Data.bagValue > bagBefore, "shutdown banks the loose parts before writing")
	check(#kicks == 0, "shutdown is not mistaken for another server")

	-- Studio without API access plays, keeps nothing and says so
	Mock.studio, Mock.outage = true, "403: studio access is off"
	local studio = otherServer("studio")
	Mock.step(1)
	Mock.outage = nil
	local unsaved = Mock.saved[key(42)]
	local out = openOn(studio, player)
	check(out.session and not out.session.persists(), "Studio without API access still plays")
	out.session.data.coins = 999
	out.session.close()
	Mock.step(1)
	check(Mock.saved[key(42)] == unsaved, "and writes nothing")
	Mock.onKick = nil
end

return saves
