--!strict
-- Pure: the places in the Arcade at each stage: smash zone, workbench wall, sell stand, collection and worker
-- stations. Written the same way as Shell.
local Kit = require(script.Parent.Kit)

type Pen = Kit.Pen
type Find = (name: string) -> { Kit.Source }

local Fixtures = {}

local hex, V, at, rad = Kit.hex, Vector3.new, CFrame.new, math.rad

-- smash zone: DARK and LIT are the hazard stripes' two colors
Fixtures.Paint = {
	smash = {
		[2] = { Mat = { "#0c0920", "Steel" }, PadTop = { "#17103c", "Steel" }, PadDeck = { "#4b3fa0", "Steel" }, Line = { "#28e6ff", "Neon" }, PadGlow = { "#ff3dc8", "Neon" }, Tick = { "#ff3dc8", "Neon" }, Dark = { "#0c0920", "Steel" }, Lit = { "#ff3dc8", "Neon" }, Disc = { "#17103c", "Steel" }, Ring = { "#28e6ff", "Neon" }, PadBase = { "#0c0920", "Steel" } },
		[3] = { Mat = { "#5b1730", "Carpet" }, PadTop = { "#dccaa6", "Marble" }, PadDeck = { "#ffbe2e", "Gold" }, Line = { "#ffc23a", "Gold" }, PadGlow = { "#ffdf7a", "Neon" }, Tick = { "#ffc23a", "Gold" }, Dark = { "#8a2442", "Plain" }, Lit = { "#ffc23a", "Gold" }, Disc = { "#dccaa6", "Marble" }, Ring = { "#ffc23a", "Gold" }, PadBase = { "#5b1730", "Plain" } },
		[4] = { Mat = { "#35257e", "Facet" }, PadTop = { "#5f66dc", "Facet" }, PadDeck = { "#c9b8ff", "Gem" }, Line = { "#f4fbff", "Neon" }, PadGlow = { "#ff9be8", "Neon" }, Tick = { "#8ff5ff", "Neon" }, Disc = { "#5f66dc", "Facet" }, Ring = { "#8ff5ff", "Neon" }, PadBase = { "#4a3f9e", "Gem" } },
		[5] = { Mat = { "#0a0722", "Black" }, PadTop = { "#0d0930", "Black" }, PadDeck = { "#6a54d8", "Steel" }, Line = { "#5aebff", "Neon" }, PadGlow = { "#c07bff", "Neon" }, Tick = { "#c07bff", "Neon" }, Dark = { "#1b1050", "Steel" }, Lit = { "#5aebff", "Neon" }, Disc = { "#0d0930", "Black" }, Ring = { "#5aebff", "Neon" }, PadBase = { "#0a0722", "Steel" } },
	},
	bench = {
		[2] = { Top = { "#17103c", "Steel" }, Shelf = { "#17103c", "Steel" }, Board = { "#0c0920", "Steel" }, Leg = { "#4b3fa0", "Steel" }, BoardEdge = { "#4b3fa0", "Steel" }, Glow = { "#28e6ff", "Neon" }, BoardGlow = { "#ff3dc8", "Neon" } },
		[3] = { Top = { "#e2d2b0", "Marble" }, Shelf = { "#dccaa6", "Marble" }, Board = { "#8a2442", "Carpet" }, Leg = { "#ffbe2e", "Gold" }, BoardEdge = { "#ffbe2e", "Gold" }, Glow = { "#ffdf7a", "Neon" }, BoardGlow = { "#fff3c4", "Neon" } },
		[4] = { Top = { "#8f9cff", "Gem" }, Shelf = { "#6a62e0", "Gem" }, Board = { "#4d45b4", "Facet" }, Leg = { "#d9c2ff", "Gem" }, BoardEdge = { "#d9c2ff", "Gem" }, Glow = { "#8ff5ff", "Neon" }, BoardGlow = { "#ff9be8", "Neon" } },
		[5] = { Top = { "#1b1050", "Black" }, Shelf = { "#1b1050", "Steel" }, Board = { "#0d0830", "Black" }, Leg = { "#6a54d8", "Steel" }, BoardEdge = { "#6a54d8", "Steel" }, Glow = { "#5aebff", "Neon" }, BoardGlow = { "#c07bff", "Neon" } },
	},
	sell = {
		[2] = { Counter = { "#0f2a24", "Steel" }, CounterBase = { "#0c0920", "Steel" }, CounterTop = { "#4b3fa0", "Steel" }, Column = { "#0c0920", "Steel" }, SignBack = { "#0c0920", "Steel" }, CounterGlow = { "#3dff9a", "Neon" }, Bulb = { "#3dff9a", "Neon" }, Awning = { "#17103c", "Plain" }, Scallop = { "#ff3dc8", "Neon" }, Carpet = { "#0c0920", "Steel" }, VaultWall = { "#17103c", "Steel" }, VaultDoor = { "#2b1c6b", "Steel" }, VaultInner = { "#3dff9a", "Neon" }, Beam = { "#ff3dc8", "Neon" } },
		[3] = { Counter = { "#e2d2b0", "Marble" }, CounterBase = { "#ffbe2e", "Gold" }, Column = { "#dccaa6", "Marble" }, SignBack = { "#8a2442", "Carpet" }, Awning = { "#a3203f", "Carpet" }, Scallop = { "#ffc23a", "Gold" }, Carpet = { "#a3203f", "Carpet" }, VaultWall = { "#f1e6cf", "Marble" }, VaultDoor = { "#ffbe2e", "Gold" }, VaultInner = { "#f0c96a", "Gold" }, CounterGlow = { "#ffdf7a", "Neon" } },
		[4] = { Counter = { "#3fcfa4", "Gem" }, CounterBase = { "#5a4fd0", "Gem" }, CounterTop = { "#d8f4ff", "Gem" }, Column = { "#5fe0c0", "Gem" }, SignBack = { "#2f7f86", "Facet" }, Awning = { "#7af0d8", "Gem" }, Scallop = { "#ff9be8", "Gem" }, Carpet = { "#4a41b8", "Facet" }, VaultWall = { "#6a72e8", "Facet" }, VaultDoor = { "#bfe8ff", "Gem" }, VaultInner = { "#5fe0b0", "Gem" }, CounterGlow = { "#8ff5ff", "Neon" }, Beam = { "#d9c2ff", "Gem" }, TowerCoin = { "#ffdf6a", "Gem" } },
		[5] = { Counter = { "#120a38", "Black" }, CounterBase = { "#6a54d8", "Steel" }, CounterTop = { "#6a54d8", "Steel" }, Column = { "#1b1050", "Black" }, SignBack = { "#0a0722", "Black" }, Awning = { "#33208a", "Plain" }, Scallop = { "#5aebff", "Neon" }, Carpet = { "#0d0930", "Black" }, VaultWall = { "#140c3a", "Steel" }, VaultDoor = { "#1b0850", "Black" }, VaultInner = { "#c07bff", "Neon" }, CounterGlow = { "#c07bff", "Neon" }, Beam = { "#5aebff", "Neon" }, Bulb = { "#bfeaff", "Neon" } },
	},
	collection = {
		[2] = { Back = { "#0c0920", "Steel" }, Plinth = { "#17103c", "Steel" }, Pillar = { "#4b3fa0", "Steel" }, Cornice = { "#4b3fa0", "Steel" }, PlinthGlow = { "#28e6ff", "Neon" }, PillarGlow = { "#ff3dc8", "Neon" }, CorniceGlow = { "#28e6ff", "Neon" } },
		[3] = { Back = { "#7a1f3c", "Carpet" }, Plinth = { "#dccaa6", "Marble" }, Pillar = { "#ffbe2e", "Gold" }, Cornice = { "#ffbe2e", "Gold" }, PlinthGlow = { "#ffdf7a", "Neon" }, PillarGlow = { "#ffdf7a", "Neon" }, CorniceGlow = { "#fff3c4", "Neon" } },
		[4] = { Back = { "#4038a0", "Facet" }, Plinth = { "#6a62e0", "Gem" }, Pillar = { "#d9c2ff", "Gem" }, Cornice = { "#d9c2ff", "Gem" }, PlinthGlow = { "#8ff5ff", "Neon" }, PillarGlow = { "#ff9be8", "Neon" }, CorniceGlow = { "#8ff5ff", "Neon" } },
		[5] = { Back = { "#0d0830", "Black" }, Plinth = { "#140c3a", "Steel" }, Pillar = { "#6a54d8", "Steel" }, Cornice = { "#6a54d8", "Steel" }, PlinthGlow = { "#c07bff", "Neon" }, PillarGlow = { "#5aebff", "Neon" }, CorniceGlow = { "#c07bff", "Neon" } },
	},
	-- the lamps, rims and signs of a station are the server's: they say whether a worker is on it
	workers = {
		[2] = { Mat = { "#120d2e", "Black" }, Board = { "#0f0a2c", "Steel" }, StationPad = { "#2b1c6b", "Steel" }, PitWall = { "#4b3fa0", "Steel" }, RailLeg = { "#0c0920", "Steel" }, RailArm = { "#0c0920", "Steel" }, ClawRail = { "#4b3fa0", "Steel" }, Rail = { "#ff3dc8", "Neon" }, RailPost = { "#0c0920", "Steel" }, Dark = { "#0c0920", "Steel" }, Lit = { "#28e6ff", "Neon" } },
		[3] = { Mat = { "#8a2442", "Carpet" }, Board = { "#8a2442", "Carpet" }, StationPad = { "#dccaa6", "Marble" }, PitWall = { "#ffbe2e", "Gold" }, RailLeg = { "#ffbe2e", "Gold" }, RailArm = { "#ffbe2e", "Gold" }, ClawRail = { "#ffd768", "Gold" }, Rail = { "#ffc23a", "Gold" }, RailPost = { "#ffbe2e", "Gold" }, Dark = { "#8a2442", "Plain" }, Lit = { "#ffc23a", "Gold" } },
		[4] = { Mat = { "#4a41b8", "Facet" }, Board = { "#5a52d0", "Facet" }, StationPad = { "#8f9cff", "Gem" }, PitWall = { "#c9b8ff", "Gem" }, RailLeg = { "#7f86f0", "Gem" }, RailArm = { "#7f86f0", "Gem" }, ClawRail = { "#d9c2ff", "Gem" }, Rail = { "#8ff5ff", "Neon" }, RailPost = { "#d9c2ff", "Gem" } },
		[5] = { Mat = { "#0d0830", "Black" }, Board = { "#0d0830", "Black" }, StationPad = { "#1b1050", "Steel" }, PitWall = { "#6a54d8", "Steel" }, RailLeg = { "#1b1050", "Steel" }, RailArm = { "#1b1050", "Steel" }, ClawRail = { "#6a54d8", "Steel" }, Rail = { "#5aebff", "Neon" }, RailPost = { "#6a54d8", "Steel" }, Dark = { "#1b1050", "Steel" }, Lit = { "#c07bff", "Neon" } },
	},
} :: { [string]: { [number]: { [string]: any } } }

function Fixtures.smash(pen: Pen, stage: number)
	local put = pen.put
	for i, corner in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		local x, z = corner[1] * 16.4, corner[2] * 16.4
		if stage == 2 then
			put(at(x, 3.5, z), V(1.2, 7, 1.2), "#0c0920", "Steel")
			for k = 0, 4 do
				put(at(x, 1 + k * 1.4, z), V(1.4, 0.3, 1.4), if k % 2 == 1 then "#ff3dc8" else "#28e6ff", "Neon", { move = "chase", phase = k / 5 })
			end
			put(at(x, 7.6, z), V(1.3, 1.3, 1.3), "#28e6ff", "Neon", { shape = "Ball" })
		elseif stage == 3 then
			put(at(x, 0.5, z), V(1, 2.4, 2.4), "#ffbe2e", "Gold", { shape = "Cylinder", rz = 90 })
			put(at(x, 3.6, z), V(6, 1.1, 1.1), "#dccaa6", "Marble", { shape = "Cylinder", rz = 90 })
			put(at(x, 6.8, z), V(0.6, 1.9, 1.9), "#ffbe2e", "Gold", { shape = "Cylinder", rz = 90 })
			put(at(x, 7.9, z), V(1.7, 1.7, 1.7), "#ffc23a", "Gold", { shape = "Ball" })
		elseif stage == 4 then
			Kit.cluster(pen, at(x, 0.05, z), 1.4, 4, i / 4)
		elseif stage == 5 then
			put(at(x, 0.4, z), V(1.6, 0.8, 1.6), "#1b1050", "Steel")
			put(at(x, 3, z), V(0.35, 5, 0.35), "#c07bff", "Neon", { clear = 0.35 })
			Kit.planet(pen, at(x, 6.6, z), 1.15, ({ "#ff9f5a", "#6fb6ff", "#ff7fd0", "#8fe89a" })[i], "#bfeaff")
		end
	end
	if stage == 2 then
		for _, s in { -1, 1 } do
			put(at(s * 16.4, 6.6, 0), V(0.2, 0.2, 31.6), "#ff3dc8", "Neon")
		end
	elseif stage == 3 then
		-- velvet ropes on three sides, the front left open
		for _, y in { 4.2, 5.6 } do
			local color, finish = if y > 5 then "#ffc23a" else "#a3203f", if y > 5 then "Gold" else "Carpet"
			for _, s in { -1, 1 } do
				put(at(s * 16.4, y, 0), V(0.3, 0.3, 31.7), color, finish)
			end
			put(at(0, y, -16.4), V(31.7, 0.3, 0.3), color, finish)
		end
	elseif stage == 4 then
		-- the pad throws its own rainbow: one round its edge and one to each side
		for i = 0, 3 do
			local side = CFrame.Angles(0, i * math.pi / 2, 0)
			Kit.spectrum(pen, side * at(0, 0.62, 13.95), 27.6, 0.22, 0.2, 10, i / 4)
			Kit.rainbow(pen, side * at(0, 0.075, 18.6), 5.5, 9)
		end
	elseif stage == 5 then
		Kit.ring(pen, at(0, 1.6, 0), 18.6, 0.4, 0.2, "#5aebff", "Neon", 48, { move = "orbit", pivot = Vector3.zero })
		Kit.ring(pen, at(0, 1.6, 0), 19.6, 0.18, 0.18, "#c07bff", "Neon", 48)
		for k = 0, 11 do
			local a = k / 12 * math.pi * 2
			put(at(math.cos(a) * 19.1, 1.6, math.sin(a) * 19.1), V(0.7, 0.7, 0.7), "#ffffff", "Neon", { ry = 45, rz = 45, move = "orbit", pivot = Vector3.zero })
		end
	end
end

function Fixtures.bench(pen: Pen, stage: number)
	local put = pen.put
	local ends, mid = { -39.8, -19.7 }, -29.75
	if stage == 2 then
		for _, x in ends do
			put(at(x, 4.6, 47), V(0.35, 8.6, 0.35), "#ff3dc8", "Neon")
		end
		put(at(mid, 9.1, 47), V(20.4, 0.35, 0.35), "#ff3dc8", "Neon")
		put(at(mid, 0.3, 42.6), V(19.4, 0.3, 0.2), "#28e6ff", "Neon")
		for i = 0, 3 do
			Kit.ring(pen, at(-22.25 - i * 5, 2.72, 45), 2.15, 0.14, 0.12, if i % 2 == 1 then "#28e6ff" else "#ff3dc8", "Neon", 20, { move = "chase" })
		end
	elseif stage == 3 then
		for _, x in ends do
			put(at(x, 4.6, 46.6), V(8, 1.1, 1.1), "#dccaa6", "Marble", { shape = "Cylinder", rz = 90 })
			put(at(x, 8.9, 46.6), V(1.5, 0.7, 1.5), "#ffbe2e", "Gold")
			put(at(x, 0.4, 46.6), V(1.5, 0.7, 1.5), "#ffbe2e", "Gold")
			put(at(x, 9.9, 46.6), V(1.2, 1.2, 1.2), "#ffc23a", "Gold", { shape = "Ball" })
		end
		put(at(mid, 9.4, 46.8), V(18.6, 0.6, 0.9), "#ffbe2e", "Gold")
		put(at(mid, 2.1, 45), V(19.9, 0.2, 5.3), "#ffbe2e", "Gold")
	elseif stage == 4 then
		for i, x in ends do
			Kit.cluster(pen, at(x, 0.1, 46.2), 1.2, 3, i * 0.4)
		end
		for i = 0, 7 do
			Kit.crystal(pen, at(-37.4 + i * 2.2, 9, 47.1) * CFrame.Angles(0, 0, rad((3.5 - i) * 4)) * CFrame.Angles(0, math.pi / 4, 0), 1.7 + 1.3 * math.abs(math.sin(i * 1.1)), 0.72, Kit.prism(i / 8), false)
		end
		Kit.spectrum(pen, at(mid, 2.1, 42.4), 19.4, 0.2, 0.12, 9, 0)
	elseif stage == 5 then
		for i = 0, 3 do
			local x = -22.25 - i * 5
			Kit.ring(pen, at(x, 3.3, 45), 2.35, 0.14, 0.14, "#5aebff", "Neon", 20)
			Kit.ring(pen, at(x, 8.7, 45), 1.7, 0.2, 0.2, "#c07bff", "Neon", 16)
			put(at(x, 5.9, 45), V(3, 5, 3), "#5aebff", "Neon", { clear = 0.92 })
		end
		for _, x in ends do
			Kit.planet(pen, at(x, 8.6, 46), 0.95, if x < -30 then "#ff9f5a" else "#ff7fd0", "#ffe0b0")
		end
	end
end

function Fixtures.sell(pen: Pen, stage: number)
	local on = at(36.5, 0, 36.5) * CFrame.Angles(0, rad(225), 0) -- its middle, the front toward +Z
	local function put(size: Vector3, x: number, y: number, z: number, color: string | Color3, finish: string, more: Kit.More?)
		pen.put(on * at(x, y, z), size, color, finish, more)
	end
	local vault = on * at(0, 5.2, -4.6)
	if stage == 2 then
		for _, s in { -1, 1 } do
			put(V(0.4, 17, 0.4), s * 10.4, 8.5, -2, "#3dff9a", "Neon")
			put(V(0.4, 14, 0.4), s * 11.3, 7, -2, "#ff3dc8", "Neon")
		end
		put(V(20.4, 0.4, 0.4), 0, 17, -2, "#3dff9a", "Neon")
		Kit.halo(pen, vault, 5.1, 0.35, "#3dff9a", "Neon", 28, { move = "chase" })
	elseif stage == 3 then
		for _, s in { -1, 1 } do
			put(V(15, 1.7, 1.7), s * 10.6, 8, -1.6, "#dccaa6", "Marble", { shape = "Cylinder", rz = 90 })
			put(V(2.6, 1.2, 2.6), s * 10.6, 16.1, -1.6, "#ffbe2e", "Gold")
			put(V(2.6, 1, 2.6), s * 10.6, 0.5, -1.6, "#ffbe2e", "Gold")
			for i = 0, 21 do -- a heap of coins at each end of the counter
				local a, r = i * 2.4, math.sqrt(i) * 0.42
				put(V(0.28, 1.5, 1.5), s * 8.6 + math.cos(a) * r, 0.25 + (2.2 - r) * 0.9, 4.4 + math.sin(a) * r, if i % 3 > 0 then "#ffc23a" else "#f0c96a", "Gold",
					{ shape = "Cylinder", rz = 90 + (pen.roll() - 0.5) * 40, ry = i * 50, fine = i > 10 })
			end
			put(V(12.6, 1, 2), s * 5.7, 19.6, -1.8, "#ffc23a", "Gold", { rz = -s * 18 })
		end
		put(V(24, 1.4, 2.4), 0, 17.4, -1.6, "#ffbe2e", "Gold")
	elseif stage == 4 then
		for _, s in { -1, 1 } do
			Kit.cluster(pen, on * at(s * 11, 0.1, 0.4), 1.45, 4, 0.8 + s * 0.2)
		end
		for i = 0, 8 do
			Kit.crystal(pen, on * at((i - 4) * 2.2 + (if i < 4 then -1.6 else 1.6), 17.2, -3.2) * CFrame.Angles(0, 0, rad(-(i - 4) * 5)) * CFrame.Angles(0, math.pi / 4, 0), 4 - math.abs(i - 4) * 0.45, 1, Kit.prism(i / 9 + 0.6), i % 2 == 0)
		end
		for i = 0, 27 do -- the vault's ring turns through the rainbow
			local a = i / 28 * math.pi * 2
			pen.put(vault * CFrame.Angles(0, 0, a) * at(4.9, 0, 0), V(0.35, 1.14, 0.35), Kit.prism(i / 28), "Neon", { move = "shimmer", phase = i / 28 })
		end
		Kit.rainbow(pen, on * at(0, 0.08, 6.5), 9, 10)
	elseif stage == 5 then
		for i, ring in { { 4.9, "#5aebff" }, { 4.3, "#c07bff" }, { 3.1, "#ff7fd0" } } :: { { any } } do
			Kit.halo(pen, vault * at(0, 0, i * 0.12), ring[1], 0.32, ring[2], "Neon", 28, { move = "chase" })
		end
		for i = 0, 13 do -- coins in orbit over the sign
			local a = i / 14 * math.pi * 2
			put(V(0.3, 1.5, 1.5), math.cos(a) * 10.6, 18.6 + math.sin(a) * 1.3, -2.4 + math.sin(a) * 2.2, "#ffd36a", "Gold", { shape = "Cylinder", ry = 90 + i * 26, move = "spin" })
		end
		for _, s in { -1, 1 } do
			put(V(0.5, 15, 0.5), s * 10.6, 7.5, -2, "#5aebff", "Neon")
			Kit.planet(pen, on * at(s * 10.6, 16.6, -2), 1.2, if s > 0 then "#6fb6ff" else "#ff7fd0", "#ffe0b0")
		end
	end
end

function Fixtures.collection(pen: Pen, stage: number)
	local put = pen.put
	for i, z in { -25.4, 25.4 } do
		local s = math.sign(z)
		if stage == 2 then
			put(at(45.9, 10, z), V(0.5, 20, 0.35), "#28e6ff", "Neon")
			put(at(45.9, 10, z + s * 0.7), V(0.5, 20, 0.2), "#ff3dc8", "Neon")
		elseif stage == 3 then
			put(at(46.2, 10, z), V(18.2, 1.7, 1.7), "#dccaa6", "Marble", { shape = "Cylinder", rz = 90 })
			for _, y in { 0.6, 19.6 } do
				put(at(46.2, y, z), V(2.6, 1.2, 2.6), "#ffbe2e", "Gold")
			end
			put(at(46.2, 21.2, z), V(2, 2, 2), "#ffc23a", "Gold", { shape = "Ball" })
		elseif stage == 4 then
			Kit.cluster(pen, at(45.4, 0.1, z), 1.4, 3, i * 0.45)
			Kit.crystal(pen, at(46.6, 5.4, z) * CFrame.Angles(0, math.pi / 4, 0), 14.5, 1.3, Kit.prism(0.3 + i * 0.3), true)
		elseif stage == 5 then
			put(at(46, 10, z), V(0.4, 19, 0.4), "#c07bff", "Neon")
			Kit.planet(pen, at(45.6, 20.8, z), 1.4, if z > 0 then "#ff9f5a" else "#6fb6ff", "#ffe0b0")
		end
	end
	if stage == 3 then
		for i = 0, 6 do -- picture lights over the shelves
			local z = -21 + i * 7
			put(at(45.4, 18.9, z), V(1.4, 0.3, 0.3), "#ffbe2e", "Gold")
			put(at(44.8, 18.7, z), V(0.5, 0.5, 1.6), "#fff3c4", "Neon")
		end
	elseif stage == 4 then
		Kit.spectrum(pen, at(43, 0.55, 0) * CFrame.Angles(0, math.pi / 2, 0), 47, 0.18, 0.12, 12, 0)
	end
end

function Fixtures.workers(pen: Pen, stage: number, find: Find)
	local put = pen.put
	for i, pad in find("StationPad") do
		-- the station's own frame: its pad is off to one side of it
		local mats = find("Mat")
		local x = if mats[i] then mats[i].at.X else pad.at.X
		for _, s in { -1, 1 } do
			local px = x + s * 6.75
			if stage == 2 then
				put(at(px, 6.2, -47), V(0.3, 12.4, 0.3), if s > 0 then "#ff3dc8" else "#28e6ff", "Neon")
				put(at(px, 0.15, -43), V(0.2, 0.12, 9), if s > 0 then "#ff3dc8" else "#28e6ff", "Neon")
			elseif stage == 3 then
				put(at(px, 6.2, -46.8), V(12, 0.45, 0.9), "#dccaa6", "Marble", { shape = "Cylinder", rz = 90 })
				put(at(px, 12.4, -46.8), V(0.48, 0.7, 1.3), "#ffbe2e", "Gold")
				put(at(px, 3, -38.2), V(0.5, 1, 1), "#ffc23a", "Gold")
				put(at(px, 1.3, -38.2), V(0.3, 2.6, 0.3), "#ffbe2e", "Gold")
			elseif stage == 4 then
				Kit.crystal(pen, at(px - s * 0.2, 0.1, -46.4) * CFrame.Angles(0, math.pi / 4, 0), 7.5, 0.95, Kit.prism(i * 0.2 + s * 0.08), true)
				Kit.crystal(pen, at(px - s * 0.2, 0.1, -45.2) * CFrame.Angles(rad(14), math.pi / 4, 0), 3.2, 0.7, Kit.prism(i * 0.2 + 0.3), false)
			elseif stage == 5 then
				put(at(px, 6, -47), V(0.3, 11.6, 0.3), "#c07bff", "Neon")
				put(at(px, 1.6, -38.2), V(0.7, 0.7, 0.7), "#ffffff", "Neon", { ry = 45, rz = 45, move = "spin" })
				put(at(px, 0.15, -43), V(0.2, 0.12, 9), "#5aebff", "Neon")
			end
		end
		if stage == 2 then
			put(at(x, 12.4, -47), V(13.2, 0.35, 0.35), "#28e6ff", "Neon")
		elseif stage == 3 then
			put(at(x, 12.95, -46.9), V(13.4, 0.5, 1), "#ffbe2e", "Gold")
		elseif stage == 4 then
			Kit.spectrum(pen, at(x, 12.4, -47), 13.2, 0.35, 0.35, 7, i / 4)
		elseif stage == 5 then
			local spot = at(pad.at.X, 0, pad.at.Z)
			Kit.ring(pen, spot * at(0, 0.75, 0), 5, 0.18, 0.18, "#5aebff", "Neon", 24)
			Kit.ring(pen, spot * at(0, 9.6, 0), 3.4, 0.18, 0.18, "#c07bff", "Neon", 20)
		end
	end
end

return Fixtures
