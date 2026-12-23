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
local _, client, shared = Mock.loadProject(root)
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
	check(ChatLog.joined(b, entry) and not ChatLog.joined(c, b) and not ChatLog.joined(d, c), "names are grouped wrongly")
	check(ChatLog.newest(log, 1) == d and ChatLog.newest(log, 4) == entry, "newest is not the newest")
	for i = 1, ChatLog.Keep * 1.3 do
		ChatLog.put(log, "m" .. i, { at = i, kind = "player", from = 1, text = "x" })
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
	check(chat.width <= (w - l.toy.width) / 2 - 8 and chat.width >= 210, `{at}: chat {chat.width} wide meets the health bar`)
	check(chat.bar * l.factor >= 56, `{at}: the bar is lower than Roblox's`)
	check(news.height >= 60, `{at}: {news.height} left for messages`)
	local bottom = news.top + news.height
	if l.compact then
		check(news.left >= l.dock.left + l.dock.width, `{at}: messages over the menu tray`)
		local pops = l.toy.top + l.toy.height + l.toy.meter + l.toy.tag + 8 + l.pop.bannerHeight
		check(news.top >= pops, `{at}: messages under the banner`)
		check(bottom <= h - l.hint.bottom - l.hint.height, `{at}: messages over the guide card`)
	else
		check(news.top >= chat.bar and bottom <= l.dock.top, `{at}: messages over the menu tray`)
	end
	local low = chat.bar + chat.open
	check(chat.open >= 150 and low <= h - l.toolName.bottom - l.toolName.height, `{at}: the open chat ({chat.open}) reaches the hotbar`)
	check(chat.width <= (w - l.hint.width) / 2 or low <= h - l.hint.bottom - l.hint.height, `{at}: the open chat reaches the guide card`)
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
		if row.Name == "Message" and (not best or row.LayoutOrder < best.LayoutOrder) then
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
	check(row.Words.Text == "hello <b>" and not row.Words.RichText, `{at}: a player's words are drawn as rich text`)
	check(string.find(row.Head.PlayerName.Text, "Mina &lt;3", 1, true), `{at}: name is not escaped: {row.Head.PlayerName.Text}`)
	check(row.Head:FindFirstChild("Tag"), `{at}: no rebirth label`)
	say(2, "again")
	check(newest().Head.Visible and not row.Head.Visible, `{at}: the name is not on the newest of the run`)
	say(1, "plain")
	check(not newest().Head:FindFirstChild("Tag"), `{at}: a label at rebirth 0`)
	say(3, "psst", nil, nil, "RBXWhisper:1_3")
	check(newest().Head:FindFirstChild("Private"), `{at}: a whisper is not marked`)
	say(nil, "<font color='#FFFFFF'>help</font>")
	check(newest().Words.RichText, `{at}: Roblox's own lines lose their color`)

	-- fades by itself, and comes back when the chat opens
	local last = newest()
	check(last.Visible, `{at}: a new message does not show`)
	Mock.step(8)
	check(not last.Visible, `{at}: messages never fade`)
	check(not find("Back").Visible, `{at}: the chat is open by itself`)
	find("ChatButton").Activated:Fire()
	Mock.step(0.5)
	check(last.Visible and find("Back").Visible and find("Area").Size.Y.Offset == layout.chat.open, `{at}: the button does not open it`)
	find("ChatButton").Activated:Fire()
	Mock.step(0.5)
	check(not last.Visible and not find("Back").Visible, `{at}: the button does not close it`)

	-- typing
	local box = find("TextBox")
	box.Focused:Fire()
	box.Text = "  good game "
	check(find("Back").Visible, `{at}: typing does not open it`)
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
	local before = drawnRows()
	say(1, "o##", "Success", at)
	check(drawnRows() == before and newest().Words.Text == "o##", `{at}: my message shows twice`)
	say(1, "spam", "Floodchecked")
	check(string.find(newest().Words.Text, "Slow down", 1, true), `{at}: a refused message is not explained`)

	-- a long chat draws a page at a time
	for i = 1, 90 do
		say(2, "line " .. i)
	end
	check(drawnRows() == 30, `{at}: {drawnRows()} rows drawn while playing`)
	find("ChatButton").Activated:Fire()
	local list = find("Messages")
	rawget(list:FindFirstChildOfClass("UIListLayout"), "_props").AbsoluteContentSize = Roblox.Vector2.new(300, 900)
	list.CanvasPosition = Roblox.Vector2.new(0, 880)
	check(drawnRows() == 60, `{at}: scrolling down shows nothing older`)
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
		local well, button, box = find("Well"), find("ChatButton"), find("TextBox")
		local function clear(x: number, y: number): boolean
			return x * layout.factor >= taken or y * layout.factor >= 57
		end
		check(clear(button.Position.X.Offset - button.Size.X.Offset, button.Position.Y.Offset - button.Size.Y.Offset / 2), `{at}: the button is behind them`)
		if well.Visible == false then
			check(layout.compact, `{at}: no text box`)
			button.Activated:Fire()
			Mock.step(0.3)
			check(well.Visible, `{at}: no text box in the open chat`)
		end
		check(clear(well.Position.X.Offset, well.Position.Y.Offset), `{at}: the text box is behind them`)
		check(well.Size.X.Offset >= 90, `{at}: the text box is {well.Size.X.Offset} wide`)
		-- about half the letter's height a letter, and the / key
		local room = well.Size.X.Offset - 20 - (if layout.compact or screen[3] then 0 else 30)
		check(#box.PlaceholderText * box.TextSize * 0.5 <= room, `{at}: "{box.PlaceholderText}" does not fit`)
		local area = find("Area")
		check(area.Position.Y.Offset >= well.Position.Y.Offset + well.Size.Y.Offset or area.Position.X.Offset > 0, `{at}: messages over the text box`)
		check(area.Size.Y.Offset >= 60, `{at}: {area.Size.Y.Offset} left for messages`)
		page:ClearAllChildren()
	end
end
rawget(Gui, "_props").TopbarInset = inset
input.TouchEnabled = false

-- when Roblox keeps the words to itself, its window takes over in our frame
Chat.make(page, HudLayout.get(1280, 720, false))
local rows = drawnRows()
say(2, "")
check(drawnRows() == rows, "an empty message is drawn")

print(`OK: {passed} checks passed`)
process.exit(0)
