-- Knuckles landing: a pop for every punch, and a shockwave when both fists come down.
local Fx = require(script.Parent.Parent.Fx)
local Particles = require(script.Parent.Parent.Particles)

return {
	hit = function(ctx: any)
		if not ctx.target then
			return
		end
		Particles.play("punch", ctx.target)
		if ctx.last then
			Particles.play("slam", ctx.target)
			if ctx.own then
				Fx.play("fist_slam")
				if not ctx.calm then
					Fx.shake(1)
				end
			end
		end
	end,
}
