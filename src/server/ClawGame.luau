-- The claw machine's server side: what is in the pit, the fee, which toy the claw touched, the
-- grade and the win. The claw's flight and the reveal are played by the client (client/ClawGame).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Claw = require(Shared.Claw)
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)
local Drift = require(Shared.Drift)
local Grip = require(Shared.Grip)
local Prestige = require(Shared.Prestige)
local Rules = require(Shared.Rules)
local Traits = require(Shared.Traits)
local World = require(script.Parent.World)

local K = Config.Claw

export type Round = {
	tier: number,
	phase: string, -- "aim", "drift" (arrows push the claw) or "squeeze"
	start: number,
	deadline: number,
	freeAt: number, -- no drop before this (an empty grab is still coming up)
	fee: number,
	ticket: boolean, -- a claw ticket paid for this go
	lucky: boolean, -- a ticket paid and was not used up
	x: number, -- where the claw was let go
	z: number,
	cards: { Drift.Card },
	hits: { number }, -- when each card reaches the claw
	index: number?, -- the toy that was touched
	aim: string?,
	kind: string?, -- which timing game: "rings", "dots" or "path"
	count: number, -- how many results it gives
	begins: number, -- when it starts, and for dots when the open circle opened
	targets: { number },
	dots: { Grip.Point },
	path: Grip.Path?,
	results: { string? },
}

-- what this module needs from the session code
export type Host = {
	toysByTier: { { any } },
	toys: { [string]: any },
	send: (Player, string, any?) -> (),
	toast: (Player, string, string?, { [string]: any }?) -> (),
	tellOthers: (Player, string, { [string]: any }?) -> (), -- a message to everyone but this player
	near: (Player, Vector3, number) -> boolean,
	alive: (any) -> boolean, -- the session is still the player's
	-- puts the toy on the player's pad, or in the inventory while that is taken; returns what one coin of part value now sells for
	win: (any, any, number, string?, string?) -> number,
	-- puts a toy a worker won at the back of the player's line
	keep: (any, any, number, string?, string?) -> (),
}

local ClawGame = {}

local host: Host
local pools: { { string } } = {}

function ClawGame.init(given: Host)
	host = given
	for tier, list in host.toysByTier do
		pools[tier] = {}
		for _, toy in list do
			table.insert(pools[tier], toy.id)
		end
	end
end

-- "ever" for a player's first toy, "rarity" for their first of its rarity, else nil
local function firstOf(data: any, pool: any, toy: any): string?
	if data.won[toy.id] ~= 1 then
		return nil
	end
	local others = 0
	for id, count in data.won do
		others += if id ~= toy.id and count > 0 then 1 else 0
	end
	if others == 0 then
		return "ever"
	end
	for _, other in pool do
		if other.id ~= toy.id and (data.won[other.id] or 0) > 0 then
			return nil
		end
	end
	return "rarity"
end

local function shapesOf(pit: { Claw.Prize }): { Claw.Shape }
	local out = {}
	for i, prize in pit do
		out[i] = Claw.shape(K, host.toys[prize.id], prize.size)
	end
	return out
end

local function sendPit(session: any)
	host.send(session.player, "pit", {
		tier = session.pitTier,
		toys = session.pit,
		room = session.plot.model.Name, -- not the model: it is nil on a client the room has not reached yet
		origin = session.plot.machine:GetAttribute("Origin"),
	})
end

local function luckOf(session: any): Traits.Luck
	return { trait = 1 + Prestige.perk(session.data, "traits"), size = 1 + Prestige.perk(session.data, "sizes") }
end

-- fills the machine with toys of one rarity and dresses it in that rarity's colors
function ClawGame.stock(session: any, tier: number)
	if #pools[tier] == 0 then
		return
	end
	if session.pitTier ~= tier then
		session.pitTier = tier
		session.pits[tier] = session.pits[tier] or Claw.stock(K, pools[tier], math.random, luckOf(session))
		session.pit = session.pits[tier]
	end
	World.skinClaw(session.plot, Economy.ToyTiers[tier].rarity, Rules.clawStage(session.data, Economy, tier))
	sendPit(session)
end

-- a grander machine pays a little more for its toys
local function stageValue(session: any, tier: number): number
	return Economy.StageValue[Rules.clawStage(session.data, Economy, tier)]
end

-- whether there is a place for one more toy; tells the player when there is not
function ClawGame.room(session: any): boolean
	if session.pad and #session.data.stash >= Rules.StashMax then
		host.toast(session.player, "Smash a toy to make room.", "warn", { kind = "shelfFull" })
		return false
	end
	return true
end

export type Won = { toy: any, trait: string?, size: string?, tier: number, gradeMult: number, gold: number, bonus: number }

-- writes a win down, and tells the server about a rare one
local function record(session: any, prize: Won)
	local toy, trait, size = prize.toy, prize.trait, prize.size
	Rules.recordWin(session.data, toy.id, if trait or size then Traits.key(trait, size) else nil)
	session.dirty = true
	if Traits.oneIn(trait, size) >= Economy.AnnounceOneIn then
		host.tellOthers(session.player, `{session.player.DisplayName} won a {Traits.title(toy.name, trait, size)}!`,
			{ kind = "luckyWin", toy = toy.id, trait = trait, rarity = toy.rarity })
	end
end

-- A toy a worker won (server/Crew), at any of the machines: it goes to the back of the line and nothing
-- opens on the player's screen. Returns its full name and rarity.
function ClawGame.keep(session: any, prize: Won): { name: string, rarity: string, toy: string, trait: string? }
	record(session, prize)
	host.keep(session, prize.toy, prize.gradeMult * prize.gold * prize.bonus, prize.trait, prize.size)
	return { name = Traits.title(prize.toy.name, prize.trait, prize.size), rarity = prize.toy.rarity, toy = prize.toy.id, trait = prize.trait }
end

-- Gives a won toy to the player and sends the "result" their screen reveals. Toy Drop and the Toy Cannon win this way too.
-- `more` adds to the message: the claw's grade, the drop's gold pegs, the cannon's ring.
function ClawGame.award(session: any, prize: Won, more: { [string]: any })
	local data = session.data
	local toy, trait, size = prize.toy, prize.trait, prize.size
	record(session, prize)
	local rolled = prize.gradeMult * prize.gold * prize.bonus
	local mult = rolled * Traits.value(trait, size)
	local before = #data.stash
	local rate = host.win(session, toy, rolled, trait, size)
	local value = Economy.ToyTiers[prize.tier].value * Economy.Worth * mult * rate
	local result: { [string]: any } = {
		id = toy.id,
		stored = #data.stash > before, -- the pad is taken or has a line, so it waits its turn
		trait = trait,
		size = size,
		tier = prize.tier,
		gradeMult = prize.gradeMult,
		gold = prize.gold, -- what the gold arrows or pegs multiplied it by
		mult = mult,
		value = math.floor(value + 1e-6),
		core = math.floor(value * Economy.CoreShare + 1e-6),
		won = data.won[toy.id],
		first = firstOf(data, host.toysByTier[prize.tier], toy),
		bonus = Economy.ToyBonus[toy.rarity],
		stageBonus = prize.bonus - 1,
	}
	for key, value in more do
		result[key] = value
	end
	host.send(session.player, "result", result)
end

function ClawGame.play(session: any, tier: any)
	if type(tier) ~= "number" or tier % 1 ~= 0 or tier < 1 or tier > session.data.tier then
		return
	end
	if session.game or #pools[tier] == 0 or not ClawGame.room(session) then
		return
	end
	local prompt = session.plot.prompts.claw.Parent :: BasePart
	if not host.near(session.player, prompt.Position, K.PlayRange) then
		return
	end
	local fee, ticket = Rules.playFee(session.data, Economy, tier)
	if session.data.coins < fee then
		host.toast(session.player, "To play, you still need", "warn", { kind = "broke", amount = math.ceil(fee - session.data.coins) })
		return
	end
	session.data.coins -= fee
	-- a lucky ticket pays and stays
	local lucky = ticket and math.random() < Prestige.perk(session.data, "ticketKeep")
	if ticket and not lucky then
		session.data.tickets -= 1
	end
	if session.pitTier ~= tier then
		ClawGame.stock(session, tier)
	end
	local now = Workspace:GetServerTimeNow()
	local round: Round = {
		tier = tier,
		phase = "aim",
		start = now,
		deadline = now + Economy.Qte.aimTime,
		freeAt = now,
		fee = fee,
		ticket = ticket and not lucky,
		lucky = lucky,
		x = 0,
		z = 0,
		cards = {},
		hits = {},
		count = 0,
		begins = 0,
		targets = {},
		dots = {},
		results = {},
	}
	session.game = round
	session.dirty = true
	host.send(session.player, "aim", {
		deadline = round.deadline,
		tier = tier,
		fee = fee,
		level = session.data.upgrades.claw,
		bonus = stageValue(session, tier),
		perfect = Rules.stat(session.data, Economy, "claw"),
		good = Rules.goodWindow(session.data, Economy),
	})
	-- the client drops by itself when time is up; this catches one that never does
	task.spawn(function()
		while host.alive(session) and session.game == round and round.phase == "aim" do
			local left = round.deadline + K.Latency - Workspace:GetServerTimeNow()
			if left <= 0 then
				ClawGame.drop(session, { x = 0, z = 0, time = round.deadline })
				return
			end
			task.wait(left)
		end
	end)
end

local function finish(session: any, round: Round)
	if session.game ~= round then
		return
	end
	local index = round.index :: number
	local prize: Claw.Prize = session.pit[index]
	local data = session.data
	local toy, trait, size = host.toys[prize.id], prize.trait, prize.size
	data.wins += 1
	local wish = Prestige.perk(data, "wish")
	if wish > 0 and data.wins % wish == 0 and not trait then
		trait = Traits.sure(math.random)
	end
	local results = { round.aim :: string }
	for i = 1, round.count do
		table.insert(results, round.results[i] or "Miss")
	end
	local missed = table.find(results, "Miss")
	if missed and Prestige.perk(data, "forgive") > 0 then
		results[missed] = "Good"
	end
	local grade, gradeMult = Rules.grade(Economy, results)
	local gold = Drift.value(Economy, round.cards, Prestige.perk(data, "gold"))
	data.grabs += 1
	session.game = nil
	ClawGame.award(session, {
		toy = toy,
		trait = trait,
		size = size,
		tier = round.tier,
		gradeMult = gradeMult,
		gold = gold, -- what the gold arrows multiplied it by
		bonus = stageValue(session, round.tier),
	}, { grade = grade })
	if round.lucky then
		host.toast(session.player, "Lucky Ticket! That one is still yours.", "good")
	end
	if math.random() < Prestige.perk(data, "secondToy") and #data.stash < Rules.StashMax then
		local second = host.toys[pools[round.tier][math.random(#pools[round.tier])]]
		Rules.recordWin(data, second.id, nil)
		host.win(session, second, 1, nil, nil)
		host.toast(session.player, `Double Grab! {second.name} came along too.`, "good")
	end
	Claw.refill(K, session.pit, index, pools[round.tier], math.random, Economy.Qte.freshToys, luckOf(session))
	Claw.shuffle(session.pit, math.random)
	sendPit(session)
end

-- A worker's go with one of the player's claw tickets, on their newest rarity. It plays a "Good" game,
-- without arrows. `luck` over 1 is the chance to look at a second toy and take the better one.
function ClawGame.auto(session: any, luck: number): any
	local data = session.data
	local tier = data.tier
	if data.tickets < 1 or #pools[tier] == 0 then
		return nil
	end
	if math.random() >= Prestige.perk(data, "ticketKeep") then
		data.tickets -= 1
	end
	session.pits[tier] = session.pits[tier] or Claw.stock(K, pools[tier], math.random, luckOf(session))
	local pit = session.pits[tier]
	local index = math.random(#pit)
	if math.random() < luck - 1 then
		local other = math.random(#pit)
		if Traits.value(pit[other].trait, pit[other].size) > Traits.value(pit[index].trait, pit[index].size) then
			index = other
		end
	end
	local prize = pit[index]
	data.wins += 1
	data.grabs += 1
	local trait = prize.trait
	local wish = Prestige.perk(data, "wish")
	if wish > 0 and data.wins % wish == 0 and not trait then
		trait = Traits.sure(math.random)
	end
	local won = ClawGame.keep(session, { toy = host.toys[prize.id], trait = trait, size = prize.size, tier = tier,
		gradeMult = select(2, Rules.grade(Economy, { "Good" })), gold = 1, bonus = stageValue(session, tier) })
	Claw.refill(K, pit, index, pools[tier], math.random, Economy.Qte.freshToys, luckOf(session))
	if session.pitTier == tier then
		sendPit(session)
	end
	return won
end

-- picks and lays out the timing game; returns when its last chance has passed
local function begin(session: any, round: Round, dropped: number): number
	local squeezes, level = Economy.ToyTiers[round.tier].squeezes, session.data.upgrades.claw
	local kind = Grip.pick(session.lastGrip, math.random)
	session.lastGrip = kind
	round.kind = kind
	round.count = Grip.count(Economy, kind, squeezes)
	round.begins = dropped + K.DropTime + K.FirstSqueeze
	if kind == "dots" then
		round.dots = Grip.dots(K, round.count, math.random)
		return round.begins + round.count * Grip.dotLimit(Economy, level)
	elseif kind == "path" then
		local path = Grip.measure(Grip.path(K, Grip.Shapes[math.random(#Grip.Shapes)], math.random(2) == 1))
		round.path = path
		return Grip.pathEnd(Economy, path, round.begins)
	end
	round.targets = Claw.targets(K, dropped, round.count)
	return round.targets[#round.targets] + Rules.goodWindow(session.data, Economy)
end

-- the arrows are done (or skipped): the claw goes down where they left it, onto the nearest toy
local function land(session: any, round: Round, braces: Drift.Results, at: number)
	local level = session.data.upgrades.claw
	local x, z = Drift.land(K, Economy, round.cards, braces, #round.cards, round.tier, level, round.x, round.z)
	local index, distance, slid = Claw.settle(K, session.pit, shapesOf(session.pit), x, z)
	if slid then
		x, z = session.pit[index].x, session.pit[index].z
	end
	round.phase = "squeeze"
	round.index = index
	round.aim = Claw.aim(Economy, distance, level)
	local last = begin(session, round, at)
	host.send(session.player, "grab", {
		index = index, x = x, z = z, aim = round.aim,
		kind = round.kind, count = round.count, begins = round.begins,
		targets = round.targets, dots = round.dots, path = round.path and round.path.points,
	})
	task.delay(last + K.Latency - Workspace:GetServerTimeNow(), function()
		if host.alive(session) then
			finish(session, round)
		end
	end)
end

function ClawGame.drop(session: any, payload: any)
	local round: Round? = session.game
	if not round or round.phase ~= "aim" or type(payload) ~= "table" then
		return
	end
	local x, z, at = payload.x, payload.z, payload.time
	if type(x) ~= "number" or type(z) ~= "number" or x ~= x or z ~= z or at < round.freeAt - 0.05 then
		return
	end
	x, z = Claw.limit(K, x, z)
	local index = Claw.catch(K, session.pit, shapesOf(session.pit), x, z)
	if not index and at >= round.deadline - K.LastCall then
		-- out of time over a gap: the arrows start from the nearest toy
		index = Claw.nearest(session.pit, x, z)
		x, z = session.pit[index :: number].x, session.pit[index :: number].z
	end
	if not index then
		round.freeAt = at + K.DropTime * 2
		round.deadline = math.max(round.deadline, round.freeAt + K.Retry)
		host.send(session.player, "empty", { deadline = round.deadline })
		return
	end
	round.phase = "drift"
	round.x, round.z = x, z
	round.cards = Drift.roll(Economy, math.random)
	round.hits = Drift.hits(K, round.cards, at)
	host.send(session.player, "drift", { x = x, z = z, cards = round.cards, hits = round.hits })
	-- the client says when it is done; this catches one that never does
	task.delay(round.hits[#round.hits] + K.Drift.Settle + K.Latency - Workspace:GetServerTimeNow(), function()
		if host.alive(session) and session.game == round and round.phase == "drift" then
			land(session, round, {}, Workspace:GetServerTimeNow())
		end
	end)
end

-- the arrows have been shown or skipped; `braces` holds when each one was braced, 0 for never
function ClawGame.settle(session: any, payload: any)
	local round: Round? = session.game
	if not round or round.phase ~= "drift" or type(payload) ~= "table" then
		return
	end
	local braces: Drift.Results = {}
	local given = payload.braces
	if type(given) == "table" then
		for i, hit in round.hits do
			local at = given[i]
			if type(at) == "number" and at >= hit - K.Drift.Early and at <= payload.time then
				braces[i] = Drift.judge(Economy, at - hit, session.data.upgrades.claw) :: any
			end
		end
	end
	land(session, round, braces, payload.time)
end

local Press: { [string]: (any, Round, any) -> () } = {}

function Press.rings(session, round, payload)
	local i, at = payload.index, payload.time
	local target = type(i) == "number" and round.targets[i]
	if not target or round.results[i] or at < target - K.EarlyPress then
		return
	end
	round.results[i] = Rules.judge(at - target, Rules.stat(session.data, Economy, "claw"), Rules.goodWindow(session.data, Economy))
	if i == round.count then
		finish(session, round)
	end
end

function Press.dots(session, round, payload)
	local i, at, x, y = payload.index, payload.time, payload.x, payload.y
	if type(i) ~= "number" or type(x) ~= "number" or type(y) ~= "number" then
		return
	end
	local level = session.data.upgrades.claw
	local limit = Grip.dotLimit(Economy, level)
	-- circles that ran out before this click
	while #round.results + 1 < i and #round.results < round.count and at >= round.begins + limit - K.DotLag do
		table.insert(round.results, "Miss")
		round.begins += limit
	end
	local dot = round.dots[i]
	if not dot or i ~= #round.results + 1 or at < round.begins then
		return
	end
	if (dot[1] - x) ^ 2 + (dot[2] - y) ^ 2 > (K.DotSize * K.DotSlack + 0.01) ^ 2 then
		return
	end
	round.results[i] = Grip.judgeDot(Economy, at - round.begins, level, payload.slip == true)
	round.begins = at
	if i == round.count then
		finish(session, round)
	end
end

-- the whole drag arrives at once, as x, y and time for every place it went
function Press.path(session, round, payload)
	local points = payload.points
	if type(points) ~= "table" or #points % 3 ~= 0 or #points > K.MaxSamples * 3 then
		return
	end
	local trace = Grip.trace(round.path :: Grip.Path, round.count, round.begins)
	local last = round.begins
	for i = 1, #points, 3 do
		local x, y, at = points[i], points[i + 1], points[i + 2]
		if type(x) ~= "number" or type(y) ~= "number" or type(at) ~= "number" or not (at >= last and at <= payload.time) then
			break
		end
		last = at
		Grip.follow(K, Economy, trace, session.data.upgrades.claw, x, y, at)
	end
	round.results = trace.results :: { string? }
	finish(session, round)
end

function ClawGame.press(session: any, payload: any)
	local round: Round? = session.game
	if round and round.phase == "squeeze" and type(payload) == "table" then
		Press[round.kind :: string](session, round, payload)
	end
end

-- the player's screen could not open the game, so the round never happened
function ClawGame.refuse(session: any)
	local round: Round? = session.game
	if round and round.phase == "aim" then
		ClawGame.cancel(session)
		host.toast(session.player, "Your claw machine is still loading. Nothing was charged, try again in a moment.", "warn", { kind = "claw" })
	end
end

-- the player died or left mid-game: nothing was won, so the fee goes back
function ClawGame.cancel(session: any)
	local round: Round? = session.game
	if round then
		session.game = nil
		session.data.coins += round.fee
		if round.ticket then
			Rules.refundTicket(session.data, Economy)
		end
		if (round :: any).capsule then -- a round of Toy Drop (DropGame)
			session.data.capsules = math.min(session.data.capsules + 1, Economy.Drop.max)
		end
		if (round :: any).fuse then -- a round of the Toy Cannon (CannonGame)
			session.data.fuses = math.min(session.data.fuses + 1, Economy.Cannon.max)
		end
		session.dirty = true
	end
end

return ClawGame
