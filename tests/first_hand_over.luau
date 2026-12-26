-- lune run tests/first_hand_over            (from the game folder)
-- The end of a first claw play: the player is put at the pad's edge, a swing from the toy, with a clear
-- view of it from the closest camera zoom to the farthest, in the room the game builds.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local ClawPlayer = require("./claw_player")
local Mock = require("./mock")
local check, shared, client = Arcade.check, Arcade.shared, Arcade.client
local V = roblox.Vector3

local Config = Mock.require(shared:FindFirstChild("Config"))
local Layout = Mock.require(shared:FindFirstChild("MapLayout"))
local Sight = Mock.require(client:FindFirstChild("Sight"))

local game = Arcade.start()
game.enter()

local root = game.rootPart
local line = game.plot:FindFirstChild("Conveyor")
local pad = line:GetAttribute("Frame").Position

-- the free toy off the pad first, as a new player has it by their first play
game.goTo(pad + V.new(0, 1, 11))
for _ = 1, 60 do
	local toy = game.last.state.toy
	if not toy or toy.left <= 0 then
		break
	end
	game.toServer:FireServer("swing", { tool = "hammer", aim = pad + V.new(0, 4, 0) })
	Mock.step(0.8)
end
Mock.step(6)
local claws = ClawPlayer.new(game.player, game.plot)
-- zoomed as far out as it goes
local camera = Mock.workspace.CurrentCamera
game.goTo(game.find("ClawMachine"):FindFirstChild("PromptPoint", true).Position)
camera.Focus = roblox.CFrame.new(camera.CFrame.Position + camera.CFrame.LookVector * 128)
claws:play(1)
Mock.step(1)

local flat = V.new(root.Position.X - pad.X, 0, root.Position.Z - pad.Z)
check(math.abs(flat.Magnitude - (Layout.smashBay.padSize / 2 + Config.Attack.Edge)) < 0.5, `the player ends at the pad, {flat.Magnitude} from its middle`)
check(flat.Magnitude <= Config.Attack.Stand, "inside a swing of the toy")

local head = root.Position + V.new(0, 1.5, 0)
local way = camera.CFrame.LookVector
check(way:Dot((pad - head).Unit) > 0.8, "the camera faces the toy")

-- Where Roblox's camera ends up at a zoom: that far behind the head, drawn in by whatever is solid or
-- large and seen (client/Guide's rule)
local solids = {}
for _, solid in Sight.solids(Mock.workspace) do
	local part = solid.part
	local large = math.max(part.Size.X, part.Size.Y, part.Size.Z) >= 4
	local toy, up = false, part
	while up do
		toy = toy or up.Name == "Toys" or up.Name == "Toy"
		up = up.Parent
	end
	if not toy and ((large and part.CanCollide) or (part.Transparency <= 0.25 and (large or part.CanCollide))) then
		table.insert(solids, solid)
	end
end
check(#solids > 100, "the room is built round them")
local function reach(from, to): number
	local least = 1
	for _, solid in solids do
		local met = Sight.meets(solid, from, to, 0.2)
		if met and met > 0 then
			least = math.min(least, met)
		end
	end
	return least
end
local target = pad + V.new(0, 4, 0)
local claw = game.find("ClawMachine")
local low, high = claw:GetBoundingBox()
for _, zoom in { 0.5, 12.5, 128 } do
	local eye = head - way * zoom
	eye = head:Lerp(eye, reach(head, eye))
	local out = (eye - head).Magnitude
	check(out >= math.min(zoom, 7) - 0.3, `zoom {zoom}: nothing crowds the camera, it stands {out} back`)
	check(reach(eye, target) > 0.9, `zoom {zoom}: the toy is in sight`)
	local inside = low:PointToObjectSpace(eye)
	check(math.abs(inside.X) > high.X / 2 or math.abs(inside.Y) > high.Y / 2 or math.abs(inside.Z) > high.Z / 2, `zoom {zoom}: the camera is not in the claw machine`)
end

-- and the claw's card is out of range
local prompt = claw:FindFirstChild("PromptPoint", true)
local asked = prompt:FindFirstChildOfClass("ProximityPrompt")
check((root.Position - prompt.Position).Magnitude > asked.MaxActivationDistance, "the claw's prompt card is left behind")

check(game.player.CameraMaxZoomDistance == 16, "zoomed far out, the view is brought in for the first hit")

local before = game.last.state.toy.left
game.toServer:FireServer("swing", { tool = "hammer", aim = target })
Mock.step(1.5)
check(game.last.state.toy.left < before, "the first swing lands")

-- walking away gives the zoom back
game.goTo(pad + V.new(60, 0, 0))
local pushed = 0
for _ = 1, 8 do
	Mock.step(0.1)
	pushed = math.max(pushed, game.player.CameraMinZoomDistance)
end
check(pushed > 100, "the camera is pushed back out to their own zoom")
check(game.player.CameraMaxZoomDistance == 128 and game.player.CameraMinZoomDistance == 0.5, "and their limits are as they were")

Arcade.done("first play hand-over")
