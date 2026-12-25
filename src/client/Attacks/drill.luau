-- What the drill screws out of the toy. The sparks off its point while it turns are `work` in Shared/Attacks.
local Strike = require(script.Parent.Parent.Strike)

return { hit = Strike.new("drill", { air = false, flare = 0.5 }) }
