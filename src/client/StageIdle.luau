-- What the two top stages of every weapon do while they are only held (client/Attack runs it):
--   CRYSTAL  glows: a soft light round it that breathes, with glints, and the colors of a cut gem run over its lit parts
--   COSMIC   streaks of light revolve round it on tilted rings, each with a star at its head
-- Where the streaks go is `swirl` in the weapon's Shared/Attacks file, or worked out from its pieces:
--   swirl = { at = { x, y, z }, axis = "x" | "y" | "z", out = studs from the middle, long = studs they
--             climb along the axis, on = the group they follow }
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ToolKit = require(Shared:WaitForChild("Models"):WaitForChild("ToolKit"))
local ToolModels = require(Shared:WaitForChild("Models"):WaitForChild("ToolModels"))
local WeaponGlow = require(Shared:WaitForChild("WeaponGlow"))

local Particles = require(script.Parent.Particles)
local Settings = require(script.Parent.Settings)

local StageIdle = {}
StageIdle.__index = StageIdle

StageIdle.Crystal, StageIdle.Cosmic = 4, 5

local ARC = math.rad(150) -- how much of its ring a streak covers
local REACH = 4 / 3 * math.tan(ARC / 4) -- a curve's handles, for a part of a circle this long
local PULSE = 1 / 15 -- seconds between changes of the lit parts
local RINGS, PHONE_RINGS, LOW_RINGS = 3, 2, 2
local WHITE = Color3.new(1, 1, 1)
local PRISM = {}
for i, color in ToolKit.Prism do
	PRISM[i] = Color3.fromRGB(color[1], color[2], color[3])
end
local AXES = {
	x = CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, Vector3.xAxis, -Vector3.zAxis),
	y = CFrame.identity,
	z = CFrame.fromMatrix(Vector3.zero, Vector3.xAxis, Vector3.zAxis, -Vector3.yAxis),
}

-- round the middle of the weapon, along its longest side
local function measure(id: string, tier: number): any
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, spec in ToolModels.dressed(id, tier) do
		if spec.name ~= "Tier" then
			local at, half = Vector3.new(spec[2][1], spec[2][2], spec[2][3]), Vector3.one * math.min(spec[1][1], spec[1][2], spec[1][3]) / 2
			low, high = low:Min(at - half), high:Max(at + half)
		end
	end
	local size, middle = high - low, (low + high) / 2
	local axis = if size.Y >= size.X and size.Y >= size.Z then "y" elseif size.Z >= size.X then "z" else "x"
	local across = if axis == "y" then math.max(size.X, size.Z) elseif axis == "z" then math.max(size.X, size.Y) else math.max(size.Y, size.Z)
	return { at = { middle.X, middle.Y, middle.Z }, axis = axis, out = math.clamp(across / 2 + 0.35, 0.6, 2.4), long = (size :: any)[string.upper(axis)] * 0.5 }
end

-- the color of the gem at `x`, which runs through all of them
local function prism(x: number): Color3
	local i = math.floor(x)
	return PRISM[i % #PRISM + 1]:Lerp(PRISM[(i + 1) % #PRISM + 1], x - i)
end

-- a part has its own color most of the time, so that what is thrown looks like what was held; now and then
-- another color of the gem passes over it
local function gleam(own: Color3, x: number, i: number): Color3
	local turn = math.floor(x)
	local near = math.max(0, 1 - math.abs((x - turn) * 2 - 1) / 0.35)
	return if near == 0 then own else own:Lerp(PRISM[(turn + i) % #PRISM + 1], math.min(1, near * 1.6))
end

function StageIdle.swirl(id: string, tier: number, data: any): any
	return data.swirl or measure(id, tier)
end

-- `on` is the part it follows and `middle` the middle of the rings on it. `parts` may flush.
function StageIdle.new(id: string, tier: number, on: BasePart, middle: CFrame, swirl: any, parts: { BasePart }): any
	local main, accent = WeaponGlow.of(id, tier)
	local self = setmetatable({
		tier = tier, main = main, accent = accent, middle = middle * AXES[swirl.axis or "y"], out = swirl.out, long = swirl.long or 0,
		time = 0, next = 0, low = false, streaks = {}, loops = {}, made = {}, lit = {}, seen = true,
	}, StageIdle)
	for _, part in parts do
		local c = part.Color
		if part.Material == Enum.Material.Neon and math.max(c.R, c.G, c.B) > 0.2 then -- the black hole stays black
			table.insert(self.lit, { part = part, color = c })
		end
	end
	local phone = Particles.phone()
	local center = Instance.new("Attachment")
	center.CFrame = self.middle
	center.Parent = on
	table.insert(self.made, center)
	table.insert(self.loops, Particles.attach(if tier == StageIdle.Crystal then "crystal_idle" else "cosmic_idle", on,
		{ on = center, color = main, accent = accent, scale = swirl.out, amount = if phone then 0.5 else 1 }))
	if tier == StageIdle.Crystal then
		if not phone then
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness, light.Shadows = main, 8, 0.5, false
			light.Parent = center
			self.light = light
		end
		return self
	end
	for i = 1, if phone then PHONE_RINGS else RINGS do
		local tail, head = Instance.new("Attachment"), Instance.new("Attachment")
		tail.Parent, head.Parent = on, on
		local streak: any = { tail = tail, head = head, beams = {} }
		local color, other = if i % 2 == 1 then main else accent, if i % 2 == 1 then accent else main
		-- a soft wide one under a thin hot one
		for layer = 1, if phone then 1 else 2 do
			local thin = layer == 1
			local beam = Instance.new("Beam")
			beam.Attachment0, beam.Attachment1 = tail, head
			beam.CurveSize0, beam.CurveSize1 = REACH * swirl.out, REACH * swirl.out
			beam.Segments, beam.FaceCamera = 14, true
			beam.Width0, beam.Width1 = 0, if thin then 0.24 else 0.85
			beam.LightEmission, beam.LightInfluence = 1, 0
			beam.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, other), ColorSequenceKeypoint.new(0.6, color), ColorSequenceKeypoint.new(1, if thin then color:Lerp(WHITE, 0.75) else color) })
			beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, if thin then 0.3 else 0.75), NumberSequenceKeypoint.new(1, if thin then 0 else 0.4) })
			beam.Parent = on
			table.insert(streak.beams, beam)
		end
		table.insert(self.made, tail)
		table.insert(self.made, head)
		table.insert(self.streaks, streak)
		streak.loop = Particles.attach("cosmic_head", on, { on = head, color = color, accent = other, amount = if phone then 0.4 else 1 })
	end
	self:place()
	return self
end

function StageIdle.place(self)
	local t = self.time
	for i, streak in self.streaks do
		local part = i / #self.streaks
		local way = if i == 2 then -1 else 1 -- one goes the other way round
		-- each ring leans, the lean itself turns, and it rides up and down the weapon
		local ring = self.middle * CFrame.new(0, math.sin(t * 1.1 + part * 6.3) * self.long / 2, 0)
			* CFrame.Angles(0, t * 0.6 + part * math.pi * 2, 0) * CFrame.Angles(math.rad(26), 0, 0)
		local turn = way * (t * (3.6 + i * 0.7) + part * math.pi * 2)
		for _, one in { { streak.tail, -way * ARC }, { streak.head, 0 } } do
			-- a curve leaves an attachment along its x axis: that has to be the way the streak travels
			local angle = turn + one[2]
			local out, along = Vector3.new(math.cos(angle), 0, math.sin(angle)), Vector3.new(-math.sin(angle), 0, math.cos(angle)) * way
			one[1].CFrame = ring * CFrame.fromMatrix(out * self.out, along, Vector3.yAxis)
		end
	end
end

function StageIdle.show(self, seen: boolean)
	local low = Particles.low() -- fewer rings, only their thin streaks, and no light
	if seen == self.seen and low == self.low then
		return
	end
	self.seen, self.low = seen, low
	for i, streak in self.streaks do
		local kept = seen and not (low and i > LOW_RINGS)
		for layer, beam in streak.beams do
			beam.Enabled = kept and not (low and layer > 1)
		end
		streak.loop.rate(if kept then 1 else 0)
	end
	for _, loop in self.loops do
		loop.rate(if seen then 1 else 0)
	end
	if self.light then
		self.light.Enabled = seen and not low
	end
end

-- `rush` 0 to 1: a swing drives it faster. `still` is Reduce Motion. `away`: the weapon has been thrown.
function StageIdle.step(self, dt: number, rush: number, still: boolean, away: boolean?)
	self:show(not away and Settings.get("particles") > 0)
	if not self.seen then
		return
	end
	self.time += dt * (if still then 0.25 else 1 + 1.6 * rush)
	self:place()
	self.next -= dt
	if self.next > 0 then
		return
	end
	self.next = PULSE
	local wave = 0.5 - 0.5 * math.cos(self.time * 2.4)
	if self.light then
		self.light.Brightness = 0.35 + 0.5 * wave
		self.light.Color = prism(self.time * 0.5)
	end
	for i, one in self.lit do
		-- never toward white: Studio's bloom does that by itself. The light of a cosmic weapon wanders over it.
		one.part.Color = if self.tier == StageIdle.Crystal then gleam(one.color, self.time * 0.3 + i * 0.17, i)
			else one.color:Lerp(if i % 2 == 0 then self.main else self.accent, 0.5 - 0.5 * math.cos(self.time * 1.8 + i * 0.9))
	end
end

function StageIdle.destroy(self)
	for _, loop in self.loops do
		loop:stop()
	end
	for _, streak in self.streaks do
		streak.loop:stop()
		for _, beam in streak.beams do
			beam:Destroy()
		end
	end
	for _, item in self.made do
		item:Destroy()
	end
	for _, one in self.lit do
		one.part.Color = one.color
	end
end

return StageIdle
