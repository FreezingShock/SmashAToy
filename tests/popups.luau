-- lune run tests/popups            (from the game folder)
-- The two pop-ups: every kind has its art, repeats add up, and nothing piles up or overlaps.
local process = require("@lune/process")
local roblox = require("@lune/roblox")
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
local Notices, Config, HudLayout, Effects = load("Notices"), load("Config"), load("HudLayout"), load("Effects")
local Popups, Theme = Mock.require(client:FindFirstChild("Popups")), Mock.require(client:FindFirstChild("Theme"))
local Icons, Bags, Tools = Mock.require(client:FindFirstChild("Icons")), load("Bags"), load("Tools")

-- the kinds ------------------------------------------------------------------------
for name, kind in Notices.Kinds do
	check(Theme.Faces[kind.face], `{name}: no face {kind.face}`)
	check(Icons.ready(kind.icon), `{name}: no icon {kind.icon}`)
	check(not kind.effect or Effects.Screen[kind.effect], `{name}: no effect {kind.effect}`)
end
local _, id = Notices.kind(nil, "warn")
check(id == "warn", "a tone alone picks its kind")
_, id = Notices.kind("nonsense", nil)
check(id == "info", "an unknown kind is plain news")
-- every kind the scripts name exists
for _, folder in { "server", "client" } do
	for _, file in fs.readDir(`{root}/src/{folder}`) do
		if string.find(file, "%.luau$") then
			for name in string.gmatch(fs.readFile(`{root}/src/{folder}/{file}`), '{ kind = "(%w+)"') do
				check(Notices.Kinds[name], `{file} names an unknown kind {name}`)
			end
		end
	end
end
local shares = Config.Popups.SaleShares
check(Notices.saleLevel(50, 0, shares) == 3 and Notices.saleLevel(50, 10000, shares) == 1, "sale size ignores what the player has")
check(Notices.saleLevel(2000, 10000, shares) == 2, "a middling sale is not big")
check(Notices.hold(string.rep("a", 900), true, Config.Popups) == Config.Popups.Max, "no cap on how long a message stays")

-- on screen ------------------------------------------------------------------------
local function named(parent: any, name: string): { any }
	local list = {}
	for _, d in parent:GetDescendants() do
		if d.Name == name then
			table.insert(list, d)
		end
	end
	return list
end

for _, view in { { 1280, 720, false }, { 1024, 768, true }, { 844, 390, true } } do
	local at = `{view[1]}x{view[2]}`
	local layout = HudLayout.get(view[1], view[2], view[3])
	local page = Mock.Instance.new("Frame")
	Popups.mount(page, layout)
	local top = layout.toy.top + layout.toy.height + layout.toy.meter + layout.toy.tag + 8
	local where = { x = 0.5, inset = 0, top = top, low = false }
	Popups.place(where)

	-- no two pop-ups touch, and the lowest stays clear of the next-step card
	local function boxes(): { { number } }
		local list = {}
		for _, notice in named(page, "Notice") do
			local over = (layout.pop.medal - layout.pop.height) / 2
			table.insert(list, { notice.Position.Y.Offset - over, notice.Position.Y.Offset + layout.pop.height + over })
		end
		for _, sign in named(page, "Banner") do
			local half = sign.Size.Y.Offset / 2
			table.insert(list, { sign.Position.Y.Offset - half, sign.Position.Y.Offset + half })
		end
		table.sort(list, function(a, b)
			return a[1] < b[1]
		end)
		return list
	end
	local function clear(what: string)
		local list = boxes()
		for i, box in list do
			check(i == 1 or box[1] >= list[i - 1][2], `{at}: {what}: pop-ups overlap`)
		end
		check(list[1][1] >= top - 1, `{at}: {what}: over the health bar`)
		check(list[#list][2] <= layout.screen.h - layout.hint.bottom - layout.hint.height - (if layout.compact then 0 else layout.hint.saving), `{at}: {what}: over the next step`)
	end

	for i = 1, 5 do
		Popups.notice({ text = `Message {i}`, tone = "good" })
	end
	Mock.step(0.5)
	check(#named(page, "Notice") == layout.pop.max, `{at}: more notices than fit`)
	clear("notices")
	Mock.step(30)
	check(#named(page, "Notice") == 0, `{at}: notices stay for good`)

	-- repeats
	for _ = 1, 3 do
		Popups.notice({ text = "At the very top!", tone = "good", kind = "top" })
	end
	check(#named(page, "Notice") == 1 and named(page, "Value")[1].Text == "x3", `{at}: a repeat does not count up`)
	Mock.step(12)
	Popups.notice({ text = "Goodbye, Dealer", kind = "letGo", amount = 100 })
	Popups.notice({ text = "Goodbye, Dealer", kind = "letGo", amount = 1150 })
	Mock.step(1.5)
	check(#named(page, "Notice") == 1 and named(page, "Value")[1].Text == "+1,250", `{at}: sales do not add up`)

	-- the banner, at its largest
	Popups.banner({ kind = "sold", amount = 4000, level = 3, sub = "coins" })
	Popups.notice({ text = "Something else", tone = "warn" })
	Mock.step(1.4)
	check(#named(page, "Banner") == 1 and #named(page, "Notice") == 1, `{at}: too much beside the banner`)
	check(named(page, "Main")[1].Text == "+4,000", `{at}: the number does not arrive`)
	clear("banner")
	Popups.banner({ kind = "sold", amount = 366, level = 1, sub = "coins" })
	Mock.step(1)
	check(#named(page, "Banner") == 1 and named(page, "Main")[1].Text == "+4,366", `{at}: a second sale does not add up`)
	Mock.step(10)
	check(#named(page, "Banner") == 0 and #named(page, "Notice") == 0, `{at}: the banner stays`)

	-- a window opens: the banner goes, notices move to the bottom
	Popups.banner({ kind = "upgraded", text = "TOYS PAY +5%", sub = "Claw upgraded" })
	Popups.place({ x = 0.5, inset = 0, top = top, low = true, max = 2 })
	Popups.notice({ text = "You still need", kind = "broke", amount = 45 })
	check(#named(page, "Banner") == 0, `{at}: the banner covers a window`)
	local low = named(page, "Notice")[1]
	check(low.Position.Y.Scale == 1 and low.Position.Y.Offset + layout.pop.height <= 0, `{at}: off the bottom of the screen`)
	Mock.step(10)

	-- the shop keeps room for one in its header
	Popups.place({ x = 0.5, inset = 0, top = top, low = true, slot = roblox.Vector2.new(-100, -200) })
	Popups.notice({ text = "It is yours", tone = "good" })
	Popups.notice({ text = "Another one", tone = "good" })
	local up = named(page, "Notice")
	check(#up == 1 and up[1].Position.Y.Scale == 0.5 and up[1].Position.Y.Offset < 0, `{at}: not in the window's header`)
	Mock.step(20)

	-- late news (a ticket a worker found) holds back while a window is open, and leaves when one opens over it
	Popups.place(where)
	Popups.notice({ text = "Ada found a ticket!", kind = "timed" })
	check(#named(page, "Notice") == 1, `{at}: late news is not shown`)
	Popups.place({ x = 0.5, inset = 0, top = top, low = true, max = 2 })
	Popups.notice({ text = "Bo found a ticket!", kind = "timed" })
	check(#named(page, "Notice") == 0, `{at}: late news over a window`)
	Popups.notice({ text = "You still need", kind = "broke", amount = 45 })
	check(#named(page, "Notice") == 1, `{at}: late news holds up other news`)
	Mock.step(10)
	check(#named(page, "Notice") == 0, `{at}: late news over a window, later`)
	Popups.place(where)
	check(#named(page, "Notice") == 2, `{at}: late news is lost with the window`)
	Mock.step(20)

	-- a machine for the book waits too: it is said on joining, when PRIZES may be open already
	Popups.place({ x = 0.5, inset = 0, top = top, low = true, slot = roblox.Vector2.new(-100, -200) })
	Popups.notice({ text = "Claw Machine", kind = "ticketFound", machine = "claw_common_1" })
	Mock.step(10)
	check(#named(page, "Notice") == 0, `{at}: a find for the book over a window`)
	Popups.notice({ text = "Ride the Worker Chute for a new worker!", kind = "ticketFound", tone = "good" })
	check(#named(page, "Notice") == 0, `{at}: a found worker ticket over a window`)
	Popups.notice({ text = "Smash toys to find a worker ticket.", kind = "workerTicket", tone = "warn" })
	check(#named(page, "Notice") == 1, `{at}: the answer to a press waits`)
	Mock.step(10)
	Popups.place(where)
	check(#named(page, "Notice") == 1, `{at}: two finds said at once, or none`)
	local first = named(page, "Notice")[1]
	local nextOne = false
	for _ = 1, 100 do
		Mock.step(0.1)
		local now = named(page, "Notice")
		nextOne = nextOne or now[#now] ~= nil and now[#now] ~= first
	end
	check(nextOne, `{at}: finds are lost with the window`)
	Mock.step(20)

	-- news that comes during the claw game waits for its end
	Popups.place(where)
	Popups.pause(true)
	Popups.notice({ text = "Wait for me", tone = "good" })
	Mock.step(10)
	check(#named(page, "Notice") == 0, `{at}: a notice over the claw game`)
	Popups.pause(false)
	check(#named(page, "Notice") == 1, `{at}: news lost during the claw game`)

	-- everything that can be drawn on one
	for i in Bags.List do
		Popups.notice({ text = "bag", tone = "warn", bag = i })
	end
	Mock.step(20)
	for _, tool in Tools.List do
		Popups.notice({ text = tool.name, kind = "tool", tool = tool.id })
		Mock.step(2)
	end
	Mock.step(20)
	Popups.notice({ text = "toy", kind = "luckyWin", toy = "biscuit_bot", trait = "golden", rarity = "Rare" })
	check(#named(page, "Toy_biscuit_bot") == 1, `{at}: the toy is not drawn`)
	Mock.step(20)
	-- a sentence too long for one line has room for two that can be read
	local long = "Sleepy Stocker won you a Celestial Lantern Koi Pagoda!"
	Popups.notice({ text = long, kind = "luckyWin", toy = "biscuit_bot", rarity = "Rare" })
	local message, heading = named(page, "Message")[1], named(page, "Kind")[1]
	check(message.Text == long and message.Size.Y.Offset >= 2 * 13, `{at}: a long sentence is squeezed small`)
	check(not heading.Visible or heading.Position.Y.Offset + heading.Size.Y.Offset <= message.Position.Y.Offset + 1, `{at}: the heading lies on the words`)
	Mock.step(20)
	Popups.notice({ text = "claw", kind = "ticketFound", machine = "claw_epic_1" })
	check(#named(page, "Icon_claw_epic") == 1, `{at}: the machine is not drawn`)
	Mock.step(20)
end

-- on a phone, the machines' windows keep pop-ups in their header: ODDS and PLAY are along the foot
do
	local phone = HudLayout.get(844, 390, true)
	local nothing = function() end
	local actions = { send = nothing, close = nothing, open = nothing, warn = nothing }
	local ClawPath = Mock.require(client:FindFirstChild("ClawPath"))
	local windows = { path = ClawPath.panel, dropPath = ClawPath.drop, cannonPath = ClawPath.cannon }
	-- the ODDS window's header is full, so it keeps news back instead
	for _, name in { "ClawMenu", "DropMenu", "CannonMenu" } do
		local panel = Mock.require(client:FindFirstChild(name)).panel(Mock.Instance.new("Frame"), true, actions)
		check(panel.quiet and not panel.notices, `{name}: news would lie over the window`)
	end
	for _, name in { "ChuteMenu" } do
		windows[name] = Mock.require(client:FindFirstChild(name)).panel
	end
	for name, open in windows do
		local slot = open(Mock.Instance.new("Frame"), true, actions).notices
		check(slot, `{name}: a pop-up would lie over the buttons on a phone`)
		check(slot.Y + phone.pop.height / 2 <= 64 - 175, `{name}: a pop-up reaches out of the header`)
		check(slot.X - phone.pop.width / 2 > -402 + 130 and slot.X + phone.pop.width / 2 < 402 - 184, `{name}: a pop-up covers the name or the coins`)
	end
end

-- a quiet window holds news until it closes; an answer to a press still shows
do
	local home = Mock.Instance.new("Frame")
	Popups.mount(home, HudLayout.get(1280, 720, false))
	local where = { x = 0.5, inset = 0, top = 100, low = true, quiet = true }
	Popups.place(where)
	local function says(words: string): boolean
		for _, label in named(home, "Message") do
			if label.Text == words then
				return true
			end
		end
		return false
	end
	Popups.notice({ text = "a worker levelled up", kind = "trained", tone = "good" })
	check(not says("a worker levelled up"), "news shows over a quiet window")
	Popups.notice({ text = "no coins", kind = "broke", tone = "warn" })
	check(says("no coins"), "a refusal is held back")
	where.low, where.quiet = false, false
	Popups.place(where)
	Mock.step(30)
end

do -- before the first sale: one ticket at a time, and news of finds waits for it
	local page = Mock.Instance.new("Frame")
	Popups.mount(page, HudLayout.get(1280, 720, false))
	Popups.place({ x = 0.5, inset = 0, top = 200, low = false })
	Popups.firstSale(true)
	Popups.notice({ text = "A ticket", tone = "good", kind = "ticketFound" })
	check(#named(page, "Notice") == 0 and Popups.holds("charm"), "a find covers the first smash")
	Popups.notice({ text = "One", tone = "good" })
	Popups.notice({ text = "Two", tone = "good" })
	check(#named(page, "Notice") == 1, `one at a time before the first sale, got {#named(page, "Notice")}`)
	Popups.firstSale(false)
	Mock.step(12)
	check(not Popups.holds("charm"), "still held after the sale")
end

do -- finds are said one at a time, after the first sale too
	local page = Mock.Instance.new("Frame")
	Popups.mount(page, HudLayout.get(844, 390, true))
	Popups.place({ x = 0.5, inset = 0, top = 150, low = false })
	Popups.notice({ text = "A worker ticket", tone = "good", kind = "ticketFound" })
	Popups.notice({ text = "A new charm", tone = "good", kind = "charm" })
	check(#named(page, "Notice") == 1, `two finds at once, got {#named(page, "Notice")}`)
	Popups.banner({ kind = "charm", text = "Lucky Die", sub = "New charm!" })
	Mock.step(1)
	check(#named(page, "Banner") == 1 and #named(page, "Notice") == 0, "a ticket beside a charm on the marquee")
	Mock.step(30)
	check(#named(page, "Notice") <= 1, "both after all")
end

do -- no pop-up lies over the guide card's open drawer
	local open, shut = false, 0
	local over = 350
	Popups.card(function(): number?
		return if open then over else nil
	end, function()
		shut += 1
		open = false
	end)
	local function bottom(banner: any): number
		return banner.Position.Y.Offset + banner.Size.Y.Offset / 2 + 4
	end
	local function show(): any
		local page = Mock.Instance.new("Frame")
		Popups.mount(page, HudLayout.get(1280, 720, false))
		Popups.place({ x = 0.5, inset = 0, top = 110, low = false })
		return page
	end
	for _, kind in { "charm", "arcade", "smashIt" } do
		-- arriving over the open drawer
		local page = show()
		open = true
		Popups.banner({ kind = kind, text = "Lost Button", sub = "New charm!" })
		Mock.step(1)
		local banner = named(page, "Banner")[1]
		check(open and bottom(banner) <= over, `a {kind} pop-up lands on the open card, {bottom(banner)}`)
		-- and already up when the card is opened
		page = show()
		open = false
		Popups.banner({ kind = kind, text = "Lost Button", sub = "New charm!" })
		Mock.step(1)
		open = true
		Popups.cardOpened()
		Mock.step(1)
		banner = named(page, "Banner")[1]
		check(banner and bottom(banner) <= over, `the card opens under a {kind} pop-up`)
	end
	-- no room above the card: it shuts for the news
	local page = show()
	open, over = true, 130
	Popups.banner({ kind = "charm", text = "Lost Button", sub = "New charm!" })
	Mock.step(1)
	check(shut == 1 and #named(page, "Banner") == 1, "nowhere to go, and the card stays over it")
	Popups.card(function(): number?
		return nil
	end, function() end)
end

for _, phone in { false, true } do -- on the title screen they stand at the right edge, and stay on the screen as they grow
	local layout = if phone then HudLayout.get(844, 390, true) else HudLayout.get(1280, 720, false)
	local page = Mock.Instance.new("Frame")
	Popups.mount(page, layout)
	Popups.place({ x = 1, inset = 16, top = 66, low = false })
	Popups.notice({ text = "You still need", kind = "broke", amount = 1250 })
	Mock.step(1)
	local notice = named(page, "Notice")[1]
	local ticket = named(notice, "Ticket")[1]
	check(ticket and notice.Position.X.Offset + ticket.Size.X.Offset / 2 <= -15, "a notice with an amount runs off the title screen")
	Mock.step(20)
end

do -- on a wide, low phone nothing lies over the road either, and what has no room comes later
	local layout = HudLayout.get(844, 390, true)
	local page = Mock.Instance.new("Frame")
	Popups.mount(page, layout)
	local top = 100
	Popups.place({ x = 0.5, inset = 0, top = top, low = false })
	local road = top + layout.pop.height + layout.pop.gap + 10 -- room for one
	Popups.card(function(): number?
		return nil
	end, function() end, function(): number?
		return road
	end)
	for i = 1, 3 do
		Popups.notice({ text = `News {i}`, tone = "good" })
	end
	Mock.step(0.5)
	check(#named(page, "Notice") == 1, "a notice lies over the road")
	check(Popups.showing(), "one is up and the boost cards do not know")
	Popups.banner({ kind = "sold", amount = 4000, level = 3, sub = "coins" })
	Mock.step(0.5)
	check(#named(page, "Banner") == 1 and #named(page, "Notice") == 0, "a banner pushes a notice onto the road")
	Mock.step(40)
	check(#named(page, "Notice") == 0 and not Popups.showing(), "the waiting ones never leave")
	Popups.card(function(): number?
		return nil
	end, function() end)
end

print(`OK: {passed} checks passed`)
process.exit(0)
