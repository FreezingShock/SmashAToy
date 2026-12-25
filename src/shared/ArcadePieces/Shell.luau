--!strict
-- Pure: the Arcade itself at each stage: floor, walls, roof, beams and signs. `Paint` says what happens to the
-- parts that stand there, by name; the functions add pieces. Stage 2 is Neon, 3 Gold, 4 Crystal, 5 Cosmic.
local Kit = require(script.Parent.Kit)

type Pen = Kit.Pen
type Find = (name: string) -> { Kit.Source }

local Shell = {}

local hex, V, at, rad = Kit.hex, Vector3.new, CFrame.new, math.rad
local WHITE = Color3.new(1, 1, 1)

-- "" keeps the room's own color; `false` hides the part
Shell.Paint = {
	floor = {
		[2] = { Floor = { "#120d2e", "Black" }, Border = { "#0b0820", "Steel" }, FloorNeon = { "#ff3dc8", "Neon" }, Inlay = { "#28e6ff", "Neon" }, InlayHeart = { "#0b0820", "Steel" } },
		[3] = { Floor = { "#e2d2b0", "Marble" }, Border = { "#7a1f3c", "Carpet" }, FloorNeon = { "#ffc23a", "Gold" }, Inlay = { "#ffc23a", "Gold" }, InlayHeart = { "#fff3d6", "Marble" } },
		[4] = { Floor = { "#4a41b8", "Facet" }, Border = { "#35257e", "Facet" }, FloorNeon = false, Inlay = { "#ff9be8", "Neon" }, InlayHeart = { "#e8f4ff", "Gem" } },
		[5] = { Floor = { "#0b0826", "Black" }, Border = { "#160d40", "Black" }, FloorNeon = { "#5aebff", "Neon" }, Inlay = { "#c07bff", "Neon" }, InlayHeart = { "#ffffff", "Neon" } },
	},
	walls = {
		[2] = { Brickwork = { "#1a1140", "Steel" }, UpperField = { "#0d0926", "Steel" }, Panel = false, Skirting = { "#0b0820", "Steel" }, SkirtingCap = { "#ff3dc8", "Neon" }, ToeGlow = { "#28e6ff", "Neon" },
			Rail = { "#ff3dc8", "Neon" }, RailThin = { "#8ff4ff", "Neon" }, TopRail = { "#28e6ff", "Neon" }, RailBack = { "#0b0820", "Steel" }, WallTrim = { "#28e6ff", "Neon" } },
		[3] = { Brickwork = { "#d6c09a", "Marble" }, UpperField = { "#8a2442", "Carpet" }, Panel = false, Skirting = { "#7a1f3c", "Carpet" }, SkirtingCap = { "#ffc23a", "Gold" }, ToeGlow = { "#ffe08a", "Neon" },
			Rail = { "", "Neon" }, RailThin = { "#ffc23a", "Gold" }, TopRail = { "#ffc23a", "Gold" }, RailBack = { "#ffbe2e", "Gold" }, WallTrim = { "#ffc23a", "Gold" } },
		[4] = { Brickwork = { "#4d45b4", "Facet" }, UpperField = { "#3d348f", "Facet" }, Panel = false, Skirting = { "#4a2c92", "Facet" }, SkirtingCap = { "#e8f7ff", "Gem" }, ToeGlow = { "#8ff5ff", "Neon" },
			Rail = { "#f4fbff", "Neon" }, RailThin = { "#ff9be8", "Neon" }, TopRail = { "#8ff5ff", "Neon" }, RailBack = { "#6a5cd0", "Gem" }, WallTrim = { "#d9f8ff", "Neon" } },
		[5] = { Brickwork = { "#20124f", "Black" }, UpperField = { "#120a36", "Black" }, Panel = false, Skirting = { "#0d0a2a", "Steel" }, SkirtingCap = { "#6a54d8", "Steel" }, ToeGlow = { "#c07bff", "Neon" },
			Rail = { "#5aebff", "Neon" }, RailThin = { "#ffffff", "Neon" }, TopRail = { "#c07bff", "Neon" }, RailBack = { "#1b1050", "Steel" }, WallTrim = { "#5aebff", "Neon" } },
	},
	roof = {
		[2] = { Slab = { "#0c0920", "Black" }, PanelRing = { "#ff3dc8", "Neon" }, Cove = { "#ff3dc8", "Neon" }, Lip = { "#28e6ff", "Neon" }, PanelFrame = { "#0c0920", "Steel" } },
		[3] = { Slab = { "#d8c49c", "Marble" }, PanelRing = { "#ffbe2e", "Gold" }, Cove = { "#ffe08a", "Neon" }, Lip = { "#ffc23a", "Gold" }, PanelFrame = { "#8a2442", "Plain" }, Lamp = { "#fff2d0", "Neon" } },
		[4] = { Slab = { "#3a3192", "Facet" }, PanelRing = { "#ff9be8", "Neon" }, Cove = { "#8ff5ff", "Neon" }, Lip = { "#e8fbff", "Neon" }, PanelFrame = { "#8f9cff", "Gem" }, Lamp = { "#f4fdff", "Neon" } },
		[5] = { Slab = { "#0b0628", "Black" }, PanelRing = { "#5aebff", "Neon" }, Cove = { "#c07bff", "Neon" }, Lip = { "#5aebff", "Neon" }, PanelFrame = { "#0a0722", "Steel" }, Lamp = { "#e8f4ff", "Neon" } },
	},
	beams = {},
	signs = {
		[2] = { Board = { "#28e6ff", "Neon" }, BannerBulb = { "#ff3dc8", "Neon" } },
		[3] = { Board = { "#ffc23a", "Gold" }, BannerBulb = { "#fff3c4", "Neon" } },
		[4] = { Board = { "#c9b2ff", "Gem" }, BannerBulb = { "#8ff5ff", "Neon" } },
		[5] = { Board = { "#c07bff", "Neon" }, BannerBulb = { "#5aebff", "Neon" } },
	},
} :: { [string]: { [number]: { [string]: any } } }

-- pilasters, columns and the ceiling's beams share one scheme: body, trim, lit crown, lit tube
for stage, look in {
	[2] = { { "#0c0920", "Steel" }, { "#3a2f8c", "Steel" }, { "#ff3dc8", "Neon" }, { "#28e6ff", "Neon" } },
	[3] = { { "#dccaa6", "Marble" }, { "#ffbe2e", "Gold" }, { "#ffc23a", "Gold" }, { "#ffc23a", "Gold" } },
	[4] = { { "#7f86f0", "Gem" }, { "#d9c2ff", "Gem" }, { "#ff9be8", "Neon" }, { "#8ff5ff", "Neon" } },
	[5] = { { "#140c3a", "Steel" }, { "#6a54d8", "Steel" }, { "#c07bff", "Neon" }, { "#5aebff", "Neon" } },
} do
	local body, trim, crown, tube = look[1], look[2], look[3], look[4]
	local paint: { [string]: any } = { LanternWall = body, Mullion = trim, Cornice = trim, Beam = if stage == 3 then trim else body }
	for _, name in { "Pilaster", "Column" } do
		paint[name], paint[name .. "Foot"], paint[name .. "Cap"], paint[name .. "Band"], paint[name .. "Crown"], paint[name .. "Tube"] = body, trim, trim, trim, crown, tube
	end
	Shell.Paint.beams[stage] = paint
end

local ALONG = { { 0, -47.88, 0 }, { -47.88, 0, 90 }, { 47.88, 0, -90 } } -- the three long walls: x, z and turn, facing in
local function wall(i: number): CFrame
	local w = ALONG[i]
	return at(w[1], 0, w[2]) * CFrame.Angles(0, rad(w[3]), 0)
end
-- the bays between the pilasters that nothing hangs in or stands before, as places on their wall
local BAYS = { { 1, -36 }, { 1, 12 }, { 1, 36 }, { 2, 36 }, { 2, 12 }, { 2, -12 }, { 2, -36 }, { 3, -36 }, { 3, 36 } }
local HANGING = { { -30, 30 }, { 30, 14 }, { -33, -30 }, { 30, -29 } } -- where something may hang from the ceiling: clear of the lamps and the toy line

-- floor -----------------------------------------------------------------------------------------------

function Shell.floor(pen: Pen, stage: number)
	local put = pen.put
	if stage == 2 then
		for i = -4, 4 do
			put(at(i * 8, 0.012, 0), V(0.14, 0.03, 73), "#7a35e8", "Neon")
			put(at(0, 0.012, i * 8), V(73, 0.032, 0.14), "#7a35e8", "Neon")
		end
		for _, x in { -8, 8 } do
			put(at(x, 0.06, 36.5), V(0.4, 0.05, 21), "#28e6ff", "Neon")
		end
		for i = 0, 3 do
			for _, s in { -1, 1 } do
				put(at(s * 1.1, 0.06, 43 - i * 4.4), V(3.4, 0.05, 0.55), if i % 2 == 0 then "#ff3dc8" else "#28e6ff", "Neon", { ry = s * 38, move = "chase", phase = i / 4 })
			end
		end
	elseif stage == 3 then
		local cell = 74 / 8
		for x = 0, 7 do
			for z = 0, 7 do
				if (x + z) % 2 == 0 then
					put(at((x - 3.5) * cell, 0.006, (z - 3.5) * cell), V(cell, 0.03, cell), "#a8743c", "Marble")
				end
				if x > 0 and z > 0 and (x + z) % 2 == 0 then
					put(at((x - 4) * cell, 0.014, (z - 4) * cell), V(1.9, 0.03, 1.9), "#ffc23a", "Gold", { ry = 45 })
				end
			end
		end
		put(at(0, 0.05, 33.5), V(15, 0.05, 28), "#a3203f", "Carpet")
		for _, x in { -7.3, 7.3 } do
			put(at(x, 0.06, 33.5), V(0.6, 0.06, 28), "#ffc23a", "Gold")
		end
	elseif stage == 4 then
		-- every tile is cut in two, and the colors run through the rainbow from corner to corner
		local n, cell = 8, 74 / 8
		for x = 0, n - 1 do
			for z = 0, n - 1 do
				local hue = (x + z) / (n * 2) * 0.52
				local base = Kit.prism(hue):Lerp(hex("#3b2fa6"), 0.42)
				local other = Kit.prism(hue + 0.07):Lerp(WHITE, 0.14):Lerp(hex("#5a52d8"), 0.3)
				Kit.facets(pen, at((x - (n - 1) / 2) * cell, 0.006, (z - (n - 1) / 2) * cell), cell, cell, 0.04, base:Lerp(Color3.new(), pen.roll() * 0.2), other:Lerp(WHITE, pen.roll() * 0.16), (x + z) % 2 == 0, "Facet")
			end
		end
		for i = 0, 3 do
			Kit.spectrum(pen, CFrame.Angles(0, i * math.pi / 2, 0) * at(0, 0.05, 37), 74, 0.05, 0.4, 14, i / 4)
		end
		for _, x in { -8, 8 } do
			put(at(x, 0.06, 36.5), V(0.35, 0.05, 21), "#f4fbff", "Neon")
		end
	elseif stage == 5 then
		for _ = 1, 44 do
			local x, z = (pen.roll() - 0.5) * 90, (pen.roll() - 0.5) * 90
			local size = 0.18 + pen.roll() ^ 3 * 0.5
			put(at(x, 0.035, z), V(size, 0.03, size), if pen.roll() > 0.6 then "#bfeaff" else "#ffffff", "Neon", { ry = 45, fine = true, move = "twinkle", phase = pen.roll() })
		end
		Kit.ring(pen, at(0, 0.07, 0), 22.5, 0.22, 0.05, "#c07bff", "Neon", 60)
		Kit.ring(pen, at(0, 0.07, 0), 26.5, 0.12, 0.05, "#5aebff", "Neon", 60)
		for _, spot in { { 0.5, 22.5, "#ffd36a", 1.3 }, { 2.6, 26.5, "#ff7fd0", 1.7 }, { 4.4, 22.5, "#6fd0ff", 1 } } :: { { any } } do
			put(at(math.cos(spot[1]) * spot[2], 0.1, math.sin(spot[1]) * spot[2]), V(0.06, spot[4] * 2, spot[4] * 2), spot[3], "Neon", { shape = "Cylinder", rz = 90, move = "orbit", pivot = Vector3.zero })
		end
		for _, x in { -8, 8 } do
			for i = 0, 5 do
				put(at(x, 0.06, 45 - i * 3.6), V(0.5, 0.05, 2.4), "#5aebff", "Neon", { move = "chase", phase = i / 6 })
			end
		end
	end
end

-- walls -----------------------------------------------------------------------------------------------

function Shell.walls(pen: Pen, stage: number)
	local put = pen.put
	if stage == 4 then
		-- cut like a gem: raised points along the top, flat cuts below, the rainbow running along the rails
		for _, s in { -1, 1 } do -- either side of the door
			local face = at(s * 28.5, 0, 47.88) * CFrame.Angles(0, math.pi, 0)
			for k = 0, 4 do
				for band, y in { 8, 17.9 } do
					local hue = 0.12 + (k + band) * 0.07
					Kit.facets(pen, face * at((k - 2) * 7.8, y, 0.1) * CFrame.Angles(math.pi / 2, 0, 0), 7.8, if band == 1 then 9 else 6.4, 0.12,
						Kit.prism(hue):Lerp(hex("#3d349c"), 0.55), Kit.prism(hue + 0.08):Lerp(hex("#6a62e0"), 0.5), (k + band) % 2 == 0, "Facet")
				end
			end
		end
		for i = 1, 3 do
			local face = wall(i)
			for k = 0, 11 do
				local x = (k - 5.5) * 7.9
				local taken = (i == 1 and x > -19 and x < 3) or (i == 3 and math.abs(x) < 24)
				local hue = 0.26 + 0.26 * math.sin((i * 4 + k) / 12 * math.pi * 2) -- cyan to rose; gold and green turn grey in the violet
				if not taken then
					Kit.point(pen, face * at(x, 17.6, 0.05) * CFrame.Angles(math.pi / 2, 0, 0), 7.9, 6.6, 1.3, Kit.prism(hue):Lerp(hex("#5a4fd0"), 0.48), "Facet")
				end
				if not (i == 3 and math.abs(x) < 24) then
					Kit.facets(pen, face * at(x, 8, 0.1) * CFrame.Angles(math.pi / 2, 0, 0), 7.9, 9, 0.12, Kit.prism(hue + 0.1):Lerp(hex("#3d349c"), 0.62), Kit.prism(hue + 0.2):Lerp(hex("#6a62e0"), 0.55), k % 2 == 0, "Facet")
				end
			end
			Kit.spectrum(pen, face * at(0, 13.55, 0.44), 94, 0.4, 0.12, 14, i / 3)
			Kit.spectrum(pen, face * at(0, 21.3, 0.4), 94, 0.3, 0.12, 14, i / 3 + 0.5)
		end
		return
	end
	for b, bay in BAYS do
		local on = wall(bay[1]) * at((if bay[1] == 2 then -1 else 1) * bay[2], 17.5, 0.1)
		if stage == 2 then -- a graphic equalizer
			for i = 0, 16 do
				local tall = 1 + 4.6 * math.abs(math.sin(i * 0.55 + b) * math.cos(i * 0.21 + b * 2))
				put(on * at((i - 8) * 1.14, -2.9 + tall / 2, 0.25), V(0.66, tall, 0.2), if i % 2 == 1 then "#ff3dc8" else "#28e6ff", "Neon", { move = "beat", phase = i / 17 + b * 0.3 })
			end
		elseif stage == 3 then -- a sunrise fan between two lamps
			for i = 0, 8 do
				local a = i / 8 * math.pi
				put(on * at(math.cos(a) * 2.9, -2.7 + math.sin(a) * 2.9, 0.3), V(4.6, 0.34, 0.25), if i % 2 == 1 then "#ffc23a" else "#f0c96a", "Gold", { rz = i / 8 * 180 })
			end
			put(on * at(0, -2.7, 0.3), V(0.4, 2.6, 2.6), "#ffc23a", "Gold", { shape = "Cylinder", ry = 90 })
			for _, s in { -1, 1 } do
				put(on * at(s * 7.2, -0.4, 0.5), V(1.1, 2.4, 0.7), "#ffbe2e", "Gold")
				put(on * at(s * 7.2, 1.5, 0.7), V(0.95, 0.95, 0.95), "#fff0c0", "Neon", { shape = "Ball" })
			end
		elseif stage == 5 then
			local looks = { { "#ff9f5a", 1.9, "#ffd9a0" }, { "#5ab8ff", 1.5 }, { "#ff6fc0", 1.7, "#ffc3ec" }, { "#7fe08a", 1.4 }, { "#c07bff", 2, "#e5c8ff" } } :: { { any } }
			local look = looks[b % 5 + 1]
			Kit.planet(pen, on * at(0, 0, 1.8), look[2], look[1], look[3])
			-- a constellation: stars joined by a thin line
			local last: Vector3? = nil
			for i = 0, 4 do
				local p = V((if i < 2 then -8.5 + i * 3.4 else 1.8 + i * 1.9), (pen.roll() - 0.5) * 5, 0.25)
				Kit.star(pen, on * at(p), 0.5 + pen.roll() * 0.5, "#ffffff")
				if last and i ~= 2 then
					local way = p - last
					put(on * CFrame.lookAt((p + last) / 2, p), V(0.07, 0.07, way.Magnitude), "#7f8cff", "Neon", { fine = true })
				end
				last = p
			end
		end
	end
end

-- roof ------------------------------------------------------------------------------------------------

function Shell.roof(pen: Pen, stage: number)
	local put = pen.put
	if stage == 2 then
		for n, k in { 18, 21, 24 } do
			for _, s in { -1, 1 } do
				local color = if n == 2 then "#ff3dc8" else "#28e6ff"
				put(at(0, 23.9, s * k), V(k * 2 + 0.3, 0.25, 0.3), color, "Neon", { move = "chase", phase = n / 3 })
				put(at(s * k, 23.9, 0), V(0.3, 0.25, k * 2 - 0.3), color, "Neon", { move = "chase", phase = n / 3 })
			end
		end
	end
	if stage == 4 then -- the ceiling is cut too, in big pieces, all round the skylight
		for x = 0, 5 do
			for z = 0, 5 do
				local px, pz = (x - 2.5) * 16, (z - 2.5) * 16
				local wide, deep = if z == 2 or z == 3 then 14.4 else 16, if z == 2 or z == 3 then 14.4 else 16.6
				if math.abs(px) > 16 or math.abs(pz) > 16 then
					local side = if z == 2 or z == 3 then px + math.sign(px) * 0.4 * (3 - math.abs(x - 2.5)) else px
					local depth = if z == 2 or z == 3 then math.sign(pz) * 7.2 else math.sign(pz) * (14.6 + (if math.abs(z - 2.5) > 2 then 24.9 else 8.3))
					local hue = 0.1 + (x + z) * 0.045
					Kit.facets(pen, at(side, 23.97, depth), if z == 2 or z == 3 then 15.8 else wide, deep, 0.05,
						Kit.prism(hue):Lerp(hex("#3a3192"), 0.62), Kit.prism(hue + 0.06):Lerp(hex("#4c44b8"), 0.55), (x + z) % 2 == 0, "Facet")
				end
			end
		end
	end
	for i, spot in HANGING do
		local x, z = spot[1], spot[2]
		if stage == 3 then -- chandeliers, above everyone's head
			put(at(x, 22.4, z), V(0.25, 3.2, 0.25), "#ffbe2e", "Gold")
			Kit.ring(pen, at(x, 19.6, z), 3.2, 0.4, 0.4, "#ffc23a", "Gold", 14)
			Kit.ring(pen, at(x, 20.8, z), 1.8, 0.35, 0.35, "#ffc23a", "Gold", 10)
			for k = 0, 7 do
				local around = at(x, 20.2, z) * CFrame.Angles(0, k / 8 * math.pi * 2, 0)
				put(around * at(3.2, 0.2, 0), V(0.7, 0.7, 0.7), "#fff3c4", "Neon", { shape = "Ball" })
				put(around * at(2.5, 0, 0), V(1.6, 0.14, 0.14), "#ffd768", "Gold", { rz = -38, fine = true })
			end
			Kit.point(pen, at(x, 19.4, z) * CFrame.Angles(math.pi, math.pi / 4, 0), 1.3, 1.3, 1.6, hex("#fff3c4"), "Gem")
		elseif stage == 4 then
			-- crystals grow down, and the big one throws a rainbow on the floor
			for k = 0, 4 do
				local a = k * 1.45 + i
				local far = if k == 0 then 0 else 1.9
				Kit.crystal(pen, at(x + math.cos(a) * far, 23.95, z + math.sin(a) * far) * CFrame.Angles(math.pi, k * 0.6, 0), if k == 0 then 5.6 else 2 + pen.roll() * 1.7, if k == 0 then 1.6 else 0.85,
					Kit.prism(i / 4 + k * 0.15), k == 0)
			end
			local yaw = math.atan2(-x, -z)
			Kit.rainbow(pen, at(x, 0.06, z) * CFrame.Angles(0, yaw + (if i % 2 == 0 then 0.5 else -0.5), 0), 13, 6)
		elseif stage == 5 then
			local looks = { { "#ff9f5a", 2.2, "#ffd9a0" }, { "#6fb6ff", 1.7 }, { "#ff7fd0", 1.9, "#ffd0f0" }, { "#8fe89a", 1.5 } } :: { { any } }
			Kit.planet(pen, at(x, 19.4, z), looks[i][2], looks[i][1], looks[i][3])
		end
	end
	if stage == 5 then
		for _ = 1, 30 do
			local x, z = (pen.roll() - 0.5) * 90, (pen.roll() - 0.5) * 90
			if math.max(math.abs(x), math.abs(z)) > 17 then
				Kit.star(pen, at(x, 23.7 - pen.roll() * 1.2, z), 0.4 + pen.roll() * 0.6, if pen.roll() > 0.5 then "#ffffff" else "#bfeaff")
			end
		end
	end
end

-- beams: pilasters, corner columns and what crosses the ceiling -----------------------------------------

function Shell.beams(pen: Pen, stage: number, find: Find)
	local put = pen.put
	local glow = ({ [2] = "#ff3dc8", [3] = "#fff0c0", [4] = "#8ff5ff", [5] = "#c07bff" })[stage]
	for i, beam in find("Beam") do
		local size, across = beam.size, beam.size.X > beam.size.Z
		if stage == 4 then
			Kit.spectrum(pen, beam.at * at(0, -0.66, 0) * CFrame.Angles(0, if across then 0 else math.pi / 2, 0), math.max(size.X, size.Z), 0.12, 0.34, 7, i / 4)
		else
			put(beam.at * at(0, -0.66, 0), if across then V(size.X, 0.12, 0.34) else V(0.34, 0.12, size.Z), glow, "Neon")
		end
	end
	for i, post in find("Pilaster") do
		local on = post.at * at(0, -11, 0)
		if stage == 2 then
			for _, s in { -1, 1 } do
				put(on * at(s * 0.72, 11.5, 0.5), V(0.22, 15.6, 0.25), "#ff3dc8", "Neon")
			end
		elseif stage == 3 then
			for _, s in { -0.5, 0, 0.5 } do
				put(on * at(s, 11, 0.5), V(0.22, 14.6, 0.2), "#e0c890", "Marble")
			end
			put(on * at(0, 18.4, 0.6), V(1.9, 1.9, 0.6), "#ffc23a", "Gold", { rz = 45 })
		elseif stage == 4 then
			Kit.crystal(pen, on * at(0, 3.3, 0.8) * CFrame.Angles(0, math.pi / 4, 0), 10, 1.2, Kit.prism(i * 0.21), true)
			Kit.crystal(pen, on * at(0, 21, 0.7) * CFrame.Angles(math.pi, math.pi / 4, 0), 6.5, 0.9, Kit.prism(i * 0.21 + 0.3), false)
		elseif stage == 5 then
			for _, y in { 6, 11, 16 } do
				put(on * at(0, y, 0.6), V(2.6, 0.22, 1.5), "#5aebff", "Neon")
				put(on * at(0, y + 1.2, 1), V(0.8, 0.8, 0.8), "#ffffff", "Neon", { rz = 45, ry = 45, move = "spin" })
			end
		end
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local x, z = sx * 46.4, sz * 46.4
			if stage == 2 then
				for _, y in { 5, 7.5, 10, 16, 18.5 } do
					put(at(x, y, z), V(3.2, 0.25, 3.2), if y % 5 == 0 then "#ff3dc8" else "#28e6ff", "Neon", { move = "chase", phase = y / 20 })
				end
			elseif stage == 3 then
				put(at(x, 11.5, z), V(17, 2.7, 2.7), "#dccaa6", "Marble", { shape = "Cylinder", rz = 90 })
				for _, y in { 3.6, 20 } do
					put(at(x, y, z), V(1, 3.7, 3.7), "#ffc23a", "Gold", { shape = "Cylinder", rz = 90 })
				end
			elseif stage == 4 then
				Kit.cluster(pen, at(sx * 44.6, 0.1, sz * 44.6), 1.5, 4, sx * 0.2 + sz * 0.35)
			elseif stage == 5 then
				for n, y in { 6, 10, 16.5 } do
					Kit.ring(pen, at(x, y, z), 2.7, 0.25, 0.25, if n == 2 then "#c07bff" else "#5aebff", "Neon", 16)
				end
			end
		end
	end
end

-- signs: a frame round each one ---------------------------------------------------------------------------

function Shell.signs(pen: Pen, stage: number, find: Find)
	local put = pen.put
	for _, name in { "WallSign", "Banner", "ShelfSign", "MachineSign" } do
		for _, sign in find(name) do
			local on, w, h = sign.at, sign.size.X, sign.size.Y
			local function bars(k: number, thick: number, color: string, finish: string)
				for _, s in { -1, 1 } do
					put(on * at(0, s * (h / 2 + k), 0), V(w + 2 * k + thick, thick, 0.3), color, finish)
					put(on * at(s * (w / 2 + k), 0, 0), V(thick, h + 2 * k - thick, 0.3), color, finish)
				end
			end
			if stage == 2 then
				bars(0.5, 0.2, "#ff3dc8", "Neon")
				bars(0.95, 0.2, "#28e6ff", "Neon")
			elseif stage == 3 then
				bars(0.35, 0.7, "#ffbe2e", "Gold")
				for _, s in { -1, 1 } do
					for _, u in { -1, 1 } do
						put(on * at(s * (w / 2 + 0.35), u * (h / 2 + 0.35), 0.1), V(1.3, 1.3, 0.6), "#f0c96a", "Gold", { rz = 45 })
					end
				end
				local n = math.round(w / 1.8)
				for i = 0, n do
					for _, s in { -1, 1 } do
						put(on * at((i / n - 0.5) * w, s * (h / 2 + 0.35), 0.3), V(0.45, 0.45, 0.45), "#fff6d0", "Neon", { shape = "Ball", move = "chase", phase = i / 5 })
					end
				end
			elseif stage == 4 then
				-- pointed crystals fan out from the corners, a rainbow under and over the words
				for _, s in { -1, 1 } do
					Kit.spectrum(pen, on * at(0, s * (h / 2 + 0.22), 0.05), w + 0.6, 0.26, 0.4, 9, if s > 0 then 0 else 0.5)
					for i = 0, 1 do
						Kit.crystal(pen, on * at(s * (w / 2 + 0.2 - i * 0.9), h / 2 + 0.1, -0.05) * CFrame.Angles(0, 0, rad(-s * (46 - i * 17))) * CFrame.Angles(0, math.pi / 4, 0), 2.7 - i * 0.7, 0.75 - i * 0.12,
							Kit.prism(i * 0.16 + (if s > 0 then 0.35 else 0)), false)
					end
					Kit.crystal(pen, on * at(s * (w / 2 + 0.1), -h / 2, -0.05) * CFrame.Angles(0, 0, rad(-s * 132)) * CFrame.Angles(0, math.pi / 4, 0), 1.9, 0.55, Kit.prism(0.1 + s * 0.2), false)
				end
			elseif stage == 5 then
				local n, rx, ry = 32, w / 2 + 1.6, h / 2 + 1
				for i = 0, n - 1 do
					local a = i / n * math.pi * 2
					put(on * at(math.cos(a) * rx, math.sin(a) * ry, 0.1), V(1.25 * math.max(1, w / 16), 0.2, 0.2), if i % 2 == 1 then "#5aebff" else "#c07bff", "Neon",
						{ rz = math.deg(math.atan2(math.cos(a) * ry, -math.sin(a) * rx)), move = "chase", phase = i / n * 2 })
				end
				for _, moon in { { 0.6, "#ffd36a", 0.8 }, { 3.6, "#ff7fd0", 0.65 } } :: { { any } } do
					put(on * at(math.cos(moon[1]) * rx, math.sin(moon[1]) * ry, 0.4), V(1, 1, 1) * moon[3] * 2, moon[2], "Plain", { shape = "Ball" })
				end
			end
		end
	end
end

return Shell
