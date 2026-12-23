-- The upgrade board beside Toy Drop, a peg board of its own: seven columns of three round lamps, one
-- column per rarity standing in its own cup, a capsule sitting on the stage the machine has now, and the
-- next stage on a ticket at the bottom. Columns past the claw machine's rarity are behind a padlock.
local Rarity = require(script.Parent.Parent.Parent.Rarity)
local BuyWords = require(script.Parent.Parent.Parent.BuyWords)
local Kit = require(script.Parent.Parent.Claws.Kit)
local ClawSign = require(script.Parent.Parent.Claws.Sign)

local DARK, GOLD, WHITE = Kit.Dark, Kit.Gold, Kit.White
local INK = { 12, 16, 40 }
local GREEN, BUTTON = { 120, 255, 110 }, { 24, 122, 62 }
local ROMAN = { "I", "II", "III" }
local LOCK = { ".###.", "#...#", "#...#", "#####", "##.##", "#####" }
local DROP = { -- a capsule falling through pegs, on the back
	"p..p..p",
	"..www..",
	".wwwww.",
	".ggggg.",
	"..ggg..",
	"p..p..p",
	"b.b.b.b",
	"bbbbbbb",
}

-- tier and stage: how far this machine is. claw: the claw machine's tier, which this one cannot pass.
-- cost: price of the next step, or nil when there is none yet. bonus: what it brings.
export type Progress = { tier: number, stage: number, claw: number, cost: number?, bonus: string?, afford: boolean? }

local Sign = {}

-- where the machine is, what comes next, and the price
function Sign.words(p: Progress): (string, string, string)
	local here = `{string.upper(Rarity.Order[p.tier])} {ROMAN[p.stage]}`
	if p.cost then
		local tier, stage = p.tier, p.stage + 1
		if stage > Kit.MaxStage then
			tier, stage = tier + 1, 1
		end
		return here, `NEXT: {string.upper(Rarity.Order[tier])} {ROMAN[stage]}`, (string.gsub(string.reverse((string.gsub(string.reverse(tostring(p.cost)), "(%d%d%d)", "%1,"))), "^,", ""))
	elseif p.tier < #Rarity.Order then
		return here, `NEEDS {string.upper(Rarity.Order[p.tier + 1])} CLAW`, "LOCKED"
	end
	return here, "EVERY DROP IS OPEN", "MAX!"
end

-- what one press of its button buys
function Sign.buys(p: Progress): string
	local at = Kit.MaxStage * (p.tier - 1) + p.stage
	return BuyWords.stages(at, at + 1, Kit.MaxStage)
end

function Sign.parts(p: Progress): { any }
	local rarity = Rarity.Order[p.tier]
	local k = Kit.new(rarity, p.stage, true)
	local t = k.theme
	local box, neon, cyl = k.box, k.neon, k.cyl
	local here, following, price = Sign.words(p)
	local color = ClawSign.colorOf(rarity)
	local deep = Kit.mix(t.body, INK, 0.45)
	local function words(name: string, x: number, y: number, z: number, w: number, h: number, text: string, ink: { number }, back: { number }, font: string, extra: any?)
		box(name, x, y, z, w, h, 0.12, back, Kit.with({ text = text, textColor = ink, font = font }, extra))
	end

	-- a round foot, like a pinball table's leg, and the cabinet leaning on two posts
	box("Foot", 0, 0.2, 0.2, 7.2, 0.4, 3, DARK)
	neon("FootGlow", 0, 0.22, 1.75, 6.8, 0.14, 0.1, t.glow)
	k.sides(function(side)
		cyl("Leg", "y", side * 2.7, 1.1, 0, 1.4, 0.7, Kit.Steel, { material = "Metal" })
		cyl("LegCap", "y", side * 2.7, 0.55, 0, 0.3, 1.1, t.trim)
	end)
	box("Frame", 0, 6.7, 0, 7.3, 9.8, 1, t.trim)
	box("Screen", 0, 6.7, 0.54, 6.7, 9.2, 0.14, INK)
	neon("Edge", 0, 11.5, 0.56, 6.86, 0.14, 0.12, t.glow)
	neon("Edge", 0, 1.9, 0.56, 6.86, 0.14, 0.12, t.glow)
	k.sides(function(side)
		neon("Edge", side * 3.5, 6.7, 0.56, 0.14, 9.74, 0.12, t.glow)
	end)

	-- the crest: a capsule splitting open over the name
	box("Crest", 0, 12.3, 0, 7.7, 1.4, 1.2, deep)
	words("Title", 0, 12.3, 0.64, 6.9, 1.0, "DROP UPGRADES", WHITE, deep, "heading")
	k.ball("CrestTop", 0, 14.0, 0, 1.7, t.trim)
	k.ball("CrestBottom", 0, 13.72, 0, 1.78, WHITE)
	cyl("CrestBand", "y", 0, 13.86, 0, 0.16, 1.96, t.glow, { material = "Neon", anim = Kit.blink(0, 1.2) })
	k.sides(function(side)
		for i = 1, 3 do
			k.ball("Bulb", side * (0.9 + i * 0.82), 13.2, 0.1, 0.42, if i % 2 == 0 then t.glow else { 255, 236, 150 }, { material = "Neon", collide = false, anim = Kit.blink(i / 3, 1.4) })
		end
	end)

	-- where it is now
	words("Here", 0, 10.65, 0.68, 6.2, 1.0, here, Kit.mix(color, WHITE, 0.25), INK, "heading")

	-- the board
	local pitch, tall = 0.9, 1.24
	for i, name in Rarity.Order do
		local x = (i - 4) * pitch
		local hue = ClawSign.colorOf(name)
		local open = i <= p.claw
		for s = 1, Kit.MaxStage do
			local y = 6.5 + (s - 1) * tall + (i % 2) * 0.24
			local done = i < p.tier or (i == p.tier and s <= p.stage)
			local isNext = p.cost ~= nil and ((i == p.tier and s == p.stage + 1) or (i == p.tier + 1 and s == 1 and p.stage == Kit.MaxStage))
			cyl("Ring", "z", x, y, 0.66, 0.14, 0.72, if done or isNext then WHITE else Kit.mix(hue, INK, if open then 0.55 else 0.8))
			if done then
				cyl("Lamp", "z", x, y, 0.74, 0.18, 0.56, hue, { material = "Neon" })
				box("LampShine", x - 0.1, y + 0.1, 0.85, 0.12, 0.12, 0.06, Kit.mix(hue, WHITE, 0.8))
			elseif isNext then
				cyl("NextLamp", "z", x, y, 0.74, 0.18, 0.56, GREEN, { material = "Neon", anim = Kit.blink(0, 2) })
			else
				cyl("Dark", "z", x, y, 0.74, 0.14, 0.52, Kit.mix(hue, INK, if open then 0.8 else 0.92))
			end
			if i == p.tier and s == p.stage then
				-- the capsule, on its lamp
				k.ball("Here", x, y, 1.1, 0.62, WHITE, { anim = Kit.bob(0.06, 3) })
				cyl("HereBand", "y", x, y, 1.1, 0.1, 0.7, hue, { material = "Neon", anim = Kit.bob(0.06, 3) })
			end
		end
		if not open then
			k.pixels("Lock", x, 7.6, 0.9, 0.1, 0.12, LOCK, { ["#"] = GOLD })
		end
		-- its cup, with its letter
		words("Letter", x, 5.35, 0.7, 0.76, 0.7, string.sub(name, 1, 1), if i == p.tier then INK else Kit.mix(hue, INK, if open then 0 else 0.45), if i == p.tier then hue else Kit.mix(DARK, hue, 0.14), "heading")
		neon("CupLine", x, 4.92, 0.72, 0.76, 0.08, 0.16, if open then hue else Kit.mix(hue, INK, 0.5))
	end

	-- the ticket: what is next and what it costs
	words("Next", 0, 4.45, 0.68, 6.2, 0.62, following, WHITE, INK, "heading")
	local bonus = p.bonus or (if p.cost then "BETTER TOYS" elseif p.tier < #Rarity.Order then "UPGRADE THE CLAW FIRST" else "NOTHING LEFT TO BUY")
	words("Bonus", 0, 3.88, 0.68, 6.2, 0.46, bonus, GREEN, INK, "name")
	local rim = if p.cost then GREEN else GOLD
	box("PriceFrame", 0, 2.85, 0.7, 5.9, 1.4, 0.16, GOLD, { material = "Metal" })
	neon("PriceGlow", 0, 2.85, 0.8, 5.6, 1.12, 0.1, rim)
	if p.cost then
		words("Buys", 0, 3.11, 0.9, 5.3, 0.4, Sign.buys(p), WHITE, INK, "heading")
		words("Price", 0, 2.62, 0.9, 5.3, 0.54, price, WHITE, BUTTON, "value")
	else
		words("Price", 0, 2.85, 0.9, 5.3, 0.9, price, { 255, 236, 150 }, { 110, 74, 20 }, "value")
	end

	-- the back, which players can walk behind
	local turned = { rot = { 0, 180, 0 } }
	box("BackPanel", 0, 6.7, -0.56, 6.5, 9, 0.12, INK)
	for _, y in { 2.5, 10.9 } do
		neon("BackGlow", 0, y, -0.66, 6, 0.14, 0.08, t.glow)
	end
	k.pixels("BackDrop", 0, 4.6, -0.66, 0.6, 0.1, DROP, {
		p = { t.glow, { material = "Neon" } }, w = WHITE, g = { color, { material = "Neon" } }, b = { t.trim, { material = "Neon" } },
	})
	words("BackTitle", 0, 10, -0.66, 5.6, 1, "DROP UPGRADES", WHITE, INK, "heading", turned)
	words("BackHere", 0, 3.4, -0.66, 5.6, 0.9, here, color, INK, "heading", turned)

	box("PromptPoint", 0, 3, 2.6, 1, 1, 1, DARK, { transparency = 1, collide = false })
	return k.parts
end

return Sign
