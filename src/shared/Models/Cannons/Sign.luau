-- The upgrade board beside the Toy Cannon: a target range of its own, one row of three round targets per
-- rarity, with a cannonball in every one that is paid for. The next one blinks, and a ticket at the
-- bottom says what it brings and costs. Rarities past the claw machine's are behind a padlock.
local Rarity = require(script.Parent.Parent.Parent.Rarity)
local BuyWords = require(script.Parent.Parent.Parent.BuyWords)
local Kit = require(script.Parent.Parent.Claws.Kit)
local ClawSign = require(script.Parent.Parent.Claws.Sign)

local DARK, GOLD, WHITE = Kit.Dark, Kit.Gold, Kit.White
local INK = { 12, 16, 40 }
local GREEN, BUTTON = { 120, 255, 110 }, { 24, 122, 62 }
local ROMAN = { "I", "II", "III" }
local FIRST = 5 -- Legendary (shared/Cannon)
local LOCK = { ".###.", "#...#", "#...#", "#####", "##.##", "#####" }
local BALL = { -- a cannonball with a lit fuse, on the back
	"......y.",
	".....w..",
	"..bbb...",
	".bsbbb..",
	".bbbbb..",
	".bbbbb..",
	"..bbb...",
}

-- tier and stage: how far this machine is, 0 before it is built. claw: the claw machine's tier, which
-- this one cannot pass. cost: price of the next step, or nil when there is none yet. bonus: what it brings.
export type Progress = { tier: number, stage: number, claw: number, cost: number?, bonus: string?, afford: boolean? }

local Sign = {}

-- where the machine is, what comes next, and the price
function Sign.words(p: Progress): (string, string, string)
	local here = if p.tier == 0 then "NOT BUILT YET" else `{string.upper(Rarity.Order[p.tier])} {ROMAN[p.stage]}`
	if p.cost then
		local price = (string.gsub(string.reverse((string.gsub(string.reverse(tostring(p.cost)), "(%d%d%d)", "%1,"))), "^,", ""))
		if p.tier == 0 then
			return here, "BUILD THE CANNON", price
		end
		local tier, stage = p.tier, p.stage + 1
		if stage > Kit.MaxStage then
			tier, stage = tier + 1, 1
		end
		return here, `NEXT: {string.upper(Rarity.Order[tier])} {ROMAN[stage]}`, price
	elseif p.tier < #Rarity.Order then
		return here, `NEEDS {if p.tier == 0 then "MYTHIC" else string.upper(Rarity.Order[p.tier + 1])} CLAW`, "LOCKED"
	end
	return here, "EVERY SHOT IS OPEN", "MAX!"
end

-- what one press of its button buys; one not built yet stands just below its first rarity
function Sign.buys(p: Progress): string
	local at = if p.tier == 0 then Kit.MaxStage * (FIRST - 1) else Kit.MaxStage * (p.tier - 1) + p.stage
	return BuyWords.stages(at, at + 1, Kit.MaxStage)
end

function Sign.parts(p: Progress): { any }
	local rarity = Rarity.Order[math.max(p.tier, FIRST)]
	local k = Kit.new(rarity, math.max(p.stage, 1), true)
	local t = k.theme
	local box, neon, cyl = k.box, k.neon, k.cyl
	local here, following, price = Sign.words(p)
	local color = ClawSign.colorOf(rarity)
	local deep = Kit.mix(t.body, INK, 0.45)
	local function words(name: string, x: number, y: number, z: number, w: number, h: number, text: string, ink: { number }, back: { number }, font: string, extra: any?)
		box(name, x, y, z, w, h, 0.12, back, Kit.with({ text = text, textColor = ink, font = font }, extra))
	end

	-- a gun carriage for a foot: two wheels and a beam
	box("Foot", 0, 0.2, 0.2, 7.2, 0.4, 3, DARK)
	neon("FootGlow", 0, 0.22, 1.75, 6.8, 0.14, 0.1, t.glow)
	k.sides(function(side)
		cyl("Wheel", "x", side * 3.1, 1.15, 0, 0.4, 1.7, DARK)
		cyl("WheelRim", "x", side * 3.24, 1.15, 0, 0.3, 1.3, GOLD, { material = "Metal" })
		cyl("WheelHub", "x", side * 3.36, 1.15, 0, 0.26, 0.5, t.glow, { material = "Neon" })
	end)
	box("Axle", 0, 1.15, 0, 5.8, 0.5, 0.5, Kit.Steel, { material = "Metal" })
	box("Frame", 0, 6.7, 0, 7.3, 9.8, 1, t.trim)
	box("Screen", 0, 6.7, 0.54, 6.7, 9.2, 0.14, INK)
	neon("Edge", 0, 11.5, 0.56, 6.86, 0.14, 0.12, t.glow)
	neon("Edge", 0, 1.9, 0.56, 6.86, 0.14, 0.12, t.glow)
	k.sides(function(side)
		neon("Edge", side * 3.5, 6.7, 0.56, 0.14, 9.74, 0.12, t.glow)
	end)

	-- the crest: a cannonball with a burning fuse over the name
	box("Crest", 0, 12.3, 0, 7.7, 1.4, 1.2, deep)
	words("Title", 0, 12.3, 0.64, 6.9, 1.0, "CANNON UPGRADES", WHITE, deep, "heading")
	k.ball("CrestBall", 0, 13.9, 0, 1.8, DARK)
	k.ball("CrestShine", -0.4, 14.25, 0.62, 0.36, WHITE)
	cyl("CrestCap", "y", 0.3, 14.8, 0, 0.3, 0.6, Kit.Steel, { material = "Metal", rot = { 0, 0, 70 } })
	k.ball("CrestSpark", 0.55, 15.2, 0, 0.5, { 255, 176, 60 }, { material = "Neon", anim = Kit.blink(0, 3) })
	k.sides(function(side)
		for i = 1, 3 do
			k.ball("Bulb", side * (0.9 + i * 0.82), 13.2, 0.1, 0.42, if i % 2 == 0 then t.glow else { 255, 236, 150 }, { material = "Neon", collide = false, anim = Kit.blink(i / 3, 1.4) })
		end
	end)

	words("Here", 0, 10.65, 0.68, 6.2, 1.0, here, Kit.mix(color, WHITE, 0.25), INK, "heading")

	-- the range: Divine on top
	for i = FIRST, #Rarity.Order do
		local name = Rarity.Order[i]
		local y = 5.75 + (i - FIRST) * 1.72
		local hue = ClawSign.colorOf(name)
		local open = p.claw >= 6 and i <= p.claw
		words("Letter", -2.62, y, 0.7, 1.1, 1.1, string.sub(name, 1, 1), if i == p.tier then INK else Kit.mix(hue, INK, if open then 0 else 0.45), if i == p.tier then hue else Kit.mix(DARK, hue, 0.14), "heading")
		neon("RowLine", 0.5, y - 0.82, 0.68, 4.6, 0.07, 0.12, if open then hue else Kit.mix(hue, INK, 0.6))
		for s = 1, Kit.MaxStage do
			local x = -1.1 + (s - 1) * 1.6
			local done = i < p.tier or (i == p.tier and s <= p.stage)
			local isNext = p.cost ~= nil and ((i == p.tier and s == p.stage + 1) or (i == math.max(p.tier + 1, FIRST) and s == 1 and (p.tier == 0 or p.stage == Kit.MaxStage)))
			cyl("Target", "z", x, y, 0.66, 0.14, 1.34, if done or isNext then WHITE else Kit.mix(hue, INK, if open then 0.55 else 0.8))
			cyl("Target", "z", x, y, 0.72, 0.14, 1.04, if done then hue else Kit.mix(hue, INK, if open then 0.7 else 0.9))
			if done then
				k.ball("Here", x, y, 0.95, 0.72, if i == p.tier and s == p.stage then WHITE else DARK, if i == p.tier and s == p.stage then { anim = Kit.bob(0.06, 3) } else nil)
			elseif isNext then
				cyl("NextLamp", "z", x, y, 0.8, 0.14, 0.66, GREEN, { material = "Neon", anim = Kit.blink(0, 2) })
			else
				cyl("Target", "z", x, y, 0.78, 0.14, 0.44, Kit.mix(hue, INK, if open then 0.4 else 0.75))
			end
		end
		if not open then
			k.pixels("Lock", 0.5, y - 0.45, 1, 0.16, 0.14, LOCK, { ["#"] = GOLD })
		end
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
	k.pixels("BackBall", 0, 4.7, -0.66, 0.6, 0.1, BALL, { b = t.trim, s = WHITE, w = Kit.Steel, y = { { 255, 176, 60 }, { material = "Neon" } } })
	words("BackTitle", 0, 10, -0.66, 5.6, 1, "CANNON UPGRADES", WHITE, INK, "heading", turned)
	words("BackHere", 0, 3.4, -0.66, 5.6, 0.9, here, color, INK, "heading", turned)

	box("PromptPoint", 0, 3, 2.6, 1, 1, 1, DARK, { transparency = 1, collide = false })
	return k.parts
end

return Sign
