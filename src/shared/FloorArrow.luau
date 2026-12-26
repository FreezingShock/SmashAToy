-- One solid arrow lying on a floor: a shaft butted against a triangular head made of two
-- wedges, so it reads as a single shape. Pure data for the hall's props, the Arcade doors and
-- the belt. It points toward +Z and is centred on its own middle.
local FloorArrow = {}

export type Piece = { size: { number }, pos: { number }, rot: { number }, shape: string? }

-- `half` is half the head's width, `head` its length
function FloorArrow.pieces(shaftWidth: number, shaftLength: number, half: number, head: number, thick: number): { Piece }
	local base = (shaftLength - head) / 2 -- where the shaft meets the head
	return {
		{ size = { shaftWidth, thick, shaftLength }, pos = { 0, 0, base - shaftLength / 2 }, rot = { 0, 0, 0 } },
		-- a wedge's triangle is its side, so each is laid on that side
		{ size = { thick, half, head }, pos = { half / 2, 0, base + head / 2 }, rot = { 0, 180, 90 }, shape = "Wedge" },
		{ size = { thick, half, head }, pos = { -half / 2, 0, base + head / 2 }, rot = { 0, 180, -90 }, shape = "Wedge" },
	}
end

return FloorArrow
