-- Saves through trouble: autosave, another server taking over, failed loads, crashed locks, shutdown.
local Arcade = require("./arcade")
local Mock = require("./mock")
local saves = require("./saves")

local server, shared, check = Arcade.server, Arcade.shared, Arcade.check

local game = Arcade.start()
game.enter() -- moving pictures off: nothing here looks at them, and they make each long wait slower
-- another server is checked for the progress it reads back
game.rejoin(function(data)
	data.tools.nuke = true
end)

saves.servers(check, { player = game.player, server = server, shared = shared, character = game.character })

Arcade.done("save outage")
