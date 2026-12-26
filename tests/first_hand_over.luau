-- lune run tests/first_hand_over            (from the game folder)
-- The end of a first claw play, and the view after later ones: the player is put at the pad's edge, a swing from the toy, with a clear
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

-- later plays: from everywhere the claw can be played, the view ends on the toy at the player's own zoom
local Claw = game.find("ClawMachine")
local point = Claw:FindFirstChild("PromptPoint", true).Position
local middle = Claw:GetBoundingBox().Position
local out = V.new(point.X - middle.X, 0, point.Z - middle.Z).Unit
local side = V.new(-out.Z, 0, out.X)
local toy = game.plot:FindFirstChild("Toy"):GetChildren()[1]
local low, high = V.one * math.huge, -V.one * math.huge
for _, part in toy:GetDescendants() do
	if part:IsA("BasePart") and part.Transparency < 0.8 then
		low, high = low:Min(part.Position), high:Max(part.Position)
	end
end
local heart = (low + high) / 2
local all = Sight.solids(Mock.workspace)
local spots, moved = 0, {}
for _, ahead in { 0, 4, 8, 12, 15 } do
	for _, along in { -10, -5, 0, 5, 10 } do
		local spot = point + out * ahead + side * along
		local taken = false -- a part a body cannot stand in
		for _, solid in all do
			local chest = V.new(spot.X, pad.Y + 3, spot.Z)
			taken = taken or (solid.part.CanCollide and Sight.meets(solid, chest, chest, 1) ~= nil)
		end
		if not taken and (spot - point).Magnitude <= Config.Claw.PlayRange then
			spots += 1
			local head = V.new(spot.X, pad.Y + 4.5, spot.Z)
			for _, zoom in { 0.5, 12.5, 128 } do
				local look = Sight.toward(head, toy, zoom, game.character, all)
				if not look then
					moved[zoom] = (moved[zoom] or 0) + 1
					continue
				end
				local eye = head - look * zoom
				check(Sight.drawn(head, eye, game.character) == eye, `the camera stands all the way out at {zoom}`)
				for name, size in { desktop = roblox.Vector2.new(1600, 900), phone = roblox.Vector2.new(844, 390) } do
					rawget(camera, "_props").ViewportSize = size
					camera.CFrame, camera.FieldOfView = roblox.CFrame.lookAt(eye, head), 70
					local at = camera:WorldToScreenPoint(heart)
					check(at.X > size.X * 0.1 and at.X < size.X * 0.9 and at.Y > 0 and at.Y < size.Y, `{name}: the toy is on screen at zoom {zoom} from {ahead}, {along} ({at.X}, {at.Y})`)
				end
			end
		end
	end
end
print(`spots: {spots}; no clear angle from {moved[0.5] or 0} at closest, {moved[12.5] or 0} at default, {moved[128] or 0} at farthest`)
check((moved[0.5] or 0) == 0, "in first person there is always a look at the toy")
check((moved[12.5] or 0) <= spots / 4, "and at the default zoom from nearly everywhere")

-- and one played through: they stay at the machine, and the view is handed back on the toy
game.goTo(pad + V.new(0, 1, 11))
for _ = 1, 60 do
	local held = game.last.state.toy
	if not held or held.left <= 0 then
		break
	end
	game.toServer:FireServer("swing", { tool = "hammer", aim = pad + V.new(0, 4, 0) })
	Mock.step(0.8)
end
Mock.step(6)
camera.CameraType = roblox.Enum.CameraType.Custom
camera.CFrame = roblox.CFrame.lookAt(point + out * 11 + V.new(0, 6, 0), point)
camera.Focus = roblox.CFrame.new(camera.CFrame.Position + camera.CFrame.LookVector * 12.5)
-- standing where a body can, a few studs out from the machine's front
local stand = V.new(point.X, pad.Y + 3, point.Z) + out * 4
claws.start = function(self, tier)
	ClawPlayer.start(self, tier)
	root.CFrame = roblox.CFrame.new(stand)
end
claws:play(1)
Mock.step(1)
check((root.Position - stand).Magnitude < 0.5, "a later play leaves them where they stand")
local won = (game.plot:FindFirstChild("Toy"):GetChildren()[1]):GetBoundingBox().Position
local seen = root.Position + V.new(0, 1.5, 0)
check(camera.CFrame.LookVector:Dot((won - seen).Unit) > math.cos(math.rad(45)), "looking at the new toy")

Arcade.done("first play hand-over and later views")
