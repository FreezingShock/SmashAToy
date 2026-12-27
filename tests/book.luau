-- lune run tests/book           (from the game folder)
-- The collection book's screen: shelves and showcase, rewards, new finds, traits and sizes.
local roblox = require("@lune/roblox")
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
local state: any = { coins = 0, tier = 1, won = {}, tools = {}, seen = {}, claimed = {}, diceKind = 1, diceWorn = 1, diceCount = 3, toolLevels = data.toolLevels,
	upgrades = {} }
for i = 1, math.ceil(#common / 2) do
	state.won[common[i].id] = 1
end

local Codex = load("Codex")
local sets = Codex.build(Economy, toys, load("Tools").List, {})
check(Codex.payToys(state, sets) == Economy.CodexRewards.toys.Common[1] and Codex.payToys(state, sets) == 0, "half the Common shelf pays once")

-- the side button reads the state before the book is ever opened: that is what the player already had
check(Book.waiting(state) == 0, "and leaves nothing to claim")

local sent = {}
local function nothing() end
local root = Mock.Instance.new("Frame")
local panel = Book.panel(root, false, { send = function(name: string, id: any)
	table.insert(sent, `{name} {id}`)
end, equip = nothing, held = function()
	return "hammer"
end, play = nothing, close = nothing, menu = nothing, open = function(name: string)
	table.insert(sent, `open {name}`)
end, warn = nothing })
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
			if d.ClassName == "TextButton" and string.find(`|{words(d)}|`, `|{name}|`, 1, true) then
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

-- one long scroll: every rarity is on the page at once
for _, toy in toys do
	check(find("Entry_" .. toy.id), toy.id .. " has a card")
end
check(not shows("NEW"), "nothing is new on the first look")
check(not shows("Next reward") and not find("ClaimAll") and not find("Reward_toys:Common:full"), "no reward buttons and no line of words below")
local function card(id: string): any
	return find("Entry_" .. id)
end
local function face(id: string): any
	return card(id):FindFirstChild("Frame", true):GetChildren()[3]:GetChildren()[1].BackgroundColor3
end
local mine, missing = face(common[1].id), face(common[#common].id)
check(mine.R + mine.G + mine.B > missing.R + missing.G + missing.B + 0.3, "a toy is dark until it is found")
check(card(common[1].id):FindFirstChild("Art_" .. common[1].id, true), "what is on screen has its picture")
local divine
for _, toy in toys do
	divine = divine or if toy.rarity == "Divine" then toy else nil
end
check(not card(divine.id):FindFirstChild("Art_" .. divine.id, true), "what is far down waits for its picture")
press("Set_toys:Divine")
Mock.step(2)
check(find("Page_TOYS"):FindFirstChild("Shelves", true).CanvasPosition.Y > 1000, "a side button takes the page there")
check(card(divine.id):FindFirstChild("Art_" .. divine.id, true), "where the pictures are made in time")
press("Set_toys:Common")
Mock.step(2)
check(find("Page_TOYS"):FindFirstChild("Shelves", true).CanvasPosition.Y == 0, "and back up")
-- on a scaled screen (a phone) CanvasPosition is in real pixels: a button lands on the same place, and the
-- pictures there are made
local shelves = find("Page_TOYS"):FindFirstChild("Shelves", true)
press("Set_toys:Divine")
Mock.step(2)
local far = shelves.CanvasPosition.Y
press("Set_toys:Common")
Mock.step(2)
shelves.AbsoluteSize = roblox.Vector2.new(shelves.Size.X.Offset * 0.5, shelves.Size.Y.Offset * 0.5)
for _, toy in toys do
	local picture = card(toy.id):FindFirstChild("Art_" .. toy.id, true)
	if picture and toy.rarity == "Divine" then
		picture:Destroy()
	end
end
press("Set_toys:Divine")
Mock.step(2)
check(math.abs(shelves.CanvasPosition.Y - far * 0.5) <= 1, "a side button lands on its section on a scaled screen")
press("Set_toys:Common")
Mock.step(2)
shelves.AbsoluteSize = roblox.Vector2.zero

-- a pressed toy opens large, and the arrows go through them all
state.finds = { [common[1].id] = { ["galaxy:"] = 2, ["wooden:huge"] = 1 } }
draw()
check(card(common[1].id):FindFirstChild("Mark_trait_galaxy", true), "a card wears its best trait")
press("Entry_" .. common[1].id)
local view = find("View")
local function turn(way: string)
	view:FindFirstChild(way, true).Activated:Fire()
	Mock.step(0.3)
end
local list = find("Page_TOYS"):FindFirstChild("Shelves", true)
check(view.Visible and list.Parent.Visible, "a toy opens beside the list")
check(list.Position.X.Offset + list.Size.X.Offset <= view.Position.X.Offset + 8, "which makes room for it")
local wide = list.Size.X.Offset
check(view:FindFirstChild("Turning", true), "with a 3D model")
check(words(find("Find_1")):find("GALAXY") and words(find("Find_2")):find("HUGE WOODEN"), "its best versions come first")
local Traits = Mock.require(Arcade.shared:FindFirstChild("Traits"))
local listed = #Traits.Sizes
for _, info in Traits.List do
	if Traits.inSeason(info) then
		listed += 1
	end
end
check(words(view):find(`3/{listed}`, 1, true), "two traits and a size of every one listed")
check(words(find("Tags")):upper():find("GALAXY"), "it wears its best trait")
press("Find_2")
check(words(find("Tags")):upper():find("WOODEN"), "and another when that is pressed")
turn("Before")
check(not words(find("About")):find(common[1].name, 1, true) and words(find("Tags")):upper():find("SINGULARITY"), "the left arrow goes round to the last")
turn("After")
check(words(find("About")):find(common[1].name, 1, true), "and come back round")
turn("After")
check(words(find("About")):find(common[2].name, 1, true), "the right arrow shows the next")

-- the showcase turns, and a redraw for coins alone keeps every button
local camera = view:FindFirstChild("Turning", true).CurrentCamera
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
press("Back")
check(not view.Visible and list.Size.X.Offset > wide * 2, "BACK gives the list its room again")

-- a toy that is not found leads to the odds
press("Entry_" .. common[#common].id)
check(find("None"), "nothing won, nothing to show off")
press("Go")
check(sent[#sent] == "open machine", "SEE ODDS opens the machine's window")
press("TOYS")
check(not view.Visible, "the tab goes back to the page too")

-- winning the rest: new tags and a finished stamp
for _, toy in common do
	state.won[toy.id] = 1
end
Codex.payToys(state, sets)
draw()
check(shows("NEW"), "a toy won since the last look is marked new")
check(find("Stamp") and shows("COMPLETE"), "a full shelf is stamped")
press("Entry_" .. common[#common].id)
press("Back")
check(not card(common[#common].id):FindFirstChild("New", true), "a toy that was looked at is not new")
press("TOOLS")
press("TOYS")
check(not shows("NEW"), "nor is any after turning away")

-- the other pages: one scroll, a card opens the enlarged view, BACK and the tab go back
local function open(): boolean
	local shown = 0
	for _, d in root:GetDescendants() do
		shown += if d.Name == "View" and d.Visible and d.Parent.Visible then 1 else 0
	end
	return shown == 1
end

press("Entry_" .. common[1].id)
press("TRY TRAITS")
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
find("ToolPage"):FindFirstChild("Back", true).Activated:Fire()
check(not open(), "BACK goes back")

press("MACHINES")
check(shows("0/7") or shows("1/7"), "machines are counted")
press("Entry_drop_common_1")
check(shows("SEE ODDS"), "a machine leads to its odds")
press("Stage_3")
check(words(find("MachinePage").View):find("III", 1, true), "its stages can be looked at")

press("CHARMS")
check(shows("0/28") and shows("+3%") and shows("Bag space"), "the charms say what they give")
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

-- coins fly once the server says a tool reward is paid, and clear themselves away
press("TOOLS")
state.claimed["tools:half"] = true
panel.draw(state)
check(count("Flying") > 0, "coins fly to the wallet")
Mock.step(2)
check(count("Flying") == 0, "and are gone afterwards")

-- the collection shelves open the book on one toy
local other = Mock.Instance.new("Frame")
Book.panel(other, false, { send = nothing, open = nothing, close = nothing }, "toys", divine.id).draw(state)
Mock.step(0.5)
check(other:FindFirstChild("View", true).Visible and words(other:FindFirstChild("About", true)):find(divine.name, 1, true), "on that toy's own view")
other:Destroy()

-- a phone's book builds too, and closing it stops the turning
local small = Mock.Instance.new("Frame")
local phone = Book.panel(small, true, { send = nothing, open = nothing, close = nothing })
phone.draw(state)
Mock.step(0.5)
small:Destroy()
root:Destroy()
Mock.step(0.5)

Arcade.done("collection book")
