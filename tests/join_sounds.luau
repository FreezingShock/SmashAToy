-- Joining is quiet: your Arcade builds itself in without a build sound (client/Builds), and a thing bought
-- later still has its own.
local Arcade = require("./arcade")
local Mock, check = require("./mock"), Arcade.check
Arcade.movingIn = true

local game = Arcade.start()
local Fx = Mock.require(Arcade.client:FindFirstChild("Fx"))
local heard: { string } = {}
local play = Fx.play
Fx.play = function(name, ...)
	table.insert(heard, string.format("%.1f %s", os.clock() % 1000, name))
	return play(name, ...)
end
-- every sound a Sound in the world makes (Fx.block): when, and how loud
local knocks = 0
game.enter()
for _ = 1, 120 do
	Mock.step(0.1)
end
local Unbuilt = Mock.require(Arcade.client:FindFirstChild("Unbuilt"))
for _, d in Mock.workspace:GetChildren() do
	if d.Name == "BlockSound" then
		knocks += 1
		local s = d:FindFirstChildOfClass("Sound")
		check(s.Volume < 0.3 and s.RollOffMaxDistance <= 80, "a knock is quiet and gone with distance")
	end
end
check(knocks >= 1 and knocks <= 4, `blocks knock as the room builds, from at most four voices: {knocks}`)
for _, line in heard do
	local name = string.match(line, " (.*)$")
	check(name ~= "up_built" and name ~= "up_cheer" and name ~= "up_cubes" and name ~= "up_crumble", `no upgrade sound while moving in: {name}`)
end
check(Unbuilt.stands(game.plot, "claw") and Unbuilt.stands(game.plot, "pad"), "the claw and the smash zone stand")

-- what is bought later still sounds like itself
table.clear(heard)
local Builds = Mock.require(Arcade.client:FindFirstChild("Builds"))
check(Builds.play(game.plot, "sell"), "a bought thing plays its show")
for _ = 1, 60 do
	Mock.step(0.1)
end
check(string.find(table.concat(heard, " "), "up_built", 1, true), "with its own sound")

Arcade.done("join sounds")
