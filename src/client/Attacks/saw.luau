-- What the saw throws back while it is in the toy.
local Particles = require(script.Parent.Parent.Particles)

return {
	hit = function(ctx: any)
		if ctx.target then
			Particles.play("sawdust", ctx.target)
		end
	end,
}
