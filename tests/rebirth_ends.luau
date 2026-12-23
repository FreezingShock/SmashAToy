-- lune run tests/rebirth_ends
-- However a trip to the rebirth area ends, everything is as it was: a new body at any moment, also while
-- the hatch and the room are half built, and the plain way of Reduce Motion.
local Arcade = require("./arcade")
local Mock = require("./mock")
local Trip = require("./trip")

local check = Arcade.check
local trip = Trip.start(1)
local game, Rebirth, Anim, Music, prompt = trip.game, trip.Rebirth, trip.Anim, trip.Music, trip.prompt
local respawn, look, clean, until_, goTo, press, atTree, down = trip.respawn, trip.look, trip.clean, trip.until_, trip.goTo, trip.press, trip.atTree, trip.down
Mock.step(1)

-- a new body at any moment ends it
for _, wait_ in { 0.6, 2, 3.6, 6, 12 } do
	local before = look()
	goTo(prompt.Parent.Position)
	Mock.step(0.5)
	game.toServer:FireServer("dive")
	Mock.step(wait_, 1 / 30)
	check(Rebirth.active(), `down there after {wait_}`)
	respawn()
	Mock.step(4, 1 / 30)
	clean(`respawned after {wait_}`, before)
end

-- on the way up as well, where a long piece plays
do
	local before = look()
	goTo(prompt.Parent.Position)
	Mock.step(0.5)
	game.toServer:FireServer("dive")
	until_(atTree, 14)
	Mock.step(0.5)
	press("GO BACK UP")
	until_(function()
		return Music.playing() == "ascension"
	end, 3)
	check(Music.playing() == "ascension", "on the way up")
	respawn()
	Mock.step(4, 1 / 30)
	clean("respawned on the way up", before)
	check(Music.playing() ~= "ascension", "a new body ends the piece for the way up")
end

-- and while the hatch or the room is only half built, as on a slow phone: here every frame does the
-- least it can
local share = Rebirth.Share
Rebirth.Share = -1
for _, wait_ in { 0.2, 0.6, 5 } do
	local before = look()
	goTo(prompt.Parent.Position)
	Mock.step(0.5)
	game.toServer:FireServer("dive")
	Mock.step(wait_, 1 / 30)
	check(Rebirth.active() and not atTree(), `still building after {wait_}`)
	respawn()
	Mock.step(4, 1 / 30)
	clean(`half built after {wait_}`, before)
end
Rebirth.Share = share

-- without motion it is a black curtain and the same tree
Anim.setReducedMotion(true)
local before = look()
goTo(prompt.Parent.Position)
Mock.step(0.5)
game.toServer:FireServer("dive")
check(until_(atTree, 5) < 3, "the plain way is short")
Mock.step(0.5)
check(down(), "and the camera is there")
check(not Mock.workspace:FindFirstChild("Hatch"), "and nothing moves")
Mock.step(0.5)
press("GO BACK UP")
until_(function()
	return not Rebirth.active()
end, 6)
Mock.step(1)
clean("plainly", before)
check(trip.stand.Parent, "the console is still there")
Arcade.done("rebirth trip ends")
