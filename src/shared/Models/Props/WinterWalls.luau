-- What hangs on the hall's walls in winter: evergreen wreaths with a bow and lights.
local Frost = require(script.Parent.Frost)
local Kit = require(script.Parent.Kit)
local Winter = require(script.Parent.Parent.Parent.Winter)

local WinterWalls = {}

function WinterWalls.props(add: (string, string, { any }) -> (), fine: boolean)
	for n, bow in { { "winter_wreath_red", Winter.RED }, { "winter_wreath_gold", Winter.GOLD } } do
		local s = Kit.new()
		local roll = Frost.dice(110 + n)
		local cy, r = 3, 2.3
		local count = 12
		for i = 0, count - 1 do
			local a = i / count * math.pi * 2
			local deg = math.deg(a) + 90
			local x, y = math.cos(a) * r, cy + math.sin(a) * r
			s.box("Wreath", x, y, 0.45 + i % 2 * 0.03, 1.45, 0.95, 0.8, Winter.PINE[i % 3 + 1], { collide = false, rot = { 0, 0, deg } })
			for k = 1, if fine then 9 else 0 do
				local out = roll(-0.62, 0.62)
				local along = a + roll(-0.14, 0.14)
				local rr = r + out
				s.box("Needle", math.cos(along) * rr, cy + math.sin(along) * rr, 0.84 + k * 0.012, roll(0.55, 0.95), 0.2, 0.2, Winter.PINE[(i + k) % 3 + 1],
					{ collide = false, rot = { 0, roll(-20, 20), deg + (if out > 0 then -38 else 38) } })
			end
			if i % 2 == 0 then
				Frost.bulb(s, math.cos(a + 0.2) * (r + 0.1), cy + math.sin(a + 0.2) * (r + 0.1), 1.02, 0.3, i // 2)
			elseif i ~= 9 then
				for b = 0, if fine then 1 else 0 do
					s.box("Berry", x + b * 0.26 - 0.1, y + b * 0.16, 0.98, 0.27, 0.27, 0.27, { 232, 34, 48 }, Kit.SOFT)
				end
			end
			if math.sin(a) > 0.3 then -- snow lies on the upper half
				s.box("WreathSnow", x * 1.04, y + 0.46, 0.5, 1, 0.24, 0.72, Winter.SNOW[i % 2 + 1], { material = "Snow", collide = false, rot = { 0, 0, math.deg(a) - 90 } })
			end
		end
		for _, side in { -1, 1 } do
			s.box("Bow", side * 0.62, 0.86, 1.06, 1.1, 0.8, 0.3, bow[2] :: { number }, { collide = false, rot = { 0, 0, side * 18 } })
			s.box("BowTail", side * 0.42, 0.02, 1, 0.42, 1.3, 0.2, bow[2] :: { number }, { collide = false, rot = { 0, 0, side * 16 } })
		end
		s.box("BowKnot", 0, 0.82, 1.14, 0.5, 0.56, 0.42, if n == 1 then Winter.GOLD else Winter.RED, Kit.SOFT)
		add(bow[1] :: string, "Wreath", s.parts)
	end
end

return WinterWalls
