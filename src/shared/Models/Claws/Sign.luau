-- The upgrade board beside the claw machine, built like an arcade marquee: a lit crest and header for
-- where the machine is, seven rarities as a staircase of three stages each, how many upgrades are left
-- until the next rarity, what the next one brings, and its price on a big button. Rebuilt after each
-- upgrade. Faces never share a plane: stepped plates are cut into pieces that only meet edge to edge.
local Config = require(script.Parent.Parent.Parent.Config)
local Rarity = require(script.Parent.Parent.Parent.Rarity)
local BuyWords = require(script.Parent.Parent.Parent.BuyWords)
local Kit = require(script.Parent.Kit)

local DARK, GOLD, WHITE = Kit.Dark, Kit.Gold, Kit.White
local INK = { 14, 10, 34 }
local ROMAN = { "I", "II", "III" }
local GREEN, BUTTON = { 120, 255, 110 }, { 24, 122, 62 }
local ARROW = { -- "you are here", pointing down at the column
	"..###..",
	"..###..",
	"#######",
	".#####.",
	"..###..",
	"...#...",
}
local CROWN = {
	"#..#..#",
	"##.#.##",
	"#######",
}

-- tier and stage: how far the player is. cost: price of the next step, or nil at the very end.
-- bonus: what the next step brings, for the prompt.
export type Progress = { tier: number, stage: number, cost: number?, bonus: string?, afford: boolean? }

-- the claw drawn on the back
local CLAW = {
	"....#....",
	"....#....",
	"..#####..",
	".##...##.",
	".#.....#.",
	".#.ggg.#.",
	"..#ggg#..",
	"...ggg...",
}

local Sign = {}

-- the price button's face and glow: red while the owner's coins fall short
function Sign.button(afford: boolean?): ({ number }, { number })
	if afford == false then
		return { 156, 30, 46 }, { 255, 82, 96 }
	end
	return BUTTON, GREEN
end

local function thousands(n: number): string
	local text = tostring(math.floor(n))
	local count
	repeat
		text, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
	until count == 0
	return text
end

function Sign.colorOf(rarity: string): { number }
	local c = Config.Rarity[rarity].color
	return { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) }
end

-- the words on the sign: where the machine is, how many upgrades are left, to what, the price
function Sign.words(p: Progress): (string, string, string, string)
	local rarity, following = Rarity.Order[p.tier], Rarity.Order[p.tier + 1]
	local here = `{string.upper(rarity)} {ROMAN[p.stage]}`
	if not p.cost then
		return here, "TOP STAGE", "ALL CLAWS OPEN", "MAX!"
	end
	local steps = Kit.MaxStage - p.stage + (if following then 1 else 0)
	return here, `{steps} MORE`, `TO {if following then string.upper(following) else "THE TOP"}`, thousands(p.cost)
end

-- what one press of its button buys
function Sign.buys(p: Progress): string
	local at = Kit.MaxStage * (p.tier - 1) + p.stage
	return BuyWords.stages(at, at + 1, Kit.MaxStage)
end

function Sign.parts(p: Progress): { any }
	local rarity = Rarity.Order[p.tier]
	local k = Kit.new(rarity, p.stage)
	local t = k.theme
	local flat = { group = "" }
	local function box(name: string, x: number, y: number, z: number, w: number, h: number, d: number, color: { number }, extra: any?)
		k.box(name, x, y, z, w, h, d, color, Kit.with(flat, extra))
	end
	local function neon(name: string, x: number, y: number, z: number, w: number, h: number, d: number, color: { number }, extra: any?)
		box(name, x, y, z, w, h, d, color, Kit.with({ material = "Neon" }, extra))
	end
	-- a plate with its corners stepped in, the shape of every frame in the game
	local function plate(name: string, x: number, y: number, z: number, w: number, h: number, d: number, step: number, color: { number }, extra: any?)
		box(name, x, y, z, w - 2 * step, h, d, color, extra)
		for _, side in { -1, 1 } do
			box(name, x + side * (w - step) / 2, y, z, step, h - 2 * step, d, color, extra)
		end
	end
	local function words(name: string, x: number, y: number, z: number, w: number, h: number, text: string, color: { number }, back: { number }, font: string)
		box(name, x, y, z, w, h, 0.12, back, { text = text, textColor = color, font = font })
	end
	-- marquee bulbs: every third one lights together, so the light runs along the row
	local lamps = 0
	local function bulb(x: number, y: number, z: number)
		lamps += 1
		k.ball("Bulb", x, y, z, 0.32, if lamps % 2 == 0 then t.glow else { 255, 236, 150 },
			Kit.with(flat, { material = "Neon", collide = false, anim = Kit.blink((lamps % 3) / 3, 1.4) }))
	end

	local here, left, goal, price = Sign.words(p)
	local following = Rarity.Order[p.tier + 1]
	local hereColor = Sign.colorOf(rarity)
	local goalColor = if following then Kit.mix(Sign.colorOf(following), WHITE, 0.2) else GOLD
	local metal = { material = "Metal" }
	local deep = Kit.mix(t.body, INK, 0.45)

	-- a two-step plinth with a strip of light on each step
	box("Foot", 0, 0.2, 0.3, 7.6, 0.4, 3, DARK)
	neon("FootGlow", 0, 0.22, 1.85, 7.2, 0.14, 0.1, t.glow)
	box("Foot", 0, 0.65, 0.1, 7.2, 0.5, 2, t.trim)
	neon("FootGlow", 0, 0.66, 1.15, 6.6, 0.12, 0.1, t.glow)

	-- the cabinet, its dark screen, and a lit pillar of bulbs down each side
	box("Frame", 0, 5.75, 0, 6.9, 9.7, 1, t.body)
	box("Screen", 0, 5.75, 0.56, 6.7, 9.5, 0.12, INK)
	k.sides(function(side)
		box("Rail", side * 3.8, 5.75, 0, 0.7, 9.7, 1.4, deep)
		neon("RailGlow", side * 3.45, 5.75, 0.74, 0.08, 9.3, 0.1, t.glow)
		for i = 0, 10 do
			bulb(side * 3.82, 1.45 + i * 0.86, 0.78)
		end
		box("Bolt", side * 3.8, 10.85, 0, 1, 0.5, 1.7, GOLD, metal)
		box("Bolt", side * 3.8, 1.02, 0, 0.94, 0.24, 1.64, GOLD, metal)
	end)

	-- the header: where the machine is now
	plate("HeaderBox", 0, 11.65, 0, 8.6, 1.9, 1.4, 0.3, t.trim)
	plate("HeaderGlow", 0, 11.65, 0.76, 7.5, 1.5, 0.08, 0.2, hereColor, { material = "Neon" })
	words("Header", 0, 11.65, 0.86, 7.1, 1.25, here, Kit.mix(hereColor, WHITE, 0.25), INK, "heading")
	-- the crest over it, ringed in bulbs
	plate("Crest", 0, 13.2, 0, 6.6, 1.2, 1, 0.25, deep)
	words("Title", 0, 13.2, 0.56, 5.4, 0.9, "CLAW UPGRADES", WHITE, deep, "heading")
	for i = -3, 3 do
		bulb(i * 0.9, 13.97, 0.2)
	end
	for _, side in { -1, 1 } do
		bulb(side * 3.0, 13.2, 0.62)
	end

	-- the staircase: one column per rarity, one block per stage, each column a step higher
	local pitch, tall = 0.9, 0.72
	local reached = (p.tier - 1) * Kit.MaxStage + p.stage
	for i, name in Rarity.Order do
		local x = (i - 4) * pitch
		local color = Sign.colorOf(name)
		local base = 6.3 + (i - 1) * 0.2
		local mine = i == p.tier
		-- the step it stands on, with its letter and a lit edge
		words("Letter", x, (5.35 + base - 0.1) / 2, 0.7, 0.82, base - 0.1 - 5.35, string.sub(name, 1, 1),
			if mine then INK elseif i < p.tier then color else Kit.mix(color, INK, 0.25),
			if mine then color else Kit.mix(DARK, color, 0.14), "heading")
		neon("Step", x, base - 0.06, 0.74, 0.82, 0.08, 0.2, if i <= p.tier then color else Kit.mix(color, INK, 0.45))
		for s = 1, Kit.MaxStage do
			local step = (i - 1) * Kit.MaxStage + s
			local y = base + (s - 0.5) * (tall + 0.05)
			if step <= reached then
				neon("Lit", x, y, 0.74, 0.74, tall, 0.24, color)
				box("LitTop", x - 0.19, y + 0.19, 0.89, 0.22, 0.2, 0.06, Kit.mix(color, WHITE, 0.75))
				box("LitShade", x, y - 0.27, 0.89, 0.66, 0.1, 0.06, Kit.mix(color, INK, 0.35))
			elseif step == reached + 1 then
				neon("Next", x, y, 0.74, 0.74, tall, 0.24, GREEN, { anim = Kit.blink(0, 2) })
				box("NextMark", x, y, 0.89, 0.14, 0.44, 0.06, INK)
				box("NextMark", x - 0.145, y, 0.89, 0.15, 0.14, 0.06, INK)
				box("NextMark", x + 0.145, y, 0.89, 0.15, 0.14, 0.06, INK)
			else
				box("Locked", x, y, 0.68, 0.74, tall, 0.12, Kit.mix(color, INK, 0.5))
				box("Locked", x, y, 0.77, 0.54, tall - 0.2, 0.06, Kit.mix(color, INK, 0.82))
			end
		end
		local top = base + Kit.MaxStage * (tall + 0.05)
		if mine then
			k.pixels("Arrow", x, top + 0.14, 0.82, 0.12, 0.16, ARROW, { ["#"] = { WHITE, { material = "Neon" } } }, { group = "", anim = Kit.bob(0.12, 3) })
		elseif i == #Rarity.Order then
			k.pixels("Crown", x, top + 0.08, 0.76, 0.11, 0.16, CROWN, { ["#"] = { GOLD, { material = "Neon" } } }, flat)
		end
	end

	-- how many upgrades to what
	words("Left", 0, 4.75, 0.68, 6.3, 0.85, left, WHITE, INK, "value")
	words("Goal", 0, 3.95, 0.68, 6.3, 0.7, goal, goalColor, INK, "heading")
	k.sides(function(side)
		neon("Divider", side * 1.75, 3.45, 0.68, 2.8, 0.07, 0.12, goalColor)
	end)
	neon("Gem", 0, 3.45, 0.68, 0.22, 0.22, 0.12, goalColor, { rot = { 0, 0, 45 } })
	local bonus = if not p.cost then "EVERY CLAW IS YOURS" else p.bonus or "NEXT UPGRADE"
	words("Bonus", 0, 3.05, 0.68, 6.3, 0.55, bonus, GREEN, INK, "name")

	-- the price on a big arcade button
	local face, glow = Sign.button(p.afford)
	if not p.cost then
		face, glow = { 150, 96, 16 }, GOLD
	end
	plate("PriceFrame", 0, 1.85, 0.72, 6.5, 1.75, 0.2, 0.22, GOLD, metal)
	plate("PriceGlow", 0, 1.85, 0.86, 6.1, 1.4, 0.08, 0.16, glow, { material = "Neon" })
	if p.cost then
		words("Buys", 0, 2.19, 0.96, 5.5, 0.54, Sign.buys(p), WHITE, INK, "heading")
		words("Price", 0, 1.55, 0.96, 5.5, 0.74, price, WHITE, face, "value")
	else
		words("Price", 0, 1.85, 0.96, 5.5, 1.22, price, { 255, 236, 150 }, face, "value")
	end

	-- the back, which players can walk behind: a framed panel with a claw and the machine's name
	local turned = { rot = { 0, 180, 0 } }
	box("BackPanel", 0, 5.75, -0.57, 6.3, 8.6, 0.14, INK)
	for _, y in { 1.65, 9.85 } do
		neon("BackGlow", 0, y, -0.68, 5.9, 0.14, 0.08, t.glow)
	end
	k.sides(function(side)
		neon("BackGlow", side * 2.88, 5.75, -0.68, 0.14, 8.06, 0.08, t.glow)
	end)
	k.pixels("BackClaw", 0, 4.1, -0.68, 0.5, 0.1, CLAW, { ["#"] = { t.glow, { material = "Neon" } }, g = { GOLD, { material = "Neon" } } }, flat)
	box("BackTitle", 0, 8.9, -0.68, 5, 1.2, 0.08, INK, Kit.with(turned, { text = "CLAW UPGRADES", textColor = WHITE, font = "heading" }))
	box("BackRarity", 0, 2.8, -0.68, 5, 1.2, 0.08, INK, Kit.with(turned, { text = string.upper(rarity), textColor = hereColor, font = "heading" }))
	box("BackHeader", 0, 11.65, -0.74, 6.3, 1.3, 0.08, INK)
	for i = 1, #Rarity.Order do
		local color = Sign.colorOf(Rarity.Order[i])
		neon("BackPip", (i - 4) * 0.75, 11.65, -0.82, 0.4, 0.4, 0.08, if i <= p.tier then color else Kit.mix(color, INK, 0.65))
	end

	box("PromptPoint", 0, 3, 2.6, 1, 1, 1, DARK, { transparency = 1, collide = false })
	return k.parts
end

return Sign
