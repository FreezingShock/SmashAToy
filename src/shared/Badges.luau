--!strict
-- Which badge goes behind an icon: the one place that decides it. A badge's shape says what the thing
-- is and its color says how good or urgent it is. Say what the badge is about, and give the answer to
-- Ticket.seal:
--   Ticket.seal(parent, face, size, Badges.of({ rarity = "Epic" }))
--   Ticket.seal(parent, face, size, Badges.of({ character = "pip" }))
-- The shapes are drawn in art/ui/badges.py. Until they are uploaded, Ticket.seal draws the star.
local Workers = require(script.Parent.Workers)

local Badges = {}

-- plain to grand
Badges.Rarity = {
	Common = "tile", Uncommon = "hexagon", Rare = "gem", Epic = "shield", Legendary = "crown", Mythic = "wings", Divine = "halo",
	-- past Divine they all wear the halo; their colors tell them apart
	Astral = "halo", Primal = "halo", Abyssal = "halo", Eternal = "halo", Paradox = "halo", Infinite = "halo", Cosmic = "halo", Singularity = "halo",
} :: { [string]: string }

-- by id in Cast.List, no two alike
Badges.Characters = {
	penny = "coin", rusty = "gear", keeper_tools = "toolbox", keeper_bags = "bag", pip = "bubble", nova = "flask", gus = "trophy",
} :: { [string]: string }

-- by id in Notices.Kinds
Badges.Kinds = {
	info = "screen", good = "rosette", warn = "warning", owner = "screen",
	broke = "coin", bagFull = "bag", bagEmpty = "bag", shelfFull = "crate", claw = "cabinet", capsule = "cabinet", fuse = "cabinet", locked = "warning", save = "disk",
	sale = "coin", prize = "gift", timed = "gift", friendGift = "gift", reward = "book", found = "book", charm = "book", tool = "toolbox", room = "house", hired = "rosette", coop = "impact", coopShut = "warning",
	trained = "rosette", top = "trophy", bought = "gift", party = "impact", boostOver = "screen", trial = "gift", luckyWin = "rosette",
	keeper = "gift", workerTicket = "gift", ticketFound = "gift", stay = "gift", crewWin = "gift", away = "coin", crewFull = "warning", letGo = "coin",
	arcade = "house", sold = "coin", smashed = "impact", smashIt = "impact", frenzy = "impact", upgraded = "cabinet",
} :: { [string]: string }

-- by id in Goals.Steps
Badges.Steps = { win = "cabinet", smash = "impact", grab = "bag", sell = "coin" } :: { [string]: string }

export type About = { rarity: string?, character: string?, worker: string?, step: string?, kind: string?, [string]: any }

-- the most particular thing wins: a rarity, then who it is, then what kind of news
function Badges.of(about: About): string?
	local worker = if about.worker then Workers.kind(about.worker) else nil
	return (about.rarity and Badges.Rarity[about.rarity])
		or (about.character and Badges.Characters[about.character])
		or (worker and Badges.Rarity[Workers.rarityName(worker)])
		or (about.step and Badges.Steps[about.step])
		or (about.kind and Badges.Kinds[about.kind])
		or nil
end

return Badges
