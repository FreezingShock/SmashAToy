--!strict
-- Every kind of pop-up: its color, picture, heading, sound and how much of a party it is. Pure data,
-- so a new kind is one line here. Drawn by src/client/Popups.luau; the server names the kind:
--   toast(player, "Bat unlocked!", "good", { kind = "tool", tool = "bat" })
-- What a message may carry besides `kind`:
--   amount        coins, shown big at the end and added up when the same thing happens again
--   toy, trait    draws that toy; `rarity` gives the pop-up its color
--   tool, bag, worker, item, machine, boost    that thing's own icon (a bag by its number in Bags.List)
--   key           messages with the same key share one pop-up; the kind and text when left out
local Notices = {}

export type Kind = {
	face: string, -- a color of Theme.Faces
	icon: string,
	label: string,
	pitch: number?, -- of the sound; none is silent
	effect: string?, -- a flat effect of Effects.Screen as it lands
	win: boolean?, -- rays and confetti, and it stays longer
	sum: boolean?, -- repeats add their amounts together
	no: boolean?, -- shakes its head
}

Notices.Kinds = {
	-- plain ones, from the tone alone
	info = { face = "cyan", icon = "info", label = "HEADS UP", pitch = 1 },
	good = { face = "lime", icon = "check", label = "NICE", pitch = 1.3, effect = "good" },
	warn = { face = "orange", icon = "bell", label = "HOLD ON", pitch = 0.7, no = true },

	-- something is in the way
	broke = { face = "red", icon = "coin", label = "NOT ENOUGH COINS", pitch = 0.6, no = true },
	bagFull = { face = "orange", icon = "bag", label = "BAG FULL", pitch = 0.7, no = true },
	bagEmpty = { face = "orange", icon = "bag", label = "BAG EMPTY", pitch = 0.7, no = true },
	shelfFull = { face = "orange", icon = "toys", label = "SHELF FULL", pitch = 0.7, no = true },
	claw = { face = "orange", icon = "claw", label = "CLAW MACHINE", pitch = 0.7, no = true },
	locked = { face = "grey", icon = "lock", label = "LOCKED", pitch = 0.6, no = true },
	save = { face = "violet", icon = "info", label = "YOUR SAVE", pitch = 0.8 },

	-- something good
	sale = { face = "yellow", icon = "coin_bag", label = "SOLD", pitch = 1.6, effect = "coins", sum = true },
	prize = { face = "violet", icon = "gift", label = "BOOK REWARD", pitch = 1.5, effect = "coins", win = true, sum = true },
	reward = { face = "violet", icon = "book", label = "SET COMPLETE", pitch = 1.4, effect = "good", win = true },
	found = { face = "violet", icon = "book", label = "NEW IN YOUR BOOK", pitch = 1.3, effect = "good" },
	tool = { face = "orange", icon = "hammer", label = "NEW TOOL", pitch = 1.4, effect = "perfect", win = true },
	room = { face = "lime", icon = "expand", label = "BIGGER ROOM", pitch = 1.4, effect = "perfect", win = true },
	hired = { face = "cyan", icon = "friends", label = "NEW WORKER", pitch = 1.4, effect = "perfect", win = true },
	trained = { face = "cyan", icon = "level", label = "LEVEL UP", pitch = 1.4, effect = "good" },
	top = { face = "yellow", icon = "trophy", label = "FULLY UPGRADED", pitch = 1.4, effect = "good" },
	bought = { face = "pink", icon = "gift", label = "THANK YOU", pitch = 1.4, effect = "perfect", win = true },
	party = { face = "pink", icon = "music", label = "PARTY TIME", pitch = 1.4, effect = "perfect", win = true },
	boostOver = { face = "grey", icon = "timer", label = "BOOST OVER", pitch = 0.8 },
	luckyWin = { face = "yellow", icon = "star", label = "LUCKY WIN", pitch = 1.3, effect = "good" },

	-- the big banner's
	sold = { face = "yellow", icon = "coin_bag", label = "SOLD", pitch = 1.6, win = true, sum = true }, -- its coins are the sale animation's
	smashed = { face = "lime", icon = "core", label = "SMASHED!", effect = "perfect", win = true },
	frenzy = { face = "orange", icon = "power", label = "FRENZY!", pitch = 1.4, effect = "perfect", win = true },
	upgraded = { face = "cyan", icon = "claw", label = "UPGRADED!", effect = "perfect", win = true },
} :: { [string]: Kind }

-- the kind of a message; one that names none (or an unknown one) goes by its tone
function Notices.kind(name: string?, tone: string?): (Kind, string)
	local id = if name and Notices.Kinds[name] then name elseif tone and Notices.Kinds[tone] then tone else "info"
	return Notices.Kinds[id], id
end

-- how big a sale is for this player, 1 to 3: `shares` are parts of the coins they already had
function Notices.saleLevel(coins: number, held: number, shares: { number }): number
	local level = 1
	for _, share in shares do
		if coins >= held * share then
			level += 1
		end
	end
	return level
end

-- seconds a message stays up: long ones need longer to read
function Notices.hold(text: string, win: boolean, times: { Hold: number, PerLine: number, Win: number, Max: number }): number
	local extra = math.floor(#text / 40) * times.PerLine + (if win then times.Win else 0)
	return math.min(times.Hold + extra, times.Max)
end

return Notices
