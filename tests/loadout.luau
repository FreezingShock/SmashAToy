-- lune run tests/loadout   (from the game folder)
-- Which weapons grow too weak for the hotbar (shared/Loadout): the best never goes, a new player loses
-- nothing, toys they usually smash decide, one huge toy does not, and one taken back by hand stays.
local fs = require("@lune/fs")
local Mock = require("./mock")

local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

local _, _, shared = Mock.loadProject(if fs.isFile("default.project.json") then "." else "..")
local Economy = Mock.require(shared:FindFirstChild("Economy"))
local Rules = Mock.require(shared:FindFirstChild("Rules"))
local Tools = Mock.require(shared:FindFirstChild("Tools"))
local Loadout = Mock.require(shared:FindFirstChild("Loadout"))

local function count(set: any): number
	local n = 0
	for _ in set do
		n += 1
	end
	return n
end

local data = Rules.newData()
check(count(Loadout.rest(data)) == 0, "a new player has nothing put away")
Loadout.saw(data, 1e9)
check(count(Loadout.rest(data)) == 0, "the only weapon is never put away, however tough the toy")

data = Rules.newData()
data.tools = { nunchucks = true, bat = true, nuke = true }
data.toolLevels = { hammer = 8, nunchucks = 8, bat = 8, nuke = 8 }
check(count(Loadout.rest(data)) == 0, "nothing goes before there is a usual toy")
Loadout.saw(data, 200)
check(count(Loadout.rest(data)) == 0, "weapons that still clear the usual toy stay")

data.usual = {}
for _, power in { 16000, 16500, 17000 } do
	Loadout.saw(data, power)
end
local rested, instead = Loadout.rest(data)
check(rested.hammer and rested.nunchucks, "a hammer that barely dents a Mythic is put away")
check(not rested.nuke, "the best weapon stays")
check(not rested.fists, "the fists are the empty hands: never put away")
check(instead and not rested[instead] and Tools.get(instead).cooldown == 0 or instead == "nuke", "something fit to hold is offered")

data.pinned.hammer = true
check(not Loadout.rest(data).hammer, "one taken back by hand stays")
data.pinned.hammer = nil

data.toolLevels.hammer = 18
check(not Loadout.rest(data, rested).hammer, "upgrading it brings it back")

-- one Divine toy among small ones does not empty the hotbar
data.usual = {}
for _, power in { 200, 210, 48000 * 3, 220, 230 } do
	Loadout.saw(data, power)
end
check(Loadout.usual(data) == 220, "the usual toy is the middle one")
data.toolLevels.hammer = 8
check(count(Loadout.rest(data)) == 0, "one huge toy does not count for all")

-- only the last few count, and the same toy set down again counts once
data.usual = {}
for i = 1, 20 do
	Loadout.saw(data, i)
	Loadout.saw(data, i)
end
check(#data.usual == Loadout.Remembered and data.usual[1] == 16, "only the last toys are remembered")

-- a weapon on the line does not come and go: it has to get clearly better to return
data.tools = { bat = true }
local function share(level: number): number
	data.toolLevels = { hammer = level, bat = 14 }
	return Loadout.strength(data, Tools.get("hammer")) / Loadout.strength(data, Tools.get("bat"))
end
data.usual = { 1e9 }
local between: number? = nil
for level = 0, #Economy.Weapon.cost do
	local part = share(level)
	if part >= Loadout.Rest.share and part < Loadout.Return.share then
		between = level
	end
end
if between then
	share(between)
	check(not Loadout.rest(data).hammer and Loadout.rest(data, { hammer = true }).hammer, "the line is wider going back")
end

-- an old save without the new fields loads with nothing remembered
local old = Rules.sanitize({ version = Rules.VERSION, coins = 5 }, Economy)
check(#old.usual == 0 and next(old.pinned) == nil, "an old save starts empty")

print(`loadout: {passed} checks passed`)
