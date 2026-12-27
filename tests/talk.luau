-- lune run tests/talk          (from the game folder)
-- The conversation screen on its own: the camera angles, the typing, the keys, walking off, and
-- giving the camera back. What is said, and selling, is in tests/run.luau.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Mock = require("./mock")
local V, CF, Enum = roblox.Vector3, roblox.CFrame, roblox.Enum

local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

local _, client, shared = Mock.loadProject(if fs.isFile("default.project.json") then "." else "..")
local TalkShot = Mock.require(shared:FindFirstChild("TalkShot"))
local Cast = Mock.require(shared:FindFirstChild("Cast"))

-- the angles ------------------------------------------------------------------------
local eyes, open = V.new(3, 5, -2), function(from, to)
	return (to - from).Magnitude
end
for name, shot in TalkShot.List do
	for _, aspect in { 4 / 3, 16 / 9, 844 / 390, 21 / 9 } do
		for turn = 0, 330, 30 do
			local front = CF.Angles(0, math.rad(turn), 0).LookVector
			local side, distance = TalkShot.place(eyes, front, shot, open)
			local view, fov = TalkShot.view(eyes, TalkShot.eye(eyes, front, shot, side, distance), shot, aspect)
			local seen = view:PointToObjectSpace(eyes)
			local up = math.tan(math.rad(fov) / 2)
			local x, y = seen.X / -seen.Z / up / aspect, seen.Y / -seen.Z / up
			check(math.abs(x - TalkShot.At.X) < 0.04 and math.abs(y - TalkShot.At.Y) < 0.04, `{name}: the face sits left of the answers, got {x}, {y}`)
			check(math.abs(view.RightVector.Y) < 1e-4, name .. " is level")
			check(math.abs(fov - shot.fov) < 1, name .. " keeps its lens")
			check(view.LookVector:Dot(front) < -0.6, name .. " shows the face, not the back")
		end
	end
	local want = TalkShot.distance(shot)
	local first = TalkShot.eye(eyes, V.new(0, 0, -1), shot, 1, want + 0.5)
	local side, distance = TalkShot.place(eyes, V.new(0, 0, -1), shot, function(_, to)
		return if (to - first).Magnitude < 0.01 then 2 else 100
	end)
	check(side == -1 and distance == want, name .. " looks from the other side when this one is blocked")
	side, distance = TalkShot.place(eyes, V.new(0, 0, -1), shot, function()
		return 6
	end)
	check(distance == 5.5, name .. " moves in when both are")
end
do -- someone behind a counter is never filmed from behind
	local front = TalkShot.front(V.new(0, 0, -1), V.new(0, 0, 5))
	check(front:Dot(V.new(0, 0, -1)) > 0.9, "a player at the back does not turn the camera round")
end

-- the screen ----------------------------------------------------------------------
local player = Mock.Instance.new("Player")
local gui = Mock.Instance.new("PlayerGui", player)
Mock.localPlayer = player
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
local character = Mock.Instance.new("Model", Mock.workspace)
local body = Mock.Instance.new("Part", character)
body.Name = "HumanoidRootPart"
player.Character = character
local camera = Mock.workspace.CurrentCamera
local model = Cast.build("pip", Mock.workspace, CF.new(0, 0, 0))
local sent = {}
local Talk = Mock.require(client:FindFirstChild("Talk"))
Talk.init(function(kind, data)
	table.insert(sent, { kind = kind, data = data })
end, function() end)

local serial = 0
local function say(text: string, count: number)
	serial += 1
	local choices = {}
	for i = 1, count do
		choices[i] = { label = "Answer " .. i, icon = "star" }
	end
	Talk.show({ id = "pip", model = model, name = "Pip", title = "Guide", color = Cast.List.pip.color, icon = "map", text = text, shot = "hello",
		choices = choices, serial = serial })
end
local function begin()
	body.CFrame = CF.new(0, 3, -7)
	camera.CFrame, camera.FieldOfView, camera.CameraType = CF.new(0, 9, -20), 70, Enum.CameraType.Custom
	table.clear(sent)
	say("Hi <b>, *big* news. Bye!", 3)
end
local function find(name: string): any
	for _, d in gui:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	return nil
end
local function key(code)
	Mock.bound.Talk("Talk", Enum.UserInputState.Begin, { KeyCode = code })
end

begin()
local line = find("Line")
check(line.Text:find("&lt;b&gt;", 1, true) and line.Text:find("<font", 1, true) and not line.Text:find("*", 1, true), "stars color a word and tags are shown as typed")
Mock.step(0.1)
check(line.MaxVisibleGraphemes > 0 and line.MaxVisibleGraphemes < 12, "the line types itself out")
find("Speech").Activated:Fire()
check(line.MaxVisibleGraphemes == -1, "a press shows all of it")
check(find("Choice3") and not find("Choice4") and find("Leave"), "three answers and a way out")
Mock.step(1)
key(Enum.KeyCode.Two)
key(Enum.KeyCode.Three)
check(#sent == 1 and sent[1].data.index == 2, "one answer a line")
say("Next.", 1)
key(Enum.KeyCode.Two)
check(#sent == 1, "a key without an answer does nothing")
key(Enum.KeyCode.ButtonA)
check(#sent == 2 and sent[2].data.index == 1, "A answers on a controller")
Mock.step(0.5)
check(camera.CameraType == Enum.CameraType.Scriptable, "the camera is held")

-- walking off
body.CFrame += V.new(0, 0, -3)
Mock.step(0.05)
check(find("Walked").Visible, "Leave fills up while walking off")
body.CFrame += V.new(0, 0, -3)
Mock.step(0.1)
check(not Talk.isOpen() and sent[#sent].kind == "leaveTalk" and not Mock.bound.Talk, "and then it is over")
Mock.step(0.5)
check(camera.CameraType == Enum.CameraType.Custom and camera.FieldOfView == 70, "the camera comes back")
check((camera.CFrame.Position - V.new(0, 9, -26)).Magnitude < 1, "to where it was, beside the player")

-- another scene takes the camera while it glides back
begin()
Mock.step(1)
Talk.leave()
Mock.step(0.1)
camera.CFrame = CF.new(50, 50, 50)
Mock.step(0.6)
check(camera.CameraType == Enum.CameraType.Scriptable and camera.CFrame.Position == V.new(50, 50, 50), "a scene that took the camera keeps it")

-- answered while the last view was still gliding home
begin()
Mock.step(1)
Talk.leave()
Mock.step(0.1)
say("Again?", 1)
Mock.step(1)
Talk.finish()
Mock.step(0.5)
check(camera.CameraType == Enum.CameraType.Custom and camera.FieldOfView == 70, "talking again at once still ends at the player's view")

-- the player is taken far away
begin()
Mock.step(1)
body.CFrame = CF.new(900, 3, 0)
Mock.step(0.02)
check(camera.CameraType == Enum.CameraType.Custom, "a trip elsewhere cuts straight back")

Mock.step(1)
-- a finger gets no key caps
Mock.lastInput = Enum.UserInputType.Touch
begin()
check(not find("KeyCap"), "no keys on a touch screen")
Talk.leave()

print(`OK: {passed} checks passed`)
