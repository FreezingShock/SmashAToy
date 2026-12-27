-- A new player's smash zone, toy and Sell Stand are held for the intro behind PLAY. If the save stops being
-- a first visit while the title is still up (the toy already hit), they stand anyway (client/Builds).
local Arcade = require("./arcade")
local Mock, check = require("./mock"), Arcade.check

local game = Arcade.start()
local plot = game.plot
local Unbuilt = Mock.require(Arcade.client:FindFirstChild("Unbuilt"))
local session = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[game.player]
local ToyPad = Mock.require(Arcade.server:FindFirstChild("ToyPad"))
local toys = Mock.require(Arcade.server:FindFirstChild("ToyList"))

session.data.built.claw = nil -- as for somebody new; the client holds them on the next state
session.dirty = true
Mock.step(1)
for _, id in { "pad", "sell", "toy" } do
	check(not Unbuilt.stands(plot, id), `{id} is held behind the title`)
end
local info = toys.byId[session.data.pad.id]
ToyPad.set(session, info, 1, 3)
session.dirty = true
Mock.step(1)
for _, id in { "pad", "sell", "toy" } do
	check(Unbuilt.stands(plot, id), `{id} stands once the visit is no longer the first`)
end

Arcade.done("intro release")
