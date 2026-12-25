-- lune run tests/roll_anywhere           (from the game folder)
-- ROLL ANYWHERE: without the pass the server starts nothing from far off, with it every machine starts.
local Arcade = require("./arcade")
local Mock = require("./mock")
local check = Arcade.check

local shared, server = Arcade.shared, Arcade.server
local Store = Mock.require(shared:FindFirstChild("Store"))
local game = Arcade.start()
local Sessions = Mock.require(server:FindFirstChild("Sessions"))
local Reach = Mock.require(server:FindFirstChild("Reach"))
local me: any = Sessions.all[game.player]
Mock.step(1)

local item = Store.get("roll_anywhere") :: any
check(item and item.name == "ROLL ANYWHERE" and item.price == 49 and item.kind == "pass", "a 49 Robux pass")

local point = me.plot.prompts.claw.Parent
local V = require("@lune/roblox").Vector3
game.goTo(point.Position + V.new(0, 3, 200))
Mock.step(0.2)

table.clear(me.passes)
check(not Reach.near(me.player, point.Position, 16), "without the pass, far is far")
game.toServer:FireServer("play", 1)
Mock.step(0.3)
check(me.game == nil, "and the claw does not start")

me.passes.roll_anywhere = true
check(Reach.near(me.player, point.Position, 16), "with it, anywhere is near enough")
game.toServer:FireServer("play", 1)
Mock.step(0.3)
check(me.game ~= nil, "and the claw starts")
check(me.focus == point, "the machine's room is streamed in")
game.toServer:FireServer("back")
Mock.step(0.3)
check(me.game == nil, "back out")
Mock.step(25, 1)
if not me.unseen then
	check(me.focus == nil, "and the far room is let go")
end

game.toServer:FireServer("sawDeal", "double_coins")
game.toServer:FireServer("sawDeal", "roll_anywhere")
Mock.step(0.3)
check(me.data.offered.roll_anywhere and not me.data.offered.double_coins, "the save remembers the whole screen came")

check(#Mock.errors == 0, "no errors: " .. table.concat(Mock.errors, " | "))
Arcade.done("roll anywhere")
