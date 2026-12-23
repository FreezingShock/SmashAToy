-- lune run tests/rebirth_home
-- Coming back up from the space room into an Arcade with workers in it: what is due when the camera
-- returns must not fall into one frame. Studio logged frames of up to 127 ms there.
local Arcade = require("./arcade")
local Mock = require("./mock")
local Trip = require("./trip")

local check = Arcade.check
local trip = Trip.start(1, "late")
local game, W = trip.game, Mock.workspace
local roofs = Mock.game:GetService("CollectionService"):GetTagged("Roof")
check(#roofs > 500, "there are ceilings to look at")
Mock.step(1)
local rigs = W:FindFirstChild("WorkerViews")
check(rigs and #rigs:GetChildren() >= 4, "the crew is at work")
local crew = #rigs:GetChildren()

trip.goTo(trip.prompt.Parent.Position)
Mock.step(0.5)
game.toServer:FireServer("dive")
for _ = 1, 14 * 15 do -- fewer frames where none are counted
	Mock.step(1 / 15, 1 / 15)
	if trip.atTree() then
		break
	end
end
check(trip.atTree(), "down at the tree")
check(#rigs:GetChildren() == 0, "no worker is drawn while the camera is in the space room")
local touched = 0
for _, roof in roofs do
	touched += if roof.LocalTransparencyModifier ~= 0 then 1 else 0
end
check(touched == 0, "the ceilings stay as they are meanwhile: changing " .. touched .. " of them twice is what made the longest frame")

local function count(folder: any): number
	return if folder and folder.Parent then #folder:GetDescendants() else 0
end
local function claws(): number
	local all = 0
	for _, child in W:GetChildren() do
		all += if child.Name == "ZoneClaw" then 1 else 0
	end
	return all
end

trip.press("GO BACK UP")
local room = W:FindFirstChild("Cosmos", true)
check(room, "the space room is there")
local far = function()
	return (trip.camera.CFrame.Position - trip.Cosmos.Origin.Position).Magnitude > 900
end
local since: number? = nil
local most = { rigs = 0, claws = 0, shed = 0 }
local before = { rigs = 0, claws = claws(), room = count(room) }
local arrived = nil
local t = 0
while t < 11 do
	-- short frames only while something is due
	local dt = if since ~= nil and t - since < 2.5 then 1 / 30 else 1 / 15
	Mock.step(dt, dt)
	t += dt
	if not since and far() then
		since = t
	end
	local now = { rigs = #rigs:GetChildren(), claws = claws(), room = count(room) }
	if since then
		most.rigs = math.max(most.rigs, now.rigs - before.rigs)
		most.claws = math.max(most.claws, now.claws - before.claws)
		most.shed = math.max(most.shed, before.room - now.room)
		if not arrived and #game.plot.Toy:GetChildren() > 0 then
			arrived = { shut = W:FindFirstChild("Hatch") == nil, after = t - since }
		end
	end
	before = now
	if arrived then
		break
	end
end
check(since, "the camera came back")
check(#rigs:GetChildren() == crew, "the whole crew is back")
check(most.rigs == 1, "one worker is made in a frame, not " .. most.rigs)
check(most.claws <= 1, "one station's claw is made in a frame, not " .. most.claws)
check(most.shed > 0 and most.shed <= 20, "the space room goes a few things at a time, a toy too: " .. most.shed)
check(before.room == 0, "and all of it goes")
check(arrived, "the next toy comes to the pad")
check(arrived and arrived.shut, "once the doors have shut, not onto the open hatch")
check(arrived and arrived.after < 5, "and soon")

Arcade.done("rebirth way home")
