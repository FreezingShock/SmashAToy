-- Common, "Penny Pop": a plain corner-shop snack machine. Striped awning, crank knob,
-- wire coils and simple round capsules.
local Kit = require(script.Parent.Parent.VendingKit)

local WHITE = { 236, 238, 242 }
local GREY = { 190, 196, 204 }
local RED = { 222, 74, 74 }
local CAPS = { { 244, 110, 100 }, { 90, 170, 245 }, { 250, 205, 80 } }

return Kit.build({
	title = "PENNY POP",
	body = WHITE,
	trim = GREY,
	accent = { 255, 255, 255 },
	liner = { 96, 104, 124 },
	coils = true,
	item = function(spec, x, y, z, i)
		local color = CAPS[(i - 1) % #CAPS + 1]
		spec.ball("Capsule", x, y + 0.5, z, 1, color)
		spec.cyl("CapsuleBand", "y", x, y + 0.5, z, 0.14, 1.04, WHITE)
	end,
	crown = function(spec)
		spec.cyl("SignPole", "y", 0, 13.3, 0, 0.8, 0.3, GREY, { material = "Metal" })
		spec.cyl("SignCoin", "z", 0, 14.3, 0, 0.3, 1.8, { 255, 194, 58 }, { material = "Metal" })
		spec.box("SignCent", 0, 14.3, 0.2, 0.25, 1, 0.08, { 196, 140, 30 })
	end,
	exterior = function(spec)
		for i = 0, 7 do
			local x = -3.675 + i * 1.05
			spec.box("Awning", x, 10.95, 3.05, 1.05, 0.14, 1.1, if i % 2 == 0 then RED else WHITE, { rot = { 24, 0, 0 }, collide = false })
			spec.cyl("Scallop", "z", x, 10.66, 3.52, 0.12, 0.9, if i % 2 == 0 then RED else WHITE, Kit.pass)
		end
		spec.cyl("CrankPlate", "x", 4.1, 6.5, 0.6, 0.2, 1.4, GREY, { material = "Metal" })
		spec.box("CrankArm", 4.3, 6.5, 0.6, 0.2, 0.3, 1.1, { 34, 36, 48 })
		spec.ball("CrankKnob", 4.45, 6.5, 1.15, 0.55, RED)
	end,
	interior = function(spec)
		for i = -2, 2 do
			spec.box("LinerStripe", -0.9 + i * 1.1, 7.3, -1.97, 0.4, 6.6, 0.06, { 112, 122, 146 })
		end
	end,
})
