-- Benches.
local Kit = require(script.Parent.Kit)

return function(add: (string, string, { any }) -> ())
	-- the arcade bench: wooden slats between two console ends, with joystick-ball caps
	for _, bench in { { "bench_arcade_aqua", Kit.AQUA, Kit.PINK }, { "bench_arcade_pink", Kit.PINK, Kit.YELLOW }, { "bench_arcade_gold", Kit.GOLD, Kit.AQUA } } do
		local s = Kit.new()
		local trim, button = bench[2] :: { number }, bench[3] :: { number }
		for i = -1, 1 do
			s.box("Slat", 0, 1.75, i * 0.85 + 0.15, 8.4, 0.35, 0.72, Kit.WOOD, Kit.WOODEN)
		end
		for i = 0, 1 do
			s.box("Back", 0, 2.75 + i * 0.95, -1.45 - i * 0.18, 8.4, 0.72, 0.3, Kit.WOOD, { material = "WoodPlanks", rot = { -11, 0, 0 } })
		end
		for _, side in { -1, 1 } do
			local x = side * 4.55
			s.box("End", x, 1.2, 0, 0.7, 2.4, 3.4, Kit.DARK)
			s.box("EndBack", x, 3, -1.45, 0.7, 2.2, 0.6, Kit.DARK)
			s.box("Arm", x, 2.55, 0.2, 0.9, 0.3, 3.2, trim)
			s.box("Stripe", x + side * 0.37, 1.3, 0, 0.08, 0.3, 3, trim, Kit.NEON)
			s.ball("Knob", x, 3.05, 1.45, 0.9, button, Kit.SOFT)
			s.cyl("Button", "x", x + side * 0.42, 1.9, -0.5, 0.16, 0.6, button, Kit.SOFT)
			s.cyl("Button", "x", x + side * 0.42, 1.9, 0.6, 0.16, 0.6, Kit.WHITE, Kit.SOFT)
		end
		s.box("Underglow", 0, 0.16, 0, 8.4, 0.14, 2.4, trim, Kit.NEON)
		s.box("Beam", 0, 1.35, 0.2, 8.4, 0.3, 0.5, Kit.DARK)
		add(bench[1] :: string, "Arcade bench", s.parts)
	end

	-- a backless booth seat in fat cushions
	for _, stool in { { "bench_cushion_berry", Kit.PINK, Kit.PLUM }, { "bench_cushion_sea", Kit.AQUA, Kit.BLUE } } do
		local s = Kit.new()
		s.box("Base", 0, 0.65, 0, 9, 1.1, 2.8, Kit.DARK)
		s.box("Glow", 0, 0.12, 0, 9.2, 0.14, 3, stool[2] :: { number }, Kit.NEON)
		for i = -1, 1 do
			local color = (if i == 0 then stool[3] else stool[2]) :: { number }
			s.box("Cushion", i * 3.05, 1.55, 0, 2.95, 0.8, 3, color, Kit.FABRIC)
			s.box("Tuft", i * 3.05, 1.98, 0, 0.45, 0.14, 0.45, Kit.WHITE, Kit.SOFT)
		end
		add(stool[1] :: string, "Cushion bench", s.parts)
	end
end
