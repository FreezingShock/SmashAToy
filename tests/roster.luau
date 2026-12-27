-- Workers as things a player owns: rolling, tickets, the crew, levels, room and old saves. Pure rules.
local Arcade = require("./arcade")

local check, load = Arcade.check, Arcade.load
local Economy, Rules, Workers, WorkerRoll = load("Economy"), load("Rules"), load("Workers"), load("WorkerRoll")
local K = Economy.Workers.roll

local function made(kind: string, more: any?): any
	local record: any = { kind = kind, name = "Dot", level = 1, stars = 1, look = 1 }
	for key, value in more or {} do
		record[key] = value
	end
	return record
end

-- the lists ---------------------------------------------------------------------------------
do
	local jobs = { smash = true, pad = true, claw = true, drop = true, cannon = true, collect = true }
	local seen = {}
	for _, kind in Workers.List do
		check(not seen[kind.id], kind.id .. " is listed once")
		seen[kind.id] = true
		check(jobs[kind.favorite], kind.id .. " likes a job there is")
		check(next(kind.good), kind.id .. " is good at something")
		for stat in kind.good do
			check(Workers.StatInfo[stat], stat .. " is a stat")
		end
	end
	for rarity = 1, #Economy.ToyTiers do
		check(#Workers.ByRarity[rarity] == 3, "three kinds of every rarity")
	end
	for _, trait in Workers.Traits do
		for stat in trait.adds do
			check(stat == "all" or Workers.StatInfo[stat], trait.id .. " adds to a stat there is")
		end
	end
	for _, name in Workers.Names do
		check(#name > 0 and #name <= 8, "a short name: " .. name)
	end
end

-- stats ---------------------------------------------------------------------------------------
do
	local plain = Workers.stats(made("sweeper"))
	check(plain.power == 1 and plain.reach == 1.3, "a plain Common is an ordinary worker, but for what it is good at")
	for _, stat in Workers.StatOrder do
		for _, kind in Workers.List do
			local low = Workers.stats(made(kind.id))[stat]
			local grown = Workers.stats(made(kind.id, { level = 10 }))[stat]
			local starry = Workers.stats(made(kind.id, { stars = 5 }))[stat]
			check(low > 0.7 and grown > low and starry > low, `{kind.id}'s {stat} grows with levels and stars`)
			check(Workers.stats(made(kind.id, { level = 10, stars = 5, trait = "cosmic" }))[stat] <= Workers.best(stat) + 1e-6, "nobody passes the end of the bar")
		end
	end
	check(Workers.best("swing") < 6 and Workers.best("speed") < 6, "the best worker is no blur")
	check(Workers.stats(made("sweeper", { trait = "golden" })).pay == plain.pay * 2, "Golden doubles the pay")
end

-- the ride ------------------------------------------------------------------------------------
do
	local total = 0
	for _, event in K.events do
		total += event.chance
	end
	check(math.abs(total - 1) < 1e-9, "the floors' chances add up")
	local odds = WorkerRoll.odds()
	total = 0
	for i, chance in odds do
		total += chance
		check(chance > 0, "every rarity can come out")
		check(i < 3 or chance < odds[i - 1], "and the rarer, the rarer")
	end
	check(math.abs(total - 1) < 1e-9, "the odds add up")

	math.randomseed(5)
	local function ride(since: number, fan: boolean): any
		local r = WorkerRoll.begin(since)
		WorkerRoll.floor(r, math.random)
		local steps = 0
		while true do
			steps += 1
			local floor = r.now
			local at = nil
			local from = 0
			for _, door in floor.doors do
				check(math.abs(door.from - from) < 1e-9 and door.to > door.from, "the doors fill the row")
				from = door.to
				if floor.x >= door.from and floor.x < door.to then
					at = door.id
				end
			end
			check(math.abs(from - 1) < 1e-9 and at == floor.door, "they land on the door that opens")
			if fan and floor.door ~= "up" and WorkerRoll.canFan(r) then
				check(WorkerRoll.blow(r, math.random), "the fan rolls the floor again")
				check(not WorkerRoll.blow(r, math.random), "once")
			end
			if WorkerRoll.through(r) then
				break
			end
			WorkerRoll.floor(r, math.random)
		end
		check(steps == K.floors, "every ride has as many floors")
		return r
	end
	local counts, fanned, traits, N = table.create(7, 0), 0, 0, 20000
	for _ = 1, N do
		local r = ride(0, false)
		counts[r.rarity] += 1
		traits += if r.sparks > 0 then 1 else 0
		check(r.stars >= 1 and r.stars <= Workers.MaxStars and r.level >= 1 and r.level <= Workers.MaxLevel, "stars and levels stay in range")
	end
	for i = 1, 5 do
		check(math.abs(counts[i] / N - odds[i]) < 0.015, `rarity {i} comes out as often as the menu says: {counts[i] / N}, {odds[i]}`)
	end
	check(math.abs(traits / N - WorkerRoll.traitOdds()) < 0.015, "and so do traits")
	local plain, better = 0, 0
	for _ = 1, 4000 do
		plain += ride(0, false).rarity
		better += ride(0, true).rarity
		fanned += 1
	end
	check(better > plain, "using the fan on a door that is not RARER helps")
	for _ = 1, 500 do
		check(ride(K.sure - 1, false).rarity >= K.sureRarity, "the tenth ride without a Rare has one")
	end
	local record = WorkerRoll.worker(ride(0, false), math.random)
	check(Workers.kind(record.kind) and record.look >= 1, "someone comes out")
	local r = WorkerRoll.begin(0)
	r.rarity, r.sparks = 7, 1
	record = WorkerRoll.worker(r, math.random)
	check(Workers.kind(record.kind).rarity == 7 and record.trait, "of the ride's rarity, with a trait for a spark")
end

-- having workers -------------------------------------------------------------------------------
do
	local data = Rules.newData()
	check(data.workerTickets == Economy.Workers.start and Workers.count(data) == 0, "a new player starts with tickets and nobody")
	local ids = {}
	for i = 1, 5 do
		ids[i] = Workers.add(data, made(if i == 5 then "king" else "sweeper"))
	end
	check(#data.crew == 4 and not Workers.working(data, ids[5]), "four go straight to work, the fifth waits")
	check(data.workers[ids[1]].job == "collect", "at the job they like")
	check(not Workers.equip(data, ids[5]), "no fifth at once")
	data.workers[ids[1]].weapon = "hammer"
	check(Workers.release(data, ids[1]) == nil, "nobody at work can be let go")
	check(Workers.unequip(data, ids[1]) and data.workers[ids[1]].weapon == nil and data.workers[ids[1]].job == nil, "off work, the job and weapon are free")
	data.workers[ids[1]].locked = true
	check(Workers.release(data, ids[1]) == nil, "nor a locked one")
	data.workers[ids[1]].locked = nil
	check((Workers.release(data, ids[1]) or 0) > 0 and not data.workers[ids[1]], "the rest can, for coins")
	Workers.unequip(data, ids[2])
	Workers.add(data, made("intern"))
	data.workers[ids[3]].weapon = "bat"
	check(Workers.equipBest(data) and data.crew and Workers.working(data, ids[5]), "the best ones go to work")
	check(not Workers.equipBest(data), "and pressing again changes nothing")
	check(Workers.sorted(data)[1].id == data.crew[1], "the crew is listed first")
	check(#Workers.crew(data) == #data.crew, "and is all there")

	data.coins = 0
	check(not Rules.buyWorkerRoom(data), "room costs coins")
	data.coins = 1e9
	local room = Workers.room(data)
	while Rules.buyWorkerRoom(data) do
	end
	check(room == 20 and Workers.room(data) == Economy.Workers.room[#Economy.Workers.room], "20 to start with, and more to buy")
	-- a farewell never pays more than the levels cost
	for _, kind in Workers.List do
		local spent = 0
		for level = 1, Workers.MaxLevel - 1 do
			local cost = Workers.cost(kind.id, level)
			check(cost and cost > 0, "each level has a price")
			spent += cost
		end
		check(Workers.cost(kind.id, Workers.MaxLevel) == nil, "until the top")
		check(Workers.farewell(made(kind.id, { level = Workers.MaxLevel })) < spent, kind.id .. " cannot be trained and let go for a profit")
	end
end

-- tickets ----------------------------------------------------------------------------------------
do
	local data = Rules.newData()
	data.workerTickets = 0
	for i = 1, Economy.Workers.dry - 1 do
		check(not Rules.rollWorkerTicket(data, Economy, 1, 0.99), "unlucky")
	end
	check(Rules.rollWorkerTicket(data, Economy, 1, 0.99) and data.workerTickets == 1 and data.workerDry == 0, "but never for long")
	check(Rules.rollWorkerTicket(data, Economy, "worker", 0.001) and not Rules.rollWorkerTicket(data, Economy, "worker", 0.5), "workers find some too")
	data.workerTickets = Economy.Workers.max
	check(not Rules.rollWorkerTicket(data, Economy, 7, 0), "up to a limit")
end

-- saves ------------------------------------------------------------------------------------------
do
	local old = Rules.newData() :: any
	old.version, old.workers, old.resting = 1, { sweeper = 6, basher = 2, robot = 3 }, { basher = true }
	old.crew, old.workerNext, old.workerTickets = nil, nil, nil
	local data = Rules.load(old, Economy)
	check(Workers.count(data) == 2 and #data.crew == 2 and data.version == Rules.VERSION, "hired workers come along")
	check(data.workers.w1.name == "Dot" and data.workers.w1.level == 6 and data.workers.w2.name == "Bo" and data.workers.w2.level == 2, "with their names and levels")
	check(data.workerTickets == Economy.Workers.start, "and the first tickets")
	check(Workers.add(data, made("king")) == "w3", "new ones get new ids")
	local again = Rules.load(data, Economy)
	check(Workers.sign(again) == Workers.sign(data), "nothing changes from one visit to the next")
	local bad = Rules.sanitize({ workers = { w4 = { kind = "king", level = 99, stars = -2, look = "x", job = 5 }, w5 = 3, w6 = { level = 2 } }, crew = { "w4", "w4", "w8", 7 } }, Economy)
	check(Workers.count(bad) == 1 and bad.workers.w4.level == 10 and bad.workers.w4.stars == 1 and bad.workers.w4.job == nil, "a broken worker is put right")
	check(#bad.crew == 1 and bad.workerNext == 4, "nobody works twice, and ids are never used again")
end

Arcade.done()
