-- Every toy, machine, prop, stand and character in the game, lit up and looked at from a few sides. The line
-- has to touch the shape all the way round, keep off its face, and stay a gradient. New models are picked up
-- from the catalogs by themselves.
--
-- The picture it is judged by is made here, by shooting a ray at the true shape of every part, and shares
-- nothing with how shared/Outline finds the line.
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local V, CF = roblox.Vector3, roblox.CFrame
local check, shared, server = Arcade.check, Arcade.shared, Arcade.server
local function get(where: any, name: string): any
	return Mock.require(where:FindFirstChild(name))
end
local only = process.args[1] -- lune run tests/outlines <part of a name>: just those, with their numbers

local client = Arcade.client
client.Parent = Mock.game:GetService("ReplicatedStorage")
local player = Mock.Instance.new("Player")
player.Parent = Mock.game:GetService("Players")
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
Mock.Instance.new("PlayerGui", player)
local Outline, GlowBars, GlowLooks = get(shared, "Outline"), get(client, "GlowBars"), get(shared, "GlowLooks")
local world = Mock.Instance.new("Folder", Mock.workspace)

local RES = 110

-- a picture of some parts: 1 where a ray hits one. `view` is the camera, the rest says how big a step is
local function picture(parts: { any }, view: any, left: number, foot: number, step: number, wide: number, tall: number): buffer
	local out = buffer.create(wide * tall)
	for _, part in parts do
		local size, shape = part.Size, if part.Shape then part.Shape.Name else "Block"
		local hx, hy, hz = size.X / 2, size.Y / 2, size.Z / 2
		local seen = view:Inverse() * part.CFrame
		local u0, v0, u1, v1 = math.huge, math.huge, -math.huge, -math.huge
		for n = 0, 7 do
			local p = seen * V.new(if n % 2 == 0 then -hx else hx, if n // 2 % 2 == 0 then -hy else hy, if n // 4 == 0 then -hz else hz)
			local deep = math.max(-p.Z, 0.1)
			u0, v0, u1, v1 = math.min(u0, p.X / deep), math.min(v0, p.Y / deep), math.max(u1, p.X / deep), math.max(v1, p.Y / deep)
		end
		local back = seen:Inverse()
		local o = back.Position
		local _, _, _, a, b, c, d, e, f, g, h, k = back:GetComponents()
		for row = math.max(0, math.floor((v0 - foot) / step)), math.min(tall - 1, math.ceil((v1 - foot) / step)) do
			for column = math.max(0, math.floor((u0 - left) / step)), math.min(wide - 1, math.ceil((u1 - left) / step)) do
				local at = row * wide + column
				if buffer.readu8(out, at) == 0 then
					local u, v = left + (column + 0.5) * step, foot + (row + 0.5) * step
					local dx, dy, dz = a * u + b * v - c, d * u + e * v - f, g * u + h * v - k
					local hit
					if shape == "Ball" then
						local r = math.min(hx, hy, hz)
						local dd, od = dx * dx + dy * dy + dz * dz, o.X * dx + o.Y * dy + o.Z * dz
						hit = od * od - dd * (o:Dot(o) - r * r) > 0
					else
						-- between each pair of sides in turn
						local near, far = 0, math.huge
						local function slab(start: number, way: number, half: number)
							if math.abs(way) < 1e-9 then
								if math.abs(start) > half then
									far = -1
								end
								return
							end
							local p, q = (-half - start) / way, (half - start) / way
							near, far = math.max(near, math.min(p, q)), math.min(far, math.max(p, q))
						end
						slab(o.X, dx, hx)
						if shape == "Cylinder" then
							local r = math.min(hy, hz)
							local dd, od, oo = dy * dy + dz * dz, o.Y * dy + o.Z * dz, o.Y * o.Y + o.Z * o.Z - r * r
							local root = od * od - dd * oo
							if root < 0 then
								far = -1
							elseif dd > 1e-12 then
								near, far = math.max(near, (-od - math.sqrt(root)) / dd), math.min(far, (-od + math.sqrt(root)) / dd)
							elseif oo > 0 then
								far = -1
							end
						else
							slab(o.Y, dy, hy)
							slab(o.Z, dz, hz)
							if shape == "Wedge" then
								-- under the slope: y / hy <= z / hz
								local s, w = o.Y / hy - o.Z / hz, dy / hy - dz / hz
								if math.abs(w) < 1e-9 then
									far = if s > 0 then -1 else far
								elseif w > 0 then
									far = math.min(far, -s / w)
								else
									near = math.max(near, -s / w)
								end
							end
						end
						hit = near < far
					end
					if hit then
						buffer.writeu8(out, at, 1)
					end
				end
			end
		end
	end
	return out
end

type Score = { touch: number, front: number, stray: number, blocks: number }

-- how well the line fits, from `eye`. `lined` is what the line goes round, if not the parts themselves.
local function judge(parts: { any }, eye: any, lined: { any }?): Score
	local cage = GlowBars.cage()
	GlowBars.fit(cage, lined or parts)
	local traced = Outline.trace(cage.items, eye, Outline.Fine)
	check(traced, "there is an outline")
	cage.floor = traced.low.Y
	GlowBars.follow(cage, traced)
	GlowBars.draw(cage, eye, 1, 1, GlowLooks.rarity("Rare"), 0.35, 0, true, false)
	GlowBars.flush()
	local bars = {}
	for _, line in cage.live do
		for _, drawn in line.drawn do
			table.insert(bars, drawn.part)
		end
	end
	local view = CF.lookAt(eye, (traced.low + traced.high) / 2)
	local reach = (traced.high - traced.low).Magnitude / 2 / (traced.low:Lerp(traced.high, 0.5) - eye).Magnitude * 1.3
	local step = reach * 2 / RES / 1.3
	local n = math.ceil(reach * 2 / step)
	local solid = picture(parts, view, -reach, -reach, step, n, n)
	local line = picture(bars, view, -reach, -reach, step, n, n)

	-- what the outside reaches without crossing the shape
	local open = buffer.create(n * n)
	local stack = { 0 }
	buffer.writeu8(open, 0, 1)
	while #stack > 0 do
		local c = table.remove(stack) :: number
		local x = c % n
		for _, to in { if x > 0 then c - 1 else -1, if x < n - 1 then c + 1 else -1, c - n, c + n } do
			if to >= 0 and to < n * n and buffer.readu8(solid, to) == 0 and buffer.readu8(open, to) == 0 then
				buffer.writeu8(open, to, 1)
				table.insert(stack, to)
			end
		end
	end
	local function any(of: buffer, c: number, r: number, value: number): boolean
		local x, y = c % n, c // n
		for row = math.max(0, y - r), math.min(n - 1, y + r) do
			for column = math.max(0, x - r), math.min(n - 1, x + r) do
				if buffer.readu8(of, row * n + column) == value then
					return true
				end
			end
		end
		return false
	end
	local thick = math.ceil(cage.wide / (view.Position - traced.low:Lerp(traced.high, 0.5)).Magnitude / step)
	local rim, touched, lit, front, stray = 0, 0, 0, 0, 0
	for c = 0, n * n - 1 do
		if buffer.readu8(solid, c) == 1 and any(open, c, 1, 1) then
			rim += 1
			touched += if any(line, c, 1, 1) then 1 else 0
		end
		if buffer.readu8(line, c) == 1 then
			lit += 1
			if buffer.readu8(solid, c) == 1 then
				front += if any(solid, c, thick + 1, 0) then 0 else 1 -- nowhere near the background
			else
				stray += if any(solid, c, thick + 1, 1) then 0 else 1 -- hanging in the air
			end
		end
	end
	local score = { touch = touched / rim, front = front / lit, stray = stray / lit, blocks = #bars }
	GlowBars.clear(cage)
	GlowBars.flush()
	return score
end

local SIDES = { V.new(0.25, 0.3, 1), V.new(-0.9, 0.55, 0.8), V.new(1, 0.15, -0.35) } -- the front of a model is its +Z
local worst = { touch = 1, front = 0, stray = 0, blocks = 0 }
local looked = 0
local function test(name: string, model: any, sides: number)
	if only and not string.find(name, only, 1, true) then
		return
	end
	local parts, low, high = {}, V.one * math.huge, V.one * -math.huge
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.95 then
			table.insert(parts, d)
			low, high = low:Min(d.Position - d.Size / 2), high:Max(d.Position + d.Size / 2)
		end
	end
	if #parts == 0 then
		return
	end
	looked += 1
	local far = math.max((high - low).Magnitude * 1.15, 6)
	for i = 1, sides do
		local score = judge(parts, (low + high) / 2 + SIDES[i].Unit * far)
		if only then
			print(string.format("%-28s side %d  touches %.1f%%  front %.1f%%  stray %.1f%%  %d blocks", name, i, score.touch * 100, score.front * 100, score.stray * 100, score.blocks))
		else
			check(score.touch > 0.9, `{name}: the line leaves the shape on {math.round((1 - score.touch) * 100)}% of its edge, side {i}`)
			check(score.front < 0.05, `{name}: {math.round(score.front * 100)}% of the line runs over the front, side {i}`)
			check(score.stray < 0.02, `{name}: {math.round(score.stray * 100)}% of the line hangs in the air, side {i}`)
			check(score.blocks <= 520, `{name}: {score.blocks} blocks is too many, side {i}`)
		end
		worst.touch, worst.front = math.min(worst.touch, score.touch), math.max(worst.front, score.front)
		worst.stray, worst.blocks = math.max(worst.stray, score.stray), math.max(worst.blocks, score.blocks)
	end
	model:Destroy()
end

-- first, that this would notice: a line round a box a little too big, and one round a box inside another
do
	local function box(size: number): any
		return { CFrame = CF.new(0, 2, 0), Size = V.one * size }
	end
	local eye = V.new(4, 6, 11)
	local good = judge({ box(4) }, eye)
	check(good.touch > 0.98 and good.front == 0 and good.stray == 0, "a plain box is outlined right")
	local loose = judge({ box(4) }, eye, { box(5) })
	check(loose.touch < 0.5 and loose.stray > 0.5, `a loose line is caught, got {loose.touch} and {loose.stray}`)
	check(judge({ box(4) }, eye, { box(2.6) }).front > 0.5, "and so is one across the front")
end

-- toys, as big as on the pad, and one of them as small as in the claw machine and as big as they come
local Config, ToyView = get(shared, "Config"), get(server, "ToyView")
for _, module in shared:FindFirstChild("Toys"):GetChildren() do
	local toy = Mock.require(module)
	if type(toy) == "table" and toy.grid then
		test(toy.id, ToyView.new(world, toy, CF.new(), Config.VoxelSize, false).body, 1)
	end
end
local sample = get(shared:FindFirstChild("Toys"), "geode_dragon")
for name, scale in { small = 0.12, colossal = 1.6 } do
	test(`{name} {sample.id}`, ToyView.new(world, sample, CF.new(3, 1, 2) * CF.Angles(0, 0.7, 0), scale, false).body, 3)
end

-- everything in the model catalog: machines at every stage, props, tools
local Catalog, Loader = get(shared:FindFirstChild("Models"), "Catalog"), get(server, "ModelLoader")
for _, entry in Catalog.List do
	test(entry.id, Loader.spawn(world, entry.id, CF.new()), if string.find(entry.id, "^claw_") then 2 else 1)
end
test("sell stand", (get(server, "SellStand").build(world, CF.new())), 3)
local Cast = get(shared, "Cast")
for id in Cast.List do
	test("character " .. id, Cast.build(id, world, CF.new() * CF.Angles(0, math.pi, 0)), 1)
end

-- the colors ----------------------------------------------------------------------------------
do
	local function shades(name: string, colors: { any }, plain: boolean?)
		local dark, light, seen, kinds = 1, 0, {}, 0
		for i = 0, 40 do
			local _, color = GlowBars.shade(colors, i / 40, 0.35, 0, plain)
			local bright = math.max(color.R, color.G, color.B) * 0.5 + (color.R + color.G + color.B) / 6
			dark, light = math.min(dark, bright), math.max(light, bright)
			local key = tostring(color)
			if not seen[key] then
				seen[key] = true
				kinds += 1
			end
		end
		check(kinds >= 6, `{name} is a gradient, got {kinds} shades`)
		return dark, light
	end
	for _, rarity in get(shared, "Rarity").Order do
		local colors = GlowLooks.rarity(rarity)
		local dark, light = shades(rarity, colors)
		check(light - dark > 0.25, `{rarity} runs from dark to light, got {dark} to {light}`)
		local _, s = colors[4]:ToHSV()
		check(rarity == "Common" or s > 0.3, `the light end of {rarity} keeps its color, got {s}`)
	end
	for _, trait in get(shared, "Traits").List do
		local dark, light = shades(trait.id, GlowLooks.cycle(trait.look.aura.cycle))
		check(light - dark > 0.2, `{trait.id} runs from dark to light, got {dark} to {light}`)
		for _, color in GlowLooks.cycle(trait.look.aura.cycle) do
			check(math.min(color.R, color.G, color.B) < 0.72, `{trait.id} never goes white`)
		end
	end
end

print(string.format("%d things: the line touches at least %.1f%% of the edge, at most %.1f%% is on the front and %.1f%% in the air, %d blocks at most",
	looked, worst.touch * 100, worst.front * 100, worst.stray * 100, worst.blocks))
Arcade.done("outline")
