-- lune run tests/badges            (from the game folder)
-- Everything with a badge gets a drawn shape, no two rarities or characters share one, and the star
-- stands in until the sheets are uploaded.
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
local Badges, ArtIds, ArtSheet = load("Badges"), load("ArtIds"), load("ArtSheet")
local Ticket, Theme = Mock.require(client:FindFirstChild("Ticket")), Mock.require(client:FindFirstChild("Theme"))
local cells = ArtSheet.badges.cells

local function drawn(what: string, ids: { string }, choose: (string) -> string?, unique: boolean)
	local used = {}
	for _, id in ids do
		local shape = choose(id)
		check(shape and cells[shape] and ArtSheet.badges_face.cells[shape], `{what} {id} has no badge`)
		check(not unique or not used[shape], `{what} {id} shares its badge with {used[shape :: string]}`)
		used[shape :: string] = id
	end
end
local function keys(list: { [string]: any }): { string }
	local ids = {}
	for id in list do
		table.insert(ids, id)
	end
	return ids
end
drawn("rarity", load("Rarity").Order, function(id)
	return Badges.of({ rarity = id })
end, true)
drawn("character", keys(load("Cast").List), function(id)
	return Badges.of({ character = id })
end, true)
drawn("notice", keys(load("Notices").Kinds), function(id)
	return Badges.of({ kind = id })
end, false)
local steps, workers = {}, {}
for _, step in load("Goals").Steps do
	table.insert(steps, step.id)
end
for _, worker in load("Workers").List do
	table.insert(workers, worker.id)
end
drawn("step", steps, function(id)
	return Badges.of({ step = id })
end, true)
drawn("worker", workers, function(id)
	return Badges.of({ worker = id }) -- by rarity, so some share
end, false)
check(Badges.of({ rarity = "Epic", kind = "smashIt" }) == Badges.Rarity.Epic, "a toy's rarity beats the kind of news")
check(Badges.of({}) == nil and Badges.of({ kind = "nonsense" }) == nil, "nothing known means the star")

-- drawing ----------------------------------------------------------------------------
local cyan = Theme.Faces.cyan
local seal, face, sheet = ArtIds.seal, ArtIds.badges_face, ArtIds.badges
ArtIds.seal, ArtIds.badges, ArtIds.badges_face = 1, 0, 0
local page = Mock.Instance.new("Frame")
local medal, set = Ticket.seal(page, cyan, 90, "gem")
check(medal:FindFirstChild("Art_seal") and not medal:FindFirstChild("Art_badges"), "the star stands in before the upload")
set(Theme.Faces.pink, "crown")
ArtIds.badges, ArtIds.badges_face = 2, 3
medal = Ticket.seal(page, cyan, 90)
check(medal:FindFirstChild("Art_seal"), "a badge without a shape is the star")
medal, set = Ticket.seal(page, cyan, 90, "gem")
local front, back = medal:FindFirstChild("Art_badges"), medal:FindFirstChild("Art_badges_face")
check(front and back and not medal:FindFirstChild("Art_seal"), "the shape is drawn")
local function shows(shape: string): boolean
	local at = cells[shape]
	return front.ImageRectOffset.X == at[1] and front.ImageRectOffset.Y == at[2] and back.ImageRectOffset == front.ImageRectOffset
end
check(shows("gem"), "the right shape")
set(Theme.Faces.pink)
check(shows("gem") and front.ImageColor3 == Theme.Faces.pink[1], "a new color keeps the shape")
set(Theme.Faces.lime, "halo")
check(shows("halo"), "the shape changes")
ArtIds.seal, ArtIds.badges, ArtIds.badges_face = seal, sheet, face

print(`OK: {passed} checks passed`)
process.exit(0)
