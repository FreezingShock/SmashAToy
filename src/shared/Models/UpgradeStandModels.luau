-- The small stand beside each toy machine that upgrades it, as one stage of one rarity's:
-- `parts("drop", "Epic", 2)`. It wears its machine's colors and wall and grows with it: lit rails and gold
-- corners at stage 2, gold wings at stage 3. Top to bottom it says UPGRADE, the rarity, the
-- stage with a block for each, what is next and its price; the last two are written by server/UpgradeStand.
-- The arrow over it is the group "Arrow", which client/UpgradeStand lights up when the coins reach.
local Config = require(script.Parent.Parent.Config)
local Kit = require(script.Parent.Claws.Kit)
local Cannons = require(script.Parent.Cannons.Looks)
local Drops = require(script.Parent.Drops.Looks)

local Models = {}

Models.Wide, Models.Deep = 4.2, 2.6
Models.High = 9.6 -- clear of the arrow, its hop included
Models.Prompt = 3 -- how high its prompt sits
Models.Green, Models.Quiet = { 92, 255, 104 }, { 112, 120, 150 } -- the arrow: the next step can be paid, or not yet
Models.Button = { 24, 122, 62 }

local WIDE, DEEP = Models.Wide, Models.Deep
local NEON, METAL = { material = "Neon" }, { material = "Metal" }
local INK = { 14, 10, 34 }
local FACE = 0.5 -- the front of the board
local ARROW = {
	"...##...",
	"..####..",
	".######.",
	"########",
	"..####..",
	"..####..",
	"..####..",
}
local STAR = {
	"...#...",
	"..###..",
	"#######",
	".#####.",
	"..###..",
	".##.##.",
}

local function colorOf(rarity: string): { number }
	local c = Config.Rarity[rarity].color
	return { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) }
end

local built: { [string]: { any } } = {}

function Models.parts(id: string, rarity: string, stage: number): { any }
	local key = `{id}_{rarity}_{stage}`
	if built[key] then
		return built[key]
	end
	local look = if id == "cannon" then Cannons[rarity] else Drops[rarity]
	local k = Kit.new(rarity, stage, true)
	local t, box, neon = k.theme, k.box, k.neon
	local color = colorOf(rarity)
	local bright = Kit.mix(color, Kit.White, 0.25)
	local deep = Kit.mix(t.body, INK, 0.45)
	local function words(name: string, y: number, w: number, h: number, said: string, ink: { number }, back: { number }, font: string)
		box(name, 0, y, FACE + 0.16, w, h, 0.12, back, { text = said, textColor = ink, font = font })
	end

	-- a stepped foot on a strip of light
	box("Foot", 0, 0.18, 0, WIDE, 0.36, DEEP, Kit.Dark)
	neon("FootGlow", 0, 0.2, DEEP / 2 + 0.03, WIDE - 0.4, 0.12, 0.08, t.glow)
	box("Foot", 0, 0.5, -0.05, WIDE - 0.3, 0.28, DEEP - 0.7, t.trim)

	-- the board, its dark screen and a rail down each side
	box("Body", 0, 3.5, 0, 3.5, 5.74, 0.9, t.body, { material = look.wall })
	box("Screen", 0, 3.3, FACE + 0.02, 3.4, 5.2, 0.12, INK)
	k.sides(function(side)
		box("Rail", side * 1.88, 3.5, 0, 0.36, 5.74, 1.2, if stage >= 2 then t.trim else deep)
		if stage >= 2 then
			neon("RailGlow", side * 1.88, 3.5, 0.64, 0.12, 5.3, 0.08, t.glow, { anim = Kit.blink(if side < 0 then 0 else 0.5, 0.6) })
			box("Corner", side * 1.86, 0.92, 0.06, 0.48, 0.5, 1.4, Kit.Gold, METAL)
		end
		if stage >= 3 then
			box("Wing", side * 1.96, 6.85, 0, 0.28, 1.5, 1.5, Kit.Gold, METAL)
			box("Wing", side * 1.96, 7.75, 0, 0.28, 0.32, 0.9, Kit.Gold, METAL)
		end
	end)

	-- UPGRADE, on the one color that means it everywhere in the game
	box("HeaderBox", 0, 6.45, 0.05, 3.6, 1.16, 1.3, Kit.mix(Models.Button, INK, 0.2))
	neon("HeaderGlow", 0, 6.45, 0.74, 3.5, 1.06, 0.08, Models.Green)
	box("Header", 0, 6.45, 0.84, 3.3, 0.86, 0.12, Models.Button, { text = "UPGRADE", textColor = Kit.White, font = "name" })
	box("HeaderTop", 0, 7.12, 0.05, 3.7, 0.18, 1.4, if stage >= 2 then Kit.Gold else t.trim, if stage >= 2 then METAL else nil)

	-- what the machine is now: its rarity on its own color, the stage, and a block for each
	neon("RarityGlow", 0, 5.3, FACE + 0.1, 3.24, 0.86, 0.08, color)
	words("Rarity", 5.3, 3.04, 0.68, string.upper(rarity), bright, INK, "name")
	words("Stage", 4.42, 3.04, 0.78, `STAGE {stage}`, Kit.White, INK, "name")
	for i = 1, Kit.MaxStage do
		local x = (i - 2) * 1.04
		if i <= stage then
			neon("StageLit", x, 3.58, FACE + 0.2, 0.9, 0.62, 0.24, color)
			box("StageShine", x - 0.24, 3.74, FACE + 0.35, 0.26, 0.16, 0.06, Kit.mix(color, Kit.White, 0.75))
		elseif i == stage + 1 then -- the one an upgrade fills
			neon("StageNext", x, 3.58, FACE + 0.14, 0.9, 0.62, 0.12, Models.Green, { anim = Kit.blink(0, 1.6) })
			box("StageHole", x, 3.58, FACE + 0.2, 0.7, 0.42, 0.12, INK)
			neon("StagePlus", x, 3.58, FACE + 0.29, 0.34, 0.1, 0.08, Models.Green)
			neon("StagePlus", x, 3.58, FACE + 0.3, 0.1, 0.34, 0.08, Models.Green)
		else
			box("StageOff", x, 3.58, FACE + 0.14, 0.9, 0.62, 0.12, Kit.mix(color, INK, 0.6))
			box("StageHole", x, 3.58, FACE + 0.2, 0.7, 0.42, 0.12, INK)
		end
	end

	-- what is next and what it costs
	neon("Line", 0, 3.06, FACE + 0.1, 3, 0.06, 0.08, t.glow)
	words("Next", 2.56, 3.2, 0.62, "NEXT", Kit.White, INK, "name")
	box("PriceFrame", 0, 1.54, FACE + 0.14, 3.24, 1.14, 0.16, Kit.Gold, METAL)
	box("Price", 0, 1.54, FACE + 0.26, 3, 0.9, 0.12, Models.Button, { text = " ", textColor = Kit.White, font = "value" })

	-- the arrow, grey until its owner can pay (client/UpgradeStand)
	k.pixels("Arrow", 0, 7.56, 0.05, 0.22, 0.5, ARROW, { ["#"] = Models.Quiet }, { group = "Arrow", collide = false })
	-- the back, against the wall
	box("BackPanel", 0, 3.5, -0.52, 3.2, 5.2, 0.12, INK)
	k.pixels("BackStar", 0, 3.4, -0.6, 0.3, 0.1, STAR, { ["#"] = { t.glow, NEON } })

	built[key] = k.parts
	return k.parts
end

return Models
