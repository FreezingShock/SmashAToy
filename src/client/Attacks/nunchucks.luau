-- A quick smack wherever the loose stick lands.
local Particles = require(script.Parent.Parent.Particles)

return {
	hit = function(ctx: any)
		if ctx.target then
			Particles.play("whack", ctx.target)
		end
	end,
}
