-- lune run tests/queue_line        (from the game folder)
-- The ceiling line's numbers: the rail has no jumps, the next toy hangs level with the middle of
-- the pad, nothing on the line can touch the biggest toy, and a dropped toy lands where it should.
local fs = require("@lune/fs")
local Mock = require("./mock")

local root = if fs.isFile("default.project.json") then "." else ".."
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

local _, _, shared = Mock.loadProject(root)
local function load(name)
	return Mock.require(shared:FindFirstChild(name))
end
local Config, Layout, Line = load("Config"), load("MapLayout"), load("QueueLine")
local K, spec = Config.Conveyor, Layout.queueLine

local px, pz = Line.at(0)
for i = 1, 400 do
	local x, z, dx, dz = Line.at(Line.Length * i / 400)
	check(math.sqrt((x - px) ^ 2 + (z - pz) ^ 2) < Line.Length / 400 + 0.01, "the rail has no jumps")
	check(math.abs(math.sqrt(dx * dx + dz * dz) - 1) < 1e-6, "its direction is a unit")
	px, pz = x, z
end
local first = Line.pose(1)
check(math.abs(first.Z) < 0.01 and math.abs(first.X - spec.x) < 0.01, "the next toy is level with the middle of the pad")
check(math.abs(Line.Along.Z) < 1e-6, "so the arm goes straight out")
for place = 1, spec.shown do
	local at = Line.pose(place)
	check(math.abs(at.X) - K.ToyMax / 2 * 1.42 > Config.MaxToyWidth / 2, "a waiting toy, however it turns, is clear of the biggest one")
	if place > 1 then
		check((at.Position - Line.pose(place - 1).Position).Magnitude > K.ToyMax, "and of its neighbour")
	end
end
local dock = Line.pose(Line.Dock)
check(math.abs(dock.X - spec.dockX) < 0.01 and math.abs(dock.Z - spec.dockZ) < 0.01 and math.abs(dock.Y - spec.dockTop) < 1e-4, "new toys come out of the hatch")
for i = 0, 60 do
	local a, b = Line.pose(1 + 5 * i / 60), Line.pose(1 + 5 * math.min(60, i + 0.05) / 60)
	check((a.Position - b.Position).Magnitude < 1, "a toy never jumps along the line")
end

local top = Layout.smashBay.padTop
local start, small = Line.flight(0, 0.3, top)
check((start.Position - first.Position).Magnitude < 1e-3 and small == 0.3, "the drop starts from the first place")
local down, size, squash = Line.flight(Line.Arrival, 0.3, top)
check(math.abs(down.Y - top) < 1e-6 and down.X == 0 and down.Z == 0 and size == 1 and math.abs(squash - 1) < 1e-6, "and ends full size in the middle")
check(Line.arm(0) == 0 and Line.arm(K.Carry) == 1 and Line.arm(K.Carry + K.Retract) == 0, "the arm goes out and back")
-- the tallest toy grows up to where the arm was: it is out of the way by then
for i = 0, 100 do
	local t = K.Carry + K.Fall * i / 100
	local at, grown = Line.flight(t, 0.12, top)
	local reach = 1.4 + (Line.Reach - 1.4) * Line.arm(t)
	if at.Y + Config.MaxToyHeight * grown > Line.Rail - 1 then
		check(spec.x + reach < -Config.MaxToyWidth / 2 * grown + 0.01, `the arm is clear of the biggest toy ({t})`)
	end
end
check(Line.hatch(0) == 0 and Line.hatch(K.Open) == 1 and Line.hatch(Line.HatchSeconds + K.Shut + K.Open) == 0, "the hatch opens and shuts")
check(Line.sunk(K.Open, 5) > 5 and Line.sunk(Line.HatchSeconds, 5) == 0, "a toy starts below the doors")

print(`OK: {passed} checks passed`)
