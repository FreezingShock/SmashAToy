-- lune run tests/rebirth_ends
-- A new body ends a trip to the rebirth area at any moment, and everything is as it was, the music too.
-- Half-built trips and Reduce Motion are in rebirth_plain.
local Arcade = require("./arcade")
local Mock = require("./mock")
local Trip = require("./trip")

local check = Arcade.check
local trip = Trip.start(1)
local game, Rebirth, Music, prompt = trip.game, trip.Rebirth, trip.Music, trip.prompt
local respawn, look, clean, until_, goTo, press, atTree = trip.respawn, trip.look, trip.clean, trip.until_, trip.goTo, trip.press, trip.atTree
Mock.step(1)

-- a new body at any moment ends it
for _, wait_ in { 0.6, 2, 3.6, 6, 12 } do
	local before = look()
	goTo(prompt.Parent.Position)
	Mock.step(0.5, 1 / 30)
	game.toServer:FireServer("dive")
	Mock.step(wait_, 1 / 30)
	check(Rebirth.active(), `down there after {wait_}`)
	respawn()
	Mock.step(4, 1 / 30)
	clean(`respawned after {wait_}`, before)
end

-- on the way up as well, where a long piece plays: before it starts, while the camera climbs, so that the
-- new body comes when the trip is nearly over, and in the Arcade again
for _, wait_ in { 0.5, 3, 5.5 } do
	local before = look()
	goTo(prompt.Parent.Position)
	Mock.step(0.5, 1 / 30)
	game.toServer:FireServer("dive")
	until_(atTree, 14)
	press("GO BACK UP")
	Mock.step(wait_, 1 / 30)
	check(Rebirth.active() and (Music.playing() == "ascension") == (wait_ > 1), `on the way up for {wait_}`)
	respawn(function()
		check(Music.playing() ~= "ascension", `dying after {wait_} on the way up ends its piece`)
	end)
	check(Music.playing() ~= "ascension", `and it does not start again ({wait_})`)
	Mock.step(4, 1 / 30)
	clean(`respawned after {wait_} on the way up`, before)
end
Arcade.done("rebirth trip ends")
