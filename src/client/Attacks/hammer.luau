-- The blow: a ring and dust where the head lands.
local Particles = require(script.Parent.Parent.Particles)

return {
	hit = function(ctx: any)
		if ctx.target then
			Particles.play("slam", ctx.target)
		end
	end,
}
