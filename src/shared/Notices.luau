--!strict
-- Every kind of pop-up: its color, picture, heading, sound and how much of a party it is. Pure data,
-- so a new kind is one line here. Drawn by src/client/Popups.luau; the server names the kind:
--   toast(player, "Bat unlocked!", "good", { kind = "tool", tool = "bat" })
-- What a message may carry besides `kind`:
--   amount        coins, shown big at the end and added up when the same thing happens again
--   toy, trait    draws that toy; `rarity` gives the pop-up its color
--   tool, bag, worker, item, machine, boost    that thing's own icon (a bag by its number in Bags.List)
--   charm         draws that charm (Charms.luau)
-- Until a new player's first sale, the kinds marked `sold` wait, so nothing lies over their first smash.
--   key           messages with the same key share one pop-up; the kind and text when left out
local Notices = {}

export type Kind = {
	face: string, -- a color of Theme.Faces
	icon: string,
	label: string,
	sound: string?, -- from Sounds.luau; none is silent
	effect: string?, -- a flat effect of Effects.Screen as it lands
	win: boolean?, -- rays and confetti, and it stays longer
	low: boolean?, -- its banner sits above the guide card, clear of the middle of the screen
	sum: boolean?, -- repeats add their amounts together
	later: boolean?, -- can wait: while a window is open it holds back, clear of the window
	sold: boolean?, -- waits for a new player's first sale
	no: boolean?, -- shakes its head
}

Notices.Kinds = {
	-- plain ones, from the tone alone
	info = { face = "cyan", icon = "info", label = "HEADS UP", sound = "news_info" },
	good = { face = "lime", icon = "check", label = "NICE", sound = "news_good", effect = "good" },
	warn = { face = "orange", icon = "bell", label = "HOLD ON", sound = "news_no", no = true },

	owner = { face = "red", icon = "bell", label = "NEWS FROM THE OWNER", sound = "news_win", effect = "good", win = true }, -- /say and /sayall

	-- something is in the way
	broke = { face = "red", icon = "coin", label = "NOT ENOUGH COINS", sound = "news_no", no = true },
	bagFull = { face = "orange", icon = "bag", label = "BAG FULL", sound = "news_no", no = true },
	bagEmpty = { face = "orange", icon = "bag", label = "BAG EMPTY", sound = "news_no", no = true },
	shelfFull = { face = "orange", icon = "toys", label = "SHELF FULL", sound = "news_no", no = true },
	claw = { face = "orange", icon = "claw", label = "CLAW MACHINE", sound = "news_no", no = true },
	capsule = { face = "pink", icon = "capsule", label = "TOY DROP", sound = "news_no", no = true },
	fuse = { face = "orange", icon = "fuse", label = "TOY CANNON", sound = "news_no", no = true },
	locked = { face = "grey", icon = "lock", label = "LOCKED", sound = "news_no", no = true },
	save = { face = "violet", icon = "info", label = "YOUR SAVE", sound = "news_info" },

	-- something good
	sale = { face = "yellow", icon = "coin_bag", label = "SOLD", sound = "news_coins", effect = "coins", sum = true },
	prize = { face = "violet", icon = "gift", label = "BOOK REWARD", sound = "news_coins", effect = "coins", win = true, sum = true },
	stay = { face = "pink", icon = "gift", label = "FREE GIFT", sound = "news_win", effect = "good", win = true },
	timed = { face = "mint", icon = "gift", label = "REWARD READY", sound = "news_win", effect = "good", win = true, later = true },
	friendGift = { face = "mint", icon = "friends", label = "FRIEND REWARD", sound = "news_win", effect = "coins", win = true },
	reward = { face = "violet", icon = "book", label = "SET COMPLETE", sound = "news_win", effect = "good", win = true, sold = true },
	found = { face = "violet", icon = "book", label = "NEW IN YOUR BOOK", sound = "news_good", effect = "good", later = true, sold = true },
	charm = { face = "yellow", icon = "star", label = "NEW CHARM", sound = "news_win", effect = "perfect", win = true, low = true, later = true, sold = true },
	tool = { face = "orange", icon = "hammer", label = "NEW TOOL", sound = "news_win", effect = "perfect", win = true },
	arcade = { face = "cyan", icon = "blueprint", label = "NEW LOOK", win = true, low = true }, -- a part of the Arcade reached a stage
	room = { face = "lime", icon = "expand", label = "BIGGER ARCADE", sound = "news_win", effect = "perfect", win = true },
	hired = { face = "cyan", icon = "friends", label = "NEW WORKER", sound = "news_win", effect = "perfect", win = true },
	keeper = { face = "yellow", icon = "toys", label = "NEW KEEPER", sound = "news_good", effect = "good", win = true },
	workerTicket = { face = "cyan", icon = "worker_ticket", label = "WORKER TICKET", sound = "news_good", effect = "good" },
	ticketFound = { face = "cyan", icon = "worker_ticket", label = "WORKER TICKET", sound = "news_good", effect = "good", later = true, sold = true }, -- the kind above also answers a press
	crewFull = { face = "orange", icon = "friends", label = "CREW FULL", sound = "news_no", no = true },
	letGo = { face = "yellow", icon = "coins", label = "GOODBYE", sound = "news_coins", effect = "coins", sum = true },
	trained = { face = "cyan", icon = "level", label = "LEVEL UP", sound = "news_good", effect = "good" },
	top = { face = "yellow", icon = "trophy", label = "FULLY UPGRADED", sound = "news_good", effect = "good" },
	party = { face = "pink", icon = "music", label = "PARTY TIME", sound = "news_win", effect = "perfect", win = true },
	trial = { face = "lime", icon = "timer", label = "FREE TRIAL", sound = "news_info" },
	boostOver = { face = "grey", icon = "timer", label = "BOOST OVER", sound = "news_info" },
	away = { face = "yellow", icon = "coins", label = "WELCOME BACK", sound = "news_coins", effect = "coins" },
	crewWin = { face = "cyan", icon = "claw", label = "YOUR WORKER WON", sound = "news_good", effect = "good", later = true },
	luckyWin = { face = "yellow", icon = "star", label = "LUCKY WIN", sound = "news_good", effect = "good" },

	coop = { face = "cyan", icon = "friends", label = "SMASH TOGETHER", sound = "news_good", effect = "good" },
	coopShut = { face = "grey", icon = "lock", label = "LOOK AROUND", sound = "news_info" },

	-- the big banner's
	sold = { face = "yellow", icon = "coin_bag", label = "SOLD", sound = "news_coins", win = true, sum = true }, -- its coins are the sale animation's
	smashIt = { face = "orange", icon = "hammer", label = "SMASH IT!", sound = "news_good", effect = "good", win = true, low = true },
	smashed = { face = "lime", icon = "core", label = "SMASHED!", effect = "perfect", win = true },
	frenzy = { face = "orange", icon = "power", label = "FRENZY!", sound = "news_frenzy", effect = "perfect", win = true },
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
