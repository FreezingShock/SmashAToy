-- What every Toy Drop machine shares: the board of pegs, the seven cups with their trapdoors, the shaft
-- under them and the chute, exactly where Config.Drop says. Rarity looks are drawn around it (Looks).
--
-- Parts the client moves or recolors are in groups: "Pegs" (Peg_row_column), "Cards" (Card1 to 7, the
-- boards behind the toys), "Doors" (Door1L, Door1R...) and "Chute". "Front" is hidden while playing.
local Config = require(script.Parent.Parent.Parent.Config)
local Intake = require(script.Parent.Parent.Intake)
local Kit = require(script.Parent.Parent.Claws.Kit)

local K = Config.Drop
local F, CUP = K.Floor, K.Step * 2
local CUPS, ROWS = 7, 8
local EDGE = CUPS * CUP / 2 -- inner side of the cabinet
local BOARD = -0.95 -- the face of the board
local FRONT, BACK = 0.95, -0.75 -- the cups and the shaft, front to back
local ROOF = 15.7

local Cabinet = {}

Cabinet.Roof = ROOF

local NEON, METAL = { material = "Neon" }, { material = "Metal" }

-- the same picture one cell bigger all round, for the edge behind it
local function rim(art: { string }): { string }
	local out = {}
	local function full(r: number, c: number): boolean
		return art[r] ~= nil and string.sub(art[r], c, c) == "#"
	end
	for r = 0, #art + 1 do
		local row = ""
		for c = 0, #art[1] + 1 do
			local near = false
			for dr = -1, 1 do
				for dc = -1, 1 do
					near = near or full(r + dr, c + dc)
				end
			end
			row ..= if near then "#" else "."
		end
		table.insert(out, row)
	end
	return out
end

-- `look`: name (on the marquee), ink, plate and frame colors for it, art (nine rows of nine), wall (a material),
-- extra (draws what only this rarity has)
function Cabinet.draw(k: any, look: any)
	local t, s = k.theme, k.stage
	local box, span, cyl, neon = k.box, k.span, k.cyl, k.neon
	local wall = { material = look.wall }
	local deep = Kit.mix(t.body, Kit.Pit, 0.45)

	-- plinth: low enough to walk onto, a step more at every stage
	local w, d = 13.4 + s * 0.6, 7.6 + s * 0.4
	box("Plinth", 0, 0.14, -3.7 + d / 2, w, 0.28, d, Kit.Dark)
	neon("PlinthGlow", 0, 0.2, -3.68 + d, w - 0.4, 0.12, 0.1, t.glow)
	if s >= 2 then
		box("Plinth", 0, 0.4, 0.1, w - 0.8, 0.24, 7.2, t.trim)
		k.sides(function(side)
			neon("PlinthGlow", side * (w / 2 - 0.37), 0.4, 0.1, 0.1, 0.12, 6.8, t.glow)
		end)
	else
		box("Under", 0, 0.38, -0.5, 12.2, 0.24, 6, Kit.Dark)
	end

	-- the base, hollow where the toys go down
	span("Base", -6.5, 6.5, 0.5, F - 0.5, FRONT, 2.6, t.body, wall)
	span("Base", -6.5, 6.5, 0.5, F - 0.5, -3.6, BACK, t.body, wall)
	k.sides(function(side)
		span("Base", math.min(side * EDGE, side * 6.5), math.max(side * EDGE, side * 6.5), 0.5, F - 0.5, BACK, FRONT, t.body, wall)
	end)
	span("Lip", -6.6, 6.6, F - 0.5, F, FRONT, 2.7, t.trim)
	span("Lip", -6.6, 6.6, F - 0.5, F, -3.7, BACK, t.floor)
	-- a dark strip before the cups, where their chances are shown
	box("ChanceStrip", 0, F + 0.02, 1.86, EDGE * 2, 0.06, 1.3, Kit.Dark, { collide = false })
	neon("ChanceEdge", 0, F + 0.03, 2.56, EDGE * 2, 0.07, 0.08, t.glow, { collide = false })
	neon("LipGlow", 0, F - 0.25, 2.74, 12.6, 0.16, 0.08, t.glow)

	-- the shaft under the cups: dark walls with rungs of light, as in the prize chamber it leads to
	span("ShaftBottom", -EDGE, EDGE, 0.52, 0.6, BACK, FRONT, Kit.Pit)
	span("ShaftWall", -EDGE, EDGE, 0.6, F - 0.24, BACK - 0.02, BACK + 0.06, Kit.Pit)
	span("ShaftWall", -EDGE, EDGE, 0.6, F - 0.24, FRONT - 0.06, FRONT + 0.02, Kit.Pit)
	for i, y in { 3.3, 2.4, 1.5 } do
		neon("ShaftRung", 0, y, BACK + 0.1, EDGE * 2, 0.1, 0.08, t.glow, { transparency = i * 0.2 - 0.1 })
		neon("ShaftRung", 0, y, FRONT - 0.1, EDGE * 2, 0.1, 0.08, t.glow, { transparency = i * 0.2 - 0.1 })
	end

	-- the cups: two doors for a floor, lit walls between them, and a board behind each toy
	for cup = 1, CUPS do
		local x = (cup - (CUPS + 1) / 2) * CUP
		local star = cup == 1 or cup == CUPS
		for _, side in { -1, 1 } do
			box(`Door{cup}{if side < 0 then "L" else "R"}`, x + side * CUP / 4, F - 0.12, (FRONT + BACK) / 2, CUP / 2 - 0.06, 0.2, FRONT - BACK - 0.16,
				t.trim, { group = "Doors", collide = false })
		end
		local name = "Card" .. cup
		local color = if star then { 150, 96, 20 } else Kit.mix(t.floor, Kit.Pit, 0.35)
		box(name, x, F + 0.95, BOARD + 0.14, CUP - 0.24, 1.8, 0.08, color, { group = "Cards", collide = false })
		neon(name, x, F + 1.88, BOARD + 0.16, CUP - 0.24, 0.1, 0.1, if star then Kit.Gold else t.glow, { group = "Cards", collide = false })
		if star then
			-- a star, so a trait is promised before it is read
			for _, turn in { 0, 45 } do
				neon(name, x, F + 1.35, BOARD + 0.2 + turn / 1500, 0.52, 0.52, 0.08, { 255, 224, 90 }, { group = "Cards", collide = false, rot = { 0, 0, turn } })
			end
		end
	end
	for i = 0, CUPS do
		local x = (i - CUPS / 2) * CUP
		box("CupWall", x, (F + K.Wall) / 2, 0.1, 0.16, K.Wall - F, 1.6, t.trim)
		neon("CupCap", x, K.Wall + 0.06, 0.12, 0.24, 0.12, 1.66, t.glow, { anim = Kit.blink(i / 8, 0.6) })
	end

	-- the cabinet behind the board, the board, and its big dim picture
	span("Back", -6.5, 6.5, F, ROOF, -3.6, -1.25, t.body, wall)
	span("Board", -EDGE - 0.2, EDGE + 0.2, F, ROOF, -1.25, BOARD, t.floor)
	k.pixels("BoardArt", 0, 6.75, BOARD, 0.88, 0.1, look.art, { ["#"] = Kit.mix(t.floor, t.trim, 0.2) })
	-- every second lane a shade lighter, so the eye can follow the capsule down to a cup
	for cup = 2, CUPS - 1, 2 do
		box("BoardLane", (cup - (CUPS + 1) / 2) * CUP, (K.Wall + ROOF) / 2, BOARD + 0.02, CUP - 0.1, ROOF - K.Wall, 0.04, Kit.mix(t.floor, t.trim, 0.1), { collide = false })
	end
	for i = 0, 9 do
		neon("BoardStar", ((i * 37) % 23) / 2 - 5.4, 6.8 + ((i * 53) % 17) / 2, BOARD + 0.02, 0.14, 0.14, 0.08, t.glow, { transparency = 0.45, anim = Kit.blink(i / 7, 0.4) })
	end
	k.sides(function(side)
		box("Post", side * 6.3, (F + ROOF) / 2, 0.15, 1.0, ROOF - F, 2.6, t.body, wall)
		box("PostTrim", side * 6.3, (F + ROOF) / 2, 1.5, 0.6, ROOF - F, 0.14, t.trim)
		-- lights that run up both posts
		for i = 0, 4 do
			neon("PostGlow", side * 6.3, F + 1.25 + i * 2.25, 1.6, 0.2, 2.05, 0.1, t.glow, { anim = Kit.blink(-i / 5, 0.8) })
		end
		for _, y in { F + 0.12, ROOF - 0.12 } do
			box("PostCap", side * 6.3, y, 0.2, 1.16, 0.24, 2.86, look.frame, if look.metal then METAL else nil)
		end
		for i = 0, 5 do
			box("SideStripe", side * 6.84, 5.4 + i * 1.8, 0, 0.1, 0.9, 2, if i % 2 == 0 then t.trim else deep)
		end
	end)

	-- a machine that glows yellow gets pale pegs, so its gold ones stand out
	local plain = if t.glow[1] > 200 and t.glow[2] > 200 then { 176, 226, 255 } else t.glow
	-- pegs, and bumpers on the walls in the rows that reach them
	for row = 1, ROWS do
		local y = K.LastRow + (ROWS - row) * K.Row
		for column = (row - 1) % 2, CUPS * 2 - 2, 2 do
			local x = (column - (CUPS - 1)) * K.Step
			if column == 0 or column == CUPS * 2 - 2 then
				local side = if column == 0 then -1 else 1
				box("Bumper", side * (EDGE - 0.12), y, 0.05, 0.4, 0.34, 1.5, t.trim)
				neon("BumperGlow", side * (EDGE - 0.36), y, 0.05, 0.1, 0.24, 1.4, t.glow)
			else
				cyl("PegStem", "z", x, y, -0.3, 1.2, 0.2, Kit.Steel, { material = "Metal", collide = false })
				cyl(`Peg_{row}_{column}`, "z", x, y, 0.42, 0.3, K.Peg, plain, { group = "Pegs", material = "Neon", collide = false })
			end
		end
	end

	-- the chute on its rail
	for _, z in { -0.5, 0.75 } do
		box("Rail", 0, ROOF - 0.18, z, EDGE * 2, 0.16, 0.16, Kit.Steel, METAL)
	end
	local loose = { group = "Chute", collide = false }
	box("ChuteTop", 0, K.Mouth + 0.62, 0.1, 1.6, 0.24, 1.5, look.frame, Kit.with(loose, if look.metal then METAL else nil))
	box("ChuteBody", 0, K.Mouth + 0.42, 0.1, 1.42, 0.2, 1.36, t.trim, loose)
	neon("ChuteGlow", 0, K.Mouth + 0.62, 0.88, 1.1, 0.12, 0.08, t.glow, loose)
	k.ball("ChuteLamp", 0, K.Mouth + 0.42, 0.82, 0.24, Kit.Gold, Kit.with(loose, { material = "Neon" }))
	k.sides(function(side)
		cyl("ChuteWheel", "z", side * 0.5, K.Mouth + 0.7, 0.96, 0.12, 0.34, Kit.Dark, loose)
		cyl("ChuteHub", "z", side * 0.5, K.Mouth + 0.7, 1.03, 0.06, 0.14, t.glow, loose)
		-- the jaws reach round the capsule: shoulder, arm and a lit tip
		box("ChuteJaw", side * 0.64, K.Mouth + 0.2, 0.1, 0.2, 0.5, 1.2, Kit.Steel, Kit.with(METAL, loose))
		box("ChuteJaw", side * 0.58, K.Mouth - 0.14, 0.1, 0.16, 0.36, 1.1, t.trim, loose)
		neon("ChuteTip", side * 0.55, K.Mouth - 0.36, 0.1, 0.22, 0.1, 1.14, t.glow, loose)
	end)

	box("GlassFront", 0, (F + ROOF) / 2, 1.4, EDGE * 2, ROOF - F, 0.08, Kit.Glass, { transparency = 0.9, group = "Front" })

	-- the desk: a lever, the big button and a tube of capsules
	span("DeskLeg", -4.6, 4.6, 0.5, 3.0, 2.6, 3.4, t.body, wall)
	span("Desk", -5.4, 5.4, 3.0, F - 0.55, 2.6, 4.4, deep, wall)
	span("DeskTop", -5.2, 5.2, F - 0.55, F - 0.45, 2.75, 4.25, Kit.Dark)
	neon("DeskEdge", 0, 3.3, 4.43, 10.4, 0.24, 0.1, t.glow)
	cyl("ButtonBase", "y", 0, F - 0.35, 3.5, 0.2, 1.6, if s == 1 then Kit.Steel else Kit.Gold, METAL)
	cyl("Button", "y", 0, F - 0.13, 3.5, 0.3, 1.2, Kit.Red, NEON)
	box("LeverBase", -3.4, F - 0.35, 3.5, 1.1, 0.2, 1, t.trim)
	box("Lever", -3.4, F + 0.2, 3.5, 0.2, 1, 0.2, Kit.Steel, { material = "Metal", rot = { 0, 0, 18 }, group = "Front" })
	k.ball("LeverKnob", -3.58, F + 0.74, 3.5, 0.5, Kit.Red, { group = "Front" })
	cyl("TubeBase", "y", 3.6, F - 0.35, 3.5, 0.2, 1.4, t.trim)
	cyl("Tube", "y", 3.6, F + 0.65, 3.5, 1.8, 1.1, Kit.Glass, { transparency = 0.75, group = "Front", collide = false })
	cyl("TubeCap", "y", 3.6, F + 1.62, 3.5, 0.16, 1.24, t.trim, { group = "Front" })
	-- an open funnel: the capsule a play costs goes in here (Intake) and lands on these two
	cyl("TubeFunnel", "y", 3.6, Intake.Tube.Y - 0.12, 3.5, 0.2, 1.5, Kit.Gold, { material = "Metal", group = "Front" })
	cyl("TubeGlow", "y", 3.6, Intake.Tube.Y - 0.03, 3.5, 0.06, 1.3, t.glow, { material = "Neon", group = "Front", collide = false })
	cyl("TubeMouth", "y", 3.6, Intake.Tube.Y, 3.5, 0.06, 1.1, Kit.Pit, { group = "Front", collide = false })
	for i, color in { t.trim, Kit.White } do
		k.ball("TubeCapsule", 3.6 + (i % 2) * 0.16 - 0.08, F - 0.02 + (i - 1) * 0.6, 3.5, 0.6, color, { group = "Front", collide = false })
	end

	-- the front of the base: the picture, the machine's stage, and running lights
	box("Emblem", 0, 1.8, 3.46, 2.4, 2.3, 0.16, t.trim)
	box("Emblem", 0, 1.8, 3.52, 2.1, 2, 0.16, Kit.Dark)
	k.pixels("EmblemPicture", 0, 0.95, 3.64, 0.19, 0.12, look.art, { ["#"] = { t.glow, NEON } })
	box("PlayPlate", -2.9, 1.9, 3.46, 1.9, 0.9, 0.14, Kit.Dark, { text = "1 CAPSULE", textColor = t.glow, font = "heading" })
	k.sides(function(side)
		box("Vent", side * 5.4, 1.75, 2.66, 1.3, 1.9, 0.14, Kit.Dark)
		k.ball("VentLamp", side * 5.4, 2.95, 2.62, 0.3, t.glow, { material = "Neon", collide = false, anim = Kit.blink(if side < 0 then 0 else 0.5, 1) })
		for i = 0, 2 do
			box("VentBar", side * 5.4, 1.2 + i * 0.55, 2.74, 1.1, 0.16, 0.12, t.trim)
		end
		neon("DeskStripe", side * 2.9, 0.85, 3.44, 2.2, 0.12, 0.1, t.glow)
	end)
	for i = 1, Kit.MaxStage do
		local lit = i <= s
		box("StagePip", 2.05 + (i - 1) * 0.85, 1.9, 3.46, 0.5, 0.5, 0.2, if lit then t.glow else Kit.Dark,
			{ rot = { 0, 0, 45 }, material = if lit then "Neon" else nil, anim = if lit then Kit.blink(i / 3, 0.7) else nil })
	end

	-- the roof and the marquee, ringed in bulbs that run round it
	span("Roof", -6.9, 6.9, ROOF, ROOF + 0.5, -3.7, 1.9, t.trim)
	span("MarqueeBox", -6.2, 6.2, ROOF + 0.5, ROOF + 2.9, -2.6, 1.5, deep)
	span("MarqueeCap", -6.6, 6.6, ROOF + 2.9, ROOF + 3.2, -2.9, 1.9, t.trim)
	local middle = ROOF + 1.7
	box("MarqueeFrame", 0, middle, 1.62, 11.8, 2.3, 0.24, look.frame, if look.metal then METAL else nil)
	box("Marquee", 0, middle, 1.76, 10.6, 1.6, 0.2, look.plate, { text = look.name, textColor = look.ink, font = "heading" })
	local lamps = 0
	local function bulb(x: number, y: number)
		lamps += 1
		k.ball("Bulb", x, y, 1.78, 0.26, if lamps % 2 == 0 then t.glow else { 255, 236, 150 },
			{ material = "Neon", collide = false, anim = Kit.blink(lamps % 3 / 3, 1.4) })
	end
	for i = 0, 10 do
		bulb(-5.4 + i * 1.08, middle + 0.97)
		bulb(-5.4 + i * 1.08, middle - 0.97)
	end
	for _, side in { -1, 1 } do
		bulb(side * 5.6, middle + 0.4)
		bulb(side * 5.6, middle - 0.4)
	end

	-- the picture again as the crown of the machine, bigger at each stage and turning from stage 2
	local cell = ({ 0.28, 0.32, 0.36 })[s]
	local turn = if s >= 2 then Kit.spin(0, -0.4, 32) else nil
	k.pixels("Topper", 0, ROOF + 3.2 + cell, -0.4, cell, cell * 2.2, look.art, { ["#"] = { t.glow, NEON } }, { anim = turn })
	k.pixels("TopperEdge", 0, ROOF + 3.2, -0.4, cell, cell * 1.2, rim(look.art), { ["#"] = t.trim }, { anim = turn })

	look.extra(k, s)

	box("PromptPoint", 0, 3, 5.4, 1, 1, 1, Kit.Dark, { transparency = 1, collide = false })
end

return Cabinet
