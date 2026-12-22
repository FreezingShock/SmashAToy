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

-- a toy of yours can be tried on in every trait and size
press("TRY TRAITS")
check(shows("1 in 60"), "trait odds are shown")
press("Entry_trait_galaxy")
check(shows(`1 in 3,000`) and shows("x22"), "the picked trait's chance and worth")
press("Page_SIZES")
check(shows("1 in 500"), "size odds are shown")
press("Entry_size_colossal")
check(shows("x" .. Economy.Sizes.colossal.value), "the picked size's worth")

-- tools and machines
press("TOOLS")
press("Entry_nuke")
check(find("UPGRADES") or shows("UPGRADES"), "a locked tool points to UPGRADES")
press("MACHINES")
check(shows("0 of 8 machines found"), "machines are counted")
-- the drawers beside the tools: what you own, and what you do not
press("TOOLS")
press("Filter_owned")
check(find("Entry_hammer") and not find("Entry_nuke"), "OWNED shows only your tools")
press("Filter_missing")
check(find("Entry_nuke") and not find("Entry_hammer"), "MISSING shows the rest")
press("Filter_all")

-- what one page wrote under the showcase never stays on the next
press("TRAITS")
check(find("Benefit_Chance"), "a trait says its chance")
press("TOYS")
check(not find("Benefit_Chance") and find("Benefit_Sell bonus"), "back on TOYS the toy's own benefits show")
press("TRAITS")
press("TOOLS")
check(not find("Benefit_Chance") and find("Benefit_Damage") and count("Benefit_Damage") == 1, "and on TOOLS the tool's")
press("MACHINES")
check(find("Benefit_Toys inside") and not find("Benefit_Damage"), "and on MACHINES the machine's")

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
