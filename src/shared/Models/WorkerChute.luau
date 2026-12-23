-- The Worker Chute: a glass wind tower with six floors of trapdoors, fans up both sides and a pipe at the
-- bottom that new workers dive into. One look for everybody; it is not upgraded.
--
-- The rows stand where Config.Chute says. The client hides "Slats" (the doors on show) and "Front" (the
-- glass) while someone rides, and draws the real doors of each floor itself (client/ChuteGame).
local Config = require(script.Parent.Parent.Config)
local Kit = require(script.Parent.Claws.Kit)
local WorkerRoll = require(script.Parent.Parent.WorkerRoll)

local K = Config.Chute
local HALF = K.Half
local LOW = K.Top - (K.Floors - 1) * K.Step -- the last row of doors
local ROOF = K.Top + 2.7
local BACK, FRONT = -1.25, 1.35 -- the wind tunnel, back to front
local PIPE = 1.25 -- half the mouth of the pipe

local BODY, DEEP, TRIM, GLOW = { 40, 54, 98 }, { 26, 34, 68 }, { 255, 190, 46 }, { 116, 255, 206 }
local NEON, METAL = { material = "Neon" }, { material = "Metal" }

-- a hard hat over a grin
local HAT = {
	"...yyyy...",
	"..yywwyy..",
	".yyywwyyy.",
	".yyywwyyy.",
	"yyyyyyyyyy",
	".ffffffff.",
	".fkffffkf.",
	".ffffffff.",
	".ffkkkkff.",
	"..ffffff..",
}
-- an arrow down, on the back wall between the rows
local ARROW = { "#...#", "##.##", ".###.", "..#.." }

local Chute = {}

Chute.Required = { "PromptPoint", "PipeMouth" }

local built: { any }? = nil

local function draw(k: any)
	local box, span, cyl, neon = k.box, k.span, k.cyl, k.neon

	-- plinth, low enough to walk onto
	box("Plinth", 0, 0.14, 0.1, 13.2, 0.28, 8, Kit.Dark)
	neon("PlinthGlow", 0, 0.2, 4.12, 12.8, 0.12, 0.1, GLOW)
	box("Plinth", 0, 0.4, -0.1, 12.4, 0.24, 7.2, TRIM)

	-- the base with the pipe going down through it
	span("Base", -5.9, 5.9, 0.5, 2.5, PIPE + 0.25, 2.9, BODY)
	span("Base", -5.9, 5.9, 0.5, 2.5, -3.6, -PIPE - 0.25, BODY)
	k.sides(function(side)
		span("Base", math.min(side * (PIPE + 0.25), side * 5.9), math.max(side * (PIPE + 0.25), side * 5.9), 0.5, 2.5, -PIPE - 0.25, PIPE + 0.25, BODY)
	end)
	span("BaseLip", -6.05, 6.05, 2.5, 2.8, FRONT + 0.1, 3.05, TRIM)
	neon("BaseGlow", 0, 2.65, 3.1, 11.8, 0.12, 0.08, GLOW)
	-- hazard stripes along the front of it
	for i = 0, 10 do
		box("Hazard", -5.35 + i * 1.07, 0.95, 2.95, 0.5, 0.62, 0.1, if i % 2 == 0 then TRIM else Kit.Dark, { collide = false })
	end
	box("PlayPlate", -3.5, 1.85, 2.98, 3.4, 0.86, 0.14, Kit.Dark, { text = "1 TICKET", textColor = GLOW, font = "heading" })
	box("PlayPlate", 3.5, 1.85, 2.98, 3.4, 0.86, 0.14, Kit.Dark, { text = "NOW HIRING", textColor = TRIM, font = "heading" })

	-- the funnel and the pipe under the last floor: dark inside, with rings of light going down
	span("PipeBottom", -PIPE, PIPE, 0.52, 0.6, -PIPE, PIPE, Kit.Pit)
	k.sides(function(side)
		span("PipeWall", side * (PIPE + 0.12) - 0.13, side * (PIPE + 0.12) + 0.13, 0.6, 2.86, -PIPE, PIPE, Kit.Pit)
		span("PipeWall", -PIPE, PIPE, 0.6, 2.86, side * (PIPE + 0.12) - 0.13, side * (PIPE + 0.12) + 0.13, Kit.Pit)
		-- the slope toward the mouth
		local x0, x1 = PIPE + 0.1, HALF + 0.05
		local rise = LOW - 0.55 - 2.9
		box("Funnel", side * (x0 + x1) / 2, 2.9 + rise / 2, 0.05, math.sqrt((x1 - x0) ^ 2 + rise ^ 2), 0.2, FRONT - BACK, DEEP,
			{ rot = { 0, 0, side * math.deg(math.atan2(rise, x1 - x0)) }, collide = false })
		for i = 1, 3 do
			local t = i / 4
			neon("FunnelGlow", side * (x0 + (x1 - x0) * t), 2.98 + rise * t, 0.05, 0.16, 0.12, FRONT - BACK - 0.2, GLOW,
				{ collide = false, anim = Kit.blink(t, 1.1) })
		end
	end)
	for i, y in { 2.88, 2.1, 1.3 } do
		local clear = (i - 1) * 0.25
		k.sides(function(side)
			neon(if i == 1 then "PipeMouth" else "PipeRing", side * PIPE, y, 0, 0.14, 0.14, PIPE * 2 + 0.14, GLOW, { transparency = clear, collide = false })
			neon("PipeRing", 0, y, side * PIPE, PIPE * 2, 0.14, 0.14, GLOW, { transparency = clear, collide = false })
		end)
	end

	-- the wind tunnel: back wall with arrows pointing down, a rail at every floor
	span("Back", -5.9, 5.9, 2.5, ROOF, -3.6, BACK - 0.12, BODY)
	span("Board", -HALF - 0.1, HALF + 0.1, 2.5, ROOF, BACK - 0.12, BACK, DEEP)
	for i = 0, K.Floors - 1 do
		local y = K.Top - i * K.Step
		neon("FloorRail", 0, y - 0.16, BACK + 0.04, HALF * 2, 0.1, 0.08, GLOW, { transparency = 0.25, collide = false, anim = Kit.blink(i / K.Floors, 0.8) })
		for column = -1, 1 do
			k.pixels("Arrow", column * 2.4, y + 0.55, BACK + 0.03, 0.2, 0.06, ARROW, { ["#"] = Kit.mix(DEEP, GLOW, 0.22) }, { collide = false })
		end
		-- the doors on show, one of each kind in turn
		local ids = { "coffee", "star", "coffee", "up", "coffee", "spark", "star", "coffee" }
		for n = 1, 8 do
			local wide = HALF * 2 / 8
			local info = WorkerRoll.DoorInfo[ids[(n + i * 3 - 1) % 8 + 1]]
			box("Slat", -HALF + (n - 0.5) * wide, y, 0.05, wide - 0.1, 0.18, FRONT - BACK - 0.3, info.color, { group = "Slats", collide = false })
		end
	end

	-- the posts, each with three fans
	k.sides(function(side)
		box("Post", side * 4.95, (2.8 + ROOF) / 2, 0.05, 1.9, ROOF - 2.8, 2.7, BODY)
		neon("PostEdge", side * 4.03, (2.8 + ROOF) / 2, 1.42, 0.1, ROOF - 2.8, 0.1, GLOW)
		box("PostSide", side * 5.93, (2.8 + ROOF) / 2, 0.05, 0.12, ROOF - 3.6, 1.6, TRIM)
		for i = 0, 2 do
			local x, y = side * 4.98, 5.4 + i * 4.75
			cyl("FanRing", "z", x, y, 1.43, 0.24, 1.8, TRIM, METAL)
			cyl("FanWell", "z", x, y, 1.5, 0.2, 1.5, Kit.Pit)
			for blade = 0, 1 do
				box("FanBlade", x, y, 1.62, 1.3, 0.3, 0.08, GLOW, { rot = { 0, 0, blade * 90 }, collide = false, anim = Kit.roll(x, y, side * 260) })
			end
			cyl("FanHub", "z", x, y, 1.68, 0.12, 0.42, Kit.White, { collide = false })
			for bolt = 0, 1 do
				k.ball("PostLamp", x, y + 1.6 + bolt * 0.75, 1.44, 0.34, if bolt == 0 then TRIM else GLOW,
					{ material = "Neon", collide = false, anim = Kit.blink((i * 2 + bolt) / 6, 1) })
			end
		end
	end)

	-- not the Glass material: Roblox leaves out labels and particles seen through that
	box("GlassFront", 0, (2.8 + ROOF) / 2, FRONT + 0.08, HALF * 2, ROOF - 2.8, 0.08, Kit.Glass, { transparency = 0.88, group = "Front" })
	for i, wide in { 0.5, 0.18 } do
		box("GlassShine", 1.2 + i * 0.62, 12, FRONT + 0.16, wide, 7, 0.04, Kit.White, { transparency = 0.86, collide = false, group = "Front", rot = { 0, 0, -24 } })
	end

	-- the roof, two pipes that new workers arrive through, and the sign
	span("Roof", -6.2, 6.2, ROOF, ROOF + 0.45, -3.7, 1.75, TRIM)
	neon("RoofLight", 0, ROOF - 0.08, 0.1, HALF * 1.6, 0.1, 0.4, Kit.White, { light = 13, collide = false })
	k.sides(function(side)
		cyl("AirPipe", "y", side * 4.6, ROOF + 1.3, -2.3, 1.8, 1.7, BODY)
		cyl("AirPipeBand", "y", side * 4.6, ROOF + 1.1, -2.3, 0.3, 1.95, TRIM)
		cyl("AirPipeRim", "y", side * 4.6, ROOF + 2.2, -2.3, 0.3, 2.05, GLOW, NEON)
	end)
	span("SignBox", -5.4, 5.4, ROOF + 0.45, ROOF + 2.55, -1, 1.35, DEEP)
	box("SignFrame", 0, ROOF + 1.5, 1.45, 11, 2.2, 0.22, TRIM)
	box("Sign", 0, ROOF + 1.5, 1.6, 10.2, 1.55, 0.2, Kit.Dark, { text = "WORKER CHUTE", textColor = GLOW, font = "heading" })
	for i = 0, 9 do
		for _, up in { -1, 1 } do
			k.ball("SignBulb", -4.95 + i * 1.1, ROOF + 1.5 + up * 0.93, 1.62, 0.24, if (i + up) % 2 == 0 then GLOW else { 255, 236, 150 },
				{ material = "Neon", collide = false, anim = Kit.blink(i % 3 / 3, 1.4) })
		end
	end
	-- the face of the machine, in front of the base
	box("Emblem", 0, 1.75, 3.0, 2.5, 2.4, 0.2, TRIM)
	box("Emblem", 0, 1.75, 3.08, 2.2, 2.1, 0.2, Kit.Dark)
	k.pixels("EmblemPicture", 0, 0.8, 3.24, 0.19, 0.14, HAT, { y = { TRIM, NEON }, w = Kit.White, f = { 255, 214, 168 }, k = Kit.Dark }, { collide = false })

	box("PromptPoint", 0, 3, 5, 1, 1, 1, Kit.Dark, { transparency = 1, collide = false })
end

function Chute.parts(): { any }
	local parts = built
	if not parts then
		local k = Kit.new("Rare", 1, true)
		draw(k)
		parts = k.parts
		built = parts
	end
	return parts :: any
end

return Chute
