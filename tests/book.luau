-- lune run tests/book           (from the game folder)
-- The collection book's screen: shelves and showcase, rewards, new finds, traits and sizes.
local Arcade = require("./arcade")
local Mock = require("./mock")
local check, load = Arcade.check, Arcade.load

local Economy, Rules = load("Economy"), load("Rules")
local shared, client = Arcade.shared, Arcade.client
local Book = Mock.require(client:FindFirstChild("Book"))

local data = Rules.newData()
local toys = {}
for _, module in shared:FindFirstChild("Toys"):GetChildren() do
	table.insert(toys, Mock.require(module))
end
table.sort(toys, function(a, b)
	return a.name < b.name
end)
local common = {}
for _, toy in toys do
	if toy.rarity == "Common" then
		table.insert(common, toy)
	end
end
local state: any = { coins = 0, tier = 1, won = {}, tools = {}, seen = {}, claimed = {}, toolLevels = data.toolLevels,
	upgrades = {} }
for i = 1, math.ceil(#common / 2) do
	state.won[common[i].id] = 1
end

-- the side button reads the state before the book is ever opened: that is what the player already had
check(Book.waiting(state) == 1, "half the Common shelf is a reward")

local sent = {}
local function nothing() end
local root = Mock.Instance.new("Frame")
local panel = Book.panel(root, false, { send = function(name: string, id: any)
	table.insert(sent, `{name} {id}`)
end, equip = nothing, held = function()
	return "hammer"
end, play = nothing, close = nothing, menu = nothing, open = nothing, warn = nothing })
local function draw()
	panel.draw(state)
	Mock.step(0.5)
end
draw()

local function find(name: string): any
	for _, d in root:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	return nil
end
local function words(object: any): string
	local out = {}
	for _, d in object:GetDescendants() do
		if d.ClassName == "TextLabel" then
			table.insert(out, d.Text)
		end
	end
	return table.concat(out, "|")
end
local function press(name: string)
	local button = find(name)
	if not button then
		for _, d in root:GetDescendants() do
			if d.ClassName == "TextButton" and words(d) == name then
				button = d
				break
			end
		end
	end
	assert(button, "no button " .. name)
	button.Activated:Fire()
	Mock.step(0.3)
end
local function shows(text: string): boolean
	return string.find(words(root), text, 1, true) ~= nil
end
local function count(name: string): number
	local n = 0
	for _, d in root:GetDescendants() do
		n += if d.Name == name then 1 else 0
	end
	return n
end

check(find("Entry_" .. common[1].id), "the Common shelf is filled")
check(not shows("NEW"), "nothing is new on the first look")
check(find("Turning"), "the showcase holds a 3D model")
check(not find("ClaimAll").Visible, "one waiting reward needs no claim-all")

-- the arrows step through the shelf, and round again
check(words(find("Detail")):find(common[1].name, 1, true), "the first toy is on show")
press("After")
check(words(find("Detail")):find(common[2].name, 1, true), "the right arrow shows the next")
press("Before")
press("Before")
check(words(find("Detail")):find(common[#common].name, 1, true), "the left arrow goes round to the last")

-- the showcase turns, and a redraw for coins alone keeps every button
local camera = find("Turning").CurrentCamera
local before = camera.CFrame
Mock.step(1)
check(camera.CFrame ~= before, "the model turns")
local buttons = {}
for _, d in root:GetDescendants() do
	if d.ClassName == "TextButton" then
		table.insert(buttons, d)
	end
end
state.coins = 99
draw()
for _, button in buttons do
	check(button.Parent, "coins replace no button")
end

-- winning the rest: new tags, a finished stamp, and every reward in one press
for _, toy in common do
	state.won[toy.id] = 1
end
draw()
check(shows("NEW"), "a toy won since the last look is marked new")
check(find("ClaimAll").Visible, "two rewards can be claimed together")
press("ClaimAll")
Mock.step(1)
check(sent[1] == "claim toys:Common:half" and sent[2] == "claim toys:Common:full", "claim-all asks for each reward")

-- coins fly once the server says a reward is paid, and clear themselves away
state.claimed["toys:Common:half"] = true
panel.draw(state)
check(count("Flying") > 0, "coins fly to the wallet")
Mock.step(2)
check(count("Flying") == 0, "and are gone afterwards")

-- the other pages: one scroll, a card opens the enlarged view, BACK and the tab go back
local function open(): boolean
	local shown = 0
	for _, d in root:GetDescendants() do
		shown += if d.Name == "View" and d.Visible and d.Parent.Visible then 1 else 0
	end
	return shown == 1
end

press("TRAITS")
check(shows("1 in 80") and shows("1 in 500"), "every trait and size says its odds")
press("Entry_trait_galaxy")
check(open() and shows("1 in 4,000") and shows("x22"), "a pressed trait opens with its chance and worth")
press("Try_" .. common[1].id)
check(find("TraitPage") and words(find("TraitPage").View):find(common[1].name, 1, true), "it is tried on the toy that was pressed")
press("TRAITS")
check(not open(), "the tab pressed again goes back to all of them")

press("TOOLS")
check(find("Entry_hammer") and find("Entry_nuke") and not open(), "every weapon is on one page")
press("Entry_nuke")
check(open() and shows("GET IT"), "a weapon not owned points to UPGRADES")
press("Tier_COSMIC")
check(shows("LEVEL 20"), "its last tier can be looked at first")
press("Back")
check(not open(), "BACK goes back")

press("MACHINES")
check(shows("0/7") or shows("1/7"), "machines are counted")
press("Entry_drop_common_1")
check(shows("SEE ODDS"), "a machine leads to its odds")
press("Stage_3")
check(words(find("MachinePage").View):find("III", 1, true), "its stages can be looked at")

press("CHARMS")
check(shows("0/28") and shows("+3% Bag space"), "the charms say what they give")
press("Entry_marble")
check(open() and shows("+8%"), "one opens with its power, and twice that for the full row")
state.charms = {}
for _, id in { "lost_button", "lucky_die", "marble", "spare_key" } do
	state.charms[id] = true
end
draw()
check(shows("POWERS DOUBLED"), "a row that fills up says so while it is open")
press("Reward_charms:Common:full")
check(sent[#sent] == "claim charms:Common:full", "and is claimed there")
state.claimed["charms:Common:full"] = true
panel.draw(state)
check(count("Flying") > 0, "its coins fly to the wallet")
Mock.step(2)
press("CHARMS")
check(shows("NEW"), "charms found since the last look are new")
press("TOOLS")
press("CHARMS")
check(not shows("NEW"), "and not after the page was turned")

-- once a shelf's rewards are claimed the dead buttons go
press("TOYS")
press("Set_toys:Common")
state.claimed["toys:Common:full"] = true
draw()
check(find("Stamp") and shows("COMPLETE"), "a full shelf is stamped")
check(not find("Reward_toys:Common:full") and not shows("CLAIMED"), "and has no dead buttons")

-- NEW goes once you have turned away from the page
press("Set_toys:Divine")
press("Set_toys:Common")
check(not shows("NEW"), "seen things stop being new")

-- a phone's book builds too, and closing it stops the turning
local small = Mock.Instance.new("Frame")
local phone = Book.panel(small, true, { send = nothing, open = nothing, close = nothing })
phone.draw(state)
Mock.step(0.5)
small:Destroy()
root:Destroy()
Mock.step(0.5)

Arcade.done("collection book")
