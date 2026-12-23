-- The Toy Cannon before it is built: the machine under a striped cover on its own floor, the gun already
-- poking out, crates of parts and a notice that says what it is.
local Kit = require(script.Parent.Parent.Claws.Kit)

local Covered = {}

local NAVY, VIOLET = { 48, 40, 96 }, { 92, 70, 176 }
local ROPE, WOOD, PALE = { 214, 178, 120 }, { 150, 104, 70 }, { 196, 150, 104 }
local LOCK = { ".###.", "#...#", "#...#", "#####", "##.##", "#####" }

function Covered.draw(k: any)
	local box, span, cyl, neon = k.box, k.span, k.cyl, k.neon
	box("Plinth", 0, 0.14, 0.25, 13.6, 0.28, 14.2, Kit.Dark)
	for i = 0, 8 do
		box("Hazard", -5.6 + i * 1.4, 0.34, 6.9, 0.7, 0.12, 0.6, Kit.Gold)
	end
	-- the cover: broad stripes that step up toward the back, over the shape of the machine
	for i = 0, 8 do
		local x = (i - 4) * 1.4
		local color = if i % 2 == 0 then NAVY else VIOLET
		local out = 0.06 * (i % 2)
		span("Cover", x - 0.7, x + 0.7, 0.28, 4.6 + out, -6.8, 5.4 + out, color, { material = "Fabric" })
		span("Cover", x - 0.7, x + 0.7, 4.6 + out, 9 + out, -6.8, 0.4 + out, color, { material = "Fabric" })
		span("Cover", x - 0.7, x + 0.7, 9 + out, 13 + out, -6.8, -3.4 + out, color, { material = "Fabric" })
		-- its scalloped hem
		cyl("Hem", "z", x, 0.75, 5.5 + out, 0.16, 1.3, color, { material = "Fabric" })
	end
	-- ropes over it, and pegs
	k.sides(function(side)
		box("Rope", side * 4.2, 4.72, 3.06, 0.22, 0.16, 5.16, ROPE)
		box("Rope", side * 4.2, 2.57, 5.56, 0.22, 4.14, 0.16, ROPE)
		box("Rope", side * 4.2, 6.9, 0.56, 0.22, 4.2, 0.16, ROPE)
		box("Rope", side * 4.2, 11.1, -3.24, 0.22, 4, 0.16, ROPE)
		cyl("Peg", "y", side * 4.2, 0.5, 6.1, 0.9, 0.3, Kit.Steel, { material = "Metal" })
	end)
	-- the gun through a gap in the cover
	cyl("Gun", "z", 0, 6.1, 1.4, 2.6, 1.5, Kit.Steel, { material = "Metal", rot = nil })
	cyl("GunMouth", "z", 0, 6.1, 2.7, 0.5, 1.9, Kit.Gold, { material = "Metal" })
	cyl("GunBore", "z", 0, 6.1, 2.94, 0.06, 1.1, Kit.Pit)
	-- crates of parts
	for _, crate in { { -5.4, 6, 1.6 }, { 5.5, 6, 1.5 } } do
		box("Crate", crate[1], 0.28 + crate[3] / 2, crate[2], crate[3], crate[3], crate[3], WOOD, { material = "WoodPlanks" })
		box("CrateBand", crate[1], 0.28 + crate[3] / 2, crate[2], crate[3] + 0.08, 0.24, crate[3] + 0.08, PALE)
	end
	k.ball("Shot", -5.4, 2.2, 6, 0.7, Kit.Dark)
	-- the notice
	box("Notice", 0, 2.7, 5.72, 6.4, 3.2, 0.24, Kit.Gold, { material = "Metal" })
	box("NoticeBoard", 0, 2.7, 5.82, 6, 2.8, 0.2, Kit.Dark)
	box("NoticeTitle", 0.7, 3.4, 5.96, 4.3, 0.9, 0.1, Kit.Dark, { text = "TOY CANNON", textColor = Kit.Gold, font = "heading" })
	box("NoticeText", 0.7, 2.5, 5.96, 4.3, 0.6, 0.1, Kit.Dark, { text = "BUILD IT AT THE", textColor = Kit.White, font = "name" })
	box("NoticeText", 0.7, 1.95, 5.96, 4.3, 0.6, 0.1, Kit.Dark, { text = "BOARD NEXT TO IT", textColor = Kit.White, font = "name" })
	k.pixels("Lock", -2.15, 1.95, 5.98, 0.26, 0.14, LOCK, { ["#"] = Kit.Gold })
	for i = 0, 5 do
		neon("NoticeLamp", -2.5 + i, 4.42, 5.8, 0.24, 0.24, 0.2, if i % 2 == 0 then { 255, 236, 150 } else { 255, 120, 60 }, { anim = Kit.blink(i / 6, 1) })
	end
	box("PromptPoint", 0, 3, 8.4, 1, 1, 1, Kit.Dark, { transparency = 1, collide = false })
end

return Covered
