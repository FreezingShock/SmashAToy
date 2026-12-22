-- The crack of the bat.
local Fx = require(script.Parent.Parent.Fx)
local Particles = require(script.Parent.Parent.Particles)

return {
	hit = function(ctx: any)
		if ctx.target then
			Particles.play("crack", ctx.target)
			if ctx.own then
				Fx.play("smash", 1.5)
			end
		end
	end,
}
