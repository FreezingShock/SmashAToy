-- The blow: a star of light and a heavy ring. The last of a combo makes the ground jump, toy or not.
local Strike = require(script.Parent.Parent.Strike)

return { hit = Strike.new("hammer", { floor = true, last = "fist_slam", flare = 1 }) }
