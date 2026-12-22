-- The gradients highlights wear: a deep, a plain and a light version of one color, so a thing glows in its
-- own rarity. Tables are made once and kept, since GlowBars mixes each table it has not seen before.
local Rarity = require(script.Parent.Rarity)

local GlowLooks = {}

local made: { [string]: { Color3 } } = {}

-- dark, plain, light, plain: it closes on itself, so it can run round without a seam. The two ends are
-- there twice, so they show as bands and not just as a passing tint
function GlowLooks.of(color: Color3): { Color3 }
	local key = color:ToHex()
	local known = made[key]
	if known then
		return known
	end
	local h, s, v = color:ToHSV()
	local gray = s < 0.12
	local deep = Color3.fromHSV(h, if gray then s else math.min(1, s * 1.15), v * (if gray then 0.55 else 0.38)) -- a dark gray is lost against the hall
	local plain = Color3.fromHSV(h, if gray then s else math.min(1, s * 1.1), v)
	local light = color:Lerp(Color3.new(1, 1, 1), if gray then 0.6 else 0.35)
	local out = { deep, deep, plain, light, light, plain }
	made[key] = out
	return out
end

local dims: { [string]: { Color3 } } = {}

-- the same without its light end, for a small thing that has to stay readable through the glow
function GlowLooks.dim(color: Color3): { Color3 }
	local key = color:ToHex()
	local out = dims[key]
	if not out then
		local full = GlowLooks.of(color)
		out = { full[1], full[1]:Lerp(full[3], 0.7) }
		dims[key] = out
	end
	return out
end

-- A trait's own colors, with a dark end so the gradient always shows, and no white: neon white is only glare.
-- `list` is RGB triples. The caller keeps the table.
function GlowLooks.cycle(list: { { number } }): { Color3 }
	local first = Color3.fromRGB(list[1][1], list[1][2], list[1][3])
	local h, s, v = first:ToHSV()
	local out = { Color3.fromHSV(h, math.min(1, s * 1.3), v * 0.4) }
	for _, c in list do
		local color = Color3.fromRGB(c[1], c[2], c[3])
		local hue, full, bright = color:ToHSV()
		if full < 0.35 and bright > 0.6 then
			color = Color3.fromHSV(if full < 0.05 then h else hue, 0.35, bright)
		end
		table.insert(out, color)
	end
	return out
end

-- a rarity's own gradient; nil for a name that is not one
function GlowLooks.rarity(name: string?): { Color3 }?
	local info = Rarity.Info[name or ""]
	return if info then GlowLooks.of(Color3.fromRGB(info.trim[1], info.trim[2], info.trim[3])) else nil
end

return GlowLooks
