-- The tail of sparks the saw throws while it is in the toy. Those it always throws are `work` in Shared/Attacks.
local Strike = require(script.Parent.Parent.Strike)

return { hit = Strike.new("saw", { air = false, flare = 0.5 }) }
