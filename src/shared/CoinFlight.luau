--!strict
-- The math of the coins that fly to the counter after a sale: how many there are, what each one
-- is worth and where it is at any moment. Pure numbers, so the tests can check them; client/CoinFly
-- draws them.
--
-- Each coin bursts out of one point, hangs for a moment, then curves into the counter, the
-- nearest ones first, so the counter ticks up in a stream.

local CoinFlight = {}

-- the most coins on screen at once
CoinFlight.MAX = 40
CoinFlight.MAX_PHONE = 22

CoinFlight.BURST = 0.32 -- seconds flying outwards
local FIRST_LEAVES, LAST_LEAVES = 0.42, 0.92 -- seconds after the burst started

export type Coin = {
	share: number, -- coins it adds to the counter when it lands
	angle: number,
	x0: number, y0: number, -- where the burst starts
	x1: number, y1: number, -- where it throws the coin
	x2: number, y2: number, -- the counter
	leaves: number, -- seconds when it turns for the counter
	arrives: number,
	bend: number, -- how far it swings out before turning back
	spin: number, -- turns a second
	phase: number,
}

-- a bigger sale throws more coins, up to `cap`
function CoinFlight.count(amount: number, cap: number): number
	if amount < 1 then
		return 0
	end
	local n = math.floor(5 + 7 * math.log10(amount) + 0.5)
	return math.max(1, math.min(n, math.floor(amount), cap))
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

-- `reach` is how far the burst goes; `random` returns 0 to 1
function CoinFlight.plan(amount: number, cap: number, fromX: number, fromY: number, toX: number, toY: number,
	reach: number, random: () -> number): { Coin }
	local n = CoinFlight.count(amount, cap)
	local coins: { Coin } = {}
	for i = 1, n do
		-- spread all the way round, with a little jitter so it is not a perfect ring
		local angle = (i + random() * 0.8) / n * math.pi * 2
		local far = reach * (0.45 + random() * 0.55)
		coins[i] = {
			share = 0,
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
	local function distance(c: Coin): number
		return (c.x2 - c.x1) ^ 2 + (c.y2 - c.y1) ^ 2
	end
	table.sort(coins, function(a: Coin, b: Coin)
		return distance(a) < distance(b)
	end)
	local shares = CoinFlight.shares(amount, n)
	for i, coin in coins do
		local at = if n > 1 then (i - 1) / (n - 1) else 0
		coin.share = shares[i]
		coin.leaves = FIRST_LEAVES + (LAST_LEAVES - FIRST_LEAVES) * at
		coin.arrives = coin.leaves + 0.42 + random() * 0.1
	end
	return coins
end

-- where a coin is `t` seconds after the burst: x, y, size (1 is full) and how wide it is while
-- it spins (1 is face on)
function CoinFlight.at(coin: Coin, t: number): (number, number, number, number)
	local turn = math.abs(math.cos(coin.phase + t * coin.spin * math.pi))
	local wide = 0.3 + 0.7 * turn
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
	local size = 0.35 + 0.95 * eased - 0.3 * math.clamp((t - CoinFlight.BURST) / 0.2, 0, 1)
	if t <= coin.leaves then
		return x, y, size, wide
	end
	local p = math.clamp((t - coin.leaves) / (coin.arrives - coin.leaves), 0, 1)
	local s = p * (0.3 + 0.7 * p) -- starts slow, then rushes in
	local bx, by = x + dx * coin.bend, y + dy * coin.bend
	local q = 1 - s
	return q * q * x + 2 * q * s * bx + s * s * coin.x2,
		q * q * y + 2 * q * s * by + s * s * coin.y2,
		size - 0.35 * s,
		wide + (1 - wide) * s
end

return CoinFlight
