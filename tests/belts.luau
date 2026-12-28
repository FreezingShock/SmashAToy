-- The hall belt's moving pieces: the ones out of sight may stand still, but none in view ever does.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local V, CF = roblox.Vector3, roblox.CFrame
local check = Arcade.check

local game = Arcade.start()
game.enter()

local camera = Mock.workspace.CurrentCamera
local slats = {}
for _, part in Mock.workspace:FindFirstChild("BeltArrows"):GetChildren() do
	if part.Name == "BeltSlat" then
		table.insert(slats, part)
	end
end
check(#slats > 100, "the belt has its slats")

-- in front of the camera and near enough to be looked at
local function inView(position: any): boolean
	local to = position - camera.CFrame.Position
	return to.Magnitude < 200 and to:Dot(camera.CFrame.LookVector) > 1
end

-- turn about and wait, so that pieces come and go out of sight, then watch each new view
local eyes = { V.new(0, 9, 0), V.new(-150, 9, 30), V.new(150, 30, -30), V.new(0, 60, 0) }
for turn = 1, 16 do
	local eye = eyes[turn % #eyes + 1]
	local angle = turn * 2.4
	camera.CFrame = CF.lookAt(eye, eye + V.new(math.cos(angle), -0.3, math.sin(angle)))
	Mock.step(3 + turn % 5)
	local was = {}
	for i, part in slats do
		was[i] = part.Position
	end
	Mock.step(0.2)
	for i, part in slats do
		if inView(was[i]) then
			check((part.Position - was[i]).Magnitude > 0.05, `turn {turn}: a slat in view stands still`)
		end
	end
	for i, part in slats do
		if inView(part.Position) then
			for j = i + 1, #slats do
				check((slats[j].Position - part.Position).Magnitude > 1.5, `turn {turn}: two slats stand on one spot`)
			end
		end
	end
end

Arcade.done("belt")
