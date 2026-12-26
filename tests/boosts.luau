-- lune run tests/boosts            (from the game folder)
-- The boost and one-use cards: what a full bar is, the times, the names and the order they stack in.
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

-- the cards ------------------------------------------------------------------------------
local Boosts = Mock.require(client:FindFirstChild("Boosts"))
check(Boosts.short(41) == "41s" and Boosts.short(23 * 60) == "23m" and Boosts.short(5400) == "1h 30m", "short times")
check(Boosts.short(14 * 3600 + 13 * 60) == "14h", "many hours drop the minutes")
check(Boosts.short(7200) == "2h", "whole hours drop the minutes")

local holder = Mock.Instance.new("Frame")
local HudLayout = load("HudLayout")
local spot = HudLayout.get(1280, 720, false).boost
local used = nil
local row = Boosts.new(holder, spot, false, function(id: string)
	used = id
end)
local function named(name: string): any
	for _, d in holder:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	return nil
end
local store = { boosts = { power = 900, luck = 1 }, full = { power = 1800, luck = 1800 } }
local function bar(id: string): number
	return named("Boost_" .. id):FindFirstChild("Fill", true).Size.X.Scale
end
local function said(name: string): string
	return named(name):FindFirstChild("Left", true).Text
end
row.sync({ store = store })
check(named("Boost_power").Visible and not named("Boost_double").Visible, "only running boosts have a card")
check(math.abs(bar("power") - 0.5) < 0.01, "the card's bar is the time left of the whole")
check(said("Boost_power") == "15m left", "and it says the time left: " .. said("Boost_power"))
check(named("Boost_power"):FindFirstChild("CardName", true).Text == "2x POWER", "and what it does")

-- the one-use buys stack first, then the boosts, and a full column starts another to its left
store = { boosts = { power = 900, double = 900, luck = 900 }, charges = { nuke = 2, frenzy = 1, confetti = 1 } }
row.sync({ store = store })
check(said("Use_nuke") == "USE x2" and said("Use_frenzy") == "USE", "a button says how many are left")
named("Use_nuke").Activated:Fire()
check(used == "nuke", "pressing the whole card uses it")
local y = -1
for _, name in { "Use_nuke", "Use_frenzy", "Use_confetti", "Boost_double", "Boost_power", "Boost_luck" } do
	local at = named(name).Position
	check(at.X.Offset == 0 and at.Y.Offset > y, name .. " is out of order")
	y = at.Y.Offset
end
local phone = Mock.Instance.new("Frame")
local small = HudLayout.get(844, 390, true).boost
local two = Boosts.new(phone, small, true)
two.sync({ store = store })
local first = phone:FindFirstChild("Use_confetti", true)
check(first.Position.X.Offset == -(small.width + small.gap) and first.Position.Y.Offset == 0, "a third card starts a second column on a phone")
two.aside(true) -- a pop-up lies over the second column
check(not first.Parent.Visible and phone:FindFirstChild("Use_nuke", true).Parent == phone, "only the columns after the first step aside")
two.aside(false)
check(first.Parent.Visible, "the second column comes back")
store = { boosts = { power = 900, luck = 1 }, full = { power = 1800, luck = 1800 } }
row.sync({ store = store })
-- it counts down between states, and painting the same state again does not start over
Mock.step(1.1)
row.sync({ store = store })
check(not named("Boost_luck").Visible, "a boost that ran out loses its card without a new state")

print(`tests/boosts: {passed} checks passed`)
process.exit(0)
