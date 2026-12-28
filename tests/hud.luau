-- lune run tests/hud            (from the game folder)
-- The toy health bar and the shared HUD layout.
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
local HudLayout = Mock.require(shared:FindFirstChild("HudLayout"))

-- the three pieces never cover each other, the corners or the screen's edges ----------
for _, view in {
	{ 1280, 720, false }, { 1920, 1080, false }, { 2560, 1080, false }, { 1440, 900, false }, { 800, 600, false },
	{ 1024, 768, true }, { 1366, 1024, true }, { 2732, 2048, true },
	{ 844, 390, true }, { 750, 347, true }, { 734, 372, true }, { 667, 375, true }, { 666, 374, true }, { 932, 430, true }, { 568, 320, true },
} do
	local at = `{view[1]}x{view[2]}`
	local l = HudLayout.get(view[1], view[2], view[3])
	local w, h = l.screen.w, l.screen.h
	local left, right = (w - l.toy.width) / 2, (w + l.toy.width) / 2
	local corner, dock = l.corner, l.dock
	-- a window (and the 8 its cabinet reaches past it) stays on screen, lowered under Roblox's buttons
	local tall = if l.compact then 350 else 620
	local top = (h - tall) / 2 + HudLayout.windowDip(l, tall)
	check(top >= 0 and top + tall + 8 <= h + 0.5 or h < tall, `{at}: a window leaves the screen`)
	check(HudLayout.underBar(l.factor) * l.factor >= 58, `{at}: corner cards still under Roblox's buttons`)
	check(left >= dock.left + dock.width + 8, `{at}: health bar over the menu tray`)
	check(right <= w - corner.right - corner.width - corner.gap - 8, `{at}: health bar over the coins`)
	-- under the bag, one column: the Core chips, then tickets, capsules and fuses
	local ticket, boost = l.ticket, l.boost
	check(ticket.width == corner.width, `{at}: the counts are not as wide as the coins and the bag`)
	check(ticket.top >= corner.top + corner.height + 8 + corner.bag, `{at}: counts over the bag count`)
	check(l.cores.top >= ticket.top + 3 * (ticket.height + ticket.gap), `{at}: the Cores over the counts`)
	local column = l.cores.top + l.cores.height
	-- the one-use buys and boosts stand left of it, under everything along the top, `per` in a column
	local tall = boost.per * (boost.height + boost.gap) - boost.gap
	local reach = boost.right + 2 * boost.width + boost.gap
	check(boost.right >= corner.right + ticket.width, `{at}: boost cards over the counts`)
	check(boost.top >= l.toy.top + l.toy.height + l.toy.meter or w - boost.right - boost.width >= right, `{at}: boost cards over the health bar`)
	check(w - reach >= dock.left + dock.width, `{at}: boost cards reach the menu tray`)
	check(not l.compact or w - l.gain.right - l.gain.width >= right, `{at}: the +N over the health bar`)
	-- the road, which shows while playing, keeps its price: the counts and the cards end above it or beside it
	local road, over = (w + l.hint.road) / 2, h - l.hint.bottom - l.hint.height - l.hint.saving
	check(w - corner.right - ticket.width >= road or ticket.top + 3 * (ticket.height + ticket.gap) <= over, `{at}: the counts cover the road`)
	check(w - boost.right - boost.width >= road or boost.top + tall <= over, `{at}: the boost cards cover the road`)
	-- the sprint bar's touch area may reach a little above its picture
	local over = math.max(0, HudLayout.reach(l) - l.sprint.height) / 2
	check(not view[3] or h - l.sprint.bottom - l.sprint.height - over >= column, `{at}: counts under the sprint bar`)
	-- a phone's cards past the first column step aside for a pop-up instead (Boosts.aside)
	check(w - boost.right - boost.width >= (w + l.pop.bannerWidth) / 2 or l.compact, `{at}: a banner lies over the boost cards`)
	check(boost.top + tall <= h - l.bar.bottom - l.bar.height - 8, `{at}: boost cards reach the bottom`)
	check(dock.top * l.factor >= 56, `{at}: menu tray under Roblox's buttons`)
	check(dock.top + dock.height <= h - l.toolName.bottom - l.toolName.height - 8, `{at}: menu tray reaches the bottom`)
	check(dock.button * l.factor >= 44 or l.kind ~= "phone", `{at}: menu buttons are too small for a thumb: {dock.button * l.factor}`)
	local label = l.test
	check(label.top >= dock.top + dock.height and label.top + label.height <= h, `{at}: test save label over the tray or off screen`)
	check(label.left + label.width <= left - 8 and label.left + label.width <= (w - l.bar.maxWidth) / 2, `{at}: test save label over the health bar or hotbar`)
	check(l.toy.top >= (l.toy.medal - l.toy.height) / 2, `{at}: the seal leaves the screen`)
	local lowest = l.toy.top + l.toy.height + l.toy.meter + l.toy.tag
	-- with the road hidden, under a third of the screen is taken from the toy; the road, which is shown until
	-- its button hides it, may take some of that for names a phone can read
	local card = h - (l.hint.bottom + l.hint.height)
	check(lowest < card - l.hint.strip - h * 0.3, `{at}: no room left to see the toy`)
	check(lowest < card - l.hint.saving - h * 0.22, `{at}: the road leaves no room to see the toy`)
	check(l.hint.road >= 500 and (w - l.hint.road) / 2 >= l.dock.left + l.dock.width, `{at}: the road is too narrow for its names, or over the menu tray`)
	local s = l.sprint
	local from, top = w - s.right - s.width, h - s.bottom - s.height
	check(from >= 0 and top >= column, `{at}: sprint bar off screen or over the counts`)
	check(from >= w - boost.right or top >= boost.top + tall, `{at}: sprint bar over the boosts`)
	-- beside the hotbar, or above it, the tool name and the guide card
	check(from >= (w + l.bar.maxWidth) / 2 or s.bottom >= l.bar.bottom + l.bar.height, `{at}: sprint bar over the hotbar`)
	check(from >= (w + l.hint.width) / 2 or s.bottom >= l.hint.bottom + l.hint.height + l.hint.saving, `{at}: sprint bar over the guide card`)
	check(from >= right or top >= l.toy.top + l.toy.height + l.toy.meter + l.toy.tag, `{at}: sprint bar over the health bar`)
	if view[3] then
		-- clear of Roblox's jump button, in real pixels
		local clear = if math.min(view[1], view[2]) <= 500 then 92 else 212
		check(s.bottom * l.factor >= clear, `{at}: sprint bar on the jump button`)
	end
	check(l.toolName.bottom >= l.bar.bottom + l.bar.height, `{at}: tool name over the hotbar`)
	check(l.hint.bottom >= l.toolName.bottom + l.toolName.height, `{at}: hint over the tool name`)
	check(l.bar.maxWidth >= 8 * l.bar.slot, `{at}: hotbar too narrow`)
	if l.kind ~= "desktop" then
		-- Roblox's jump button reaches this far in from the right, in real pixels
		local jump = if math.min(view[1], view[2]) <= 500 then 95 else 170
		check((w - l.bar.maxWidth) / 2 * l.factor >= jump, `{at}: hotbar under the jump button`)
	end
end

-- the test save label: only in Studio, only on a test save --------------------------
do
	local player = Mock.Instance.new("Player")
	local playerGui = Mock.Instance.new("PlayerGui", player)
	rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
	local TestLabel = Mock.require(client:FindFirstChild("TestLabel"))
	local storage = Mock.game:GetService("ReplicatedStorage")
	local function shown()
		TestLabel.start()
		return playerGui:FindFirstChild("TestSaveLabel")
	end
	check(not shown(), "a label without a test save")
	Mock.studio = false
	storage:SetAttribute("TestSave", "run1")
	check(not shown(), "a live player is shown the test label")
	Mock.studio = true
	check(shown(), "no label on a test save")
	storage:SetAttribute("TestSave", nil)
end

-- the health bar itself ---------------------------------------------------------------
local ToyHud = Mock.require(client:FindFirstChild("ToyHud"))
for _, view in { { 1280, 720 }, { 844, 390 } } do
	local layout = HudLayout.get(view[1], view[2], false)
	local moves = 0
	local page = Mock.Instance.new("Frame")
	local bar = ToyHud.new(page, layout, function()
		moves += 1
	end)
	local function find(name: string): any
		for _, child in bar.root:GetDescendants() do
			if child.Name == name then
				return child
			end
		end
		return nil
	end
	local toy = { id = "biscuit_bot", name = "Biscuit Bot", rarity = "Common", left = 1000, total = 1000 }
	bar.draw(nil)
	check(not bar.root.Visible and bar.bottom() == layout.toy.top, "shows a bar with no toy")
	bar.draw(toy)
	Mock.step(1)
	check(bar.root.Visible, "the bar stays hidden with a toy on the pad")
	check(find("Percent").Text == "100%", "a new toy is not at 100%: " .. find("Percent").Text)
	check(find("ToyName").Text == "Biscuit Bot", "name not shown")
	check(not find("Power").Visible, "power shows for a toy without it")
	check(not find("Variant").Visible, "a plain toy has a trait tag")
	check(find("HitsLeft").Text == "?", "hits left with nothing to count with: " .. find("HitsLeft").Text)
	local function waiting(count: number, text: string)
		bar.draw(toy, count)
		for _, child in find("Waiting"):GetDescendants() do
			if child.ClassName == "TextLabel" and child.Text == text then
				return true
			end
		end
		return false
	end
	check(waiting(0, "0 WAITING") and waiting(1, "1 WAITING") and waiting(3, "3 WAITING"), "wrong count of toys waiting")
	bar.draw(toy, 0)
	bar.draw(toy, 0)
	check(not find("Waiting").Visible, "nothing waiting is still shown")
	local marks = 0
	for _, child in find("Health"):GetChildren() do
		marks += if child.Name == "Mark" then 1 else 0
	end
	check(marks == 9, `{marks + 1} segments in the health bar`)

	toy.left = 400
	bar.draw(toy)
	check(find("Damage") ~= nil and find("Damage").Text == "-60%", "no damage number on a hit")
	-- it stays inside the health bar, clear of the name above
	local damage, health = find("Damage"), find("Health")
	check(damage.Parent == health and damage.Size.Y.Offset <= health.Size.Y.Offset, "damage number leaves the bar")
	check(damage.Position.Y.Scale == 0.5 and damage.Position.Y.Offset == 0, "damage number is not level with the bar")
	Mock.step(1)
	check(find("Percent").Text == "40%", "health after a hit: " .. find("Percent").Text)
	check(find("Damage") == nil, "damage number stays on screen")
	check(math.abs(find("Health"):FindFirstChild("Fill").Size.X.Scale - 0.4) < 1e-6, "bar not at 40%")
	check(math.abs(find("Ghost").Size.X.Scale - 0.4) < 1e-6, "trailing chip does not catch up")

	-- the estimate is there before the first hit, and follows the weapon
	bar.draw(toy, 0, 27)
	Mock.step(1)
	check(find("HitsLeft").Text == "27", "the estimate is not shown: " .. find("HitsLeft").Text)
	bar.hits(12)
	Mock.step(1)
	check(find("HitsLeft").Text == "12", "another weapon does not change it: " .. find("HitsLeft").Text)
	toy.left, toy.core = 350, 100
	bar.draw(toy, 0, 5)
	Mock.step(1)
	check(find("HitsLeft").Text == "5", "a hit does not change it: " .. find("HitsLeft").Text)
	check(find("Percent").Text == "28%", "the Core counts as health: " .. find("Percent").Text)
	bar.hits(4000)
	Mock.step(1)
	check(find("HitsLeft").Text == "999+", "a huge count is not shortened: " .. find("HitsLeft").Text)
	toy.core = nil

	-- the heading: rarity, name and power share one row and never touch
	do
		local long = { id = "biscuit_bot", rarity = "Legendary", left = 1000, total = 1000, power = 61234 }
		local label, window, column = find("ToyName"), find("NameWindow"), find("Heading").Size.X.Offset
		long.name = "Taxi"
		bar.draw(long)
		Mock.step(1)
		local from, room = window.Position.X.Offset, window.Size.X.Offset
		check(from > 0 and room > 60 and from + room < column, `no room for the name: {from}, {room} of {column}`)
		local still = label.Position.X.Offset
		check(math.abs(from + still + #long.name * label.TextSize * 0.22 - column / 2) < 2, "a short name is not over the middle of the bar")
		Mock.step(8)
		check(label.Position.X.Offset == still, "a short name scrolls")
		-- one a little too long gets smaller letters and stands still, so nothing is cut off beside the rarity
		local size = label.TextSize
		long.name, long.id = string.rep("m", math.ceil(room / (size * 0.44)) + 1), "pickle_sub"
		bar.draw(long)
		Mock.step(8)
		check(label.TextSize < size and label.TextSize >= size * 0.75, `a name just too long is not a little smaller: {label.TextSize} of {size}`)
		check(#long.name * label.TextSize * 0.44 <= window.Size.X.Offset, "a name just too long still does not fit")
		long.name, long.id = "Kraken Treasure Galleon Deluxe Edition", "arcade_ape"
		bar.draw(long)
		local seen = {}
		for _ = 1, 300 do
			Mock.step(0.1)
			seen[label.Position.X.Offset] = true
		end
		local low, high = math.huge, -math.huge
		for x in seen do
			low, high = math.min(low, x), math.max(high, x)
		end
		check(high > 0 and low < 0, "a long name does not scroll back and forth")
		check(low + #long.name * label.TextSize * 0.44 <= window.Size.X.Offset, "the end of a long name never shows")
	end

	-- the smallest phone has no room for a long name beside its rarity: the word leaves, and comes back for the next toy
	do
		local gui = Mock.Instance.new("Frame")
		local small = ToyHud.new(gui, HudLayout.get(568, 320, true))
		local function get(name: string)
			return gui:FindFirstChild(name, true)
		end
		for i, one in { { "Pickle Submarine", "Uncommon" }, { "Penguin Ice Cream Cart", "Singularity" }, { "Taxi", "Uncommon" } } do
			small.draw({ id = ({ "pickle_sub", "alarm_rooster", "arcade_ape" })[i], name = one[1], rarity = one[2], left = 1000, total = 1000, power = 1250 })
			Mock.step(8)
			local crowded = one[1] ~= "Taxi"
			check(get("Rarity").Visible ~= crowded, `{one[1]}: the rarity word is {get("Rarity").Visible}`)
			check((get("NameWindow").Position.X.Offset == 0) == crowded, `{one[1]}: the name does not start where the rarity ends`)
			check(#one[1] * get("ToyName").TextSize * 0.44 <= get("NameWindow").Size.X.Offset, `{one[1]}: still too long for the bar`)
		end
	end

	bar.draw(nil)
	Mock.step(1)
	toy.left, toy.trait, toy.size, toy.power = 1000, "golden", "huge", 1250
	bar.draw(toy)
	Mock.step(1)
	check(find("Variant").Visible, "no trait tag")
	check(bar.bottom() == layout.toy.top + layout.toy.height + layout.toy.tag, "pop-ups are not under the tags")
	check(find("Power").Visible, "power not shown")
	-- with no labels and nothing waiting, pop-ups move up into the row's place
	toy.trait, toy.size = nil, nil
	bar.draw(nil)
	Mock.step(1)
	bar.draw(toy)
	Mock.step(1)
	check(bar.bottom() < layout.toy.top + layout.toy.height + layout.toy.tag, "pop-ups leave a gap for labels that are not there")
	toy.trait, toy.size = "golden", "huge"
	toy.power = 200000
	bar.draw(nil)
	Mock.step(1)
	bar.draw(toy)
	local long = false
	for _, child in find("Power"):GetChildren() do
		long = long or child.ClassName == "TextLabel" and child.Text == "200K"
	end
	check(long, "a big power number is not shortened")

	Mock.step(1) -- the ticket has landed
	local before = bar.bottom()
	bar.meter(0.5)
	check(find("Meter").Visible and bar.bottom() == before + layout.toy.meter, "meter row does not grow the card")
	-- the name, the bar, the meter and the labels share the middle of the screen
	local health = find("Health")
	check(math.abs(health.Position.X.Offset + health.Size.X.Offset / 2 - layout.toy.width / 2) <= 1, "the health bar is off the middle")
	check(find("Meter").Position.X.Scale == 0.5 and find("Meter").AnchorPoint.X == 0.5, "the smash meter is off the middle")
	check(find("Word").Text == "SMASH METER" and find("Count").Text == "50%", "the smash meter does not say how full it is")
	bar.meter(0.8)
	check(find("Word").Text == "ALMOST FRENZY!", "nearly full does not show")
	bar.meter(0.7, 4.2)
	check(find("Word").Text == "FRENZY!" and find("Count").Text == "5s", "a frenzy does not show its seconds")
	bar.meter(0.2, 1.2, true)
	check(find("Count").Text == "2s" and find("Fill").Size.X.Scale >= 0, "the frenzy clock stands still")
	Mock.step(1)
	bar.meter(0)
	check(find("Word").Text == "FRENZY OVER" and find("Count").Text == "0%", "the end of a frenzy says nothing")
	Mock.step(2)
	bar.meter(0)
	check(find("Word").Text == "SMASH METER", "the meter does not start over after a frenzy")
	-- what a frenzy does, once its name has been read
	for _, team in { false, true } do
		bar.meter(1, 8, false, team)
		check(find("Word").Text == "FRENZY!", "a frenzy does not open with its name")
		Mock.step(2)
		bar.meter(0.6, 5, false, team)
		check(find("Word").Text == (if team then "EVERYONE FASTER!" else "SMASH FASTER!"), "a frenzy does not say what it does")
		bar.meter(0.3)
		Mock.step(2)
		bar.meter(0.3)
	end
	bar.meter(nil)
	check(not find("Meter").Visible and bar.bottom() == before, "meter row does not go away")

	-- broken: SMASHED! on the ticket, and the next toy takes the card after a moment
	local function fresh(left: number): any
		local new = table.clone(toy)
		new.left = left
		return new
	end
	local function percent(): string
		return find("Percent").Text
	end
	local broke = { sub = "Zodiac Ram: grab the Core", core = true }
	bar.draw(fresh(100))
	Mock.step(1)
	bar.smashed(broke)
	Mock.step(0.3)
	check(find("Smashed").Visible and find("SmashedHint").Text == broke.sub and find("SmashedPrize").Visible, "a broken toy does not say SMASHED!")
	check(not find("Heading").Visible and not find("Percent").Visible, "the name is still under SMASHED!")
	bar.draw(nil)
	Mock.step(1)
	check(bar.root.Visible and find("Smashed").Visible, "SMASHED! leaves before it is read")
	check(bar.bottom() > layout.toy.top, "pop-ups move over SMASHED!")
	Mock.step(3)
	check(not bar.root.Visible and not find("Smashed").Visible, "SMASHED! never leaves")
	bar.draw(fresh(1000))
	Mock.step(1)
	check(bar.root.Visible and find("Heading").Visible and find("Percent").Visible and percent() == "100%", "the ticket is not whole after SMASHED!")

	-- the next toy lands at once: SMASHED! still shows, then gives way
	local last = fresh(100)
	bar.draw(last)
	Mock.step(1)
	bar.smashed(broke)
	bar.draw(last) -- old state painted again is not a new toy
	bar.draw(fresh(1000))
	Mock.step(0.3)
	check(find("Smashed").Visible, "the next toy cuts SMASHED! off at once")
	Mock.step(1.2)
	check(not find("Smashed").Visible and find("Heading").Visible and percent() == "100%", "the next toy never takes the card")
	-- ...and at once when it is hit while it waits
	bar.draw(fresh(100))
	Mock.step(1)
	bar.smashed(broke)
	bar.draw(fresh(1000))
	bar.draw(fresh(900))
	Mock.step(0.5)
	check(not find("Smashed").Visible and percent() == "90%", "a hit on the next toy does not end SMASHED!: " .. percent())
	-- broken twice in a row, and walking off in the middle
	bar.smashed(broke)
	bar.draw(fresh(1000))
	bar.smashed(broke)
	Mock.step(0.3)
	check(find("Smashed").Visible, "the second break says nothing")
	bar.near(false)
	Mock.step(1)
	check(not bar.root.Visible, "SMASHED! holds the card after walking off")
	bar.near(true)
	Mock.step(1)
	check(not bar.root.Visible, "a broken toy comes back")

	toy.left = 50
	bar.draw(toy)
	Mock.step(1)
	bar.draw(nil)
	check(find("Percent").Text == "SMASHED!", "a broken toy does not say so")
	Mock.step(2)
	check(find("HitsLeft").Text == "0", "hits left on a smashed toy: " .. find("HitsLeft").Text)
	check(not bar.root.Visible, "bar stays after the toy is gone")
	bar.draw(toy)
	Mock.step(1)
	check(bar.root.Visible, "bar does not come back")

	-- walking off: the pieces leave one after another, and walking back brings them all in again
	local function whole(when: string)
		for _, piece in bar.root:GetDescendants() do
			if piece.Name == "Cell" or piece.Name == "Mark" or piece.Name == "Dash" or piece.Name == "Card" then
				check(piece.Visible ~= false, `{when}: a piece of the bar stays hidden`)
				local scale = piece:FindFirstChild("AnimScale")
				check(not scale or math.abs(scale.Scale - 1) < 1e-6, `{when}: a piece is left shrunk`)
			end
		end
		check(math.abs(find("Health").Size.X.Offset - (layout.toy.width - find("Health").Position.X.Offset * 2 + 6)) <= 8,
			`{when}: the health bar did not stretch back out: {find("Health").Size.X.Offset}`)
	end
	bar.meter(0.4)
	bar.near(false)
	check(bar.bottom() == layout.toy.top, "pop-ups wait for a ticket that is leaving")
	Mock.step(0.1)
	check(bar.root.Visible, "the bar vanishes without leaving")
	Mock.step(1)
	check(not bar.root.Visible, "the bar never finishes leaving")
	bar.near(true)
	Mock.step(1.5)
	check(bar.root.Visible, "the bar does not arrive again")
	whole("back again")
	-- turning round half way
	bar.near(false)
	Mock.step(0.3)
	bar.near(true)
	Mock.step(1.5)
	check(bar.root.Visible, "turned round: the bar leaves anyway")
	whole("turned round")
	-- swapped away while still healthy: gone at once, not "smashed"
	toy.left = 900
	bar.draw(toy)
	bar.draw(nil)
	Mock.step(1)
	check(not bar.root.Visible and find("Percent").Text ~= "SMASHED!", "a stored toy reads as smashed")
	check(moves > 0, "pop-ups are never told to move")

	-- after leaving and coming back, every backing is solid again
	local function solid(when: string)
		local ticket, clear = find("Ticket"), nil
		for _, child in ticket:GetDescendants() do
			if child.Name == "Fill" and (child.BackgroundTransparency or 0) ~= 0 then
				clear = child
			end
		end
		check(clear == nil and (find("Health").BackgroundTransparency or 0) == 0 and (find("Well").BackgroundTransparency or 0) == 0,
			`{when}: the ticket is see-through`)
	end
	toy.left = 900
	bar.draw(toy)
	Mock.step(1)
	solid("back again")
	-- a new toy while the old card is still fading
	bar.draw(nil)
	Mock.step(0.05)
	bar.draw(toy)
	Mock.step(1)
	check(bar.root.Visible, "a toy put down mid-fade has no card")
	solid("swapped mid-fade")
end

-- the hotbar with more tools than fit: ten a page, arrows, and the walking plate -----------
do
	local Tools = Mock.require(shared:FindFirstChild("Tools"))
	local Hotbar = Mock.require(client:FindFirstChild("Hotbar"))
	local Rules = Mock.require(shared:FindFirstChild("Rules"))
	local Economy = Mock.require(shared:FindFirstChild("Economy"))
	local Ui = Mock.require(client:FindFirstChild("Ui"))
	local Roblox = require("@lune/roblox")
	local picked: string? = nil
	local over, items = Mock.Instance.new("Frame"), Mock.Instance.new("Frame")
	items.Parent = over
	Hotbar.init({ spot = function()
		return over, 1, items
	end, use = function(id: string)
		picked = id
		for _, tool in Tools.List do
			if tool.id == id then
				Hotbar.setTool(tool)
			end
		end
	end, openBag = function() end })
	for _, view in { { 1280, 720, false }, { 844, 390, true }, { 734, 372, true }, { 667, 375, true } } do
		local layout = HudLayout.get(view[1], view[2], view[3])
		local parent = Mock.Instance.new("Frame")
		Hotbar.make(parent, layout)
		local function find(name: string): any
			for _, child in parent:GetDescendants() do
				if child.Name == name then
					return child
				end
			end
			return nil
		end
		local owned = {}
		for _, tool in Tools.List do
			owned[tool.id] = true
		end
		local state = { tools = owned, won = { sir_quackers = 1 }, diceKind = 1, diceWorn = 1, diceCount = 3, toolLevels = { hammer = 16 }, bag = 1, bagVoxels = 0, capacity = 100, bagValue = 0, crew = {}, workers = {} }
		Hotbar.setState(state)
		Hotbar.setTool(Tools.get("hammer"))
		Mock.step(1)
		local at = `{view[1]}x{view[2]}`
		check(find("Back") and find("More") and find("Page2"), `{at}: no second page with {#Tools.List} tools`)
		check(find("Page1").Visible and not find("Page2").Visible, `{at}: both pages show at once`)
		check(find("Hotbar").Size.X.Offset <= layout.bar.maxWidth, `{at}: the paged tray is too wide`)
		check(find("Slot_" .. Tools.List[1].id).Size.X.Offset >= (if view[2] < 500 then 40 else 56), `{at}: slots too small`)
		if layout.compact then
			local slot = find("Slot_" .. Tools.List[1].id)
			-- ten across leave the smallest phones (iPhone SE) a little narrower than a thumb
			local wide, tall = slot.Size.X.Offset * layout.factor, slot.Size.Y.Offset * layout.factor
			check(wide >= (if view[1] >= 734 then 43.9 else 40) and tall >= 43.9, `{at}: a slot is under a thumb: {wide} x {tall}`)
			-- the second page's slots are as big, and a thumb can also land just outward of each arrow
			local later = find("Slot_" .. Tools.List[#Tools.List].id)
			check(later.Size == slot.Size, `{at}: the second page's slots are smaller`)
			for _, name in { "Back", "More" } do
				local reach = find(name):FindFirstChild("Reach")
				check(reach and reach.Size.X.Offset * layout.factor >= 43.9 and reach.Size.Y.Offset * layout.factor >= 43.9, `{at}: {name} is under a thumb`)
			end
		end
		if layout.kind ~= "phone" then
			local function shows(level: number): boolean
				local want = "DAMAGE " .. Ui.number(Rules.toolDamage(Economy, Tools.get("hammer"), level))
				for _, child in find("ToolName"):GetDescendants() do
					if child:IsA("TextLabel") and child.Text == want then
						return true
					end
				end
				return false
			end
			check(shows(16) and not shows(0), `{at}: the tag ignores the weapon's level`)
			state.toolLevels.hammer = 17
			Hotbar.setState(state)
			Hotbar.update()
			check(shows(17), `{at}: the tag keeps the old damage after a level`)
			state.toolLevels.hammer = 16
			Hotbar.setState(state)
		end
		local top = -find("ToolName").Position.Y.Offset + find("ToolName").Size.Y.Offset
		check(top <= layout.hint.bottom, `{at}: the name tag reaches into the guide card`)
		-- the tag hugs its words, long or short (Roblox's AutomaticSize grew it for ever)
		local pill = find("ToolName")
		local words = pill:FindFirstChild("Hug")
		for _, wide in { 230, 90 } do
			words.AbsoluteSize = Roblox.Vector2.new(wide * 2, pill.Size.Y.Offset * 2) -- a screen at twice the size
			check(pill.Size.X.Offset == wide, `{at}: the name tag is {pill.Size.X.Offset} wide around {wide}`)
		end
		check(pill.AutomaticSize ~= Roblox.Enum.AutomaticSize.X, `{at}: the name tag sizes itself again`)

		local function press(key: string): boolean
			local used = Hotbar.key((Roblox.Enum.KeyCode :: any)[key])
			Mock.step(1)
			return used
		end
		press("Zero")
		check(picked == Tools.List[10].id, `{at}: 0 is not the tenth slot`)
		local plate = find("Selector")
		check(plate.Visible and plate.Parent == find("Page1"), `{at}: the plate did not walk to slot 10`)
		press("E")
		check(find("Page2").Visible, `{at}: E does not turn to the next page`)
		press("Q")
		check(find("Page1").Visible, `{at}: Q does not turn back`)
		if view[2] >= 500 then
			local caps = 0
			for _, arrow in { find("Back"), find("More") } do
				for _, label in arrow:GetDescendants() do
					if label.ClassName == "TextLabel" and (label.Text == "Q" or label.Text == "E") then
						caps += 1
					end
				end
			end
			check(caps == 2, `{at}: Q and E are not on the arrows`)
		end
		press("Equals")
		check(find("Page2").Visible and not find("Page1").Visible and picked == Tools.List[10].id, `{at}: = turns the page only`)
		press("One")
		check(picked == Tools.List[11].id, `{at}: 1 on the second page is not the eleventh tool`)
		check(plate.Parent == find("Page2"), `{at}: the plate stayed on the first page`)
		check(not press("Zero"), `{at}: an empty slot did something`)
		find("More").Activated:Fire()
		Mock.step(1)
		check(find("Page1").Visible, `{at}: the arrow does not come round to the first page`)
		-- L1 and R1 step off the end of a page and the tray follows
		press("One")
		press("ButtonL1")
		check(picked == Tools.List[#Tools.List].id and find("Page2").Visible, `{at}: stepping back did not show the last page`)
		press("ButtonR1")
		check(picked == "hammer" and find("Page1").Visible, `{at}: stepping on did not come back`)
		-- ten or fewer: one row and no arrows
		state.tools = { [Tools.List[2].id] = true }
		Hotbar.setState(state)
		Mock.step(1)
		check(not find("More") and not find("Page2"), `{at}: arrows with two tools`)
		-- a weapon too weak to matter leaves the tray, but not while it is in hand
		local second = Tools.List[3].id
		state.tools = { [second] = true }
		Hotbar.setState(state)
		Hotbar.setTool(Tools.get(second))
		state.resting = { hammer = true, [second] = true }
		Hotbar.setState(state)
		check(not find("Slot_hammer") and find("Slot_" .. second), `{at}: the weak weapons did not leave as they should`)
		Hotbar.setTool(Tools.get("fists"))
		check(not find("Slot_" .. second), `{at}: the weak weapon put away kept its slot`)
		local flying = over:FindFirstChild("Leaving_" .. second)
		check(flying and flying.ZIndex >= 30, `{at}: it does not fly to ITEMS on the top layer`)
		Mock.step(3)
		check(not over:FindFirstChild("Leaving_" .. second), `{at}: the flying weapon stayed on screen`)
		state.resting = nil
		parent:Destroy()
	end
end

print(`OK: {passed} checks passed`)
process.exit(0)
