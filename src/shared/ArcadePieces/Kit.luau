--!strict
-- Pure: what the Arcade's looks are drawn with. A room at a stage is its own parts repainted, plus pieces
-- made here from Roblox's plain shapes, so nothing has to be uploaded or loaded. Everything is in the
-- room's own space: studs, the floor at y 0, the door toward +Z.
local Kit = {}

export type Piece = {
	size: Vector3, at: CFrame, color: Color3, material: string, shape: string?, -- a PartType, "Wedge" or "CornerWedge"
	clear: number?, shine: number?, -- Transparency and Reflectance
	move: string?, -- how it moves (shared/ArcadeMotion)
	pivot: Vector3?, phase: number?, -- what an orbiting piece goes round; where in its cycle it starts
	fine: boolean?, -- small stuff that a weak phone leaves out
	kind: string?, -- winter's pieces: what each does when it melts (shared/WinterKit)
	on: string?, -- the machine it lies on: it hides when that does
	mesh: string?, -- a model in ReplicatedStorage.Assets, stretched to `size`
}
export type Paint = { color: Color3?, material: string?, shine: number?, hide: boolean? }
export type Source = { name: string, at: CFrame, size: Vector3, color: Color3, material: string, still: boolean? }

local colors: { [string]: Color3 } = {}
function Kit.hex(code: string): Color3
	local made = colors[code]
	if not made then
		made = Color3.fromHex(code)
		colors[code] = made
	end
	return made
end
local hex = Kit.hex

-- a finish by name: the material, how much it mirrors, how clear it is
Kit.Finish = {
	Gold = { "Foil", 0.12, 0 }, Steel = { "Metal", 0.08, 0 }, Marble = { "Marble", 0.06, 0 }, Carpet = { "Fabric", 0, 0 },
	Gem = { "Glass", 0.18, 0.12 }, Facet = { "Glass", 0.12, 0 }, Plain = { "SmoothPlastic", 0, 0 }, Neon = { "Neon", 0, 0 }, Beam = { "Neon", 0, 0.62 },
	Black = { "SmoothPlastic", 0.16, 0 },
} :: { [string]: { any } }

export type More = { rx: number?, ry: number?, rz: number?, shape: string?, clear: number?, move: string?, pivot: Vector3?, phase: number?, fine: boolean? }
export type Pen = {
	out: { Piece },
	put: (at: CFrame, size: Vector3, color: string | Color3, finish: string, more: More?) -> Piece,
	roll: () -> number,
}

function Kit.pen(seed: number): Pen
	local out: { Piece } = {}
	local dice = Random.new(seed)
	return {
		out = out,
		roll = function()
			return dice:NextNumber()
		end,
		put = function(at, size, color, finish, more_)
			local more: More = more_ or {}
			local f = Kit.Finish[finish]
			if more.rx or more.ry or more.rz then
				at *= CFrame.fromEulerAnglesYXZ(math.rad(more.rx or 0), math.rad(more.ry or 0), math.rad(more.rz or 0))
			end
			local piece: Piece = {
				at = at, size = size, color = if type(color) == "string" then hex(color) else color, material = f[1], shine = f[2],
				clear = more.clear or f[3], shape = more.shape, move = more.move, pivot = more.pivot, phase = more.phase, fine = more.fine,
			}
			table.insert(out, piece)
			return piece
		end,
	}
end

function Kit.lum(c: Color3): number
	return c.R * 0.3 + c.G * 0.59 + c.B * 0.11
end

-- the rainbow a prism throws, from cyan through violet, rose and gold to green, round and round
local SPECTRUM = { hex("#5cf2ff"), hex("#6f9bff"), hex("#a578ff"), hex("#ff74e0"), hex("#ff8f8f"), hex("#ffd76a"), hex("#7dffb0") }
function Kit.prism(t: number): Color3
	local at = (t % 1) * #SPECTRUM
	local i = math.floor(at)
	return SPECTRUM[i % #SPECTRUM + 1]:Lerp(SPECTRUM[(i + 1) % #SPECTRUM + 1], at - i)
end

local WHITE = Color3.new(1, 1, 1)
local at = CFrame.new
local V = Vector3.new

-- shapes made of several pieces -----------------------------------------------------------------------

-- a ring lying flat, or standing with its hole toward +Z of `frame`
function Kit.ring(pen: Pen, frame: CFrame, radius: number, wide: number, tall: number, color: string | Color3, finish: string, n: number, more_: More?)
	local more: More = more_ or {}
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		pen.put(frame * CFrame.Angles(0, a, 0) * at(radius, 0, 0), V(wide, tall, 2 * math.pi * radius / n * 1.04), color, finish,
			{ move = more.move, phase = if more.move then i / n else nil, pivot = more.pivot, fine = more.fine, clear = more.clear })
	end
end
function Kit.halo(pen: Pen, frame: CFrame, radius: number, wide: number, color: string | Color3, finish: string, n: number, more: More?)
	Kit.ring(pen, frame * CFrame.Angles(math.pi / 2, 0, 0), radius, wide, wide, color, finish, n, more)
end

-- a four-sided point, its four faces cut from corner wedges and each catching the light its own way
local FACES = { 0, 0.34, 0.12, 0.52 }
function Kit.point(pen: Pen, foot: CFrame, wide: number, deep: number, tall: number, color: Color3, finish: string, more: More?)
	for k = 0, 3 do
		local turn = CFrame.Angles(0, k * math.pi / 2, 0)
		local w, d = if k % 2 == 0 then wide else deep, if k % 2 == 0 then deep else wide
		pen.put(foot * turn * at(-w / 4, tall / 2, d / 4), V(w / 2, tall, d / 2), color:Lerp(WHITE, FACES[k + 1]), finish,
			{ shape = "CornerWedge", move = more and more.move, phase = more and more.phase, pivot = more and more.pivot, fine = more and more.fine })
	end
end

-- a cut crystal growing along +Y of `foot`: a clear body with light in its heart, and a pointed top
function Kit.crystal(pen: Pen, foot: CFrame, tall: number, wide: number, color: Color3, lit: boolean?, more: More?)
	local body = tall * 0.68
	pen.put(foot * at(0, body / 2, 0), V(wide, body, wide), color, "Gem", { clear = 0.22, move = more and more.move, phase = more and more.phase, pivot = more and more.pivot })
	if lit then
		pen.put(foot * at(0, body * 0.48, 0), V(wide * 0.34, body * 0.9, wide * 0.34), color:Lerp(WHITE, 0.55), "Neon",
			{ move = more and more.move, phase = more and more.phase, pivot = more and more.pivot, fine = true })
	end
	Kit.point(pen, foot * at(0, body, 0), wide, wide, tall - body, color, "Gem", more)
end

-- several crystals out of one foot, each its own color of the rainbow
function Kit.cluster(pen: Pen, foot: CFrame, size: number, n: number, hue: number)
	for i = 0, n - 1 do
		local a = i * 2.2 + pen.roll()
		local tall = (if i == 0 then 4.6 else 1.9 + pen.roll() * 1.5) * size
		local lean = if i == 0 then 4 else 26
		local spot = foot * at(if i == 0 then 0 else math.cos(a) * 0.75 * size, 0, if i == 0 then 0 else math.sin(a) * 0.75 * size)
		Kit.crystal(pen, spot * CFrame.Angles(math.rad(math.sin(a) * lean), 0, math.rad(-math.cos(a) * lean)) * CFrame.Angles(0, math.rad(45 + i * 25), 0),
			tall, (if i == 0 then 1.15 else 0.72) * size, Kit.prism(hue + i * 0.17), i < 2)
	end
end

-- the light that falls through a prism: seven clear bands side by side, spreading away from `from`
function Kit.rainbow(pen: Pen, from: CFrame, long: number, wide: number)
	for i = 0, 6 do
		local side = (i - 3) / 3
		pen.put(from * CFrame.Angles(0, -side * math.rad(9), 0) * at(side * wide * 0.4, i * 0.003, long / 2), V(wide / 6.2, 0.03, long), SPECTRUM[(i + 4) % 7 + 1], "Beam",
			{ move = "shimmer", phase = i / 7, fine = i % 2 == 1 })
	end
end

-- a rod of light in the rainbow's colors along X of `frame`
function Kit.spectrum(pen: Pen, frame: CFrame, long: number, tall: number, deep: number, n: number, hue: number)
	for i = 0, n - 1 do
		pen.put(frame * at((i + 0.5) / n * long - long / 2, 0, 0), V(long / n, tall, deep), Kit.prism(hue + i / n), "Neon", { move = "shimmer", phase = i / n })
	end
end

-- two triangles that fill a flat box: `frame` has its thin side along Y
function Kit.facets(pen: Pen, frame: CFrame, wide: number, deep: number, thick: number, one: Color3, two: Color3, flip: boolean, finish: string)
	local turn = if flip then CFrame.Angles(0, math.pi / 2, 0) else CFrame.identity
	local w, d = if flip then deep else wide, if flip then wide else deep
	for k, color in { one, two } do
		pen.put(frame * turn * CFrame.Angles(0, (k - 1) * math.pi, 0) * CFrame.Angles(0, 0, math.pi / 2), V(thick, w, d), color, finish, { shape = "Wedge" })
	end
end

function Kit.planet(pen: Pen, spot: CFrame, radius: number, color: string, band: string?, still: boolean?)
	local move, phase = if still then nil else "bob", (spot.X * 0.13 + spot.Z * 0.21) % 1 -- the band rides with it
	pen.put(spot, V(1, 1, 1) * radius * 2, color, "Plain", { shape = "Ball", move = move, phase = phase })
	if band then
		local tilt = spot * CFrame.Angles(0.2, 0, 0.34)
		for i = 0, 17 do
			pen.put(tilt * CFrame.Angles(0, i / 18 * math.pi * 2, 0) * at(radius * 1.7, 0, 0), V(0.34 * radius, 0.05, 2 * math.pi * radius * 1.7 / 18 * 1.06), band, "Neon", { move = move, phase = phase, fine = i % 2 == 1 and radius < 1 })
		end
	end
end

function Kit.star(pen: Pen, spot: CFrame, size: number, color: string)
	local phase = pen.roll()
	pen.put(spot, V(size, size * 0.24, size * 0.24), color, "Neon", { move = "twinkle", phase = phase, fine = true })
	pen.put(spot, V(size * 0.24, size, size * 0.24), color, "Neon", { move = "twinkle", phase = phase })
end

return Kit
