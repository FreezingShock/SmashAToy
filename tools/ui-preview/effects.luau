-- lune run tools/ui-preview/effects <out.json> [phone] [effect ...]     (from the game folder)
-- Films screen effects (Effects.Screen) for effects.mjs: what every emitter was asked for is moved the way
-- Roblox moves it, measured in Studio (docs/reference/particles.md). Close to Studio, not Studio itself.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")

local out, phone, wanted = process.args[1], false, {}
for i = 2, #process.args do
	if process.args[i] == "phone" then
		phone = true
	else
		table.insert(wanted, process.args[i])
	end
end
local FPS = 30
local COLORS = { common = { 214, 221, 235 }, uncommon = { 92, 235, 110 }, rare = { 70, 170, 255 }, epic = { 190, 90, 255 }, legendary = { 255, 190, 50 }, mythic = { 255, 80, 130 }, divine = { 255, 240, 150 },
	astral = { 120, 130, 255 }, primal = { 255, 90, 40 }, abyssal = { 30, 190, 200 }, eternal = { 120, 255, 200 }, paradox = { 220, 120, 255 }, infinite = { 255, 120, 200 }, cosmic = { 130, 90, 255 }, singularity = { 170, 60, 255 } }

local _, client, shared = Mock.loadProject(".")
local function get(folder: any, name: string): any
	return Mock.require(folder:FindFirstChild(name))
end
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 1
Mock.localPlayer = player
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
local Particles, ParticleIds = get(client, "Particles"), get(shared, "ParticleIds")
Particles.phone = function()
	return phone
end
local files = {}
for name, picture in ParticleIds do
	if picture.id == "" then
		picture.id = "preview://" .. name -- not uploaded yet
	end
	files[picture.id] = name
end

local function between(points: { any }, t: number, get_: (any) -> any): any
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		if t <= b.Time then
			local k = (t - a.Time) / math.max(1e-6, b.Time - a.Time)
			local x, y = get_(a), get_(b)
			return if typeof(x) == "Color3" then x:Lerp(y, k) else x + (y - x) * k
		end
	end
	return get_(points[#points])
end
local function value(point: any): any
	return point.Value
end
local function wide(point: any): number
	return point.Envelope
end
local function round(v: number): number
	return math.round(v * 100) / 100
end

-- every particle of a shot that is alive now
local function draw(list: { any }, shot: any, now: number)
	local p, seed = shot.props, shot.seed % 2147483647
	local function chance(): number -- the same ones every frame
		seed = seed * 48271 % 2147483647
		return seed / 2147483647
	end
	local function pick(range: any): number
		return if range then range.Min + (range.Max - range.Min) * chance() else 0
	end
	for _ = 1, shot.n do
		local life, speed, turn, spin, wild = pick(p.Lifetime), pick(p.Speed), pick(p.Rotation), pick(p.RotSpeed), chance() * 2 - 1
		local way = math.rad((p.EmissionAngle or 0) + (chance() * 2 - 1) * (p.SpreadAngle or 0))
		local rate, first = pick(p.FlipbookFramerate), math.floor(chance() * 16)
		local px, py = chance(), chance()
		local t = shot.age or now - shot.t
		if t < 0 or t >= life then
			continue
		end
		local k, pull, wind = (p.Drag or 0) * math.log(2), if p.Acceleration then p.Acceleration.Y else 0, if p.Acceleration then p.Acceleration.X else 0
		local function moved(v: number, a: number): number
			return if k < 1e-4 then v * t + a * t * t / 2 else (v - a / k) * (1 - math.exp(-k * t)) / k + a * t / k
		end
		local x, y = shot.x + moved(math.sin(way) * speed, wind), shot.y + moved(-math.cos(way) * speed, pull)
		if shot.box then
			x, y = x + (px - 0.5) * shot.box.X, y + (py - 0.5) * shot.box.Y
		end
		local age = t / life
		local size = math.max(0, between(p.Size.Keypoints, age, value) + between(p.Size.Keypoints, age, wide) * wild)
		local squash = if p.Squash then between(p.Squash.Keypoints, age, value) else 0
		local color = between(p.Color.Keypoints, age, value)
		local frame = -1
		if p.FlipbookLayout and p.FlipbookLayout.Name == "Grid4x4" then
			frame = if p.FlipbookMode.Name == "OneShot" then math.min(15, math.floor(age * 16)) else (first + math.floor(t * rate)) % 16
		end
		local shine = 255 * (p.Brightness or 1)
		table.insert(list, { files[p.TextureContent.Uri] or "star", frame, round(x), round(y), round(size * 2 ^ -squash), round(size * 2 ^ squash), round(turn + spin * t),
			round(1 - between(p.Transparency.Keypoints, age, value)), math.floor(color.R * shine), math.floor(color.G * shine), math.floor(color.B * shine), p.Blend or 0, shot.z })
	end
end

local film, gui = {}, Mock.Instance.new("ScreenGui", player)
for _, name in wanted do
	local screen = Mock.Instance.new("Frame", gui)
	local options: any = { color = roblox.Color3.fromRGB(255, 200, 60), accent = roblox.Color3.fromRGB(255, 120, 220), scale = if phone then 0.6 else 1 }
	local tone = COLORS[string.gsub(name, "reveal_", "")]
	if tone then
		options = { color = roblox.Color3.fromRGB(tone[1], tone[2], tone[3]), scale = options.scale }
	end
	local shots, frames = {}, {}
	Mock.onEmit2D = function(emitter: any, _: number, shot: any)
		local p, at, holder = shot.props, shot.at, emitter.Parent
		local offset = p.EmissionOffset or roblox.Vector2.new()
		shot.x, shot.y = at.X.Offset + offset.X * holder.Size.X.Offset, at.Y.Offset + offset.Y * holder.Size.Y.Offset
		shot.z, shot.emitter = p.ZIndex or 1, emitter
		table.insert(shots, shot)
	end
	math.randomseed(5)
	local trail = name == "trail" or name == "fuse"
	local loop = if (name == "glints" or name == "motes" or name == "embers" or name == "petals" or name == "bubbles") and Particles.glitter then Particles.glitter(name, screen, options) else nil
	if not loop and not trail then
		Particles.screen(name, screen, roblox.UDim2.fromOffset(0, 0), options)
	end
	local from, most = Mock.now, 0
	for i = 1, FPS * 3 do
		if trail and i < 50 then
			Particles.screen(name, screen, roblox.UDim2.fromOffset(-200 + i * 8, math.sin(i / 8) * 60), options)
		end
		if loop and i % 1 == 0 then
			for _, e in screen:GetDescendants() do
				if e.ClassName == "ParticleEmitter2D" and math.random() < e.Rate / FPS then
					table.insert(shots, { t = Mock.now, n = 1, seed = math.random(1, 2 ^ 30), props = table.clone(rawget(e, "_props")), x = 0, y = 0, z = e.ZIndex or 1, box = roblox.Vector2.new(360, 360) })
				end
			end
		end
		Mock.step(1 / FPS, 1 / 60)
		local list = {}
		for _, shot in shots do
			if shot.emitter then -- TimeScale slows down what is in the air
				shot.age = (shot.age or 0) + (Mock.now - (shot.seen or shot.t)) * (shot.emitter.TimeScale or 1)
				shot.seen = Mock.now
			end
			draw(list, shot, Mock.now)
		end
		for _, d in screen:GetDescendants() do -- before ParticleEmitter2D every particle was a picture
			if d.ClassName == "ImageLabel" and files[d.Image] then
				local c, q, s = d.ImageColor3, d.Position, d.Size
				table.insert(list, { files[d.Image], -1, q.X.Offset, q.Y.Offset, s.X.Offset / 2, s.Y.Offset / 2, d.Rotation or 0, 1 - (d.ImageTransparency or 0), math.floor(c.R * 255), math.floor(c.G * 255), math.floor(c.B * 255), 0, d.ZIndex or 1 })
			end
		end
		table.sort(list, function(a, b)
			return a[13] < b[13]
		end)
		most = math.max(most, #list)
		frames[i] = list
	end
	assert(#Mock.errors == 0, Mock.errors[1])
	film[name] = { frames = frames, most = most }
	print(name, "at most", most, "seconds", Mock.now - from)
end
fs.writeFile(out, serde.encode("json", { fps = FPS, order = wanted, film = film }))
