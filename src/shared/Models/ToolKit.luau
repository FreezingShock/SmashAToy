-- Draws weapons in one toy look: fat round shapes, dark joints, a lit heart. Used by the files in
-- Models/Tools that give a different model for every tier (shared/Tiers).
--   local k = Kit.new(tier, { body = ..., trim = ..., ... })   the second is the weapon's own colors, for tier 0
--   k:tube({ x, y, z }, "y", length, across, "body")            colors are names in Kit.Looks or { r, g, b }
--   return k.list                                              pieces, written as in ToolModels
-- `k.group` puts what is drawn next in a moving group; `k.name = "Tier"` marks what floats around the
-- weapon, which the podium leaves out when it measures it.
local Kit = {}
Kit.__index = Kit

-- body and dark: the shape. trim: edges and caps. glow, glow2: lit. grip: where hands go.
-- skin is the material of the body, edge of the trim
-- Lit colors keep one channel low: Studio's bloom turns anything paler into plain white.
Kit.Looks = {
	{ body = { 142, 170, 214 }, dark = { 58, 72, 112 }, trim = { 232, 241, 255 }, glow = { 70, 214, 255 }, glow2 = { 70, 214, 255 }, grip = { 44, 54, 88 }, skin = "Metal", edge = "Metal" },
	{ body = { 62, 46, 132 }, dark = { 34, 24, 76 }, trim = { 96, 74, 190 }, glow = { 110, 255, 70 }, glow2 = { 255, 60, 190 }, grip = { 30, 22, 66 }, skin = "SmoothPlastic", edge = "SmoothPlastic" },
	{ body = { 255, 186, 36 }, dark = { 158, 84, 22 }, trim = { 255, 236, 140 }, glow = { 255, 206, 30 }, glow2 = { 255, 52, 84 }, grip = { 128, 32, 48 }, skin = "Metal", edge = "Metal" },
	{ body = { 196, 44, 214 }, dark = { 86, 24, 160 }, trim = { 84, 206, 255 }, glow = { 255, 36, 170 }, glow2 = { 0, 206, 255 }, grip = { 62, 22, 122 }, skin = "SmoothPlastic", edge = "SmoothPlastic" },
	{ body = { 66, 34, 156 }, dark = { 30, 14, 84 }, trim = { 126, 88, 236 }, glow = { 176, 84, 255 }, glow2 = { 60, 226, 255 }, grip = { 24, 12, 64 }, skin = "SmoothPlastic", edge = "Metal", star = { 255, 224, 96 } },
}

-- what light turns into in a cut gem: the lit parts of CRYSTAL take turns, and its sparks are any of them
Kit.Prism = { { 255, 36, 170 }, { 0, 206, 255 }, { 144, 60, 255 }, { 255, 176, 0 }, { 0, 232, 140 } }

local LIT = { glow = true, glow2 = true, star = true }
local TURN = { x = { 0, 0, 0 }, y = { 0, 0, 90 }, z = { 0, 90, 0 } } -- a cylinder lies along x

function Kit.new(tier: number, own: { [string]: any }): any
	local look = if tier <= 0 then own else Kit.Looks[tier]
	return setmetatable({ tier = tier, look = look, list = {} }, Kit)
end

function Kit.add(self, size: { number }, at: { number }, color: any, material: string?, shape: string?, rot: { number }?)
	local lit = LIT[color]
	table.insert(self.list, {
		size, at, if type(color) == "string" then self.look[color] else color,
		material or (if lit then "Neon" elseif color == "body" then self.look.skin or "SmoothPlastic" elseif color == "trim" then self.look.edge or "SmoothPlastic"
			elseif color == "grip" then "Fabric" else "SmoothPlastic"),
		shape, rot = rot, group = self.group, name = self.name,
	})
end

-- a round bar, `long` along the axis and `across` thick
function Kit.tube(self, at: { number }, axis: string, long: number, across: number, color: any, material: string?)
	Kit.add(self, { long, across, across }, at, color, material, "Cylinder", TURN[axis])
end

function Kit.ball(self, at: { number }, across: number, color: any, material: string?)
	Kit.add(self, { across, across, across }, at, color, material, "Ball")
end

function Kit.box(self, at: { number }, size: { number }, color: any, material: string?, rot: { number }?)
	Kit.add(self, size, at, color, material, nil, rot)
end

local function spot(axis: string, at: { number }, turn: number, far: number): ({ number }, { number })
	local a, b, deg = math.cos(turn) * far, math.sin(turn) * far, math.deg(turn)
	if axis == "x" then
		return { at[1], at[2] + a, at[3] + b }, { deg, 0, 0 }
	elseif axis == "y" then
		return { at[1] + b, at[2], at[3] + a }, { 0, deg, 0 }
	end
	return { at[1] - b, at[2] + a, at[3] }, { 0, 0, deg }
end

-- `n` blocks round an axis, `far` from it. size = { along the way round, outward, along the axis }
function Kit.around(self, at: { number }, axis: string, n: number, far: number, size: { number }, color: any, material: string?, start: number?)
	local box = if axis == "x" then { size[3], size[2], size[1] } elseif axis == "y" then { size[1], size[3], size[2] } else size
	for i = 1, n do
		local where, rot = spot(axis, at, (i / n) * math.pi * 2 + math.rad(start or 0), far)
		Kit.box(self, where, table.clone(box), if type(color) == "table" and type(color[1]) ~= "number" then color[i % #color + 1] else color, material, rot)
	end
end

-- a block standing on `at` and pointing along `way`, on its edge; `sharp` adds a thinner point
function Kit.shard(self, at: { number }, way: { number }, long: number, wide: number, color: any, material: string?, sharp: boolean?)
	if self.tier == 4 and LIT[color] then -- every lit crystal is the next color of the gem
		self.gems = (self.gems or 0) + 1
		color, material = Kit.Prism[self.gems % #Kit.Prism + 1], "Neon"
	end
	local up = Vector3.new(way[1], way[2], way[3]).Unit
	local side = (if math.abs(up.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis):Cross(up).Unit
	local from = Vector3.new(at[1], at[2], at[3])
	local frame = CFrame.fromMatrix(from, side, up, side:Cross(up)) * CFrame.Angles(0, math.rad(45), 0)
	local x, y, z = frame:ToEulerAnglesXYZ()
	local rot = { math.deg(x), math.deg(y), math.deg(z) }
	local body = from + up * long * 0.5
	Kit.box(self, { body.X, body.Y, body.Z }, { wide, long, wide }, color, material, rot)
	if sharp then
		local tip = from + up * long * 1.14
		Kit.box(self, { tip.X, tip.Y, tip.Z }, { wide * 0.55, long * 0.34, wide * 0.55 }, color, material, rot)
	end
end

-- a four pointed star, flat across `axis`
function Kit.star(self, at: { number }, axis: string, size: number, thick: number, color: any)
	for _, turn in { 0, 45 } do
		local across = if turn == 0 then size else size * 0.78
		if axis == "x" then
			Kit.box(self, at, { thick, across, across }, color, nil, { turn, 0, 0 })
		elseif axis == "y" then
			Kit.box(self, at, { across, thick, across }, color, nil, { 0, turn, 0 })
		else
			Kit.box(self, at, { across, across, thick }, color, nil, { 0, 0, turn })
		end
	end
end

-- a wrapped handle from `low` to `high` up the y axis, with a knob at the bottom
function Kit.handle(self, low: number, high: number, across: number, knob: number)
	Kit.tube(self, { 0, (low + high) / 2, 0 }, "y", high - low, across, "grip")
	local n = math.max(2, math.floor((high - low) / 0.42))
	for i = 1, n do
		Kit.tube(self, { 0, low + (high - low) * (i - 0.5) / n, 0 }, "y", 0.08, across + 0.07, "dark")
	end
	Kit.ball(self, { 0, low - knob * 0.2, 0 }, knob, "trim")
	Kit.tube(self, { 0, low + 0.04, 0 }, "y", 0.12, knob * 1.06, "glow")
end

return Kit
