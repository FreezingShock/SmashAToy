--!strict
-- The kinds of dice, worst first, and every way a die can come up. Pure data: chances and prices are in
-- Economy.Drift, looks in Models/DiceModels, the big scenes in RollScenes.
local DiceKinds = {}

export type Kind = {
	id: string,
	name: string,
	about: string,
	trait: string, -- the one its enchantments favor, and its icon
	color: { number },
	glow: { number },
}

DiceKinds.List = {
	{ id = "oak", name = "Lucky Oak", about = "Carved from the first claw machine's floor", trait = "wooden", color = { 176, 112, 62 }, glow = { 255, 196, 120 } },
	{ id = "frost", name = "Frostbite", about = "Never melts, always chills", trait = "frozen", color = { 120, 196, 240 }, glow = { 200, 244, 255 } },
	{ id = "inferno", name = "Inferno", about = "Rolls hot. Too hot to hold", trait = "fiery", color = { 210, 58, 16 }, glow = { 255, 168, 46 } },
	{ id = "thunder", name = "Thunderhead", about = "A storm with six sides", trait = "electric", color = { 34, 62, 156 }, glow = { 255, 240, 90 } },
	{ id = "midas", name = "Midas", about = "Solid gold, down to the pips", trait = "golden", color = { 236, 168, 32 }, glow = { 255, 236, 140 } },
	{ id = "brilliant", name = "Brilliant", about = "Cut from one enormous diamond", trait = "diamond", color = { 126, 218, 244 }, glow = { 226, 255, 255 } },
	{ id = "prism", name = "Prism", about = "Every color, all at once", trait = "rainbow", color = { 240, 84, 160 }, glow = { 255, 255, 255 } },
	{ id = "galaxy", name = "Galaxy", about = "There are stars in there, and they move", trait = "galaxy", color = { 66, 30, 140 }, glow = { 220, 130, 255 } },
	{ id = "celestial", name = "Celestial", about = "The dice that luck itself rolls", trait = "celestial", color = { 246, 238, 216 }, glow = { 255, 218, 104 } },
} :: { Kind }

export type Roll = {
	id: string, -- the face
	name: string,
	line: string, -- what it does
	short: string, -- the word under the die
	icon: string,
	color: { number },
	ink: { number },
	group: string, -- "bad", "plain", "good" or "rare"
	rank: number?, -- of the rare ones, 1 the least rare
	title: string?, -- shouted by its scene
	big: boolean?, -- cannot be skipped
	lit: boolean?, -- its whole plate glows on the die, not only the picture
}

local BAD, BAD_INK = { 214, 44, 82 }, { 255, 240, 243 }
DiceKinds.Rolls = {
	{ id = "up", name = "Slip up", line = "Knocks the claw one toy back", short = "SLIP BACK", icon = "drift_up", color = BAD, ink = BAD_INK, group = "bad" },
	{ id = "left", name = "Slip left", line = "Knocks the claw one toy left", short = "SLIP LEFT", icon = "drift_left", color = BAD, ink = BAD_INK, group = "bad" },
	{ id = "right", name = "Slip right", line = "Knocks the claw one toy right", short = "SLIP RIGHT", icon = "drift_right", color = BAD, ink = BAD_INK, group = "bad" },
	{ id = "chip", name = "Chipped", line = "The toy is worth 10% less", short = "CHIPPED", icon = "scrap", color = { 92, 70, 84 }, ink = { 255, 150, 130 }, group = "bad" },
	{ id = "hold", name = "Steady", line = "Nothing moves", short = "STEADY", icon = "drift_none", color = { 176, 188, 230 }, ink = { 43, 42, 85 }, group = "plain" },
	{ id = "gold", name = "Pocket Gold", line = "The toy is worth 15% more", short = "+15%", icon = "gold_up", color = { 178, 118, 0 }, ink = { 255, 226, 110 }, group = "good" },
	{ id = "pull", name = "Magnet", line = "Pulls the claw one toy back to your pick", short = "MAGNET", icon = "magnet", color = { 11, 110, 142 }, ink = { 127, 240, 255 }, group = "good" },
	{ id = "star", name = "Star", line = "Three put a trait on every toy or grab a second one", short = "STAR", icon = "star", color = { 106, 47, 196 }, ink = { 241, 220, 255 }, group = "good" },
	-- Toy Drop's own
	{ id = "gust_left", name = "Gust left", line = "Every bounce leans left", short = "GUST LEFT", icon = "drop_wind_left", color = BAD, ink = BAD_INK, group = "bad" },
	{ id = "gust_right", name = "Gust right", line = "Every bounce leans right", short = "GUST RIGHT", icon = "drop_wind_right", color = BAD, ink = BAD_INK, group = "bad" },
	{ id = "shift", name = "Shuffle", line = "All toys move one cup over", short = "TOYS MOVE", icon = "drop_cups_right", color = BAD, ink = BAD_INK, group = "bad" },
	{ id = "pegs", name = "Gold Pegs", line = "Two more gold pegs", short = "GOLD PEGS", icon = "drop_gold", color = { 178, 118, 0 }, ink = { 255, 226, 110 }, group = "good" },
	{ id = "nudge", name = "Extra Push", line = "One more push in the fall", short = "+1 PUSH", icon = "expand", color = { 11, 110, 142 }, ink = { 127, 240, 255 }, group = "good" },
	-- the Toy Cannon's own; it shares the gusts
	{ id = "fuse", name = "Short Fuse", line = "The power swings faster", short = "FAST FUSE", icon = "fuse", color = BAD, ink = BAD_INK, group = "bad" },
	{ id = "bigball", name = "Big Ball", line = "The balls are bigger", short = "BIG BALL", icon = "cannon", color = { 178, 118, 0 }, ink = { 255, 226, 110 }, group = "good" },
	{ id = "slow", name = "Slow Shelves", line = "The toys slide slower", short = "SLOW TOYS", icon = "timer", color = { 11, 110, 142 }, ink = { 127, 240, 255 }, group = "good" },
	{ id = "extra", name = "Extra Ball", line = "One more ball", short = "+1 BALL", icon = "plus", color = { 20, 128, 66 }, ink = { 150, 255, 170 }, group = "good" },
	-- the rare ones, the same at every machine
	{ id = "sweet", name = "Sweet Deal", line = "The toy is worth 50% more", short = "+50%", icon = "deal", color = { 20, 128, 66 }, ink = { 150, 255, 170 }, group = "rare", rank = 1, title = "SWEET DEAL" },
	{ id = "grow", name = "Growth Spurt", line = "The toy grows a size", short = "GROW", icon = "expand", color = { 190, 84, 10 }, ink = { 255, 214, 140 }, group = "rare", rank = 2, title = "GROWTH SPURT" },
	{ id = "enchant", name = "Enchantment", line = "The toy gets a trait, most likely your dice's own", short = "ENCHANT", icon = "shiny", color = { 176, 32, 150 }, ink = { 255, 196, 246 }, group = "rare", rank = 3, title = "ENCHANTED" },
	{ id = "rankup", name = "Rank Up", line = "The toy becomes one of the next rarity. A Divine is worth 3 times as much instead", short = "RANK UP", icon = "level", color = { 28, 76, 214 }, ink = { 180, 214, 255 }, group = "rare", rank = 4, title = "RANK UP" },
	{ id = "jackpot", name = "Jackpot", line = "The toy is worth 10 times as much", short = "x10", icon = "coin_bag", color = { 214, 132, 0 }, ink = { 255, 246, 170 }, group = "rare", rank = 5, title = "JACKPOT x10", big = true },
	{ id = "mythic", name = "Mythic Roll", line = "The toy becomes a Mythic. One that is already as rare is worth 3 times as much", short = "MYTHIC", icon = "egg_mythic", color = { 176, 10, 60 }, ink = { 255, 170, 196 }, group = "rare", rank = 6, title = "MYTHIC ROLL", big = true },
	{ id = "bigbang", name = "Big Bang", line = "The toy turns Colossal, with one of the five rarest traits", short = "BIG BANG", icon = "blackhole", color = { 48, 18, 120 }, ink = { 214, 150, 255 }, group = "rare", rank = 7, title = "BIG BANG", big = true },
	{ id = "vault", name = "Vault Buster", line = "The toy is worth 100 times as much", short = "x100", icon = "coins", color = { 6, 96, 52 }, ink = { 255, 232, 120 }, group = "rare", rank = 8, title = "VAULT BUSTER x100", big = true },
	{ id = "divine", name = "Divine Roll", line = "The toy becomes a Divine, grows, gets a rare trait and is worth 3 times as much", short = "DIVINE", icon = "egg_divine", color = { 85, 255, 255 }, ink = { 0, 62, 104 }, group = "rare", rank = 9, title = "DIVINE ROLL", big = true, lit = true },
} :: { Roll }

local byId: { [string]: Roll } = {}
for _, roll in DiceKinds.Rolls do
	byId[roll.id] = roll
end

-- the lighter of a roll's two colors, for words on something dark
function DiceKinds.bright(roll: Roll): { number }
	local color, ink = roll.color, roll.ink
	return if color[1] + color[2] + color[3] > ink[1] + ink[2] + ink[3] then color else ink
end

function DiceKinds.roll(id: string): Roll?
	return byId[id]
end

-- a kind by its place, kept inside the list
function DiceKinds.get(index: number): Kind
	return DiceKinds.List[math.clamp(index, 1, #DiceKinds.List)]
end

return DiceKinds
