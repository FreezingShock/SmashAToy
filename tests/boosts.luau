-- lune run tests/boosts            (from the game folder)
-- The boost rings: what a full ring is, the shared ring, the badges and their details.
local process = require("@lune/process")
local fs = require("@lune/fs")
local Mock = require("./mock")

local root = if fs.isFile("default.project.json") then "." else ".."
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

local _, client, shared = Mock.loadProject(root)
local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local Rules, Economy = load("Rules"), load("Economy")

-- the whole is what there was after the last top-up, and it is saved -------------------
local data = Rules.newData()
Rules.addBoost(data, "power", 1800)
check(data.boostFull.power == 1800, "a new boost starts full")
data.boosts.power = 600 -- played for twenty minutes
Rules.addBoost(data, "power", 1800)
check(data.boosts.power == 2400 and data.boostFull.power == 2400, "a top-up fills the ring again")
data.boosts.power = 1200
local back = Rules.sanitize({ boosts = data.boosts, boostFull = data.boostFull }, Economy)
check(back.boosts.power == 1200 and back.boostFull.power == 2400, "half a ring survives a rejoin")
local old = Rules.sanitize({ boosts = { power = 900 } }, Economy)
check(old.boosts.power == 900 and next(old.boostFull) == nil, "an old save has no whole yet")

-- the ring ----------------------------------------------------------------------------
local Ring = Mock.require(client:FindFirstChild("Ring"))
local page = Mock.Instance.new("Frame")
local ring = Ring.new(page, 56, require("@lune/roblox").Color3.new(1, 0, 0))
local function lit(within: any): number
	local count = 0
	for _, d in within:GetDescendants() do
		if d.Name == "Lit" then
			count += 1
		end
	end
	return count
end
local all = lit(ring.root)
check(all > 40, "the ring has blocks all the way round")
ring.set(0.5)
check(math.abs(lit(ring.root) - all / 2) <= 2, "half the time, half the ring")
ring.set(0.25)
for _, d in ring.root:GetDescendants() do
	if d.Name == "Lit" then
		check(d.Position.X.Offset >= ring.root.Size.X.Offset / 2 and d.Position.Y.Offset < ring.root.Size.Y.Offset / 2,
			"a quarter is the top right: it empties clockwise")
	end
end
ring.set(0)
check(lit(ring.root) == 0, "no time, no ring")

-- the badges ----------------------------------------------------------------------------
local Boosts = Mock.require(client:FindFirstChild("Boosts"))
check(Boosts.short(41) == "41s" and Boosts.short(23 * 60) == "23m" and Boosts.short(5400) == "1h 30m", "short times")
check(Boosts.short(14 * 3600 + 13 * 60) == "14h", "many hours drop the minutes")
check(Boosts.short(7200) == "2h", "whole hours drop the minutes")

local holder = Mock.Instance.new("Frame")
local row = Boosts.new(holder, 56, false)
local function named(name: string): any
	for _, d in holder:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	return nil
end
local store = { boosts = { power = 900, quick = 1 }, full = { power = 1800, quick = 1800 } }
row.sync({ store = store })
check(named("Boost_power").Visible and not named("Boost_double").Visible, "only running boosts have a badge")
check(math.abs(lit(named("Boost_power")) - all / 2) <= 2, "the badge's ring is the time left of the whole")
check(not named("Detail").Visible, "no details until asked")
named("Boost_power").Activated:Fire()
check(named("Detail").Visible, "a press shows the details")
named("Boost_power").Activated:Fire()
check(not named("Detail").Visible, "a second press hides them")
named("Boost_power").MouseEnter:Fire()
check(named("Detail").Visible, "hover shows them too")
named("Boost_power").MouseLeave:Fire()
check(not named("Detail").Visible, "until the pointer leaves")
-- it counts down between states, and painting the same state again does not start over
Mock.step(1.1)
row.sync({ store = store })
check(not named("Boost_quick").Visible, "a boost that ran out loses its badge without a new state")

print(`tests/boosts: {passed} checks passed`)
process.exit(0)
