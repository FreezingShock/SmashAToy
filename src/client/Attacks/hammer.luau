-- The blow: a ring and dust where the head lands. A finisher shakes the floor, toy or not.
local Particles = require(script.Parent.Parent.Particles)

return {
	hit = function(ctx: any)
		if ctx.target then
			Particles.play("pound", ctx.target)
		end
		if ctx.last then
			local at = ctx.target or (ctx.point("tip") or CFrame.identity).Position
			Particles.play("slam", at, { scale = 0.7 })
		end
	end,
}
