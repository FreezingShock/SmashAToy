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
	check((l.compact and chat.left + chat.width <= w - chat.left or chat.left + chat.width <= (w - l.toy.width) / 2 - 8) and chat.width >= 210, `{at}: chat {chat.width} wide meets the health bar`)
	check(not l.compact or chat.top >= l.toy.top + l.toy.height, `{at}: the open chat covers the toy's health`)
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
	local low = chat.top + chat.open
	check(chat.open >= 150 and low <= h - l.toolName.bottom - l.toolName.height, `{at}: the open chat ({chat.open}) reaches the hotbar`)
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
local Icon = Mock.require(client:FindFirstChild("Vendor"):FindFirstChild("TopbarPlus")) :: any
local Topbar = Mock.require(client:FindFirstChild("Topbar"))
local function button(name: string): any
	return Icon.getIcon("Topbar_" .. name)
end
-- a press of the button itself, as a mouse makes it
local function press(name: string)
	Mock.step(0.2) -- the add-on ignores a second press right after the first
	button(name):getInstance("ClickRegion").MouseButton1Click:Fire()
	Mock.step(0.8)
end
local function number(name: string): string?
	local icon = button(name)
	local label = icon.notice and icon.notice.Visible and icon.notice.NoticeLabel
	check(not label or label:FindFirstChildOfClass("UIStroke"), `{name}: the count has no black edge`)
	return if label then label.Text else nil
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
	check(row:FindFirstChild("Tags") and row.Tags:FindFirstChild("Tag") and row.Tags.Tag:FindFirstChild("Shape"), `{at}: no rebirth label like the one over their head`)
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
	check(not newest():FindFirstChild("Tags", true), `{at}: a name alone gives a card labels`)
	Chat.news("join", "Mina joined", { user = 2, name = "Mina" })
	check(newest():FindFirstChild("Tags", true), `{at}: a name on a card has no labels`)
	Chat.news("welcome", "Welcome back, Mina!", { user = 2, name = "Mina", back = true })
	check(newest():FindFirstChild("Tags", true), `{at}: the welcome shows a name without its labels`)
	local look = Mock.game:GetService("TextChatService"):FindFirstChild("BubbleChatConfiguration")
	check(look.MaxBubbles == (if screen[3] then 1 else 2), `{at}: {look.MaxBubbles} bubbles stack, into the health bar`)
	Chat.news("rebirth", "<b>Bob</b> reached rebirth 2!")
	local shout = newest():FindFirstChild("Card")
	check(shout and shout:FindFirstChild("Title_rebirth", true).Text == "REBIRTH!", `{at}: news is not a card`)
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
	check(number("chat") and number("news"), `{at}: no number for what came: {number("chat")}, {number("news")}`)
	press("chat")
	check(last.Visible and find("Panel").Visible and find("Panel").Size.Y.Offset == layout.chat.open, `{at}: the button does not open it`)
	check(band.Visible, `{at}: the open chat leaves the news out`)
	check(button("chat").isSelected and not button("news").isSelected and not number("chat") and not number("news"), `{at}: the top bar does not show CHAT as open`)
	press("news")
	check(find("Panel").Visible and drawnRows() < 20 and not find("Input").Visible, `{at}: NEWS shows more than the news`)
	check(button("news").isSelected and not button("chat").isSelected, `{at}: the top bar does not go from CHAT to NEWS`)
	for _, line in find("Messages"):GetChildren() do
		check(line.Name ~= "Message" or not line:FindFirstChild("PlayerName"), `{at}: a player's words among the news`)
	end
	press("news")
	check(not find("Panel").Visible and not button("news").isSelected, `{at}: NEWS does not shut`)
	press("chat")
	press("menu")
	check(not find("Panel").Visible and button("menu").isSelected, `{at}: the menu opens over the chat`)
	say(2, "under the menu")
	Mock.step(0.3)
	for _, line in find("Messages"):GetChildren() do
		check(line.Name ~= "Message" or not line.Visible, `{at}: messages show behind the menu's list`)
	end
	press("menu")
	check(newest().Visible, `{at}: the messages do not come back after the menu`)
	-- shut, only whole messages show: the oldest that does not fit is left out, however tall the newest
	local newestTall = layout.chat.news.height - 10
	for _, line in find("Messages"):GetChildren() do
		if line.Name == "Message" then
			rawget(line, "_props").AbsoluteSize = Roblox.Vector2.new(200, (if line == newest() then newestTall else 20) * layout.factor)
		end
	end
	local top = newest()
	say(3, "one more")
	Mock.step(0.3)
	rawget(newest(), "_props").AbsoluteSize = Roblox.Vector2.new(200, 20 * layout.factor)
	Chat.yield(false)
	say(3, "two more")
	Mock.step(0.3)
	check(newest().Visible and not top.Visible, `{at}: half a message shows at the top`)
	press("menu")
	Chat.toggle("chat")
	Mock.step(0.2)
	check(find("Panel").Visible and not button("menu").isSelected, `{at}: the menu stays over the chat`)
	press("chat")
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
	local refused = newest()
	check(string.find(refused:FindFirstChild("Words", true).Text, "Slow down", 1, true), `{at}: a refused message is not explained`)
	check(refused:FindFirstChild("Side", true).Text == "8", `{at}: SLOW DOWN does not count`)
	-- ten fast messages: the blocked ones come blank, each with a line of Roblox's own. One card, nothing else
	local quiet = drawnRows()
	for i = 1, 4 do
		local id = `{at} fast {i}`
		say(1, if i % 2 == 0 then "" else "words", "Sending", id)
		say(1, "", "Floodchecked", id)
		service.MessageReceived:Fire({ MessageId = id .. " why", Text = "Debes esperar.", Metadata = "Roblox.MessageStatus.Warning.Floodchecked" })
		service.MessageReceived:Fire({ MessageId = id .. " why2", Text = "You must wait before sending another message." })
	end
	check(drawnRows() == quiet and newest() == refused, `{at}: typing too fast shows {drawnRows() - quiet} lines beside SLOW DOWN`)
	Mock.step(8.5)
	check(refused:FindFirstChild("Side", true).Text == "GO!", `{at}: SLOW DOWN never ends`)
	service.MessageReceived:Fire({ MessageId = at .. " again", Text = "x", Metadata = "Roblox.MessageStatus.Warning.Floodchecked" })
	check(newest() ~= refused and newest():FindFirstChild("Title_problem", true), `{at}: too fast again later is not explained`)

	-- a long chat draws a page at a time
	Mock.step(1) -- the box lets go of the page
	for i = 1, 90 do
		say(2, "line " .. i)
	end
	check(drawnRows() == 30, `{at}: {drawnRows()} rows drawn while playing`)
	Chat.toggle("chat")
	Mock.step(0.2)
	local list = find("Messages")
	rawget(list, "_props").AbsoluteCanvasSize = Roblox.Vector2.new(300, 900)
	rawget(list, "_props").AbsoluteSize = Roblox.Vector2.new(300, 200)
	list.CanvasPosition = Roblox.Vector2.new(0, 20)
	check(drawnRows() == 60, `{at}: scrolling up shows nothing older`)
	Chat.toggle("chat")
	Mock.step(1)
	check(drawnRows() == 30, `{at}: old rows are kept after closing`)
	page:ClearAllChildren()
end

-- beside Roblox's buttons, however many there are: with less room NEWS and then CHAT go into the menu
local Gui = Mock.game:GetService("GuiService")
local props = rawget(Gui, "_props")
local inset = props.TopbarInset
local function strip(taken: number, wide: number)
	props.TopbarInset = { Min = Roblox.Vector2.new(taken, 0), Max = Roblox.Vector2.new(wide, 58), Height = 58, Width = wide - taken }
	Gui:GetPropertyChangedSignal("TopbarInset"):Fire()
	Mock.step(0.8)
end
for _, screen in { { 549, 700, false }, { 800, 600, false }, { 1280, 720, false }, { 1920, 1080, false }, { 1024, 768, true }, { 844, 390, true }, { 568, 320, true } } do
	input.TouchEnabled = screen[3]
	for _, taken in { 60, 110, 160, 212 } do
		local at = `{screen[1]}x{screen[2]} with Roblox's buttons to {taken}`
		local layout = HudLayout.get(screen[1], screen[2], screen[3])
		strip(taken, screen[1])
		Chat.make(page, layout)
		Mock.step(0.2)
		local health = (layout.screen.w - layout.toy.width) / 2 * layout.factor
		local fit = 0
		for _, name in { "chat", "news", "menu" } do
			fit += if button(name).isEnabled then 1 else 0
		end
		check(button("menu").isEnabled, `{at}: no menu`)
		check(fit == 1 or taken + 8 + fit * 52 - 8 <= health, `{at}: {fit} buttons reach the health bar at {health}`)
		check(fit == 3 or taken + 8 + (fit + 1) * 52 - 8 > health - 8, `{at}: room for more than {fit}`)
		for _, name in { "chat", "news" } do
			check(button(name).isEnabled ~= button("row_" .. name).isEnabled, `{at}: {name} is in the bar and in the menu, or in neither`)
		end
		Chat.toggle("chat")
		Mock.step(0.3)
		local panel, box = find("Panel"), find("TextBox")
		check(panel.Position.X.Offset + panel.Size.X.Offset <= layout.screen.w and panel.Size.Y.Offset >= 140 and panel.Position.Y.Offset * layout.factor >= 58,
			`{at}: the page is {panel.Size.Y.Offset} tall at {panel.Position.Y.Offset}`)
		check(#box.PlaceholderText * box.TextSize * 0.5 <= panel.Size.X.Offset - 90, `{at}: "{box.PlaceholderText}" does not fit`)
		check(find("Input").Size.Y.Offset * layout.factor >= (if screen[3] then 43 else 22), `{at}: the text box is too low to press`)
		Chat.toggle("chat")
		Mock.step(0.3)
		page:ClearAllChildren()
	end
end

-- a phone's keyboard: the page is as wide as the screen and ends right above it
do
	input.TouchEnabled = true
	strip(64, 844)
	local layout = HudLayout.get(844, 390, true)
	Chat.make(page, layout)
	input.OnScreenKeyboardVisible, input.OnScreenKeyboardPosition = true, Roblox.Vector2.new(0, 206)
	find("TextBox").Focused:Fire()
	Mock.step(0.3)
	local panel = find("Panel")
	check(panel.Size.X.Offset >= 844 - 30 and panel.Position.Y.Offset + panel.Size.Y.Offset <= 206, "the keyboard covers the text box")
	input.OnScreenKeyboardVisible = false
	find("TextBox").FocusLost:Fire(false)
	Mock.step(1)
	check(panel.Size.X.Offset == layout.chat.width, "the page stays wide after typing")
	page:ClearAllChildren()
end

-- Roblox's microphone comes while somebody types: the words and the page stay
do
	input.TouchEnabled = false
	strip(64, 1280)
	Chat.make(page, HudLayout.get(1280, 720, false))
	Chat.toggle("chat")
	Mock.step(0.8)
	local box = find("TextBox")
	box.Text = "half a sen"
	check(find("Key").BackgroundColor3.B > 0.9, "the send button does not light up")
	strip(320, 1280)
	check(not button("news").isEnabled and not button("chat").isEnabled, "the buttons run into the health bar")
	check(find("TextBox") == box and box.Text == "half a sen" and find("Panel").Visible, "the microphone throws away what was being typed")
	Chat.toggle("chat")
	say(2, "psst")
	check(number("menu") == "1", "the menu does not count what is in it")
	press("menu")
	press("row_chat")
	check(find("Panel").Visible and not button("menu").isSelected, "CHAT in the menu does not open it")
	strip(64, 1280)
	check(button("news").isEnabled and button("chat").isEnabled and not number("menu"), "the buttons do not come back when the microphone goes")
	Chat.toggle("chat")
	Mock.step(0.8)

	-- hidden with the play screen, and for a card in the world, but not away from an open page
	local bar = Icon.container.TopbarStandard
	check(bar.Enabled, "no top bar while playing")
	Chat.yield(true)
	check(not bar.Enabled, "the top bar lies over a card")
	Chat.yield(false)
	Chat.setVisible(false)
	check(not bar.Enabled, "the top bar stays over a window")
	Chat.setVisible(true)
	check(bar.Enabled, "the top bar does not come back")
	-- M opens and shuts the menu
	local keys = Mock.game:GetService("UserInputService").InputBegan
	keys:Fire({ KeyCode = Roblox.Enum.KeyCode.M }, false)
	check(button("menu").isSelected, "M does not open the menu")
	keys:Fire({ KeyCode = Roblox.Enum.KeyCode.M }, false)
	check(not button("menu").isSelected, "M does not shut the menu")
	-- "/" for a player who is not the owner only opens the chat, and Enter then sends nothing
	rawget(find("TextBox"), "_props").CaptureFocus = function(self: any)
		self.Focused:Fire()
	end
	keys:Fire({ KeyCode = Roblox.Enum.KeyCode.Slash }, false)
	Mock.step(0.2)
	check(find("Panel").Visible and button("chat").isSelected, "/ does not open the chat")
	local sent = #Mock.sent
	find("TextBox").Text = ""
	find("TextBox").FocusLost:Fire(true)
	check(#Mock.sent == sent, "/ and Enter sends something")
	Mock.step(1)
	page:ClearAllChildren()
end
props.TopbarInset = inset

-- what a lucky win's card says
do
	local News = Mock.require(shared:FindFirstChild("ChatNews"))
	local card = News.card("lucky", "x", { name = "A<b>", won = "Galaxy Dragon", odds = "1 in 400" })
	check(card.title == "GALAXY DRAGON" and card.chip == "1 IN 400" and string.find(card.lead, "A&lt;b&gt;", 1, true), "a lucky win's card")
	check(News.card("owner", "hi").words == "hi" and News.card("problem", "x", { wait = 8 }).title == "SLOW DOWN!", "the owner's words or a refusal are lost")
end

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
check(not find("RobloxWindow").Visible and find("Messages").Visible and newest():FindFirstChild("Card"), "NEWS is lost when Roblox draws the chat")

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
