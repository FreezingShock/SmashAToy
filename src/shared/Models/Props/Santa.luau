-- A Santa hat and a knitted scarf in voxels: for the hall's characters and the statues
-- (server/WinterWear) and the toy under the Big Smash (Props/Center).
--
-- Measured in heads: the head is 1 wide and 1 tall round (0, 0, 0) and faces -Z.
local Winter = require(script.Parent.Parent.Parent.Winter)

local Santa = {}

export type Piece = { name: string, size: { number }, pos: { number }, rot: { number }?, color: { number }, material: string? }

local function box(name: string, x: number, y: number, z: number, w: number, h: number, d: number, color: { number }, lean: number?): Piece
	return { name = name, pos = { x, y, z }, size = { w, h, d }, rot = { 0, 0, lean or 0 }, color = color, material = "Fabric" }
end

-- the cone steps in as it rises, then flops over to one side
Santa.Hat = {
	box("Brim", 0, 0.49, 0, 1.24, 0.27, 1.24, Winter.WHITE),
	box("Felt", 0, 0.73, 0, 1.06, 0.26, 1.06, Winter.RED),
	box("Felt", 0.05, 0.95, 0.03, 0.84, 0.24, 0.84, Winter.RED, -6),
	box("Felt", 0.16, 1.13, 0.05, 0.62, 0.24, 0.6, Winter.RED, -20),
	box("Felt", 0.4, 1.2, 0.06, 0.46, 0.24, 0.4, Winter.RED, -48),
	box("Felt", 0.6, 1.03, 0.06, 0.3, 0.28, 0.28, Winter.RED, -10),
	box("Pompom", 0.63, 0.8, 0.06, 0.32, 0.32, 0.32, Winter.WHITE, 12),
} :: { Piece }

-- round the neck, with one end hanging down the front
function Santa.scarf(color: { number }): { Piece }
	return {
		box("Scarf", 0, -0.55, 0, 1.14, 0.24, 1.04, color),
		box("ScarfKnot", 0.24, -0.58, -0.55, 0.32, 0.28, 0.16, color, 8),
		box("ScarfEnd", 0.28, -1, -0.56, 0.28, 0.72, 0.12, color, 6),
		box("ScarfStripe", 0.29, -1.12, -0.565, 0.3, 0.1, 0.13, Winter.WHITE, 6),
		box("ScarfStripe", 0.31, -1.29, -0.565, 0.3, 0.08, 0.13, Winter.WHITE, 6),
	}
end

-- the hat drawn into a Kit model, `k` studs to a head; `anim` moves all of it as one
function Santa.draw(s: any, x: number, y: number, z: number, k: number, anim: any?)
	for _, p in Santa.Hat do
		s.box("Santa" .. p.name, x + p.pos[1] * k, y + p.pos[2] * k, z + p.pos[3] * k, p.size[1] * k, p.size[2] * k, p.size[3] * k, p.color,
			{ material = p.material, collide = false, rot = p.rot, anim = anim })
	end
end

return Santa
