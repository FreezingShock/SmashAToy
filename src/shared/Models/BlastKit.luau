-- Builders for the weapons that shoot, are thrown or explode (Models/Tools). Every one of them is a
-- function(tier) that draws six stages: the same toy each time, in the stage's colors, with more on it.
--   local k = BlastKit.new(tier, own)      own = the colors of stage 0: body, second, trim, glow, glow2, dark
--   k:box, k:ball, k:tube, k:disc ...      add pieces; k.body and the other colors are the stage's
--   return k.list
-- Front is -Z. Neon is what glows, so it is kept for lamps, edges and cores: a weapon that glows all over has no shape.
local Prism = require(script.Parent.ToolKit).Prism

local BlastKit = {}
BlastKit.__index = BlastKit
BlastKit.Prism = Prism

export type Look = { body: { number }, second: { number }, trim: { number }, glow: { number }, glow2: { number }, dark: { number } }

-- stages 1 to 5: steel, neon, gold, crystal, cosmic (Shared/Tiers)
local LOOKS: { Look } = {
	{ body = { 104, 152, 214 }, second = { 62, 88, 146 }, trim = { 232, 242, 255 }, glow = { 90, 226, 255 }, glow2 = { 255, 255, 255 }, dark = { 34, 42, 72 } },
	{ body = { 48, 38, 108 }, second = { 74, 54, 158 }, trim = { 150, 255, 110 }, glow = { 124, 255, 91 }, glow2 = { 255, 74, 206 }, dark = { 22, 17, 52 } },
	{ body = { 255, 186, 36 }, second = { 226, 116, 22 }, trim = { 255, 244, 190 }, glow = { 255, 226, 70 }, glow2 = { 255, 110, 60 }, dark = { 92, 42, 20 } },
	{ body = { 226, 44, 196 }, second = { 116, 52, 232 }, trim = { 84, 206, 255 }, glow = { 255, 36, 170 }, glow2 = { 0, 206, 255 }, dark = { 62, 22, 122 } },
	{ body = { 62, 32, 152 }, second = { 34, 18, 92 }, trim = { 96, 236, 255 }, glow = { 190, 112, 255 }, glow2 = { 255, 92, 208 }, dark = { 14, 9, 40 } },
}
BlastKit.WHITE, BlastKit.INK, BlastKit.STAR = { 255, 255, 255 }, { 30, 26, 48 }, { 255, 226, 120 }

local AXES = { x = { 0, 0, 0 }, y = { 0, 0, 90 }, z = { 0, 90, 0 } }

function BlastKit.new(tier: number, own: Look): any
	local look = if tier <= 0 then own else LOOKS[math.min(tier, #LOOKS)]
	local k: any = table.clone(look)
	k.tier, k.list, k.into = tier, {}, nil
	-- shiny stages have metal trim; the rest are plastic, as a toy is
	k.hard = if tier == 1 or tier == 3 then "Metal" else "SmoothPlastic"
	return setmetatable(k, BlastKit)
end

-- pieces added from here on belong to this group (nil for the body)
function BlastKit:group(name: string?)
	self.into = name
end

function BlastKit:piece(size: { number }, at: { number }, color: { number }, material: string?, shape: string?, rot: { number }?, more: any?): any
	local spec: any = { size, at, color, material or "SmoothPlastic", shape, rot = rot, group = self.into }
	for key, value in more or {} do
		spec[key] = value
	end
	table.insert(self.list, spec)
	return spec
end

function BlastKit:box(size: { number }, at: { number }, color: { number }, material: string?, rot: { number }?, more: any?): any
	return self:piece(size, at, color, material, nil, rot, more)
end

function BlastKit:ball(wide: number, at: { number }, color: { number }, material: string?, more: any?): any
	return self:piece({ wide, wide, wide }, at, color, material, "Ball", nil, more)
end

-- a cylinder along an axis, "x", "y" or "z"
function BlastKit:tube(axis: string, long: number, wide: number, at: { number }, color: { number }, material: string?, more: any?): any
	return self:piece({ long, wide, wide }, at, color, material, "Cylinder", AXES[axis], more)
end

-- placed by a CFrame
function BlastKit:put(cf: CFrame, size: { number }, color: { number }, material: string?, shape: string?, more: any?): any
	local x, y, z = cf:ToEulerAnglesXYZ()
	return self:piece(size, { cf.X, cf.Y, cf.Z }, color, material, shape, { math.deg(x), math.deg(y), math.deg(z) }, more)
end

-- the same piece on the left and on the right
function BlastKit:both(fn: (side: number) -> ())
	fn(1)
	fn(-1)
end

-- a gem standing on `at`, leaning toward `way`: a long lit block and a small one on its shoulder
function BlastKit:gem(at: Vector3, way: Vector3, long: number, color: { number }?)
	if self.tier == 4 then -- each the next color of a cut gem
		self.gems = (self.gems or 0) + 1
		color = Prism[self.gems % #Prism + 1]
	end
	local up = way.Unit
	local side = if math.abs(up.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
	local cf = CFrame.fromMatrix(at + up * long * 0.36, up:Cross(side).Unit, up) * CFrame.Angles(0, math.rad(45), 0)
	self:put(cf, { long * 0.32, long, long * 0.32 }, color or self.glow, "Neon", nil, { clear = 0.12 })
	self:put(cf * CFrame.new(long * 0.18, -long * 0.18, 0) * CFrame.Angles(0, 0, math.rad(-28)), { long * 0.2, long * 0.6, long * 0.2 }, self.trim, "Neon", nil, { clear = 0.2 })
end

-- a five-pointed look from two crossed blocks, on a plane facing `cf`'s -Z
function BlastKit:star(cf: CFrame, wide: number, color: { number }?, material: string?)
	for i = 0, 1 do
		self:put(cf * CFrame.Angles(0, 0, math.rad(45 * i)), { wide, wide, wide * (0.34 + i * 0.08) }, color or self.glow, material or "Neon")
	end
end

-- cubes hanging in the air on a tilted circle; a podium does not count them in the weapon's size
function BlastKit:orbit(middle: CFrame, radius: number, count: number, wide: number)
	for i = 1, count do
		local a = i / count * math.pi * 2
		self:put(middle * CFrame.Angles(0, a, 0) * CFrame.new(radius, 0, 0) * CFrame.Angles(a, a, 0), { wide, wide, wide },
			if i % 3 == 0 then self.STAR elseif i % 2 == 0 then self.glow2 else self.trim, "Neon", nil, { name = "Tier" })
	end
end

-- a hoop of blocks round an axis (CFrame's Y), open in the middle
function BlastKit:hoop(middle: CFrame, radius: number, count: number, thick: number, tall: number, color: { number }, material: string?, more: any?)
	local long = 2 * radius * math.tan(math.pi / count) + thick * 0.35
	for i = 1, count do
		self:put(middle * CFrame.Angles(0, i / count * math.pi * 2, 0) * CFrame.new(radius, 0, 0), { thick, tall, long }, color, material, nil, more)
	end
end

-- the grip every gun shares: a padded handle at the origin, `top` high, with a lit pommel
function BlastKit:grip(top: number)
	local low = -0.72
	self:box({ 0.42, top - low, 0.5 }, { 0, (top + low) / 2, 0 }, self.dark)
	self:box({ 0.5, 0.16, 0.58 }, { 0, low, 0 }, self.trim, self.hard)
	if self.tier >= 2 then
		self:box({ 0.3, 0.08, 0.62 }, { 0, low + 0.02, 0 }, self.glow, "Neon")
	end
end

-- a cartoon eye on a flat side facing `cf`'s -Z: white, pupil and a glint
function BlastKit:eye(cf: CFrame, wide: number, lit: boolean?)
	local flat = CFrame.Angles(0, math.rad(90), 0)
	self:put(cf * flat, { wide * 0.3, wide, wide }, self.WHITE, "SmoothPlastic", "Cylinder")
	self:put(cf * CFrame.new(wide * 0.06, -wide * 0.04, -wide * 0.04) * flat, { wide * 0.3, wide * 0.58, wide * 0.58 }, if lit then self.glow else self.INK, if lit then "Neon" else "SmoothPlastic", "Cylinder")
	self:put(cf * CFrame.new(-wide * 0.08, wide * 0.12, -wide * 0.1), { wide * 0.2, wide * 0.2, wide * 0.24 }, self.WHITE, "Neon")
end

return BlastKit
