-- What the weapons held in the hand share when a blow lands or cuts the air: the effects named in
-- Shared/MeleeEffects, thrown along the blow in the colors of the weapon's stage.
--   return { hit = Strike.new("bat", { sound = "bat_crack", floor = false }) }
-- `floor`: with no toy about, the last blow of a combo lands on the ground.
local Flare = require(script.Parent.Flare)
local Fx = require(script.Parent.Fx)
local Particles = require(script.Parent.Particles)

local Strike = {}

export type Style = {
	sound: string?, -- a hit, on the player's own screen
	last: string?, -- the last blow of a combo, toy or not
	floor: boolean?,
	air: boolean?, -- false: nothing at all for a swing at nothing
	flare: number?, -- how strongly a hit lights up what is round it
}

function Strike.new(name: string, style: Style): (any) -> ()
	return function(ctx: any)
		local tip = ctx.point("tip")
		local at: Vector3 = ctx.target or (tip and tip.Position) or Vector3.zero
		if ctx.last and not ctx.target and style.floor then
			at = Vector3.new(at.X, ctx.floor + 0.2, at.Z)
		end
		local options = ctx.paint({ near = at, way = ctx.way })
		if not ctx.own then
			options.amount = 0.5
		end
		if ctx.last then
			Particles.play(name .. "_end", at, options)
		elseif ctx.target then
			Particles.play(name .. "_hit", at, options)
		elseif style.air ~= false then
			Particles.play(name .. "_air", at, options)
		end
		if not ctx.own then
			return
		end
		if ctx.target or ctx.last then
			Flare.at(at - ctx.way, options.color, (style.flare or 0.7) * (if ctx.last then 1.6 else 1) * (0.8 + 0.1 * ctx.tier))
		end
		if ctx.last and style.last then
			Fx.play(style.last)
		elseif ctx.target and style.sound then
			Fx.play(style.sound)
		end
	end
end

return Strike
