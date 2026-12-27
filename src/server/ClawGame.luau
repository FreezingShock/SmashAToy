-- The claw machine's server side: what is in the pit, the fee, which toy the claw touched, the
-- grade and the win. The claw's flight and the reveal are played by the client (client/ClawGame).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Breaking = require(Shared.Breaking)
local Claw = require(Shared.Claw)
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)
local DiceKinds = require(Shared.DiceKinds)
local Drift = require(Shared.Drift)
local Landing = require(Shared.Landing)
local Drop = require(Shared.Drop)
local Pool = require(Shared.Pool)
local Prestige = require(Shared.Prestige)
local Rules = require(Shared.Rules)
local Rarity = require(Shared.Rarity)
local Traits = require(Shared.Traits)
local WinFacts = require(Shared.WinFacts)
local Checkout = require(script.Parent.Checkout)
local Spectate = require(script.Parent.Spectate)
local World = require(script.Parent.World)

local K = Config.Claw

export type Round = {
	tier: number,
	free: boolean?, -- a free Common I play
	golden: boolean?,
	phase: string, -- "aim" or "drift" (the cards hit)
	start: number,
	deadline: number,
	fee: number,
	ticket: boolean, -- a claw ticket paid for this go
	lucky: boolean?, -- a ticket paid and was not used up
	paid: boolean?, -- false while the player is still picking
	x: number, -- the picked toy, where the cards start
	z: number,
	cards: { Drift.Card },
	pick: number?, -- the toy the light stopped on
	called: number?, -- the one the player called
	dice: Drift.Set?, -- when they were rolled
	into: any, -- what the rare rolls make of the won toy (Drift.become), nil without any
	hits: { number }, -- when each card reaches the claw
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
	-- puts a toy a worker won at the back of the player's line; returns the same
	keep: (any, any, number, string?, string?) -> number,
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
		tier = math.ceil(session.pitTier / #Economy.StageValue),
		toys = session.pit,
		room = session.plot.model.Name, -- not the model: it is nil on a client the room has not reached yet
		origin = session.plot.machine:GetAttribute("Origin"),
	})
	Spectate.stock(session, "claw", session.pit, math.ceil(session.pitTier / #Economy.StageValue))
end

-- the tree's luck, and a Lucky Potion doubles whatever that makes
function ClawGame.luck(session: any): Traits.Luck
	return {
		trait = (1 + Prestige.perk(session.data, "traits")) * Checkout.perk(session, "luck"),
		size = 1 + Prestige.perk(session.data, "sizes"),
	}
end

-- the ids of every toy, by rarity
function ClawGame.pools(): { { string } }
	return pools
end

-- a pit's level: the player's machine, or Common I for a free play of someone who cannot pay theirs
local function levelOf(session: any, free: boolean?): (number, number)
	if free then
		return 1, 1
	end
	return session.data.tier, session.data.clawStage
end

-- what every toy from a machine of this level pays on top
local function machinePay(session: any, free: boolean?): number
	return Pool.pay(Economy, levelOf(session, free))
end

-- the rarity odds of this player's play at a machine of this level (Toy Drop and the Cannon use it too)
function ClawGame.odds(session: any, tier: number, stage: number, golden: boolean?): Pool.Odds
	return Pool.odds(
		Economy,
		tier,
		stage,
		{ golden = golden, luck = Checkout.perk(session, "luck") > 1, rebirths = session.data.rebirths }
	)
end

local function draws(session: any, tier: number, stage: number, golden: boolean): (Claw.Draw, Traits.Luck)
	local luck = ClawGame.luck(session)
	local odds = ClawGame.odds(session, tier, stage, golden)
	return Pool.draw(Economy, K, pools, odds, tier, math.random, luck), luck
end

-- puts the one not won yet in, and the rare ones on the hard spots
local function dress(session: any, pit: { Claw.Prize }, tier: number, luck: Traits.Luck)
	Pool.offer(K, pit, pools, session.data.won, tier, math.random, luck)
	Claw.arrange(K, pit, tier, math.random)
end

local function newPit(session: any, tier: number, stage: number, golden: boolean): { Claw.Prize }
	local draw, luck = draws(session, tier, stage, golden)
	local pit = Claw.stock(K, draw)
	dress(session, pit, tier, luck)
	return pit
end

-- Fills the machine for the player's level (or Common I for a free play) and dresses it in that rarity's
-- colors. A level keeps its toys, so nothing is rerolled by leaving and coming back.
function ClawGame.stock(session: any, free: boolean?)
	local tier, stage = levelOf(session, free)
	local key = Rules.clawIndex(Economy, tier, stage)
	if session.pitTier ~= key then
		session.pitTier = key
		session.pits[key] = session.pits[key] or newPit(session, tier, stage, false)
		session.pit = session.pits[key]
	end
	World.skinClaw(session.plot, Economy.ToyTiers[tier].rarity, stage)
	sendPit(session)
end

-- wins towards a golden play at the claw, after winning a toy of `rarity` there
local function countDry(session: any, rarity: number, golden: boolean?)
	local dry = session.data.dry
	dry.claw = if golden then 0 else Pool.dry(Economy, dry.claw or 0, rarity, session.data.tier)
end

-- whether there is a place for one more toy; tells the player when there is not
function ClawGame.room(session: any): boolean
	if session.pad and #session.data.stash >= Rules.StashMax then
		host.toast(session.player, "Smash a toy first", "warn", { kind = "shelfFull" })
		return false
	end
	return true
end

export type Won = {
	toy: any,
	trait: string?,
	size: string?,
	tier: number, -- the toy's own rarity
	gradeMult: number,
	gold: number,
	bonus: number,
	chance: number?, -- 0 to 1: how likely this toy was (shared/Pool)
}

-- writes a win down, and tells the server about a rare one
local function record(session: any, prize: Won)
	local toy, trait, size = prize.toy, prize.trait, prize.size
	Rules.recordWin(session.data, toy.id, if trait or size then Traits.key(trait, size) else nil)
	session.dirty = true
	-- a very rare trait or size, or a toy three rarities past the player's machine
	if Traits.oneIn(trait, size) >= Economy.AnnounceOneIn or prize.tier >= session.data.tier + 3 then
		host.tellOthers(
			session.player,
			`{session.player.DisplayName} won a {Traits.title(toy.name, trait, size)}{if prize.chance
				then ", " .. Pool.oneIn(prize.chance)
				else ""}!`,
			{
				kind = "luckyWin",
				toy = toy.id,
				trait = trait,
				rarity = toy.rarity,
				name = session.player.DisplayName,
				won = Traits.title(toy.name, trait, size),
				odds = if prize.chance then Pool.oneIn(prize.chance) else nil,
			}
		)
	end
end

-- the coins a won toy brings when every part of it is sold; `mult` is what the game made of it
local function worth(prize: Won, mult: number, rate: number): number
	return Economy.toy(prize.tier).value * Economy.Worth * mult * Traits.value(prize.trait, prize.size) * rate
end

-- writes the win into the player's records; returns the ones it beat
local function bests(session: any, prize: Won, value: number, rate: number): WinFacts.Bests
	local data = session.data
	local pastOdds, pastValue = 0, 0
	if data.bestOdds == 0 then
		pastOdds, pastValue =
			WinFacts.past(data, Economy, pools, ClawGame.odds(session, data.tier, data.clawStage), rate, prize.toy.id)
	end
	return WinFacts.record(data, if prize.chance then Pool.rounded(prize.chance) else 0, value, pastOdds, pastValue)
end

-- A toy a worker won (server/Crew), at any of the machines: it goes to the back of the line and nothing
-- opens on the player's screen. Returns its full name and rarity.
function ClawGame.keep(session: any, prize: Won): { name: string, rarity: string, toy: string, trait: string? }
	record(session, prize)
	local mult = prize.gradeMult * prize.gold * prize.bonus
	local rate = host.keep(session, prize.toy, mult, prize.trait, prize.size)
	-- a record too, or a lesser win of the player's own would be called their best
	bests(session, prize, worth(prize, mult, rate), rate)
	return {
		name = Traits.title(prize.toy.name, prize.trait, prize.size),
		rarity = prize.toy.rarity,
		toy = prize.toy.id,
		trait = prize.trait,
	}
end

-- the same with what the player's dice did: `second` came along. Adds the rarest roll of the go, for all to see.
function ClawGame.crewWin(session: any, prize: Won, set: Drift.Set, cards: { Drift.Card }, second: any): any
	local won = ClawGame.keep(session, prize) :: any
	if second and #session.data.stash < Rules.StashMax then
		ClawGame.keep(
			session,
			{
				toy = host.toys[second.id],
				trait = second.trait,
				size = second.size,
				tier = second.rarity or 1,
				gradeMult = 1,
				gold = 1,
				bonus = prize.bonus,
				chance = second.chance or 1,
			}
		)
	end
	ClawGame.shout(session, set, cards, prize.toy, prize.trait)
	local best = cards[#cards]
	won.roll = if best and Drift.rank(best) > 0 then best.id else nil
	return won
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
	-- which machine's chute the toy comes up (shared/Chute)
	session.from = more.machine or "claw" -- the round is already gone by now, so `more` says it
	local rate = host.win(session, toy, rolled, trait, size)
	local value = worth(prize, rolled, rate)
	local toughness = Breaking.power(toy, prize.tier, trait, size) * Pool.ease(Economy, prize.tier, data.tier)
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
		chance = prize.chance,
		-- what the side cards say (shared/WinFacts)
		bests = bests(session, prize, value, rate),
		set = WinFacts.set(data, pools[prize.tier]),
		goal = WinFacts.goal(data, Economy, value),
		hits = WinFacts.hits(data, Economy, toughness),
	}
	for key, value in more do
		result[key] = value
	end
	host.send(session.player, "result", result)
	Spectate.win(session, { id = toy.id, trait = trait, size = size, rarity = toy.rarity, chance = prize.chance })
end

local FIRST_AIM = 120 -- seconds to press GRAB! the first time ever

function ClawGame.play(session: any, tier: any)
	if type(tier) ~= "number" or (tier ~= 1 and tier ~= session.data.tier) then
		return
	end
	if session.game or not ClawGame.room(session) then
		return
	end
	local prompt = session.plot.prompts.claw.Parent :: BasePart
	if not host.near(session.player, prompt.Position, K.PlayRange) then
		return
	end
	local fee, ticket = Rules.playFee(session.data, Economy, tier)
	if not fee then
		return
	end
	if session.data.coins < fee then
		host.toast(session.player, "You need", "warn", { kind = "broke", amount = math.ceil(fee - session.data.coins) })
		return
	end
	local free = tier == 1 and fee == 0 and not ticket
	ClawGame.stock(session, free)
	-- a golden play: a pit of its own, kept until it has been played
	local golden = not free and Pool.golden(Economy, session.data.dry.claw or 0)
	if golden then
		local key = session.pitTier
		if not session.golden or session.golden.key ~= key then
			session.golden = { key = key, pit = newPit(session, session.data.tier, session.data.clawStage, true) }
		end
		session.pit = session.golden.pit
		sendPit(session)
	end
	local now = Workspace:GetServerTimeNow()
	-- a new player's first play shows no clock, so it waits for them
	local first = session.data.grabs == 0
	local round: Round = {
		tier = tier,
		free = free,
		golden = golden,
		phase = "aim",
		start = now,
		deadline = now + Config.Insert.Time + (if first then FIRST_AIM else Economy.Qte.aimTime),
		fee = fee,
		ticket = ticket,
		paid = false, -- nothing is taken until a toy is grabbed, with its odds on screen
		x = 0,
		z = 0,
		cards = {},
		hits = {},
	}
	session.game = round
	session.dirty = true
	host.send(session.player, "aim", {
		deadline = round.deadline,
		tier = if free then 1 else session.data.tier,
		golden = golden,
		first = first, -- the cards are explained and not skipped, and picking shows only GRAB!
		fee = fee,
		ticket = ticket,
		item = if ticket then "ticket" else "coin", -- what the screen puts into the machine
		dice = Rules.diceSet(session.data),
		bonus = machinePay(session, free),
	})
	Spectate.begin(
		session,
		"claw",
		{
			tier = if free then 1 else session.data.tier,
			toys = Spectate.plains(session.pit),
			item = if ticket then "ticket" else "coin",
		}
	)
	-- the client drops by itself when time is up; this catches one that never does
	task.spawn(function()
		while host.alive(session) and session.game == round and round.phase == "aim" do
			local left = round.deadline + K.Latency - Workspace:GetServerTimeNow()
			if left <= 0 then
				-- time running out buys nothing: only a play that costs nothing goes on by itself
				if round.fee > 0 or round.ticket then
					ClawGame.back(session)
				else
					ClawGame.drop(session, { toy = Claw.favorite(session.pit), time = round.deadline })
				end
				return
			end
			task.wait(left)
		end
	end)
end

-- a second toy that came up with the first, if there is a place for it
function ClawGame.alongside(
	session: any,
	prize: { id: string, trait: string?, size: string? },
	mult: number,
	why: string
)
	local data, toy = session.data, host.toys[prize.id]
	if #data.stash >= Rules.StashMax then
		host.toast(session.player, "No room for a second toy", "warn", { kind = "shelfFull" })
		return
	end
	Rules.recordWin(data, toy.id, if prize.trait or prize.size then Traits.key(prize.trait, prize.size) else nil)
	host.win(session, toy, mult, prize.trait, prize.size)
	host.toast(session.player, `{why} {Traits.title(toy.name, prize.trait, prize.size)} came along too.`, "good")
end

-- the chance of a prize whose trait a card or a perk put on it: its spot's, with that trait `often` as likely
local function withTrait(prize: Claw.Prize, trait: string, often: number): number
	local own = (prize.chance or 1) / math.max(Pool.chance(100, 1, prize.trait, prize.size), 1e-12)
	return own * Pool.chance(100, 1, nil, prize.size) * Drop.starChance(Traits.get(trait) :: Traits.Trait) * often
end

-- the chance of a toy the rare rolls changed: what it was before, and each roll that shaped it
local function reshaped(set: Drift.Set, cards: { Drift.Card }, into: any, chance: number): number
	local seen: { [string]: boolean } = {}
	for _, card in cards do
		local id = card.id
		if Drift.rank(card) == 0 or seen[id] or id == "sweet" or id == "jackpot" or id == "vault" then
			continue -- those change the worth, not the toy
		end
		seen[id] = true
		if (id == "mythic" or id == "divine") and into.lifted > 0 then
			-- whatever it was, it becomes one of these
			chance = 1 / #pools[into.tier]
		end
		chance *= Drift.often(Economy, set, id)
		if card.trait == into.trait then
			for _, one in Drift.traits(Economy, set, id) do
				chance *= if one.trait.id == card.trait then one.share else 1
			end
		end
	end
	return chance
end

-- the whole server hears of the rarest rolls
function ClawGame.shout(session: any, set: Drift.Set, cards: { Drift.Card }, toy: any, trait: string?)
	local best = cards[#cards]
	local roll = best and DiceKinds.roll(best.id)
	if roll and (roll.rank or 0) >= 6 then
		host.tellOthers(
			session.player,
			`{session.player.DisplayName} rolled a {string.upper(roll.name)}! {Pool.oneIn(
				Drift.often(Economy, set, roll.id)
			)} plays.`,
			{
				kind = "luckyWin",
				toy = toy.id,
				trait = trait,
				rarity = toy.rarity,
				name = session.player.DisplayName,
				won = roll.name,
				rolled = true,
				odds = `{Pool.oneIn(Drift.often(Economy, set, roll.id))} plays`,
			}
		)
	end
end

local function anyOf(rarity: number): string
	local pool = pools[rarity]
	return pool[math.random(#pool)]
end

-- the player's dice, thrown at "drop" or "cannon" with so many toys on show
function ClawGame.throw(session: any, machine: string, toys: number): (Drift.Set, { Drift.Card })
	local set: Drift.Set = Rules.diceSet(session.data)
	return set, Drift.roll(K, Economy, toys, math.random, set, nil, machine)
end

-- What rare rolls make of the toys of such a machine, and the true chance of each once the dice have changed
-- it. `share` is how likely the place of a toy has that trait, or none.
function ClawGame.turn(
	set: Drift.Set,
	cards: { Drift.Card },
	toys: { any },
	share: (toy: any, trait: string?) -> number
): { any }
	local often = Landing.specials(Economy, set).trait
	local turned = if Drift.turnsAt(cards) then Drift.turn(cards, toys, anyOf) else toys
	for i, toy in turned do
		local was = toys[i]
		if was.gift then
			toy.chance = (was.chance or 1)
				/ math.max(share(was, was.had), 1e-12)
				* Drop.starChance(Traits.get(was.trait) :: Traits.Trait)
				* often
		end
		if toy.was then
			toy.chance =
				reshaped(set, cards, { tier = toy.rarity, lifted = toy.lifted, trait = toy.trait }, toy.chance or 1)
		end
	end
	return turned
end

-- what the toy turns into when a rare roll says so
local function intoOf(cards: { Drift.Card }, prize: Claw.Prize): any
	return if Drift.top(cards) > 0 then Drift.become(cards, prize, prize.rarity or 1, anyOf) else nil
end

-- The toy that is won, and how likely it was, once `data.wins` counts it. `spot` is the one in the pit, `prize`
-- the same as the cards left it: a trait for all is on it. The grade and the machine's pay are still to come.
local function settled(session: any, round: Round, spot: Claw.Prize, prize: Claw.Prize): Won
	local data, into = session.data, round.into
	local id, trait, size, chance, rarity = prize.id, prize.trait, prize.size, spot.chance, spot.rarity or 1
	if into then
		id, trait, size, rarity = into.id, into.trait, into.size, into.tier
		chance = reshaped(round.dice :: Drift.Set, round.cards, into, chance or 1)
	elseif trait and trait ~= spot.trait then
		-- the stars' "trait for all": as likely as that special, then its trait
		chance = withTrait(spot, trait, Landing.specials(Economy, round.dice :: Drift.Set).trait)
	end
	local wish = Prestige.perk(data, "wish")
	if wish > 0 and data.wins % wish == 0 and not trait then
		trait = Traits.sure(math.random)
		chance = withTrait(spot, trait :: string, 1)
	end
	return {
		toy = host.toys[id],
		trait = trait,
		size = size,
		tier = rarity,
		chance = chance,
		gradeMult = 1,
		bonus = 1,
		gold = Drift.value(Economy, round.cards, Prestige.perk(data, "gold"), spot.rarity),
	} :: any
end

local function finish(
	session: any,
	round: Round,
	index: number,
	prize: Claw.Prize,
	aim: string,
	second: number?,
	toys: { Claw.Prize }
)
	local data = session.data
	local spot = session.pit[index]
	data.wins += 1
	local won = settled(session, round, spot, prize)
	local grade, gradeMult = Rules.grade(Economy, { aim })
	won.gradeMult, won.bonus = gradeMult, machinePay(session, round.free)
	data.grabs += 1
	session.game = nil
	countDry(session, spot.rarity or 1, round.golden)
	ClawGame.award(session, won, { grade = grade, golden = round.golden })
	ClawGame.shout(session, round.dice :: Drift.Set, round.cards, won.toy, won.trait)
	if round.lucky then
		host.toast(session.player, "Lucky Ticket! Still yours", "good")
	end
	local tier, stage = levelOf(session, round.free)
	local draw, luck = draws(session, tier, stage, false)
	if math.random() < Prestige.perk(data, "secondToy") and #data.stash < Rules.StashMax then
		ClawGame.alongside(session, draw(1), machinePay(session, round.free), "Double Grab!")
	end
	if second then
		ClawGame.alongside(session, toys[second], machinePay(session, round.free), "Twin Grab!")
	end
	if round.golden then
		-- the golden pit is played once; the machine's own comes back
		session.golden = nil
		session.pit = session.pits[session.pitTier]
	else
		if second then
			Claw.refill(K, session.pit, second, draw, math.random, 0, tier)
		end
		Claw.refill(K, session.pit, index, draw, math.random, Economy.Qte.freshToys, tier)
		Claw.shuffle(session.pit, math.random)
		dress(session, session.pit, tier, luck)
	end
	sendPit(session)
end

-- A worker's go with one of the player's claw tickets, on their newest rarity. It counts as a "Good" grab and
-- rolls the player's dice. `luck` over 1 is the chance to look at a second toy and take the better one.
function ClawGame.auto(session: any, luck: number): any
	local data = session.data
	local tier, stage = data.tier, data.clawStage
	if data.tickets < 1 then
		return nil
	end
	if math.random() >= Prestige.perk(data, "ticketKeep") then
		data.tickets -= 1
	end
	local key = Rules.clawIndex(Economy, tier, stage)
	session.pits[key] = session.pits[key] or newPit(session, tier, stage, false)
	local pit = session.pits[key]
	local index = math.random(#pit)
	if math.random() < luck - 1 then
		local other = math.random(#pit)
		if Traits.value(pit[other].trait, pit[other].size) > Traits.value(pit[index].trait, pit[index].size) then
			index = other
		end
	end
	local set: Drift.Set = Rules.diceSet(data)
	local cards = Drift.roll(K, Economy, #pit, math.random, set, pit[index])
	local state = Drift.play(K, Economy, cards, #cards, pit[index].x, pit[index].z, pit)
	index = Claw.settle(K, state.toys, shapesOf(state.toys), state.x, state.z)
	data.wins += 1
	data.grabs += 1
	local won = settled(
		session,
		{ cards = cards, dice = set, into = intoOf(cards, state.toys[index]) } :: any,
		pit[index],
		state.toys[index]
	)
	won.gradeMult = select(2, Rules.grade(Economy, { "Good" }))
	won.bonus = machinePay(session)
	won = ClawGame.crewWin(
		session,
		won,
		set,
		cards,
		if state.twin then state.toys[Drift.beside(state.toys, index)] else nil
	)
	local draw, traitLuck = draws(session, tier, stage, false)
	Claw.refill(K, pit, index, draw, math.random, Economy.Qte.freshToys, tier)
	dress(session, pit, tier, traitLuck)
	if session.pitTier == key then
		sendPit(session)
	end
	return won
end

-- A free toy from the player's claw machine, rolled like any other (server/Features/Stay).
-- It joins the back of the line. Returns what came, or nil when there is no place for one.
function ClawGame.free(session: any): any
	local data = session.data
	if #data.stash >= Rules.StashMax then
		return nil
	end
	local draw = draws(session, data.tier, data.clawStage, false)
	local prize = draw(1)
	local won = ClawGame.keep(
		session,
		{
			toy = host.toys[prize.id],
			trait = prize.trait,
			size = prize.size,
			tier = prize.rarity or 1,
			gradeMult = 1,
			gold = 1,
			bonus = machinePay(session),
			chance = prize.chance,
		}
	) :: any
	won.size = prize.size
	return won
end

-- A certain toy as a gift (the daily chests, server/Features/Rewards), the same way.
function ClawGame.gift(session: any, id: string, trait: string?): any
	local toy = host.toys[id]
	if not toy or #session.data.stash >= Rules.StashMax then
		return nil
	end
	return ClawGame.keep(
		session,
		{
			toy = toy,
			trait = if Traits.get(trait) then trait else nil,
			tier = table.find(Rarity.Order, toy.rarity) or 1,
			gradeMult = 1,
			gold = 1,
			bonus = machinePay(session),
		}
	)
end

-- where the claw ends once the cards are through, and on which toy
local function ending(session: any, round: Round): (Drift.State, number, number, boolean)
	local state = Drift.play(K, Economy, round.cards, #round.cards, round.x, round.z, session.pit)
	if round.pick then
		return state, round.pick, 0, false -- not a taller neighbor under the same spot
	end
	local index, distance, slid = Claw.settle(K, state.toys, shapesOf(state.toys), state.x, state.z)
	return state, index, distance, slid
end

-- The cards are done (or skipped): the claw goes down where they left it, onto the nearest toy. The toy is
-- won right here; the client plays the grab, the lift and the reveal.
local function land(session: any, round: Round)
	local state, index, distance, slid = ending(session, round)
	local x, z, toys = state.x, state.z, state.toys
	if slid then
		x, z = toys[index].x, toys[index].z
	end
	-- the called toy pays the top grade, any other the plain one
	local aim = if index == round.called then "Perfect" else "Miss"
	if aim == "Miss" and Prestige.perk(session.data, "forgive") > 0 then
		aim = "Good"
	end
	local second = if state.twin then Drift.beside(toys, index) else nil
	host.send(session.player, "grab", { index = index, x = x, z = z, aim = aim, second = second, into = round.into })
	Spectate.add(
		session,
		{
			grab = {
				index = index,
				x = x,
				z = z,
				aim = aim,
				second = second,
				into = round.into,
				at = Workspace:GetServerTimeNow(),
			},
		}
	)
	finish(session, round, index, toys[index], aim, second, toys)
end

-- takes the play's price, now that its odds have been on screen. False if it can no longer be paid.
local function pay(session: any, round: Round): boolean
	local data = session.data
	if data.coins < round.fee or (round.ticket and data.tickets < 1) then
		return false
	end
	data.coins -= round.fee
	-- a lucky ticket pays and stays
	round.lucky = round.ticket and math.random() < Prestige.perk(data, "ticketKeep")
	if round.ticket and not round.lucky then
		data.tickets -= 1
	end
	round.ticket = round.ticket and not round.lucky
	round.paid = true
	session.dirty = true
	return true
end

-- the player left the pick without grabbing: nothing was taken
function ClawGame.back(session: any)
	local round: Round? = session.game
	if round and round.phase == "aim" then
		ClawGame.cancel(session)
		host.send(session.player, "cancel", {})
	end
end

-- the player picked a toy: the claw goes to it, then the cards are dealt
function ClawGame.drop(session: any, payload: any)
	local round: Round? = session.game
	if not round or round.phase ~= "aim" or type(payload) ~= "table" then
		return
	end
	local toy, at = payload.toy, payload.time
	local prize = type(toy) == "number" and session.pit[toy]
	if not prize then
		return
	end
	if not pay(session, round) then
		ClawGame.back(session)
		return
	end
	local x, z = prize.x, prize.z
	round.phase = "drift"
	round.x, round.z = x, z
	local set: Drift.Set = Rules.diceSet(session.data)
	round.dice = set
	round.cards = Drift.roll(K, Economy, #session.pit, math.random, set, prize)
	round.called = toy
	round.pick = if session.data.grabs == 0
		then toy
		else Claw.lit(
			Claw.call(Economy, session.pit, if round.free then 1 else session.data.tier, toy, Drift.luck(Economy, set)),
			math.random()
		)
	if session.data.grabs == 0 then
		round.cards = Drift.steady(round.cards) -- the first time ever, the lit toy is the one won (Nate)
	end
	for i, card in round.cards do
		if card.id == "scramble" then
			round.cards[i] = { id = "gold", star = true } -- the toy is in the claw by now
		end
	end
	if Drift.top(round.cards) > 0 then
		-- settled now, so that the show can say what the toy turns into
		local state, index = ending(session, round)
		round.into = intoOf(round.cards, state.toys[index])
	end
	round.hits = Drift.hits(K, round.cards, at + Claw.before(K))
	host.send(
		session.player,
		"drift",
		{ toy = toy, x = x, z = z, cards = round.cards, hits = round.hits, lit = round.pick, into = round.into }
	)
	Spectate.add(session, { drift = { toy = toy, x = x, z = z, cards = round.cards, hits = round.hits } })
	-- the client says when it is done; this catches one that never does
	task.delay(
		round.hits[#round.hits]
			+ Drift.show(K, round.cards[#round.cards])
			+ K.Drift.Settle
			+ K.Latency
			- Workspace:GetServerTimeNow(),
		function()
			if host.alive(session) and session.game == round and round.phase == "drift" then
				land(session, round)
			end
		end
	)
end

-- the cards have been shown or skipped
function ClawGame.settle(session: any)
	local round: Round? = session.game
	if round and round.phase == "drift" then
		land(session, round)
	end
end

-- the player's screen could not open the game, so the round never happened
function ClawGame.refuse(session: any)
	local round: Round? = session.game
	if round and round.phase == "aim" then
		ClawGame.cancel(session)
		host.toast(session.player, "Still loading. Nothing charged", "warn", { kind = "claw" })
	end
end

-- the player died or left mid-game: nothing was won, so the fee goes back
function ClawGame.cancel(session: any)
	local round: Round? = session.game
	if round then
		session.game = nil
		local paid = (round :: any).paid ~= false -- a claw play is not paid for until the grab
		session.data.coins += if paid then round.fee else 0
		if paid and round.ticket then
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
