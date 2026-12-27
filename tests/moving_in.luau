-- A room somebody moves into builds itself in out of voxels (client/Builds): once, and everything ends up standing.
local Arcade = require("./arcade")
local Mock, check = require("./mock"), Arcade.check
Arcade.movingIn = true

local game = Arcade.start()
game.enter()
local plot = game.plot
local Unbuilt = Mock.require(Arcade.client:FindFirstChild("Unbuilt"))
local Builds = Mock.require(Arcade.shared:FindFirstChild("Builds"))

local function unseen(): number
	local n = 0
	for _, d in plot.ClawMachine:GetDescendants() do
		n += if d:IsA("BasePart") and d.LocalTransparencyModifier == 1 then 1 else 0
	end
	return n
end
local function waiting(): number
	local n = 0
	local built = `,{plot:GetAttribute("Built")},`
	for _, thing in Builds.List do
		local bought = string.find(built, `,{thing.id},`, 1, true) ~= nil
		n += if not bought or Unbuilt.stands(plot, thing.id) then 0 else 1
	end
	return n
end

Mock.step(15)
check(waiting() == 0, `everything stands after the build-in: {waiting()} still hidden`)
check(unseen() == 0, "the claw machine can be seen")
-- it happens once: a while later nothing has been taken away again
for _ = 1, 40 do
	Mock.step(0.1)
	check(waiting() == 0 and unseen() == 0, "the room is not built a second time")
end

Arcade.done("moving in")
