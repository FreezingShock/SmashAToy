--!strict
-- Pure: the Arcade's decorations, made for all five stages, the first included: a rug before each toy machine
-- and along the collection, lamps at the door and pennants under the ceiling's beams.
local Kit = require(script.Parent.Kit)
local Winter = require(script.Parent.Parent.Winter)

type Pen = Kit.Pen

local Decor = {}

local V, at = Vector3.new, CFrame.new

-- a rug's middle and size (x, z), and the picture woven into it; `thing`: only once that stands (shared/Builds)
Decor.Rugs = {
	{ thing = "claw", x = -30.4, z = 22.5, w = 11, d = 12.6, art = "star" },
	{ thing = "drop", x = -30.4, z = 0, w = 11, d = 13.4, art = "drops" },
	{ thing = "cannon", x = -24.8, z = -22.5, w = 9.6, d = 12.6, art = "target" },
	{ thing = "shelves", x = 38.6, z = 0, w = 6.4, d = 42, art = "runner" },
}
local LAMPS = { { -9.2, 45.8 }, { 9.2, 45.8 } }

-- each stage's rug: field, border, second border, picture, its heart, and their finishes
local LOOKS = {
	{ field = "#3b2a78", edge = "#ffc83d", inner = "#5a3fa8", art = "#4fe0e6", heart = "#ff7fcf", cloth = "Carpet", trim = "Carpet", pop = "Carpet" },
	{ field = "#0f0a2c", edge = "#ff3dc8", inner = "#1c1446", art = "#28e6ff", heart = "#ff3dc8", cloth = "Black", trim = "Neon", pop = "Neon" },
	{ field = "#8f1c38", edge = "#ffc23a", inner = "#5b1730", art = "#ffc23a", heart = "#fff3d6", cloth = "Carpet", trim = "Gold", pop = "Gold" },
	{ field = "#4a3fb8", edge = "#f4fbff", inner = "#6f6af0", art = "#8ff5ff", heart = "#ff9be8", cloth = "Facet", trim = "Neon", pop = "Neon" },
	{ field = "#0b0628", edge = "#5aebff", inner = "#1b1050", art = "#c07bff", heart = "#ffd36a", cloth = "Black", trim = "Neon", pop = "Neon" },
}
local WINTER = { field = "#a8243c", edge = "#eaf6ff", inner = "#1f6e55", art = "#eaf6ff", heart = "#ff5266", cloth = "Carpet", trim = "Carpet", pop = "Carpet" }

local function rug(pen: Pen, stage: number, spec: any)
	local look, put, on = if stage == 1 and Winter.enabled then WINTER else LOOKS[stage], pen.put, at(spec.x, 0, spec.z)
	local w, d = spec.w, spec.d
	local more: Kit.More = { move = nil }
	put(on * at(0, 0.09, 0), V(w, 0.06, d), look.field, look.cloth, more)
	-- the border, four strips that meet and never overlap
	local thick = if stage == 1 then 0.6 else 0.35
	for _, s in { -1, 1 } do
		if stage == 4 then
			Kit.spectrum(pen, on * at(0, 0.13, s * (d / 2 - 0.7)), w - 1.4 + thick, 0.05, thick, 5, if s > 0 then 0 else 0.5)
			Kit.spectrum(pen, on * at(s * (w / 2 - 0.7), 0.13, 0) * CFrame.Angles(0, math.pi / 2, 0), d - 1.4 - thick, 0.05, thick, 6, if s > 0 then 0.25 else 0.75)
		else
			put(on * at(0, 0.13, s * (d / 2 - 0.7)), V(w - 1.4 + thick, 0.05, thick), look.edge, look.trim)
			put(on * at(s * (w / 2 - 0.7), 0.13, 0), V(thick, 0.05, d - 1.4 - thick), look.edge, look.trim)
		end
	end
	put(on * at(0, 0.125, 0), V(w - 3, 0.05, d - 3), look.inner, look.cloth)
	-- a fringe at both short ends, or lights where there is no cloth
	if stage == 1 or stage == 3 then
		local n = math.floor(w / 0.9)
		for i = 0, n - 1 do
			for _, s in { -1, 1 } do
				put(on * at((i - (n - 1) / 2) * 0.9, 0.07, s * (d / 2 + 0.3)), V(0.3, 0.05, 0.6), look.edge, look.trim, { fine = true })
			end
		end
	end
	-- the picture
	local up = 0.165
	if spec.art == "star" then
		for k = 0, 3 do
			put(on * at(0, up + k * 0.006, 0), V(1.5, 0.04, 6), look.art, look.pop, { ry = k * 45 })
		end
		put(on * at(0, up + 0.035, 0), V(2.7, 0.04, 2.7), look.heart, look.pop, { ry = 22.5 })
	elseif spec.art == "drops" then
		for row = 0, 2 do -- the pegs of the board
			for i = 0, row + 1 do
				put(on * at((row - 1) * 2, up, (i - (row + 1) / 2) * 2.3), V(0.05, 1.2, 1.2), if (row + i) % 2 == 0 then look.art else look.heart, look.pop, { shape = "Cylinder", rz = 90 })
			end
		end
	elseif spec.art == "target" then
		for i, r in { 5.4, 4.2, 3, 1.4 } do
			put(on * at(0, up + i * 0.012, 0), V(0.04, r, r), if i == 4 then look.heart elseif i % 2 == 1 then look.art else look.inner, if i % 2 == 0 and i < 4 then look.cloth else look.pop, { shape = "Cylinder", rz = 90 })
		end
	else
		for i = -3, 3 do
			put(on * at(0, up, i * 5.4), V(1.7, 0.05, 1.7), if i % 2 == 0 then look.art else look.heart, look.pop, { ry = 45, move = if stage > 1 then "chase" else nil, phase = i / 7 })
		end
	end
	if stage == 5 then
		for _ = 1, 7 do
			put(on * at((pen.roll() - 0.5) * (w - 4), up, (pen.roll() - 0.5) * (d - 4)), V(0.24, 0.05, 0.24), "#ffffff", "Neon", { ry = 45, move = "twinkle", phase = pen.roll(), fine = true })
		end
	end
end

local function lamp(pen: Pen, stage: number, x: number, z: number)
	local put, on = pen.put, at(x, 0, z)
	if stage == 1 then
		put(on * at(0, 0.2, 0), V(0.4, 1.8, 1.8), "#2a2350", "Plain", { shape = "Cylinder", rz = 90 })
		put(on * at(0, 3.2, 0), V(5.8, 0.3, 0.3), "#8a80b8", "Steel", { shape = "Cylinder", rz = 90 })
		put(on * at(0, 6.9, 0), V(1.7, 1.7, 1.7), "#fff0c8", "Neon", { shape = "Ball" })
		put(on * at(0, 6, 0), V(0.4, 1.4, 1.4), "#ffc83d", "Plain", { shape = "Cylinder", rz = 90 })
	elseif stage == 2 then
		put(on * at(0, 0.3, 0), V(1.7, 0.6, 1.7), "#0c0920", "Steel")
		for i = 0, 5 do
			put(on * at(0, 1.2 + i * 1.1, 0), V(1, 0.7, 1), if i % 2 == 0 then "#28e6ff" else "#ff3dc8", "Neon", { move = "beat", phase = i / 6 })
		end
		put(on * at(0, 7.7, 0), V(1.4, 0.4, 1.4), "#0c0920", "Steel")
	elseif stage == 3 then
		put(on * at(0, 0.35, 0), V(0.7, 2, 2), "#dccaa6", "Marble", { shape = "Cylinder", rz = 90 })
		put(on * at(0, 3.4, 0), V(5.6, 0.45, 0.45), "#ffbe2e", "Gold", { shape = "Cylinder", rz = 90 })
		put(on * at(0, 6.3, 0), V(2, 0.3, 0.3), "#ffbe2e", "Gold")
		for i = -1, 1 do
			put(on * at(i * 0.9, 6.9 + (if i == 0 then 0.5 else 0), 0), V(0.75, 0.75, 0.75), "#fff3c4", "Neon", { shape = "Ball" })
		end
	elseif stage == 4 then
		put(on * at(0, 0.3, 0), V(1.8, 0.6, 1.8), "#6a5cd0", "Gem", { ry = 45 })
		Kit.crystal(pen, on * at(0, 0.6, 0) * CFrame.Angles(0, math.pi / 4, 0), 7, 1.05, Kit.prism(if x < 0 then 0 else 0.45), true)
	else
		put(on * at(0, 0.3, 0), V(1.7, 0.6, 1.7), "#1b1050", "Steel")
		put(on * at(0, 3, 0), V(0.3, 4.8, 0.3), "#5aebff", "Neon", { clear = 0.35 })
		Kit.planet(pen, on * at(0, 6.7, 0), 0.95, if x < 0 then "#ff9f5a" else "#6fb6ff", "#e5c8ff")
	end
end

local PENNANTS = {
	{ "#ff7fcf", "#4fe0e6", "#ffc83d" }, { "#28e6ff", "#ff3dc8", "#b9a2ff" }, { "#ffc23a", "#a3203f", "#fff3d6" }, {}, { "#5aebff", "#c07bff", "#ffd36a" },
}
-- under the beams, but not the one the toy line passes
local BEAMS = { { 31.8, 0, 0 }, { 0, 31.8, 90 }, { 0, -31.8, 90 } }

local function pennants(pen: Pen, stage: number)
	local finish = ({ "Carpet", "Neon", "Gold", "Gem", "Neon" })[stage]
	for b, beam in BEAMS do
		for i = 0, 6 do
			local color = if stage == 4 then Kit.prism(i / 7 + b * 0.2) else Kit.hex(PENNANTS[stage][i % 3 + 1])
			pen.put(at(beam[1], 22.35 - 0.4 * math.sin(i / 6 * math.pi), beam[2]) * CFrame.Angles(0, math.rad(beam[3]), 0) * at((i - 3) * 4.2, 0, 0), V(1.15, 1.15, 0.12), color, finish,
				{ rz = 45, move = "sway", phase = i / 7 })
		end
	end
end

-- `has` says whether a thing stands
function Decor.decor(pen: Pen, stage: number, has: (id: string) -> boolean)
	for _, spec in Decor.Rugs do
		if has(spec.thing) then
			rug(pen, stage, spec)
		end
	end
	if stage == 1 and Winter.enabled then
		return -- fir trees and fairy lights in their place (ArcadePieces/Winter)
	end
	for _, spot in LAMPS do
		lamp(pen, stage, spot[1], spot[2])
	end
	pennants(pen, stage)
end

return Decor
