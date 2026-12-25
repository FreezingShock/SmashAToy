-- Knuckles landing: a ring of air for every punch, and a shockwave when both fists come down.
local Fx = require(script.Parent.Parent.Fx)
local Strike = require(script.Parent.Parent.Strike)

local strike = Strike.new("punch", { last = "fist_slam", flare = 0.6 })

return {
	hit = function(ctx: any)
		strike(ctx)
		if ctx.last and ctx.target and ctx.own and not ctx.calm then
			Fx.shake(1)
		end
	end,
}
