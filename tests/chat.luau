-- lune run tests/chat            (from the game folder)
-- What the chat keeps, where it goes on every screen, and the window itself on the mock engine.
local process = require("@lune/process")
local fs = require("@lune/fs")
local Mock = require("./mock")
local Roblox = require("@lune/roblox")

local root = if fs.isFile("default.project.json") then "." else ".."
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end
local server, client, shared = Mock.loadProject(root)
local ChatLog = Mock.require(shared:FindFirstChild("ChatLog"))
local HudLayout = Mock.require(shared:FindFirstChild("HudLayout"))

-- the log -------------------------------------------------------------------------------
do
	local log = ChatLog.new()
	local _, new = ChatLog.put(log, "a", { at = 0, kind = "player", from = 1, text = "raw", sending = true })
	check(new and #log.entries == 1, "a message is not kept")
	local entry, again = ChatLog.put(log, "a", { at = 1, kind = "player", from = 1, text = "####" })
	check(not again and #log.entries == 1 and entry.text == "####" and not entry.sending, "the filtered copy does not replace the first")
	local b = ChatLog.put(log, "b", { at = 30, kind = "player", from = 1, text = "x" })
	local c = ChatLog.put(log, "c", { at = 31, kind = "player", from = 2, text = "x" })
	local d = ChatLog.put(log, "d", { at = 200, kind = "player", from = 2, text = "x" })
	check(b and c and d and #log.entries == 4, "different players or a long wait are put on one line")
	local e, fresh = ChatLog.put(log, "e", { at = 210, kind = "player", from = 2, text = "x" })
	check(e == d and not fresh and d.count == 2, "the same words said twice are two lines")
	ChatLog.put(log, "f", { at = 211, kind = "system", news = "tip", text = "x" })
	check(#ChatLog.recent(log, 9, true) == 1 and #ChatLog.recent(log, 3) == 3, "news is not told apart")
	check(ChatLog.safe("<b>&\nhi") == "&lt;b&gt;&amp; hi", "words can carry rich text: " .. ChatLog.safe("<b>&\nhi"))
	check(ChatLog.mentions("hey @Nova!", { "nova" }) and not ChatLog.mentions("hey @novakid", { "nova" }) and not ChatLog.mentions("@", { "" }), "mentions")
	check(ChatLog.newest(log, 2) == d and ChatLog.newest(log, 5) == entry, "newest is not the newest")
	for i = 1, ChatLog.Keep * 1.3 do
		ChatLog.put(log, "m" .. i, { at = i, kind = "player", from = 1, text = "x" .. i })
	end
	check(#log.entries <= ChatLog.Keep * 1.2 and not log.byId.a and log.byId["m" .. ChatLog.Keep], "a long chat never lets go")
	check(ChatLog.plain("&lt;b&gt; &amp;lt; &quot;hi&quot;") == '<b> &lt; "hi"', "escapes: " .. ChatLog.plain("&lt;b&gt; &amp;lt;"))
	check(ChatLog.clean("  hi\nthere ") == "hi there" and ChatLog.clean(" \n ") == nil, "typed text is not tidied")
	check(utf8.len(ChatLog.clean(string.rep("é", 300)) :: string) == ChatLog.MaxLetters, "a long message is not cut between letters")
	check(ChatLog.problem("Success") == nil and ChatLog.problem("Floodchecked") and ChatLog.problem("Whatever"), "problems are not explained")
end

-- the place -------------------------------------------------------------------------------
for _, screen in { { 1280, 720, false }, { 1920, 1080, false }, { 2560, 1080, false }, { 800, 600, false }, { 549, 700, false }, { 1024, 768, true }, { 2732, 2048, true },
	{ 844, 390, true }, { 667, 375, true }, { 932, 430, true }, { 568, 320, true } } do
	local at = `{screen[1]}x{screen[2]}`
	local l = HudLayout.get(screen[1], screen[2], screen[3])
	local w, h, chat, news = l.screen.w, l.screen.h, l.chat, l.chat.news
	check(chat.left + chat.width <= (w - l.toy.width) / 2 - 8 and chat.width >= 210, `{at}: chat {chat.width} wide meets the health bar`)
	check(chat.bar * l.factor >= 56, `{at}: the bar is lower than Roblox's`)
	check(news.height >= 60, `{at}: {news.height} left for messages`)
	local bottom = news.top + news.height
	if l.compact then
		check(news.left >= l.dock.left + l.dock.width, `{at}: messages over the menu tray`)
		-- a pop-up may pass over the older line for its few seconds: the road leaves no room for both
		check(news.top >= l.toy.top + l.toy.height + l.toy.meter + l.toy.tag, `{at}: messages over the toy's labels`)
		check(bottom <= h - l.hint.bottom - l.hint.height - l.hint.saving, `{at}: messages over the road`)
	else
		check(news.top >= chat.bar and bottom <= l.dock.top, `{at}: messages over the menu tray`)
	end
	local low = chat.bar + chat.open
	check(chat.open >= 150 and low <= h - l.toolName.bottom - l.toolName.height, `{at}: the open chat ({chat.open}) reaches the hotbar`)
	if chat.tuck then
		check(chat.tuck.top >= low + 8 and chat.tuck.top + l.dock.height * chat.tuck.scale <= h, `{at}: the menu tray does not fit under the open chat`)
	end
	check(l.compact or chat.left + chat.width <= (w - l.hint.width) / 2 or low <= h - l.hint.bottom - l.hint.height, `{at}: the open chat reaches the guide card`)
end

-- the window --------------------------------------------------------------------------------
local service = Mock.game:GetService("TextChatService")
local function person(id: number, name: string): any
	local player = Mock.Instance.new("Player")
	local props = rawget(player, "_props")
	props.UserId, props.Name, props.DisplayName = id, string.lower(name), name
	return player
end
local people = { person(1, "Me"), person(2, "Mina <3"), person(3, "Robo") }
people[2]:SetAttribute("Rebirth", 4)
people[3]:SetAttribute("GameOwner", true)
local players = rawget(Mock.game:GetService("Players"), "_props")
players.LocalPlayer = people[1]
players.GetPlayerByUserId = function(_, id: number)
	return people[id]
end
local gui = Mock.Instance.new("PlayerGui", people[1])
local input = rawget(Mock.game:GetService("UserInputService"), "_props")

local Chat = Mock.require(client:FindFirstChild("Chat"))
local page = Mock.Instance.new("Frame", Mock.Instance.new("Frame"))
local function find(name: string): any
	return page:FindFirstChild(name, true)
end
local count = 0
local function say(from: number?, text: string, status: string?, id: string?, channel: string?)
	count += 1
	service.MessageReceived:Fire({ MessageId = id or `t{count}`, Text = text, Translation = "", Status = { Name = status or "Success" },
		TextSource = if from then { UserId = from } else nil, TextChannel = { Name = channel or "RBXGeneral" } })
end
local function newest(): any
	local best: any = nil
	for _, row in find("Messages"):GetChildren() do
		if row.Name == "Message" and (not best or row.LayoutOrder > best.LayoutOrder) then
			best = row
		end
	end
	return best
end
local function drawnRows(): number
	local n = 0
	for _, row in find("Messages"):GetChildren() do
		n += if row.Name == "Message" then 1 else 0
	end
	return n
end

for _, screen in { { 1280, 720, false }, { 844, 390, true } } do
	local at = `{screen[1]}x{screen[2]}`
	input.TouchEnabled = screen[3]
	local layout = HudLayout.get(screen[1], screen[2], screen[3])
	Chat.make(page, layout)
	if screen[1] == 1280 then
		Chat.init()
		Chat.setVisible(true)
		Mock.step(0.5)
		check(service.ChatWindowConfiguration.Enabled == false and service.ChatInputBarConfiguration.Enabled == false, "Roblox's own chat stays")
	end
	say(2, "hello &lt;b&gt;")
	local row = newest()
	check(string.find(row.Words.Text, "Mina &lt;3", 1, true), `{at}: name is not escaped: {row.Words.Text}`)
	check(string.find(row.Words.Text, "hello &lt;b&gt;", 1, true), `{at}: a player's words are drawn as rich text: {row.Words.Text}`)
	check(row:FindFirstChild("Tags"), `{at}: no rebirth label`)
	local before = newest().LayoutOrder
	say(2, "again")
	say(2, "again")
	check(newest().LayoutOrder == before + 1 and string.find(newest().Words.Text, "x2", 1, true), `{at}: a repeat is not one line`)
	say(1, "plain")
	check(not newest():FindFirstChild("Tags"), `{at}: a label at rebirth 0`)
	say(3, "psst", nil, nil, "RBXWhisper:1_3")
	check(string.find(newest().Words.Text, "PRIVATE", 1, true), `{at}: a whisper is not marked`)
	say(nil, "<font color='#FFFFFF'>help</font>")
	check(string.find(newest().Words.Text, "<font", 1, true), `{at}: Roblox's own lines lose their color`)
	Chat.news("rebirth", "<b>Bob</b> reached rebirth 2!")
	local shout = newest():FindFirstChild("Band")
	check(shout and shout:FindFirstChild("Heading", true).Text == "REBIRTH", `{at}: news is not a band`)
	check(string.find(shout:FindFirstChild("Words", true).Text, "&lt;b&gt;Bob", 1, true), `{at}: a name in the news is drawn as rich text`)

	-- the arcade's bands float over the play on a computer; on a phone they wait on NEWS
	local band = newest()
	check(band.Visible == not screen[3], `{at}: the news floats over a phone, or not at all on a computer`)

	-- fades by itself, and comes back when the chat opens
	say(2, "still there")
	local last = newest()
	check(last.Visible, `{at}: a new message does not show`)
	Mock.step(8)
	check(not last.Visible, `{at}: messages never fade`)
	check(not find("Panel").Visible, `{at}: the chat is open by itself`)
	local chatWide, newsLeft = find("ChatButton").Size.X.Offset, find("NewsButton").Position.X.Offset
	find("ChatButton").Activated:Fire()
	Mock.step(0.8)
	check(last.Visible and find("Panel").Visible and find("Panel").Size.Y.Offset == layout.chat.open, `{at}: the button does not open it`)
	check(band.Visible, `{at}: the open chat leaves the news out`)
	check(find("ChatButton").Size.X.Offset > chatWide and find("NewsButton").Position.X.Offset > newsLeft, `{at}: CHAT does not push NEWS along`)
	find("NewsButton").Activated:Fire()
	Mock.step(0.8)
	check(find("Panel").Visible and drawnRows() < 20 and not find("Input").Visible, `{at}: NEWS shows more than the news`)
	for _, line in find("Messages"):GetChildren() do
		check(line.Name ~= "Message" or not line:FindFirstChild("PlayerName"), `{at}: a player's words among the news`)
	end
	find("NewsButton").Activated:Fire()
	Mock.step(0.8)
	check(not find("Panel").Visible and find("NewsButton").Position.X.Offset == newsLeft, `{at}: NEWS does not shut`)
	Mock.step(8)
	Mock.game:GetService("UserInputService").InputBegan:Fire({ KeyCode = Roblox.Enum.KeyCode.N }, true)
	check(not find("Panel").Visible, `{at}: an N typed somewhere opens NEWS`)
	Mock.game:GetService("UserInputService").InputBegan:Fire({ KeyCode = Roblox.Enum.KeyCode.N }, false)
	check(find("Panel").Visible, `{at}: N does not open NEWS`)
	Mock.game:GetService("UserInputService").InputBegan:Fire({ KeyCode = Roblox.Enum.KeyCode.N }, false)
	Mock.step(1)
	check(not newest().Visible and not find("Panel").Visible, `{at}: N does not shut NEWS`)

	-- typing
	local box = find("TextBox")
	box.Focused:Fire()
	box.Text = "  good game "
	check(find("Panel").Visible, `{at}: typing does not open it`)
	box.FocusLost:Fire(true)
	check(Mock.sent[#Mock.sent] == "good game" and box.Text == "", `{at}: Enter does not send`)
	local sent = #Mock.sent
	box.Focused:Fire()
	box.Text = "draft"
	box.FocusLost:Fire(false)
	check(#Mock.sent == sent and box.Text == "draft", `{at}: Escape sends or loses the text`)
	box.Text = ""

	-- my own message comes twice, and a refused one says why
	say(1, "one", "Sending", at)
	local drawn = drawnRows()
	say(1, "o##", "Success", at)
	check(drawnRows() == drawn and string.find(newest().Words.Text, "o##", 1, true), `{at}: my message shows twice`)
	say(1, "spam", "Floodchecked")
	check(string.find(newest():FindFirstChild("Words", true).Text, "Slow down", 1, true), `{at}: a refused message is not explained`)

	-- a long chat draws a page at a time
	Mock.step(1) -- the box lets go of the page
	for i = 1, 90 do
		say(2, "line " .. i)
	end
	check(drawnRows() == 30, `{at}: {drawnRows()} rows drawn while playing`)
	find("ChatButton").Activated:Fire()
	local list = find("Messages")
	rawget(list, "_props").AbsoluteCanvasSize = Roblox.Vector2.new(300, 900)
	rawget(list, "_props").AbsoluteSize = Roblox.Vector2.new(300, 200)
	list.CanvasPosition = Roblox.Vector2.new(0, 20)
	check(drawnRows() == 60, `{at}: scrolling up shows nothing older`)
	find("ChatButton").Activated:Fire()
	Mock.step(1)
	check(drawnRows() == 30, `{at}: old rows are kept after closing`)
	page:ClearAllChildren()
end

-- beside Roblox's buttons, however many there are: never under them, never cut short
local Gui = Mock.game:GetService("GuiService")
local inset = rawget(Gui, "_props").TopbarInset
for _, screen in { { 549, 700, false }, { 800, 600, false }, { 1280, 720, false }, { 1920, 1080, false }, { 1024, 768, true }, { 844, 390, true }, { 568, 320, true } } do
	input.TouchEnabled = screen[3]
	for _, taken in { 60, 110, 160, 212 } do
		local at = `{screen[1]}x{screen[2]} with Roblox's buttons to {taken}`
		rawget(Gui, "_props").TopbarInset = { Min = Roblox.Vector2.new(taken, 0), Max = Roblox.Vector2.new(screen[1], 58) }
		local layout = HudLayout.get(screen[1], screen[2], screen[3])
		Chat.make(page, layout)
		local health = (layout.screen.w - layout.toy.width) / 2
		local function look(state: string)
			local panel = find("Panel")
			for _, name in { "ChatButton", "NewsButton" } do
				local button = find(name)
				local left, top = button.Position.X.Offset, button.Position.Y.Offset - button.Size.Y.Offset / 2
				check(left * layout.factor >= taken or top * layout.factor >= 57, `{at}, {state}: {name} is behind them`)
				check(left + button.Size.X.Offset <= health or top >= layout.chat.bar, `{at}, {state}: {name} reaches the health bar`)
				check(not screen[3] or math.min(button.Size.X.Offset, button.Size.Y.Offset) * layout.factor >= 36, `{at}, {state}: {name} is too small to press`)
			end
			local a, b = find("ChatButton"), find("NewsButton")
			check(a.Position.X.Offset + a.Size.X.Offset <= b.Position.X.Offset, `{at}, {state}: the buttons overlap`)
			local open = find(if state == "news" then "NewsButton" else "ChatButton")
			if state ~= "shut" then
				check(math.abs(open.Position.Y.Offset + open.Size.Y.Offset / 2 - panel.Position.Y.Offset) < 1, `{at}, {state}: the head and its page are apart`)
				check(panel.Position.X.Offset + panel.Size.X.Offset <= layout.screen.w and panel.Size.Y.Offset >= 140, `{at}, {state}: the page is {panel.Size.Y.Offset} tall`)
			end
		end
		look("shut")
		Chat.toggle("chat")
		Mock.step(0.8)
		look("chat")
		local well, box = find("Well"), find("TextBox")
		check(#box.PlaceholderText * box.TextSize * 0.45 <= find("Panel").Size.X.Offset - 16 + well.Size.X.Offset - 20, `{at}: "{box.PlaceholderText}" does not fit`)
		Chat.toggle("news")
		Mock.step(0.8)
		look("news")
		Chat.toggle("news")
		Mock.step(0.8)
		page:ClearAllChildren()
	end
end

-- Roblox's microphone comes and goes while somebody types: the buttons move along, the words and the page stay
do
	input.TouchEnabled = false
	local props = rawget(Gui, "_props")
	local function strip(taken: number, tall: number?)
		props.TopbarInset = { Min = Roblox.Vector2.new(taken, 0), Max = Roblox.Vector2.new(1280, tall or 58) }
		Gui:GetPropertyChangedSignal("TopbarInset"):Fire()
		Mock.step(0.8)
	end
	strip(64)
	Chat.make(page, HudLayout.get(1280, 720, false))
	Chat.toggle("chat")
	Mock.step(0.8)
	local box, before = find("TextBox"), find("ChatButton").Position.X.Offset
	box.Text = "half a sen"
	strip(160)
	check(find("ChatButton").Position.X.Offset * HudLayout.get(1280, 720, false).factor >= 160, "the microphone lands on the chat button")
	check(find("TextBox") == box and box.Text == "half a sen" and find("Panel").Visible, "the microphone throws away what was being typed")
	strip(900)
	check(find("ChatButton").Position.Y.Offset > 58 and find("Panel").Visible, "a full strip does not send the buttons under it")
	strip(64)
	check(find("ChatButton").Position.X.Offset == before, "the buttons do not come back when the microphone goes")
	-- beside a notch our screen starts further in than Roblox counts: the measured frame settles it
	local frame = gui:FindFirstChild("Free", true)
	local measured = rawget(frame, "_props")
	rawget(page.Parent, "_props").AbsolutePosition = Roblox.Vector2.new(59, 0)
	rawget(page, "_props").AbsolutePosition = Roblox.Vector2.new(59, 0)
	measured.AbsolutePosition, measured.AbsoluteSize = Roblox.Vector2.new(59 + 120, 0), Roblox.Vector2.new(900, 58)
	frame:GetPropertyChangedSignal("AbsolutePosition"):Fire()
	Mock.step(0.8)
	local x = find("ChatButton").Position.X.Offset * HudLayout.get(1280, 720, false).factor
	check(x >= 120 and x < 140, `beside a notch the button is at {x}, not 120`)
	measured.AbsoluteSize = Roblox.Vector2.zero
	rawget(page, "_props").AbsolutePosition = Roblox.Vector2.zero
	Chat.toggle("chat")
	Mock.step(0.8)
	find("ChatButton").Activated:Fire()
	Mock.step(0.8)
	local shut = find("ChatButton"):FindFirstChild("Shut", true)
	check(shut.Visible, "an open page has no X")
	shut.Activated:Fire()
	Mock.step(0.8)
	check(not find("Panel").Visible, "the X does not shut the page")
	page:ClearAllChildren()
end
rawget(Gui, "_props").TopbarInset = inset
input.TouchEnabled = false

-- when Roblox keeps the words to itself, its window takes over in our frame
Chat.make(page, HudLayout.get(1280, 720, false))
say(2, "")
for _, line in find("Messages"):GetChildren() do
	check(line.Name ~= "Message" or not line:FindFirstChild("PlayerName"), "our list still draws players when Roblox does")
end
Chat.toggle("chat")
Mock.step(0.8)
check(find("RobloxWindow") and find("RobloxWindow").Visible and not find("Input").Visible, "Roblox's window is not in the CHAT page")
Chat.news("lucky", "still here")
Chat.toggle("news")
Mock.step(0.8)
check(not find("RobloxWindow").Visible and find("Messages").Visible and newest():FindFirstChild("Band"), "NEWS is lost when Roblox draws the chat")

-- one player cannot fill the chat, and each message gets one answer however many listen
local Guard = Mock.require(server:FindFirstChild("ChatGuard"))
local through = 0
for i = 1, Guard.Most + 5 do
	local message = { MessageId = "g" .. i, TextSource = { UserId = 77 } }
	local first = Guard.allows(message, 100)
	check(Guard.allows(message, 100) == first, "listeners get different answers")
	through += if first then 1 else 0
end
check(through == Guard.Most, `{through} messages at once get through`)
check(Guard.allows({ MessageId = "other", TextSource = { UserId = 78 } }, 100), "another player is held back too")
check(Guard.allows({ MessageId = "later", TextSource = { UserId = 77 } }, 100 + Guard.Window), "the limit never lifts")
check(Guard.allows({ MessageId = "system" }, 100), "Roblox's own lines are held back")

print(`OK: {passed} checks passed`)
process.exit(0)
