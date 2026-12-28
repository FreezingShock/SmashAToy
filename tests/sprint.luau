-- lune run tests/sprint          (from the game folder)
-- Stamina, then the client on the mock engine: the key, the toggle, being held still.
local process = require("@lune/process")
local fs = require("@lune/fs")
local Roblox = require("@lune/roblox")
local Mock = require("./mock")

local root = if fs.isFile("default.project.json") then "." else ".."
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

local _, client, shared = Mock.loadProject(root)
local Rules = Mock.require(shared:FindFirstChild("Sprint"))

local function run(state: any, seconds: number, wanting: boolean, moving: boolean): boolean
	local running = false
	for _ = 1, math.floor(seconds * 20 + 0.5) do
		running = Rules.step(state, 0.05, wanting, moving)
	end
	return running
end

local s = Rules.new()
check(run(s, 1, true, true) and s.stamina < 1, "running uses the bar")
local left = s.stamina
run(s, 1, true, false)
check(s.stamina >= left, "standing still with the key down costs nothing")
while not s.tired do
	run(s, 0.05, true, true)
end
check(s.stamina >= 0 and s.tired and not run(s, 0.1, true, true), "an empty bar stops the run")
run(s, Rules.Delay - 0.2, true, true)
check(s.stamina == 0, "the refill waits")
run(s, Rules.Refill * Rules.Recover + 0.4, true, true)
check(not s.tired, "it recovers with the key still held")
run(s, Rules.Refill + 2, false, false)
check(s.stamina == 1, "it fills right up")

-- the client
local player = Mock.Instance.new("Player")
local character = Mock.Instance.new("Model")
local humanoid = Mock.Instance.new("Humanoid", character)
player.Character = character
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
local camera = Mock.workspace.CurrentCamera
camera.CameraType = Roblox.Enum.CameraType.Custom
camera.FieldOfView = 70

local Sprint = Mock.require(client:FindFirstChild("Sprint"))
local HudLayout = Mock.require(shared:FindFirstChild("HudLayout"))
Sprint.init()
local page = Mock.Instance.new("Frame", Mock.Instance.new("Frame"))
Sprint.make(page, HudLayout.get(1280, 720, false))
local button = page:FindFirstChild("SprintBar")
check(button, "the bar is built")

local function frames(seconds: number)
	for _ = 1, math.floor(seconds * 20 + 0.5) do
		Sprint.update(0.05)
	end
end

humanoid.MoveDirection = Roblox.Vector3.new(0, 0, -1)
frames(0.5)
check(humanoid.WalkSpeed == 16, "walks without the key")
Mock.keys.LeftShift = true
frames(1)
check(humanoid.WalkSpeed == Rules.Speed and Sprint.running(), "Shift runs")
check(camera.FieldOfView > 70, "the view opens up")
Mock.keys.LeftShift = nil
frames(1)
check(humanoid.WalkSpeed == 16 and camera.FieldOfView == 70, "letting go walks")

button.Activated:Fire()
frames(0.5)
check(humanoid.WalkSpeed == Rules.Speed, "a tap on the bar runs")
humanoid.WalkSpeed = 0 -- the claw machine or the title has the player
frames(0.5)
check(humanoid.WalkSpeed == 0 and not Sprint.running(), "a held player is left alone")
humanoid.WalkSpeed = 16
frames(0.5)
check(humanoid.WalkSpeed == Rules.Speed, "and runs again when let go")
frames(Rules.Seconds)
check(humanoid.WalkSpeed == 16, "an empty bar walks")
frames(Rules.Refill + 2)
check(humanoid.WalkSpeed == 16, "the toggle is off after emptying")

camera.FieldOfView = 70 + 8 -- a conversation gave back a view it saved mid-run
frames(0.1)
check(camera.FieldOfView == 70, "a left-over wide view is put back")

Sprint.fit(HudLayout.get(1024, 768, true))
check(page:FindFirstChild("SprintBar") and page:FindFirstChild("SprintBar") ~= button, "rebuilt for a tablet")

-- touch screens: a round button whose ring empties and fills
local wide = HudLayout.get(844, 390, true)
check(wide.sprint.round and wide.sprint.width == wide.sprint.height, "a square spot for the round button")
check(wide.sprint.width * wide.factor >= 60, "a thumb's width and more")
check(not HudLayout.get(1280, 720, false).sprint.round, "a computer keeps the bar")
Sprint.fit(wide)
local round = page:FindFirstChild("SprintBar")
local function lit(): number
	local n = 0
	for _, d in round:GetDescendants() do
		if d.Name == "Lit" then
			n += 1
		end
	end
	return n
end
check(round:FindFirstChild("Ring", true) and not round:FindFirstChild("Stamina", true), "a ring, and no bar")
frames(Rules.Refill + 2)
local full = lit()
check(full > 40, `a full ring: {full}`)
round.Activated:Fire()
frames(Rules.Seconds / 2)
check(math.abs(lit() - full / 2) < full * 0.1, `half a run, half a ring: {lit()} of {full}`)
frames(Rules.Seconds)
frames(Rules.Refill + 2)
check(lit() == full, "and full again")

-- the feet
local Fx = Mock.require(client:FindFirstChild("Fx"))
local Steps = Mock.require(client:FindFirstChild("Steps"))
local heard: { [string]: number } = {}
Fx.play = function(name: string)
	heard[name] = (heard[name] or 0) + 1
	return true
end
local V, Material = Roblox.Vector3, Roblox.Enum.Material
local body = Mock.Instance.new("Part", character)
body.Name, body.Position = "HumanoidRootPart", V.new(0, 3, 0)
humanoid.Health, humanoid.WalkSpeed, humanoid.FloorMaterial = 100, 16, Material.Plastic
local function go(seconds: number, velocity: any)
	for _ = 1, math.floor(seconds * 20 + 0.5) do
		body.Position += velocity * 0.05
		Steps.update(0.05)
	end
end
go(1, V.new(0, 0, 0))
check(not heard.step, "standing still is silent")
go(4, V.new(16, 0, 0))
check(heard.step >= 9 and heard.step <= 12, `about three steps a second: {heard.step}`)
humanoid.FloorMaterial = Material.Air
go(0.3, V.new(0, 30, 0))
go(0.3, V.new(0, -30, 0))
humanoid.FloorMaterial = Material.Plastic
go(0.1, V.new(0, 0, 0))
check(heard.jump == 1 and heard.land == 1, "a jump is heard once, and its landing")
local before = heard.step
body.Position += V.new(500, 0, 0)
go(0.1, V.new(0, 0, 0))
check(heard.step == before, "a teleport is no step")

print(`OK: {passed} checks passed`)
process.exit(0)
