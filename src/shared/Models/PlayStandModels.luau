-- The stands beside the toy machines (shared/PlayStands) as one rarity's: `parts("capsules", "Epic")`.
-- They wear their machine's colors, wall and picture, and each has a shape of its own: a ticket booth,
-- a capsule dispenser, a rocket crate. What is in the group "Deck" floats over the foot and bobs
-- (client/PlayStand); the plays are piled on it at `Top`, in front of everything drawn here.
local Kit = require(script.Parent.Claws.Kit)
local Cannons = require(script.Parent.Cannons.Looks)
local Drops = require(script.Parent.Drops.Looks)
local PlayStands = require(script.Parent.Parent.PlayStands)

local Models = {}

Models.Top = 3 -- where the pile starts
Models.High = 8.7 -- clear of the picture on top, bobbing included
local TOP, BACK = Models.Top, -1.5
local WIDE = 3.6
local NEON, METAL = { material = "Neon" }, { material = "Metal" }
local INK = { 24, 16, 46 }

type Draw = (k: any, box: any, deck: { [string]: any }, look: any) -> ()

local function deckOf(extra: { [string]: any }?): { [string]: any }
	return Kit.with({ group = "Deck", collide = false }, extra)
end

local shapes: { [string]: Draw } = {
	-- a ticket booth: a striped awning on two posts, with its valance scalloped
	tickets = function(k, box, deck)
		local t = k.theme
		k.sides(function(side)
			box("Post", side * 1.55, 4.85, BACK, 0.3, 3.7, 0.3, Kit.Gold, Kit.with(deck, METAL))
		end)
		for i = 0, 5 do
			local x, color = (i - 2.5) * 0.66, if i % 2 == 0 then t.trim else Kit.White
			box("Awning", x, 6.72, BACK + 0.62, 0.66, 0.16, 1.75, color, Kit.with(deck, { rot = { 14, 0, 0 } }))
			box("Valance", x, 6.3 - (i % 2) * 0.04, BACK + 1.47, 0.62, 0.34, 0.1, color, deck)
		end
	end,
	-- a dispenser: a glass tube of capsules on each side under a cap with a lamp
	capsules = function(k, box, deck)
		local t = k.theme
		local colors = { t.trim, Kit.White, t.glow, Kit.Gold }
		k.sides(function(side)
			local x = side * 1.4
			k.cyl("TubeFoot", "y", x, 3.12, BACK, 0.24, 0.86, t.trim, deck)
			k.cyl("Tube", "y", x, 4.75, BACK, 3.1, 0.72, Kit.Glass, Kit.with(deck, { transparency = 0.78 }))
			for i = 0, 4 do
				k.ball("TubeCapsule", x, 3.55 + i * 0.56, BACK, 0.54, colors[(i + (if side > 0 then 2 else 0)) % 4 + 1], deck)
			end
			k.cyl("TubeCap", "y", x, 6.36, BACK, 0.24, 0.92, t.trim, deck)
			k.ball("TubeLamp", x, 6.72, BACK, 0.5, t.glow, Kit.with(deck, { material = "Neon", anim = Kit.blink(if side > 0 then 0.5 else 0, 1) }))
		end)
	end,
	-- a crate of fireworks: planks round the deck, and a big stick on each side with its fuse lit
	fuses = function(k, box, deck)
		local t = k.theme
		k.sides(function(side)
			local x = side * 1.4
			k.cyl("Stick", "y", x, 4.55, BACK, 3.1, 0.72, Kit.Red, deck)
			for _, y in { 3.5, 5.6 } do
				k.cyl("StickBand", "y", x, y, BACK, 0.26, 0.8, { 255, 240, 200 }, deck)
			end
			k.cyl("StickWick", "y", x, 6.35, BACK, 0.5, 0.16, Kit.Dark, deck)
			k.ball("StickSpark", x, 6.72, BACK, 0.42, t.glow, Kit.with(deck, { material = "Neon", anim = Kit.blink(if side > 0 then 0.4 else 0, 2) }))
			box("Plank", side * 1.72, 3.2, 0.1, 0.14, 0.4, 3, { 150, 96, 56 }, Kit.with(deck, { material = "Wood" }))
		end)
		box("Plank", 0, 3.2, 1.7, WIDE - 0.1, 0.4, 0.14, { 150, 96, 56 }, Kit.with(deck, { material = "Wood" }))
	end,
}

local built: { [string]: { any } } = {}

function Models.parts(id: string, rarity: string): { any }
	local key = id .. rarity
	if built[key] then
		return built[key]
	end
	local stand = PlayStands.get(id)
	local look = if id == "fuses" then Cannons[rarity] else Drops[rarity]
	local k = Kit.new(rarity, 1, true)
	local t, box, neon = k.theme, k.box, k.neon
	local wall = { material = look.wall }
	local deck = deckOf()

	-- the foot, with the name of what is on it, and the light it floats on
	box("Foot", 0, 0.16, 0, WIDE, 0.32, WIDE, Kit.Dark)
	neon("FootGlow", 0, 0.38, 0, WIDE - 0.3, 0.12, WIDE - 0.3, t.glow, { collide = false })
	box("Body", 0, 1.12, 0, WIDE - 0.7, 1.36, WIDE - 0.7, t.body, wall)
	box("BodyTop", 0, 1.88, 0, WIDE - 0.4, 0.16, WIDE - 0.4, t.trim)
	neon("Lift", 0, 2.02, 0, 1.9, 0.12, 1.9, t.glow, { collide = false })
	box("Plate", 0, 1.12, WIDE / 2 - 0.3, WIDE - 0.5, 0.92, 0.14, Kit.Dark, { text = stand.plate, textColor = t.glow, font = "heading" })
	-- the deck never moves for the server, and nobody stands on something that bobs
	box("Solid", 0, 2.5, 0, WIDE - 0.2, 1, WIDE - 0.2, Kit.Dark, { transparency = 1 })

	box("Tray", 0, TOP - 0.2, 0, WIDE, 0.4, WIDE, Kit.mix(t.body, Kit.Pit, 0.45), deck)
	box("TrayTop", 0, TOP - 0.02, 0, WIDE - 0.3, 0.08, WIDE - 0.3, Kit.Dark, deck)
	neon("TrayGlow", 0, TOP - 0.46, 0, WIDE - 0.7, 0.12, WIDE - 0.7, t.glow, deck)
	k.sides(function(side)
		box("TrayEdge", side * WIDE / 2, TOP - 0.2, 0, 0.12, 0.2, WIDE + 0.12, t.trim, deck)
		box("TrayEdge", 0, TOP - 0.2, side * WIDE / 2, WIDE - 0.12, 0.2, 0.12, t.trim, deck)
	end)

	-- the board behind the pile and the machine's own picture over it, ringed in running lights
	box("Board", 0, 4.75, BACK - 0.1, 2.2, 3.3, 0.16, Kit.mix(t.floor, Kit.Pit, 0.25), deckOf(wall))
	k.cyl("Crest", "z", 0, 7.35, BACK, 0.24, 1.9, t.trim, deck)
	k.cyl("CrestFace", "z", 0, 7.35, BACK + 0.08, 0.24, 1.62, INK, deck)
	k.pixels("CrestPicture", 0, 6.78, BACK + 0.24, 0.125, 0.12, look.art, { ["#"] = { t.glow, NEON } }, deck)
	for i = 0, 7 do
		local a = (i + 0.5) / 8 * math.pi * 2
		k.ball("CrestBulb", math.cos(a) * 0.9, 7.35 + math.sin(a) * 0.9, BACK + 0.14, 0.17, if i % 2 == 0 then t.glow else { 255, 236, 150 },
			deckOf({ material = "Neon", anim = Kit.blink(i / 4, 1.4) }))
	end
	shapes[id](k, box, deck, look)

	built[key] = k.parts
	return k.parts
end

return Models
