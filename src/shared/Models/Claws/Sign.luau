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
-- bonus: what the next step does to toy value, as text.
export type Progress = { tier: number, stage: number, cost: number?, bonus: string? }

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

-- the words on the sign, also used by the prompt
function Sign.words(p: Progress): (string, string, string)
	local rarity, following = Rarity.Order[p.tier], Rarity.Order[p.tier + 1]
	local here = `{string.upper(rarity)} {ROMAN[p.stage]}`
	local left = Kit.MaxStage + 1 - p.stage
	local goal = if following
		then `{left} {if left == 1 then "UPGRADE" else "UPGRADES"} TO {string.upper(following)}`
		elseif p.cost then `{left - 1} {if left == 2 then "UPGRADE" else "UPGRADES"} TO THE TOP`
		else "EVERY CLAW UNLOCKED"
	return here, goal, if p.cost then `{thousands(p.cost)} COINS` else "MAX!"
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
	local here, goal, price = Sign.words(p)

	-- stand and cabinet
	box("Foot", 0, 0.2, 0.4, 6.4, 0.4, 3.2, DARK)
	neon("FootGlow", 0, 0.28, 2.02, 6, 0.14, 0.1, t.glow)
	box("Foot", 0, 0.7, 0, 5.4, 0.6, 1.8, t.body)
	box("Frame", 0, 5.85, 0, 6.8, 9.7, 1, t.body)
	k.sides(function(side)
		box("Rail", side * 3.4, 5.85, 0.1, 0.4, 10.1, 1.2, t.trim)
		neon("RailGlow", side * 3.4, 5.85, 0.74, 0.14, 9.6, 0.1, t.glow)
		for _, y in { 0.95, 10.75 } do
			box("Bolt", side * 3.4, y, 0.2, 0.7, 0.7, 1.3, GOLD, { material = "Metal" })
		end
	end)
	box("Screen", 0, 5.8, 0.5, 6.2, 9, 0.12, INK)

	-- header with a bobbing arrow on top
	box("HeaderBox", 0, 10.75, 0.1, 6.2, 1.3, 1.3, t.trim)
	box("Header", 0, 10.75, 0.8, 5.7, 1.05, 0.12, INK, { text = "UPGRADE", textColor = { 255, 232, 90 } })
	k.pixels("Arrow", 0, 11.7, 0.1, 0.32, 0.8, ARROW, { ["#"] = { { 120, 255, 110 }, { material = "Neon" } } }, { group = "", anim = Kit.bob(0.28, 3) })

	words("Here", 9.55, 5.9, 0.95, here, Sign.colorOf(rarity), INK)

	-- the timeline: one column per rarity, one block per stage, lit up to where the player is
	local pitch, base = 0.86, 6.1
	local reached = (p.tier - 1) * Kit.MaxStage + p.stage
	box("Track", 0, base - 0.12, 0.62, 6, 0.1, 0.2, Kit.mix(DARK, WHITE, 0.25))
	for i, name in Rarity.Order do
		local x = (i - 4) * pitch
		local color = Sign.colorOf(name)
		for s = 1, Kit.MaxStage do
			local step = (i - 1) * Kit.MaxStage + s
			local y = base + (s - 0.5) * 0.74 + 0.06
			if step <= reached then
				neon("Lit", x, y, 0.72, 0.66, 0.6, 0.36, color)
				box("LitTop", x - 0.14, y + 0.14, 0.92, 0.2, 0.16, 0.06, Kit.mix(color, WHITE, 0.75))
			elseif step == reached + 1 then
				neon("Next", x, y, 0.72, 0.66, 0.6, 0.36, { 120, 255, 110 }, { anim = Kit.blink(0, 2) })
			else
				box("Locked", x, y, 0.66, 0.66, 0.6, 0.24, Kit.mix(color, INK, 0.78))
				box("Locked", x, y, 0.7, 0.42, 0.36, 0.24, INK)
			end
		end
		box("Letter", x, base - 0.5, 0.62, 0.74, 0.62, 0.12, INK, { text = string.sub(name, 1, 1), textColor = if i <= p.tier then color else Kit.mix(color, INK, 0.4) })
	end

	words("Goal", 4.6, 5.9, 0.85, goal, WHITE, INK)
	box("PriceFrame", 0, 3.3, 0.6, 5.6, 1.5, 0.2, GOLD, { material = "Metal" })
	box("Price", 0, 3.3, 0.72, 5.3, 1.2, 0.12, { 52, 30, 10 }, { text = price, textColor = { 255, 222, 74 } })
	words("Bonus", 2.05, 5.9, 0.75, p.bonus or "TOYS PAY +10%", { 130, 255, 140 }, INK)

	box("PromptPoint", 0, 3, 2.6, 1, 1, 1, DARK, { transparency = 1, collide = false })
	return k.parts
end

return Sign
