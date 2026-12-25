--!strict
-- The math of the coins on screen after a sale: how big a show it is, how many coins there are,
-- what each one is worth and where it is at any moment. Pure numbers, so the tests can check them;
-- client/CoinFly draws them.
--
-- Two kinds of coin. Burst coins fly out of the middle, hang, then curve into the counter. Rain
-- coins fall all over the screen, bounce once, then follow. Every coin is worth something and
-- every one ends in the counter, so what the player sees falling is what they earned.

local CoinFlight = {}

export type Limits = { total: number, live: number }
-- total: coins in the biggest sale; live: the most on screen at once
CoinFlight.Desktop = { total = 320, live = 170 } :: Limits
CoinFlight.Phone = { total = 150, live = 80 } :: Limits

CoinFlight.BURST = 0.32 -- seconds flying outwards
local SMALLEST = 10 -- coins thrown by the smallest sale
local BURST_MOST = 0.36 -- of the live limit, for the burst
local FIRST_LEAVES, LAST_LEAVES = 0.42, 0.92 -- seconds after the burst started
local RAIN_FROM = 0.12
local RAIN_SHORT, RAIN_LONG = 0.35, 2.5 -- seconds the rain keeps starting coins
local BOUNCE, FLY = 0.34, 0.46 -- seconds of a rain coin's bounce, and of its way to the counter

export type Coin = {
	rain: boolean,
	share: number, -- coins it adds to the counter when it lands
	born: number, -- seconds after the sale that it appears; the times below count from here
	depth: number, -- how close it looks: 1 is in front, smaller is further back
	angle: number,
	x0: number, y0: number, -- where it starts
	x1: number, y1: number, -- where the burst throws it, or where it hits the floor
	x2: number, y2: number, -- the counter
	leaves: number, -- seconds when it turns for the counter
	arrives: number,
	bend: number, -- how far it swings out before turning back
	spin: number, -- turns a second
	phase: number,
}

-- How big a show a sale gets, 0 to 1. `full` is how full the bag was (0 to 1): emptying a full bag is
-- the event, at any stage of the game, and a bigger payout adds to it.
function CoinFlight.size(amount: number, full: number?): number
	if amount < 1 then
		return 0
	end
	local worth = math.clamp((math.log10(amount) - 2) / 4, 0, 1) -- 100 coins to 1,000,000
	return if full then math.clamp(full, 0, 1) * (0.6 + 0.4 * worth) else worth
end

function CoinFlight.count(amount: number, size: number, total: number): number
	if amount < 1 then
		return 0
	end
	local n = math.floor(SMALLEST + (total - SMALLEST) * size ^ 1.2 + 0.5)
	return math.max(1, math.min(n, math.floor(amount), total))
end

-- seconds that new rain coins keep coming
function CoinFlight.rainTime(size: number): number
	return RAIN_SHORT + (RAIN_LONG - RAIN_SHORT) * size
end

-- `amount` in `n` whole parts that add up to it
function CoinFlight.shares(amount: number, n: number): { number }
	local total = math.floor(amount)
	local out = {}
	for i = 1, n do
		out[i] = math.floor(total * i / n) - math.floor(total * (i - 1) / n)
	end
	return out
end

-- The coins of a sale in the order they appear. The screen is `width` by `height`, the counter is at
-- `toX`, `toY`; `count` coins; `random` returns 0 to 1.
function CoinFlight.plan(amount: number, size: number, count: number, live: number, width: number, height: number,
	toX: number, toY: number, random: () -> number): { Coin }
	local burst = math.min(count, math.floor(SMALLEST + (live * BURST_MOST - SMALLEST) * size + 0.5))
	local reach = height * (0.3 + 0.16 * size)
	local fromX, fromY = width / 2, height / 2
	local coins: { Coin } = {}
	for i = 1, burst do
		-- spread all the way round, with a little jitter so it is not a perfect ring
		local angle = (i + random() * 0.8) / burst * math.pi * 2
		local far = reach * (0.45 + random() * 0.55)
		coins[i] = {
			rain = false,
			share = 0,
			born = 0,
			depth = 0.8 + random() * 0.3,
			angle = angle,
			x0 = fromX, y0 = fromY,
			-- wider than tall, like the screen
			x1 = fromX + math.cos(angle) * far * 1.35,
			y1 = fromY + math.sin(angle) * far * 0.85,
			x2 = toX, y2 = toY,
			leaves = 0,
			arrives = 0,
			bend = reach * (0.2 + random() * 0.35),
			spin = 1.2 + random() * 1.6,
			phase = random() * math.pi,
		}
	end
	-- the nearest ones leave first, so the counter ticks up in a stream
	table.sort(coins, function(a: Coin, b: Coin)
		return (a.x2 - a.x1) ^ 2 + (a.y2 - a.y1) ^ 2 < (b.x2 - b.x1) ^ 2 + (b.y2 - b.y1) ^ 2
	end)
	for i, coin in coins do
		coin.leaves = FIRST_LEAVES + (LAST_LEAVES - FIRST_LEAVES) * (if burst > 1 then (i - 1) / (burst - 1) else 0)
		coin.arrives = coin.leaves + 0.42 + random() * 0.1
	end

	local rain = count - burst
	local lasts = CoinFlight.rainTime(size)
	for i = 1, rain do
		local depth = 0.5 + 0.7 * random()
		-- the golden ratio spreads neighbours in time across the whole width, with no clumps
		local across = (i * 0.618034 + random() * 0.12) % 1
		local x = width * (0.02 + 0.96 * across)
		local fall = 0.95 - 0.35 * depth + random() * 0.08 -- closer coins fall faster
		coins[burst + i] = {
			rain = true,
			share = 0,
			born = RAIN_FROM + lasts * (i - random()) / rain,
			depth = depth,
			angle = 0,
			x0 = x, y0 = -40 * depth,
			-- the floor: closer coins land lower on the screen
			x1 = x + (random() - 0.5) * width * 0.05,
			y1 = height * (0.58 + 0.3 * depth),
			x2 = toX, y2 = toY,
			leaves = fall + BOUNCE,
			arrives = fall + BOUNCE + FLY + random() * 0.12,
			bend = height * (0.05 + 0.12 * random()),
			spin = 1.4 + random() * 2,
			phase = random() * math.pi,
		}
	end
	local shares = CoinFlight.shares(amount, count)
	for i, coin in coins do
		coin.share = shares[i]
	end
	return coins
end

-- from where it turns to the counter, swinging out to `bx`, `by` on the way; starts slow, then rushes in
local function home(coin: Coin, t: number, x: number, y: number, bx: number, by: number): (number, number, number)
	local p = math.clamp((t - coin.leaves) / (coin.arrives - coin.leaves), 0, 1)
	local s = p * (0.3 + 0.7 * p)
	local q = 1 - s
	return q * q * x + 2 * q * s * bx + s * s * coin.x2, q * q * y + 2 * q * s * by + s * s * coin.y2, s
end

-- where a coin is `t` seconds after it appeared: x, y, size (1 is full) and how wide it is while
-- it spins (1 is face on)
function CoinFlight.at(coin: Coin, t: number): (number, number, number, number)
	local turn = math.abs(math.cos(coin.phase + t * coin.spin * math.pi))
	local wide = 0.3 + 0.7 * turn
	if coin.rain then
		local fall = coin.leaves - BOUNCE
		local x, y
		if t < fall then
			local p = t / fall
			x = coin.x0 + (coin.x1 - coin.x0) * p
			y = coin.y0 + (coin.y1 - coin.y0) * p * (0.35 + 0.65 * p)
		else
			-- one hop, and it leaves for the counter from the top of the hop
			local p = math.min(1, (t - fall) / BOUNCE)
			x = coin.x1
			y = coin.y1 - coin.bend * (1 - (1 - p) ^ 2)
		end
		if t <= coin.leaves then
			return x, y, coin.depth, wide
		end
		local hx, hy, s = home(coin, t, x, y, x + (coin.x2 - x) * 0.15, y - coin.bend * 1.5)
		return hx, hy, coin.depth + (0.65 - coin.depth) * s, wide + (1 - wide) * s
	end
	local out = math.min(1, t / CoinFlight.BURST)
	local eased = 1 - (1 - out) ^ 3
	local x = coin.x0 + (coin.x1 - coin.x0) * eased
	local y = coin.y0 + (coin.y1 - coin.y0) * eased
	-- hanging: it keeps drifting outwards and sags a little
	local hang = math.clamp(t - CoinFlight.BURST, 0, coin.leaves - CoinFlight.BURST)
	local dx, dy = math.cos(coin.angle), math.sin(coin.angle)
	x += dx * hang * 40
	y += dy * hang * 25 + hang * hang * 90
	-- pops out bigger than it lands
	local size = (0.35 + 0.95 * eased - 0.3 * math.clamp((t - CoinFlight.BURST) / 0.2, 0, 1)) * coin.depth
	if t <= coin.leaves then
		return x, y, size, wide
	end
	local hx, hy, s = home(coin, t, x, y, x + dx * coin.bend, y + dy * coin.bend)
	return hx, hy, size + (0.65 - size) * s, wide + (1 - wide) * s
end

return CoinFlight
