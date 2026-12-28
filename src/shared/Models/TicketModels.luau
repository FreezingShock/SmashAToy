-- What each kind of ticket looks like standing on the ITEMS podium, in the pieces of ToolModels.
-- The front is towards -Z and the pieces stand on nothing, like GearModels.
local INK, DARK = { 40, 36, 66 }, { 92, 98, 124 }
local GOLD, CREAM, PINK, CYAN = { 255, 200, 56 }, { 255, 240, 200 }, { 255, 92, 190 }, { 80, 232, 255 }
local RED, WHITE = { 235, 64, 84 }, { 255, 255, 255 }

local TicketModels = {}

-- a stub standing on its long edge, 13 cubes by 7: an edge, a lighter middle, a perforated end, a bite
-- out of each side and a star
local STAR = { [5] = { { 7, 7 } }, [4] = { { 6, 8 } }, [3] = { { 4, 10 } }, [2] = { { 6, 8 } }, [1] = { { 5, 5 }, { 9, 9 } } }
local CUBE = 0.36
local function ticket(edge: { number }, middle: { number }, star: { number }): { any }
	local out = {}
	local function run(from: number, to: number, low: number, high: number, deep: number, color: { number })
		table.insert(out, { { (to - from + 1) * CUBE, (high - low + 1) * CUBE, deep }, { -((from + to) / 2 - 6) * CUBE, ((low + high) / 2 + 0.5) * CUBE, 0 }, color, "SmoothPlastic" })
	end
	run(1, 11, 0, 6, 0.4, edge)
	for _, x in { 0, 12 } do
		run(x, x, 0, 1, 0.4, edge)
		run(x, x, 5, 6, 0.4, edge)
	end
	run(4, 11, 1, 5, 0.5, middle)
	for y = 0, 6, 2 do
		run(2, 2, y, y, 0.5, INK)
	end
	for y, spans in STAR do
		for _, span in spans do
			run(span[1], span[2], y, y, 0.6, star)
		end
	end
	return out
end

local function capsule(): { any }
	return {
		{ { 2.4, 1.2, 2.4 }, { 0, 0.7, 0 }, PINK, "SmoothPlastic" },
		{ { 2.6, 0.3, 2.6 }, { 0, 1.45, 0 }, WHITE, "SmoothPlastic" },
		{ { 2.4, 1.2, 2.4 }, { 0, 2.2, 0 }, CYAN, "Glass" },
		{ { 0.8, 0.8, 0.8 }, { 0, 2.2, 0 }, GOLD, "Neon" },
		{ { 1.4, 0.35, 1.4 }, { 0, 2.95, 0 }, CYAN, "SmoothPlastic" },
	}
end

local function fuse(): { any }
	return {
		{ { 1.4, 2.4, 1.4 }, { 0, 1.3, 0 }, RED, "SmoothPlastic" },
		{ { 1.5, 0.35, 1.5 }, { 0, 0.6, 0 }, CREAM, "SmoothPlastic" },
		{ { 1.5, 0.35, 1.5 }, { 0, 2, 0 }, CREAM, "SmoothPlastic" },
		{ { 0.3, 0.8, 0.3 }, { 0, 2.9, 0 }, DARK, "SmoothPlastic" },
		{ { 0.3, 0.3, 0.8 }, { 0, 3.3, 0.25 }, DARK, "SmoothPlastic" },
		{ { 0.6, 0.6, 0.6 }, { 0, 3.45, 0.75 }, GOLD, "Neon" },
	}
end

TicketModels.List = {
	claw = function()
		return ticket({ 196, 40, 150 }, PINK, GOLD)
	end,
	capsule = capsule,
	fuse = fuse,
	worker = function()
		return ticket({ 30, 140, 190 }, CYAN, WHITE)
	end,
} :: { [string]: () -> { any } }

return TicketModels
