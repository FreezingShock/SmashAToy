-- lune run tests/camera          (from the game folder)
-- What the camera is left looking at: the view handed back after a scene, and the title screen's
-- tour, which may not film through a wall, a sign or a gate.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local check = Arcade.check
local V, CF = roblox.Vector3, roblox.CFrame
local game = Arcade.start()
game.enter()
Mock.step(2)
local Sight = Mock.require(Arcade.client:FindFirstChild("Sight"))

-- the view handed back ------------------------------------------------------------------
local at = CF.new(0, 3, 0) -- facing -Z
local head = at.Position + V.new(0, 1.5, 0)
local function pitch(view): number
	return math.deg(math.asin(view.LookVector.Y))
end
local open = Sight.behind(at, V.new(1, 0, 0), {})
check((open.Position - (head - V.new(12, 0, 0))).Magnitude < 0.01, "it looks the way they were looking, from behind them")
check(pitch(Sight.behind(at, V.new(0, -1, -0.2), {})) > -35.1, "a scene's steep look down is not kept")
check(pitch(Sight.behind(at, V.new(0, 1, -0.2), {})) < 10.1, "nor a look at the ceiling")
local down = Sight.behind(at, V.new(0, -1, 0), {})
check(down.LookVector.Z < -0.5, "looking straight down says nothing: it looks where they face")
local function box(x: number, z: number, wide: number, deep: number): any
	local half = V.new(wide / 2, 10, deep / 2)
	return { frame = CF.new(x, 5, z), half = half, x = x, y = 5, z = z, reach = half.Magnitude }
end
local wall = box(0, 4, 40, 1) -- close behind someone looking along -Z
local turned = Sight.behind(at, V.new(0, 0, -1), { wall })
check((turned.Position - head).Magnitude >= 7, "with a wall right behind them it looks another way")
check(turned.Position.Z < 2.3, "from this side of the wall")

-- the claw machine hands back the player's own view, however its scene left the camera
local camera = Mock.workspace.CurrentCamera
game.rootPart.CFrame = CF.new(0, 3, 0)
camera.CameraType = roblox.Enum.CameraType.Scriptable
camera.CFrame = CF.lookAt(V.new(0, 30, 0), V.new(0, -10, -1))
Sight.giveBack(CF.lookAt(V.new(0, 9, 12), V.new(0, 4.5, 0)))
Mock.step(1)
check(camera.CameraType == roblox.Enum.CameraType.Custom, "the camera is the player's again")
check(pitch(camera.CFrame) > -35.1 and pitch(camera.CFrame) < 10.1, "at a natural angle")
check((camera.Focus.Position - V.new(0, 4.5, 0)).Magnitude < 0.01, "around their head")

-- the guard on a scripted camera -------------------------------------------------------
local Lens = Mock.require(Arcade.client:FindFirstChild("Lens"))
local function block(name: string, at: any, size: any): any
	local part = Mock.Instance.new("Part", Mock.workspace)
	part.Name, part.Size, part.CFrame, part.CanQuery = name, size, CF.new(at), false
	return part
end
local eye = V.new(0, 500, 0) -- far from the map
local view = CF.lookAt(eye, eye + V.new(0, 0, -1))
local sign = block("Sign", eye + V.new(0, 0, -4), V.new(8, 6, 1)) -- no raycast sees it
local thread = block("Thread", eye + V.new(0, 0, -3), V.new(0.1, 20, 0.1))
local subject = block("Subject", eye + V.new(0, 0, -5), V.new(8, 8, 1))
local far = block("Far", eye + V.new(0, 0, -30), V.new(8, 8, 1))
local lens = Lens.new({ subject })
lens.look(view)
check(sign.LocalTransparencyModifier == 1, "what stands in front of the lens is taken out")
check(thread.LocalTransparencyModifier ~= 1, "a thin thing across the middle stays")
check(subject.LocalTransparencyModifier ~= 1, "what is being filmed stays")
check(far.LocalTransparencyModifier ~= 1, "as does everything further off")
lens.restore()
check(sign.LocalTransparencyModifier == 0, "and it is all back afterwards")
-- a fight's guard watches one folder, and leaves floor tiles
local looks = Mock.Instance.new("Folder", Mock.workspace)
looks.Name = "TestLooks"
local post = block("Post", eye + V.new(0, 0, -3), V.new(6, 6, 1))
post.Parent = looks
local tile = block("Tile", eye + V.new(0, 0, -3), V.new(6, 0.4, 6))
tile.Parent = looks
local fight = Lens.new({}, "TestLooks")
fight.look(view)
check(post.LocalTransparencyModifier == 1 and sign.LocalTransparencyModifier == 0, "only that folder is taken out")
check(tile.LocalTransparencyModifier ~= 1, "a floor tile stays")
fight.restore()
check(post.LocalTransparencyModifier == 0, "and it comes back")
looks:Destroy()
for _, part in { sign, thread, subject, far } do
	part:Destroy()
end

-- the tour ------------------------------------------------------------------------------
local function meets(part, a, b, room)
	local f = part.CFrame
	local from = f:PointToObjectSpace(a)
	local along = f:PointToObjectSpace(b) - from
	local enter, leave = 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local s, m, h = from[axis], along[axis], part.Size[axis] / 2 + room
		if math.abs(m) < 1e-6 then
			if math.abs(s) > h then return false end
		else
			local one, two = (-h - s) / m, (h - s) / m
			enter, leave = math.max(enter, math.min(one, two)), math.min(leave, math.max(one, two))
			if enter > leave then return false end
		end
	end
	return true
end
local Tour = Arcade.load("Tour")
local parts = {}
for _, part in Mock.workspace:GetDescendants() do
	local toy = game.plot:FindFirstChild("Toy") -- the toy on the pad is part of the picture
	if part:IsA("BasePart") and part.Transparency < 0.6 and not part:IsDescendantOf(game.character) and not (toy and part:IsDescendantOf(toy)) then
		table.insert(parts, part)
	end
end
local room = tonumber(string.match(game.plot.Name, "%d+")) :: number
-- the stops that once had a wall, a sign or a gate in front of them
local CHECKED = { ["ARCADE HALL"] = true, ["THE GREAT TREE"] = true, ["YOUR ARCADE"] = true }
for _, spot in Tour.spots(room, 0) do
	if not CHECKED[spot.name] then
		continue
	end
	local through = {}
	for step = 0, 16 do
		local view = spot.from:Lerp(spot.to, step / 16)
		local eye = view.Position
		-- a little over half the way to what it looks at: further on is the subject
		local stop = eye + view.LookVector * (spot.focus - eye).Magnitude * 0.55
		for _, part in parts do
			if meets(part, eye, stop, 0.4) then
				through[part.Parent.Name .. "." .. part.Name] = true
			end
		end
	end
	local names = {}
	for name in through do
		table.insert(names, name)
	end
	check(#names == 0, `the {spot.name} stop films through nothing: {table.concat(names, ", ")}`)
end

Arcade.done("camera")
