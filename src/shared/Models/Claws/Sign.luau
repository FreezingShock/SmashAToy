-- The upgrade sign beside the claw machine: all seven rarities as columns of three stages, how many
-- upgrades are left until the next rarity, and what the next one costs. Rebuilt after each upgrade.
local Config = require(script.Parent.Parent.Parent.Config)
local Rarity = require(script.Parent.Parent.Parent.Rarity)
local Kit = require(script.Parent.Kit)

local DARK, GOLD, WHITE = Kit.Dark, Kit.Gold, Kit.White
local INK = { 14, 10, 34 }
local ROMAN = { "I", "II", "III" }
local ARROW = {
	"...#...",
	"..###..",
	".#####.",
	"#######",
	"..###..",
	"..###..",
}

-- tier and stage: how far the player is. cost: price of the next step, or nil at the very end.
-- bonus: what the next step brings, for the prompt.
export type Progress = { tier: number, stage: number, cost: number?, bonus: string? }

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
	local function words(name: string, y: number, w: number, h: number, text: string, color: { number }, plate: { number })
		box(name, 0, y, 0.62, w, h, 0.16, plate, { text = text, textColor = color })
	end
	local here, left, goal, price = Sign.words(p)
	local following = Rarity.Order[p.tier + 1]
	local goalColor = if following then Kit.mix(Sign.colorOf(following), WHITE, 0.2) else GOLD

	-- stand and cabinet
	box("Foot", 0, 0.2, 0.4, 7, 0.4, 3.2, DARK)
	neon("FootGlow", 0, 0.28, 2.02, 6.6, 0.14, 0.1, t.glow)
	box("Foot", 0, 0.7, 0, 6, 0.6, 1.8, t.body)
	box("Frame", 0, 6.4, 0, 7.4, 10.8, 1, t.body)
	-- The rails, the header and the caps meet edge to edge and share one back face, a step
	-- behind the frame's, so no two faces lie in the same plane.
	k.sides(function(side)
		box("Rail", side * 3.75, 6.65, 0.05, 0.4, 11.7, 1.3, t.trim)
		neon("RailGlow", side * 3.75, 6.4, 0.74, 0.14, 10.7, 0.1, t.glow)
		box("Bolt", side * 3.75, 0.95, 0.075, 0.7, 0.7, 1.55, GOLD, { material = "Metal" })
		box("Bolt", side * 3.75, 12.45, 0.075, 0.7, 0.7, 1.55, GOLD, { material = "Metal" })
	end)
	box("Screen", 0, 5.9, 0.5, 6.9, 9.6, 0.12, INK)

	-- where the machine is now, with a bobbing arrow on top
	box("HeaderBox", 0, 11.6, 0.075, 7.1, 1.9, 1.35, t.trim)
	box("Header", 0, 11.6, 0.8, 6.6, 1.65, 0.12, INK, { text = here, textColor = Sign.colorOf(rarity) })
	k.pixels("Arrow", 0, 12.9, 0.1, 0.32, 0.8, ARROW, { ["#"] = { { 120, 255, 110 }, { material = "Neon" } } }, { group = "", anim = Kit.bob(0.22, 3) })

	-- the timeline: one column per rarity, one block per stage, lit up to where the player is
	local pitch, base = 0.95, 7.65
	local reached = (p.tier - 1) * Kit.MaxStage + p.stage
	box("Track", 0, base - 0.05, 0.62, 6.7, 0.1, 0.2, Kit.mix(DARK, WHITE, 0.25))
	for i, name in Rarity.Order do
		local x = (i - 4) * pitch
		local color = Sign.colorOf(name)
		for s = 1, Kit.MaxStage do
			local step = (i - 1) * Kit.MaxStage + s
			local y = base + (s - 0.5) * 0.92 + 0.06
			if step <= reached then
				neon("Lit", x, y, 0.72, 0.78, 0.76, 0.36, color)
				box("LitTop", x - 0.17, y + 0.18, 0.92, 0.24, 0.2, 0.06, Kit.mix(color, WHITE, 0.75))
			elseif step == reached + 1 then
				neon("Next", x, y, 0.72, 0.78, 0.76, 0.36, { 120, 255, 110 }, { anim = Kit.blink(0, 2) })
			else
				box("Locked", x, y, 0.66, 0.78, 0.76, 0.24, Kit.mix(color, INK, 0.6))
				box("Locked", x, y, 0.7, 0.48, 0.46, 0.24, INK)
			end
		end
		box("Letter", x, base - 0.5, 0.62, 0.9, 0.76, 0.12, INK, { text = string.sub(name, 1, 1), textColor = if i <= p.tier then color else Kit.mix(color, INK, 0.25) })
	end

	-- three lines, big enough to read from the machine: how many, to what, for how much
	words("Left", 5.75, 6.8, 1.55, left, WHITE, INK)
	words("Goal", 4.3, 6.8, 1.25, goal, goalColor, INK)
	box("PriceFrame", 0, 2.35, 0.6, 6.7, 2.2, 0.2, GOLD, { material = "Metal" })
	box("PriceBox", 0, 2.35, 0.7, 6.4, 1.9, 0.1, { 52, 30, 10 })
	if p.cost then
		k.cyl("Coin", "z", -2.35, 2.35, 0.84, 0.2, 1.4, GOLD, Kit.with(flat, { material = "Neon" }))
		box("CoinMark", -2.35, 2.35, 0.96, 0.24, 0.76, 0.08, { 190, 104, 10 })
	end
	box("Price", if p.cost then 0.75 else 0, 2.35, 0.78, if p.cost then 4.7 else 6.2, 1.8, 0.1, { 52, 30, 10 }, { text = price, textColor = { 255, 222, 74 } })

	-- the back, which players can walk behind: a framed panel with a claw and the machine's name
	local turned = { rot = { 0, 180, 0 } }
	box("BackPanel", 0, 6, -0.57, 6.3, 8.4, 0.14, INK)
	for _, y in { 1.95, 10.05 } do
		neon("BackGlow", 0, y, -0.68, 5.9, 0.14, 0.08, t.glow)
	end
	k.sides(function(side)
		neon("BackGlow", side * 2.88, 6, -0.68, 0.14, 7.96, 0.08, t.glow)
	end)
	k.pixels("BackClaw", 0, 4.3, -0.68, 0.5, 0.1, CLAW, { ["#"] = { t.glow, { material = "Neon" } }, g = { GOLD, { material = "Neon" } } }, flat)
	box("BackTitle", 0, 9.1, -0.68, 5, 1.2, 0.08, INK, Kit.with(turned, { text = "CLAW UPGRADES", textColor = WHITE }))
	box("BackRarity", 0, 3, -0.68, 5, 1.2, 0.08, INK, Kit.with(turned, { text = string.upper(rarity), textColor = Sign.colorOf(rarity) }))
	box("BackHeader", 0, 11.6, -0.64, 6.3, 1.3, 0.08, INK)
	for i = 1, #Rarity.Order do
		local color = Sign.colorOf(Rarity.Order[i])
		neon("BackPip", (i - 4) * 0.75, 11.6, -0.72, 0.4, 0.4, 0.08, if i <= p.tier then color else Kit.mix(color, INK, 0.65))
	end

	box("PromptPoint", 0, 3, 2.6, 1, 1, 1, DARK, { transparency = 1, collide = false })
	return k.parts
end

return Sign
