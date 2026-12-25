-- The click on a build button's billboard (client/BuildSign). Stepping on one is in server/BuildPads.
local BuildPads = require(script.Parent.Parent.BuildPads)

local Builds = {}

Builds.handlers = {
	build = BuildPads.click,
}

return Builds
