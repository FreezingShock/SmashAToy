-- The eleven timed rewards (shared/Rewards) as models: loose coins, stacks, a crate, a truck, then a chest for
-- every rarity and the Prismatic Chest of the seventh day (shared/Daily). In the pieces of ToolModels, with the front towards -Z and the feet at y 0.
--   RewardModels.get("royal") -> { parts, hinge }
-- Pieces with `lid` turn about the hinge when it opens; the rest stands still. `heap` marks the coins and
-- gems that are only seen once it is open.
local Rarity = require(script.Parent.Parent.Rarity)

local RewardModels = {}

export type Hinge = { at: { number }, axis: "x" | "z", open: number } -- degrees it turns through
export type Model = { parts: { any }, hinge: Hinge? }

type Color = { number }

local GOLD, AMBER, PALE = { 255, 200, 52 }, { 226, 146, 24 }, { 255, 234, 140 }
local INK, WHITE = { 38, 32, 60 }, { 250, 250, 255 }
-- the seven colors of the Prismatic Chest, in the order of a rainbow
local PRISM = { { 255, 78, 98 }, { 255, 152, 52 }, { 255, 226, 70 }, { 96, 255, 120 }, { 70, 232, 255 }, { 92, 130, 255 }, { 214, 104, 255 } }
local GEMS = { { 255, 72, 110 }, { 64, 214, 255 }, { 120, 255, 120 }, { 206, 110, 255 } }

local function mix(a: Color, b: Color, share: number): Color
	return { a[1] + (b[1] - a[1]) * share, a[2] + (b[2] - a[2]) * share, a[3] + (b[3] - a[3]) * share }
end

-- the same jumble every time
local function jumble(seed: number): (from: number, to: number) -> number
	local at = seed
	return function(from, to)
		at = (at * 1103 + 12345) % 65536
		return from + (to - from) * at / 65536
	end
end

local function builder(): any
	local out: { any } = {}
	local mark: string? = nil
	local kit: any = { parts = out }
	function kit.box(w: number, h: number, d: number, x: number, y: number, z: number, color: Color, look: { [string]: any }?)
		local part: any = { { w, h, d }, { x, y, z }, color, if look and look.neon then "Neon" else "SmoothPlastic", look and look.shape }
		part.rot = look and look.rot
		if mark then
			part[mark] = true
		end
		table.insert(out, part)
	end
	-- everything `fn` makes belongs to the lid, or to the heap
	function kit.as(name: string, fn: () -> ())
		mark = name
		fn()
		mark = nil
	end
	-- a coin lying down, or turned; `turn` tilts it, `up` stands it on its edge
	function kit.coin(x: number, y: number, z: number, size: number, tone: Color?, tilt: number?, turn: number?)
		local color = tone or GOLD
		local cf = CFrame.Angles(0, math.rad(turn or 0), 0) * CFrame.Angles(math.rad(tilt or 0), 0, 0) * CFrame.Angles(0, 0, math.rad(90))
		local rx, ry, rz = cf:ToEulerAnglesXYZ()
		local rot = { math.deg(rx), math.deg(ry), math.deg(rz) }
		kit.box(size * 0.2, size, size, x, y, z, color, { shape = "Cylinder", rot = rot })
		kit.box(size * 0.24, size * 0.7, size * 0.7, x, y, z, mix(color, AMBER, 0.55), { shape = "Cylinder", rot = rot })
		-- the star of the game's coin: two squares, one turned
		kit.box(size * 0.28, size * 0.36, size * 0.36, x, y, z, PALE, { rot = rot })
		rx, ry, rz = (cf * CFrame.Angles(math.rad(45), 0, 0)):ToEulerAnglesXYZ()
		kit.box(size * 0.28, size * 0.36, size * 0.36, x, y, z, PALE, { rot = { math.deg(rx), math.deg(ry), math.deg(rz) } })
	end
	function kit.gem(x: number, y: number, z: number, size: number, color: Color)
		kit.box(size, size, size, x, y, z, color, { rot = { 45, 35, 0 } })
		kit.box(size * 0.6, size * 0.6, size * 1.05, x, y, z, mix(color, WHITE, 0.55), { rot = { 45, 35, 0 }, neon = true })
	end
	return kit
end

-- coins piled over a rectangle, higher in the middle, with a few gems
local function pile(kit: any, seed: number, w: number, d: number, y: number, high: number, coins: number, gems: number)
	local rnd = jumble(seed)
	kit.box(w * 0.96, high * 0.35, d * 0.96, 0, y + high * 0.1, 0, AMBER)
	kit.box(w * 0.66, high * 0.4, d * 0.62, 0, y + high * 0.42, 0, mix(GOLD, AMBER, 0.6))
	for i = 1, coins do
		local x, z = rnd(-0.44, 0.44), rnd(-0.42, 0.42)
		local rise = 1 - (math.abs(x) * 1.5) ^ 2 - (math.abs(z) * 1.4) ^ 2
		kit.coin(x * w, y + high * math.max(0.2, 0.28 + rise * 0.55), z * d, rnd(0.56, 0.74), if i % 3 == 0 then PALE elseif i % 3 == 1 then GOLD else { 255, 178, 40 }, rnd(-38, 38), rnd(0, 180))
	end
	for i = 1, gems do
		kit.gem(rnd(-0.36, 0.36) * w, y + high * rnd(0.72, 0.95), rnd(-0.4, 0.1) * d, rnd(0.3, 0.42), GEMS[i % #GEMS + 1])
	end
end

-- coins ---------------------------------------------------------------------------------------------

local function change(): Model
	local kit = builder()
	for i, at in { { -1.3, 0.5, 0 }, { -0.35, -0.75, 20 }, { 0.85, -0.45, 70 }, { 1.45, 0.65, 40 }, { 0.2, 0.75, 10 }, { -1.55, -0.6, 55 } } do
		kit.coin(at[1], 0.13, at[2], 1.25, if i % 2 == 0 then GOLD else { 255, 182, 44 }, 0, at[3])
	end
	kit.coin(-0.75, 0.42, -0.1, 1.25, PALE, 14, 30)
	kit.coin(0.75, 0.42, 0.2, 1.25, GOLD, -12, 100)
	-- one on its edge, leaning on the others
	kit.coin(0, 1, 0.15, 1.5, GOLD, 78, 0)
	return { parts = kit.parts }
end

local function stacks(): Model
	local kit = builder()
	local rnd = jumble(11)
	for i, stack in { { -1.35, 0.55, 6 }, { 0, 0.75, 10 }, { 1.35, 0.5, 7 }, { -0.75, -0.65, 4 }, { 0.75, -0.7, 3 } } do
		for level = 1, stack[3] do
			kit.coin(stack[1] + rnd(-0.06, 0.06), level * 0.27 - 0.12, stack[2] + rnd(-0.06, 0.06), 1.25,
				if (level + i) % 3 == 0 then PALE elseif (level + i) % 3 == 1 then GOLD else { 255, 178, 40 }, 0, rnd(0, 90))
		end
	end
	kit.coin(1.95, 0.55, -0.7, 1.15, GOLD, 62, -30)
	return { parts = kit.parts }
end

local function crate(): Model
	local kit = builder()
	local wood, dark, pale, iron = { 196, 132, 72 }, { 140, 86, 44 }, { 224, 166, 100 }, { 112, 116, 140 }
	local W, D, H = 3.8, 2.9, 2.2
	kit.box(W - 0.3, 0.3, D - 0.3, 0, 0.3, 0, dark)
	for _, side in { -1, 1 } do
		for row = 0, 2 do
			local tone = if row % 2 == 0 then wood else pale
			kit.box(W, 0.6, 0.24, 0, 0.5 + row * 0.69, side * (D / 2 - 0.1), tone)
			kit.box(0.24, 0.6, D - 0.3, side * (W / 2 - 0.1), 0.5 + row * 0.69, 0, tone)
		end
		for _, x in { -1, 1 } do
			kit.box(0.44, H + 0.15, 0.44, x * (W / 2 - 0.08), H / 2 + 0.12, side * (D / 2 - 0.05), dark)
			for _, y in { 0.35, H - 0.1 } do
				kit.box(0.5, 0.24, 0.5, x * (W / 2 - 0.08), y, side * (D / 2 - 0.05), iron)
				kit.box(0.14, 0.14, 0.56, x * (W / 2 - 0.08), y, side * (D / 2 - 0.05), WHITE)
			end
		end
	end
	-- a coin painted on the front, on a slanted plank
	kit.box(W * 0.95, 0.42, 0.14, 0, 1.2, -D / 2 - 0.1, dark, { rot = { 0, 0, 28 } })
	kit.box(0.16, 1.25, 1.25, 0, 1.2, -D / 2 - 0.2, GOLD, { shape = "Cylinder", rot = { 0, 90, 0 } })
	kit.box(0.2, 0.86, 0.86, 0, 1.2, -D / 2 - 0.2, AMBER, { shape = "Cylinder", rot = { 0, 90, 0 } })
	kit.box(0.2, 0.62, 0.24, 0, 1.2, -D / 2 - 0.24, PALE)
	kit.as("heap", function()
		pile(kit, 5, W - 0.7, D - 0.7, 1.6, 1, 20, 0)
	end)
	kit.as("lid", function()
		for i = -1, 1 do
			kit.box(W + 0.2, 0.22, 0.9, 0, H + 0.32, i * 0.98, if i == 0 then pale else wood)
		end
		for _, x in { -1.25, 1.25 } do
			kit.box(0.4, 0.16, D + 0.15, x, H + 0.5, 0, dark)
			for _, z in { -0.98, 0, 0.98 } do
				kit.box(0.16, 0.12, 0.16, x, H + 0.6, z, iron)
			end
		end
	end)
	return { parts = kit.parts, hinge = { at = { 0, H + 0.2, D / 2 }, axis = "x", open = 112 } }
end

-- a dump truck driving to the left; its bed tips to the right
local function truck(): Model
	local kit = builder()
	local red, deep, glass, steel, tire = { 255, 92, 84 }, { 196, 44, 62 }, { 120, 226, 255 }, { 196, 204, 224 }, { 44, 40, 64 }
	kit.box(5.6, 0.4, 1.7, 0, 0.95, 0, tire)
	kit.box(5.7, 0.16, 1.9, 0, 0.8, 0, steel)
	for _, x in { -1.85, 0.75, 1.95 } do
		for _, z in { -1.05, 1.05 } do
			kit.box(0.5, 1.2, 1.2, x, 0.6, z, tire, { shape = "Cylinder", rot = { 0, 90, 0 } })
			kit.box(0.56, 0.66, 0.66, x, 0.6, z, steel, { shape = "Cylinder", rot = { 0, 90, 0 } })
			kit.box(0.6, 0.28, 0.28, x, 0.6, z, GOLD, { shape = "Cylinder", rot = { 0, 90, 0 } })
		end
	end
	-- the cab
	kit.box(1.7, 1.1, 2.3, -1.95, 1.7, 0, red)
	kit.box(1.35, 0.95, 2.1, -1.75, 2.65, 0, red)
	kit.box(1.5, 0.2, 2.3, -1.75, 3.2, 0, deep)
	kit.box(0.1, 0.66, 1.7, -2.45, 2.65, 0, glass)
	kit.box(0.95, 0.62, 2.16, -1.75, 2.66, 0, glass)
	kit.box(0.14, 0.7, 2.2, -1.75, 2.66, 0, red)
	kit.box(1.74, 0.16, 2.34, -1.95, 1.5, 0, WHITE)
	kit.box(0.2, 0.5, 1.2, -2.85, 1.6, 0, steel)
	for i = -1, 1 do
		kit.box(0.24, 0.08, 1.1, -2.86, 1.6 + i * 0.15, 0, INK)
	end
	kit.box(0.3, 0.3, 2.4, -2.85, 1.05, 0, steel)
	for _, z in { -0.88, 0.88 } do
		kit.box(0.16, 0.36, 0.36, -2.84, 1.72, z, { 255, 246, 180 }, { neon = true })
		kit.box(0.16, 0.24, 0.5, -1.4, 3.42, z * 0.6, { 255, 170, 40 }, { neon = true })
	end
	kit.box(0.24, 1.6, 0.24, -0.92, 2.7, 0.95, steel)
	kit.box(0.32, 0.24, 0.32, -0.92, 3.5, 0.95, INK)
	-- the bed and what is on it
	kit.as("lid", function()
		kit.box(3.6, 0.24, 2.3, 1, 1.36, 0, deep)
		for _, z in { -1.1, 1.1 } do
			kit.box(3.7, 1.15, 0.2, 1, 1.95, z, GOLD)
			kit.box(3.8, 0.2, 0.3, 1, 2.56, z, AMBER)
			for i = 0, 3 do
				kit.box(0.2, 1.05, 0.28, -0.45 + i * 0.97, 1.92, z, AMBER)
			end
		end
		kit.box(0.2, 1.5, 2.3, -0.78, 2.1, 0, GOLD)
		kit.box(0.2, 0.9, 2.2, 2.78, 1.85, 0, AMBER)
		local heap = builder()
		pile(heap, 23, 3.3, 2, 1.9, 1.5, 26, 3)
		for _, part in heap.parts do
			part[2][1] += 1
			part.lid = true
			table.insert(kit.parts, part)
		end
	end)
	return { parts = kit.parts, hinge = { at = { 2.7, 1.3, 0 }, axis = "z", open = -38 } }
end

-- chests --------------------------------------------------------------------------------------------

type Look = {
	body: Color, plank: Color, metal: Color, shine: Color, inside: Color, gem: Color,
	neon: boolean?, -- the gem glows
	gems: number,
	extras: ((kit: any, W: number, D: number, H: number, top: number) -> ())?, -- on the body
	crest: ((kit: any, W: number, D: number, top: number) -> ())?, -- on the lid
}

local W, D, H, FOOT = 4.2, 2.8, 1.75, 0.3
local ARCH = { { 0, 1 }, { 0.3, 0.97 }, { 0.6, 0.86 }, { 0.88, 0.66 }, { 1.1, 0.4 } } -- how high each slab of the lid starts, and how deep it is

local function chest(look: Look): Model
	local kit = builder()
	local shade = mix(look.body, INK, 0.35)
	local top = FOOT + H
	-- feet, floor and walls, so it is hollow
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			kit.box(0.7, FOOT + 0.1, 0.7, x * (W / 2 - 0.25), FOOT / 2, z * (D / 2 - 0.25), look.metal)
			kit.box(0.5, 0.14, 0.5, x * (W / 2 - 0.25), 0.07, z * (D / 2 - 0.25), look.shine)
		end
	end
	kit.box(W - 0.2, 0.3, D - 0.2, 0, FOOT + 0.15, 0, look.inside)
	local rows = 4
	local each = H / rows
	for row = 1, rows do
		local y = FOOT + (row - 0.5) * each
		local tone = if row % 2 == 0 then look.body else look.plank
		for _, side in { -1, 1 } do
			kit.box(W, each - 0.05, 0.26, 0, y, side * (D / 2 - 0.13), tone)
			kit.box(0.26, each - 0.05, D - 0.5, side * (W / 2 - 0.13), y, 0, tone)
		end
	end
	for _, side in { -1, 1 } do
		kit.box(W - 0.1, H, 0.18, 0, FOOT + H / 2, side * (D / 2 - 0.15), shade)
		kit.box(0.18, H, D - 0.5, side * (W / 2 - 0.15), FOOT + H / 2, 0, shade)
	end
	-- metal: corners, rims, two straps
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			kit.box(0.42, H + 0.04, 0.42, x * (W / 2 - 0.14), FOOT + H / 2, z * (D / 2 - 0.14), look.metal)
			for _, y in { 0.28, H / 2, H - 0.28 } do
				kit.box(0.14, 0.14, 0.5, x * (W / 2 - 0.14), FOOT + y, z * (D / 2 - 0.14), look.shine)
			end
		end
	end
	for _, z in { -1, 1 } do
		kit.box(W + 0.1, 0.22, 0.36, 0, FOOT + 0.11, z * (D / 2 - 0.13), look.metal)
		kit.box(W + 0.1, 0.24, 0.36, 0, top - 0.1, z * (D / 2 - 0.13), look.metal)
		kit.box(W - 0.3, 0.07, 0.4, 0, top - 0.06, z * (D / 2 - 0.13), look.shine)
		for _, x in { -1.12, 1.12 } do
			kit.box(0.42, H, 0.36, x, FOOT + H / 2, z * (D / 2 - 0.13), look.metal)
			kit.box(0.14, H - 0.2, 0.42, x, FOOT + H / 2, z * (D / 2 - 0.13), look.shine)
		end
	end
	for _, x in { -1, 1 } do
		kit.box(0.36, 0.22, D, x * (W / 2 - 0.13), FOOT + 0.11, 0, look.metal)
		kit.box(0.36, 0.24, D, x * (W / 2 - 0.13), top - 0.1, 0, look.metal)
		-- a handle on each side
		kit.box(0.2, 0.16, 1.1, x * (W / 2 + 0.22), FOOT + H * 0.62, 0, look.shine)
		for _, z in { -0.5, 0.5 } do
			kit.box(0.42, 0.24, 0.24, x * (W / 2 + 0.1), FOOT + H * 0.62, z, look.metal)
		end
	end
	-- the lock plate
	kit.box(1.02, 0.86, 0.2, 0, top - 0.5, -D / 2 - 0.08, look.metal)
	kit.box(0.8, 0.64, 0.24, 0, top - 0.5, -D / 2 - 0.1, look.shine)
	kit.box(0.24, 0.24, 0.3, 0, top - 0.42, -D / 2 - 0.12, INK)
	kit.box(0.12, 0.3, 0.3, 0, top - 0.6, -D / 2 - 0.12, INK)
	kit.as("heap", function()
		pile(kit, 31 + look.gems, W - 0.7, D - 0.7, top - 0.55, 1.05, 18, look.gems)
	end)

	kit.as("lid", function()
		-- the arch, in slabs that get shallower; straps follow it one step further out
		for i, step in ARCH do
			local y = top + 0.02 + step[1]
			local high = (if i < #ARCH then ARCH[i + 1][1] - step[1] else 0.16)
			local deep = D * step[2]
			local tone = if i % 2 == 0 then look.body else look.plank
			kit.box(W - 0.1, high - 0.02, deep, 0, y + high / 2, 0, tone)
			for _, x in { -1.12, 1.12 } do
				kit.box(0.42, high, deep + 0.14, x, y + high / 2 + 0.05, 0, look.metal)
				kit.box(0.14, high, deep + 0.2, x, y + high / 2 + 0.08, 0, look.shine)
			end
			for _, x in { -1, 1 } do
				kit.box(0.34, high, deep + 0.1, x * (W / 2 - 0.1), y + high / 2 + 0.03, 0, look.metal)
			end
		end
		for _, z in { -1, 1 } do
			kit.box(W + 0.1, 0.2, 0.3, 0, top + 0.12, z * (D / 2 - 0.06), look.metal)
		end
		-- what is seen of its inside when it stands open: lining, ribs, studs and a mark
		local lining = mix(look.inside, WHITE, 0.12)
		kit.box(W - 0.7, 0.08, D - 0.55, 0, top - 0.02, 0, lining)
		for _, x in { -1.12, 0, 1.12 } do
			kit.box(0.16, 0.1, D - 0.55, x, top - 0.06, 0, mix(look.inside, INK, 0.3))
		end
		for _, z in { -1, 1 } do
			kit.box(W - 0.5, 0.14, 0.16, 0, top - 0.06, z * (D / 2 - 0.34), look.metal)
			for _, x in { -1.6, -0.56, 0.56, 1.6 } do
				kit.box(0.15, 0.1, 0.15, x, top - 0.12, z * (D / 2 - 0.34), look.shine)
			end
		end
		kit.box(1.15, 0.1, 1.15, 0, top - 0.1, 0, look.metal, { rot = { 0, 45, 0 } })
		kit.box(0.86, 0.1, 0.86, 0, top - 0.14, 0, look.shine, { rot = { 0, 45, 0 } })
		kit.box(0.5, 0.12, 0.5, 0, top - 0.19, 0, look.gem, { rot = { 0, 45, 0 }, neon = look.neon })
		-- the hasp with the stone in it
		kit.box(0.62, 0.62, 0.26, 0, top + 0.22, -D / 2 - 0.12, look.metal)
		kit.box(0.4, 0.4, 0.2, 0, top + 0.22, -D / 2 - 0.22, look.gem, { rot = { 0, 0, 45 }, neon = look.neon })
		if look.crest then
			look.crest(kit, W, D, top + 1.26)
		end
	end)
	if look.extras then
		look.extras(kit, W, D, H, top)
	end
	return { parts = kit.parts, hinge = { at = { 0, top, D / 2 - 0.05 }, axis = "x", open = 104 } }
end

local function trim(rarity: string): Color
	return Rarity.Info[rarity].trim
end

local LOOKS: { [string]: Look } = {
	-- plain wood and iron
	common = {
		body = { 190, 124, 66 }, plank = { 210, 146, 84 }, metal = { 122, 128, 152 }, shine = { 206, 212, 228 }, inside = { 92, 54, 32 },
		gem = WHITE, gems = 0,
	},
	-- grown over: moss, leaves and mushrooms
	uncommon = {
		body = { 104, 142, 74 }, plank = { 128, 168, 88 }, metal = { 196, 122, 66 }, shine = { 244, 178, 104 }, inside = { 54, 66, 40 },
		gem = trim("Uncommon"), neon = true, gems = 1,
		extras = function(kit, w, d, _, top)
			for i, at in { { -1.7, 1.1, 0.7 }, { -0.4, 0.8, 0.5 }, { 1.55, 1.2, 0.9 }, { 0.6, 0.55, 0.4 } } do
				local green = if i % 2 == 0 then { 92, 210, 84 } else { 62, 172, 74 }
				kit.box(at[2] * 0.8, 0.18, 0.3, at[1], top + 0.02, -d / 2 - 0.1, green)
				kit.box(at[2] * 0.34, at[3], 0.2, at[1] - 0.1, top - at[3] / 2, -d / 2 - 0.14, green)
			end
			for _, at in { { -2, -1.75, 0.7 }, { -1.35, -1.8, 0.45 }, { 1.9, -1.8, 0.6 } } do
				kit.box(at[3] * 0.4, at[3], at[3] * 0.4, at[1], at[3] / 2, at[2], { 255, 240, 214 })
				kit.box(at[3] * 1.1, at[3] * 0.45, at[3] * 1.1, at[1], at[3] + 0.08, at[2], { 255, 84, 84 })
				kit.box(at[3] * 0.4, at[3] * 0.1, at[3] * 0.4, at[1], at[3] * 1.24 + 0.08, at[2], WHITE)
			end
		end,
		crest = function(kit, _, _, top)
			for i, at in { { -0.5, 0, 24 }, { 0.5, 0.1, -24 }, { 0, -0.35, 0 } } do
				kit.box(0.24, 0.9, 0.5, at[1], top + 0.28, at[2], if i == 3 then { 124, 255, 104 } else { 62, 190, 78 }, { rot = { 0, 0, at[3] } })
			end
			kit.box(0.4, 0.4, 0.4, 0, top + 0.75, 0, { 255, 158, 220 })
			kit.box(0.2, 0.44, 0.44, 0, top + 0.75, 0, { 255, 228, 90 })
		end,
	},
	-- from the sea: shells, bubbles and a pearl
	rare = {
		body = { 46, 92, 220 }, plank = { 64, 120, 246 }, metal = { 176, 194, 226 }, shine = { 226, 236, 252 }, inside = { 22, 38, 104 },
		gem = { 90, 240, 255 }, neon = true, gems = 3,
		extras = function(kit, w, d, h, top)
			for _, x in { -1, 1 } do -- waves along the foot
				for i = 0, 2 do
					kit.box(0.5, 0.5 - i * 0.12, 0.3, x * (w / 2 - 0.1 - i * 0.55), 0.24, -d / 2 - 0.28, { 70, 226, 255 })
					kit.box(0.5, 0.12, 0.34, x * (w / 2 - 0.1 - i * 0.55), 0.5 - i * 0.06, -d / 2 - 0.28, WHITE)
				end
			end
			for _, at in { { -2.7, 1.5, 0.34 }, { 2.75, 2.1, 0.42 }, { 2.5, 1.1, 0.24 }, { -2.5, 2.5, 0.24 } } do
				kit.box(at[3], at[3], at[3], at[1], at[2], -0.8, { 170, 244, 255 }, { shape = "Ball", neon = true })
			end
		end,
		crest = function(kit, _, _, top)
			for i = -2, 2 do -- an open shell with its pearl
				kit.box(0.34, 1.15 - math.abs(i) * 0.16, 0.26, i * 0.32, top + 0.45, 0.12, if i % 2 == 0 then { 255, 168, 214 } else { 255, 214, 236 }, { rot = { 0, 0, -i * 17 } })
			end
			kit.box(1.4, 0.22, 0.7, 0, top + 0.05, -0.1, { 255, 168, 214 })
			kit.box(0.5, 0.5, 0.5, 0, top + 0.36, -0.22, WHITE, { shape = "Ball" })
		end,
	},
	-- crystals have broken through the lid
	epic = {
		body = { 96, 36, 156 }, plank = { 122, 52, 190 }, metal = { 60, 40, 104 }, shine = { 232, 128, 255 }, inside = { 40, 14, 74 },
		gem = { 255, 110, 255 }, neon = true, gems = 5,
		extras = function(kit, w, d, h, top)
			for i, at in { { -2.1, 0.9, -20, 1.5 }, { -2.55, 0.6, -38, 0.9 }, { 2.1, 1, 22, 1.7 }, { 2.6, 0.6, 40, 1 } } do
				kit.box(0.42, at[4], 0.42, at[1], at[2], -d / 2 + 0.1, if i % 2 == 0 then { 255, 156, 255 } else { 190, 84, 255 }, { rot = { 0, 0, -at[3] }, neon = i % 2 == 0 })
			end
			for _, x in { -0.62, 0.62 } do -- runes
				kit.box(0.34, 0.34, 0.1, x * 2.65, FOOT + h * 0.62, -d / 2 - 0.04, { 255, 120, 255 }, { neon = true, rot = { 0, 0, 45 } })
				for i = 0, 1 do
					kit.box(0.34 - i * 0.14, 0.1, 0.1, x * 2.65, FOOT + h * (0.36 - i * 0.14), -d / 2 - 0.04, { 255, 120, 255 }, { neon = true })
				end
			end
		end,
		crest = function(kit, _, _, top)
			for i, at in { { 0, 1.7, 0, 0.6 }, { -0.55, 1.2, 20, 0.46 }, { 0.58, 1.3, -22, 0.46 }, { -1.0, 0.75, 38, 0.36 }, { 1.05, 0.7, -40, 0.36 } } do
				local tone = if i % 2 == 0 then { 190, 84, 255 } else { 240, 130, 255 }
				kit.box(at[4], at[2], at[4], at[1], top + at[2] * 0.36, 0, tone, { rot = { 0, 45, at[3] } })
				kit.box(at[4] * 0.45, at[2] * 1.04, at[4] * 0.45, at[1], top + at[2] * 0.36 + 0.04, -0.12, { 255, 214, 255 }, { rot = { 0, 45, at[3] }, neon = true })
			end
		end,
	},
	-- red velvet and gold, with a crown
	legendary = {
		body = { 188, 28, 58 }, plank = { 222, 44, 72 }, metal = { 255, 186, 32 }, shine = { 255, 236, 140 }, inside = { 96, 10, 34 },
		gem = { 70, 220, 255 }, neon = true, gems = 6,
		extras = function(kit, w, d, h, top)
			for _, x in { -1, 1 } do
				for i, tone in { GOLD, { 255, 236, 140 }, GOLD } do -- scrolls that stand out at the sides
					kit.box(0.24, 0.9 - i * 0.18, 0.9 - i * 0.18, x * (w / 2 + 0.34), FOOT + h * 0.3 + i * 0.36, -0.95, tone, { shape = "Cylinder" })
				end
				kit.gem(x * 1.62, FOOT + h * 0.5, -d / 2 - 0.1, 0.36, { 90, 230, 120 })
			end
			kit.box(w + 1, 0.14, d + 0.9, 0, 0.02, 0, { 122, 18, 60 })
			kit.box(w + 0.7, 0.18, d + 0.6, 0, 0.03, 0, GOLD)
		end,
		crest = function(kit, _, _, top)
			kit.box(1.9, 0.36, 1.1, 0, top + 0.18, 0, { 255, 186, 32 })
			kit.box(2, 0.12, 1.2, 0, top + 0.06, 0, { 255, 236, 140 })
			kit.box(1.5, 0.4, 0.8, 0, top + 0.4, 0, { 222, 44, 72 })
			for i = -2, 2 do
				local tall = if i == 0 then 1 elseif math.abs(i) == 2 then 0.8 else 0.55
				kit.box(0.3, tall, 0.3, i * 0.42, top + 0.3 + tall / 2, -0.42, { 255, 200, 52 })
				kit.box(0.28, 0.28, 0.28, i * 0.42, top + 0.4 + tall, -0.42, if i % 2 == 0 then { 255, 72, 110 } else { 90, 230, 255 }, { shape = "Ball", neon = true })
			end
		end,
	},
	-- black stone with fire inside, horns and claws
	mythic = {
		body = { 58, 34, 66 }, plank = { 76, 44, 84 }, metal = { 40, 30, 54 }, shine = { 255, 110, 60 }, inside = { 255, 96, 40 },
		gem = { 255, 214, 80 }, neon = true, gems = 6,
		extras = function(kit, w, d, h, top)
			for i, crack in { { -1.65, 0.55, 0.7, 24 }, { -1.5, 1.05, 0.5, -30 }, { 1.6, 0.6, 0.75, -26 }, { 1.72, 1.15, 0.45, 32 }, { -0.62, 0.45, 0.5, 60 }, { 0.62, 0.5, 0.55, -58 } } do
				kit.box(0.14, crack[3], 0.12, crack[1], FOOT + crack[2], -d / 2 - 0.05, if i % 2 == 0 then { 255, 168, 50 } else { 255, 84, 70 }, { rot = { 0, 0, crack[4] }, neon = true })
			end
			for _, x in { -1, 1 } do
				for i = -1, 1 do -- claws under it
					kit.box(0.24, 0.24, 0.7, x * (w / 2 - 0.25) + i * 0.27, 0.12, -d / 2 - 0.2, { 236, 224, 240 })
				end
				for i, flame in { { 0.4, 0.9 }, { 0.75, 0.6 }, { 0.1, 0.6 } } do -- flames at the sides
					kit.box(0.4, flame[2], 0.4, x * (w / 2 + 0.36), flame[2] / 2 + 0.1, flame[1] * 2 - 0.9, if i == 1 then { 255, 214, 80 } else { 255, 104, 60 }, { rot = { 0, 45, 0 }, neon = true })
				end
			end
		end,
		crest = function(kit, w, _, top)
			for _, x in { -1, 1 } do -- horns, in four pieces that bend up
				for i, at in { { 1.5, 0.05, 0.6, 62 }, { 1.98, 0.36, 0.5, 42 }, { 2.22, 0.82, 0.38, 14 }, { 2.2, 1.25, 0.26, -12 } } do
					kit.box(at[3], 0.62, at[3], x * at[1], top + at[2] - 0.1, 0, if i == 4 then { 255, 120, 70 } else mix({ 236, 224, 240 }, { 120, 60, 90 }, (3 - i) * 0.25), { rot = { 0, 0, -x * at[4] }, neon = i == 4 })
				end
				kit.box(0.5, 0.2, 0.16, x * 0.42, top - 0.42, -0.82, { 255, 220, 90 }, { rot = { 0, 0, -x * 18 }, neon = true }) -- eyes
			end
			for i = -1, 1 do
				kit.box(0.34, 0.7 - math.abs(i) * 0.2, 0.34, i * 0.5, top + 0.24, 0.1, { 255, 84, 160 }, { rot = { 0, 45, 0 }, neon = true })
			end
		end,
	},
	-- white marble on a cloud, with wings and a halo
	divine = {
		body = { 206, 222, 250 }, plank = { 232, 240, 255 }, metal = { 255, 206, 84 }, shine = { 255, 244, 180 }, inside = { 90, 200, 240 },
		gem = { 85, 255, 255 }, neon = true, gems = 8,
		extras = function(kit, w, d, h, top)
			for i, puff in { { -2.4, -0.7, 1.3 }, { -1.3, -1.6, 1.2 }, { 0, -1.75, 1.4 }, { 1.35, -1.6, 1.15 }, { 2.4, -0.7, 1.35 }, { -2.3, 0.9, 1.2 }, { 2.3, 0.9, 1.2 } } do
				kit.box(puff[3], puff[3], puff[3], puff[1], 0.1, puff[2], if i % 2 == 0 then { 206, 240, 255 } else WHITE, { shape = "Ball" })
			end
			for _, x in { -1, 1 } do
				-- wings: a fan of seven long feathers with gold tips, a shorter fan over it, and a gold shoulder
				local rootX, rootY = w / 2 + 0.1, FOOT + h * 0.72
				local function feather(long: number, wide: number, turn: number, z: number, color: Color, tip: Color)
					local a = math.rad(turn)
					local function at(along: number): (number, number)
						return x * (rootX + math.cos(a) * along), rootY + math.sin(a) * along
					end
					local fx, fy = at(long / 2)
					kit.box(long, wide, 0.12, fx, fy, z, color, { rot = { 0, 0, x * turn } })
					fx, fy = at(long + 0.1)
					kit.box(0.3, wide * 0.66, 0.12, fx, fy, z, tip, { rot = { 0, 0, x * turn } })
				end
				for i = 0, 6 do
					feather(2.75 - i * 0.24, 0.5, 74 - i * 17, 0.5 - i * 0.05, if i % 2 == 0 then { 238, 246, 255 } else { 184, 220, 250 }, { 255, 206, 84 })
				end
				for i = 0, 4 do
					feather(1.5 - i * 0.14, 0.44, 66 - i * 22, 0.02 - i * 0.04, if i % 2 == 0 then { 150, 226, 255 } else { 206, 240, 255 }, WHITE)
				end
				kit.box(0.3, 0.95, 0.95, x * (rootX + 0.1), rootY, -0.1, { 255, 206, 84 }, { shape = "Cylinder" })
				kit.box(0.36, 0.6, 0.6, x * (rootX + 0.1), rootY, -0.1, { 255, 244, 180 }, { shape = "Cylinder" })
				kit.gem(x * (w / 2 + 0.24), FOOT + h * 0.75, 0.1, 0.4, { 85, 255, 255 })
				kit.box(0.5, 0.12, 0.1, x * 1.62, FOOT + h * 0.5, -d / 2 - 0.04, { 85, 240, 255 }, { neon = true })
				kit.box(0.12, 0.5, 0.1, x * 1.62, FOOT + h * 0.5, -d / 2 - 0.04, { 85, 240, 255 }, { neon = true })
			end
		end,
		crest = function(kit, _, _, top)
			for i = 0, 11 do -- a halo over it
				local a = i / 12 * math.pi * 2
				kit.box(0.62, 0.2, 0.26, math.cos(a) * 1.15, top + 0.95, math.sin(a) * 0.85, { 255, 240, 130 }, { rot = { 0, -math.deg(a) + 90, 0 }, neon = true })
			end
			kit.gem(0, top + 0.4, 0, 0.7, { 85, 255, 255 })
			for _, at in { { -1.1, 1.8 }, { 1.2, 1.65 }, { 0.1, 2.05 } } do
				kit.box(0.36, 0.1, 0.1, at[1], top + at[2], 0, { 190, 255, 255 }, { neon = true })
				kit.box(0.1, 0.36, 0.1, at[1], top + at[2], 0, { 190, 255, 255 }, { neon = true })
			end
		end,
	},
}

-- the seventh day's: midnight glass and pearl, with the rainbow breaking out of it
LOOKS.prism = {
	body = { 46, 34, 98 }, plank = { 62, 46, 126 }, metal = { 196, 206, 238 }, shine = { 238, 242, 252 }, inside = { 120, 90, 220 },
	gem = { 236, 250, 255 }, neon = true, gems = 10,
	extras = function(kit, w, d, h, top)
		for i, color in PRISM do
			local x = (i - 4) * 0.62
			if math.abs(i - 4) > 0 then -- a band of light down the front for each color, the lock in the middle
				kit.box(0.4, h - 0.5, 0.12, x, FOOT + h / 2 + 0.05, -d / 2 - 0.06, color, { neon = true })
				kit.box(0.4, 0.16, 0.14, x, FOOT + h - 0.32, -d / 2 - 0.07, mix(color, WHITE, 0.6), { neon = true })
			end
			-- and a crystal of it growing out of the ground, tallest at the sides
			local side = if i % 2 == 0 then 1 else -1
			local out = w / 2 + 0.25 + (i // 2) * 0.28
			local tall = 1.9 - (i // 2) * 0.36
			kit.box(0.46, tall, 0.46, side * out, tall * 0.42, -0.9 + (i % 3) * 0.55, color, { rot = { 0, 45, -side * (14 + i * 4) }, neon = i % 3 == 0 })
			kit.box(0.2, tall * 1.05, 0.2, side * out, tall * 0.44, -1.12 + (i % 3) * 0.55, mix(color, WHITE, 0.7), { rot = { 0, 45, -side * (14 + i * 4) }, neon = true })
			-- splinters hanging in the air round it
			local a = i / 7 * math.pi * 2
			kit.box(0.22, 0.42, 0.22, math.cos(a) * (w / 2 + 1), top + 0.5 + math.sin(a) * 1.5, 0.5, color, { rot = { 20, 45, i * 31 }, neon = true })
		end
		kit.box(w + 1.2, 0.12, d + 0.9, 0, 0.02, 0, { 88, 66, 170 })
	end,
	crest = function(kit, w, _, top)
		-- a fan of seven crystals, the middle one a great clear diamond
		for i, color in PRISM do
			local off = i - 4
			local tall = 1.75 - math.abs(off) * 0.28
			kit.box(0.42, tall, 0.42, off * 0.44, top + tall * 0.36 - math.abs(off) * 0.05, 0.15, color, { rot = { 0, 45, -off * 14 }, neon = i % 2 == 0 })
			kit.box(0.17, tall * 1.04, 0.17, off * 0.44, top + tall * 0.38 - math.abs(off) * 0.05, -0.1, mix(color, WHITE, 0.65), { rot = { 0, 45, -off * 14 }, neon = true })
			kit.box(w / 7 - 0.1, 0.12, 0.5, off * (w / 7), top - 0.12, -0.35, color, { neon = true })
		end
		kit.gem(0, top + 0.5, -0.5, 0.86, { 232, 250, 255 })
	end,
}

local BUILD: { [string]: () -> Model } = { change = change, stacks = stacks, crate = crate, truck = truck }

-- `id` is a stage's of shared/Rewards, or a day's `model` of shared/Daily
function RewardModels.get(id: string): Model
	local build = BUILD[id]
	return if build then build() else chest(assert(LOOKS[id], `no reward model "{id}"`))
end

return RewardModels
