-- The chat, top left, in the look of Roblox's own. Its buttons, Chat and News, stand in Roblox's top bar
-- (Topbar.luau).
--
--   playing   new messages show under the bar on dark see-through backs, and fade
--   open      one rounded page under the bar. CHAT has everything and the text box, newest at the bottom; NEWS
--             has only what the arcade says. "/" opens CHAT, N opens or shuts NEWS. It lies over the menu tray.
--             While a phone's keyboard is up the page is as wide as the screen and ends right above it
--
-- Only the look is ours. Roblox's TextChatService sends, filters, mutes, blocks and delivers every message,
-- as its rules demand, and nothing here may pass words between players in another way. From May 2027 (perhaps
-- February) Roblox draws the messages itself: `handOver` then puts its window inside this page, and the
-- top bar and NEWS stay. See docs/reference/chat.md.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ChatLog = require(Shared:WaitForChild("ChatLog"))
local ChatNews = require(Shared:WaitForChild("ChatNews"))
local HudLayout = require(Shared:WaitForChild("HudLayout"))
local PlayerTag = require(Shared:WaitForChild("PlayerTag"))

local Device = require(script.Parent.Device)
local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local ArtSheet = require(Shared:WaitForChild("ArtSheet"))
local ChatLine = require(script.Parent.ChatLine)
local Fx = require(script.Parent.Fx)
local PlayerPlates = require(script.Parent.PlayerPlates)
local Settings = require(script.Parent.Settings)
local Theme = require(script.Parent.Theme)
local Topbar = require(script.Parent.Topbar)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Chat = {}

local STAY = 7 -- seconds a new message stays while playing
local LINGER = 1.2 -- after the pointer leaves
local HOLD = 0.6 -- the panel outlives the text box's focus this long, so SEND can still be pressed
local FADE = 0.35
local PAGE = 30 -- messages drawn at a time; scrolling up draws the next ones
local NEAR = 40 -- this close to the bottom counts as reading the newest
local CLEAR = 0.2 -- how much shows through a bubble over a head; its words stay solid
local GAP = 4 -- between two messages
local INSET = 10 -- round what is on the page
local VEIL = 34 -- how far down the fade at the top of a page reaches
local BACK = Color3.fromRGB(18, 18, 21) -- the page is the color of the top bar's buttons
local BLUE, IDLE = Color3.fromRGB(47, 123, 255), Color3.fromRGB(212, 214, 220) -- the send button with words to send, and without
local NATIVE = 206 -- real pixels: Roblox's own window draws nothing when smaller than about 200

type Row = { line: ChatLine.Line, entry: ChatLog.Entry, shown: boolean, cut: boolean? }

local log = ChatLog.new()
local tags: { [number]: PlayerTag.Info } = {} -- by UserId, so a name stays when its player has left
local rows: { [string]: Row } = {}
local bubbles: any = nil -- Roblox's settings for them
local wanted = PAGE -- how many of the newest messages have a row
local view: any = nil
local at: HudLayout.Layout? = nil
local holder: Frame? = nil
local draft = ""
local pinned = false -- opened with the button
local holding = false -- about to be typed in, or just was
local typing, pointing = false, false
local menuAt: number? = nil -- when the top bar's menu opened. Its list lies over the messages, so they go quiet
local newsTab = false -- NEWS is the page, not CHAT
local unread, unseen = 0, 0 -- messages, and news worth a number
local said = -math.huge -- when a player last said something
local allowed = true -- this account may chat
local whisperTo: TextChannel? = nil
local native = false -- Roblox draws the messages itself
local token, holdToken = 0, 0
local onScreen = false
local yielding = false -- aside for a card in the world

-- the play screen sets this: the menu tray stays under the open chat, or steps aside on a phone
Chat.onOpen = function(_open: boolean) end

-- Set for the owner alone (server/OwnerKit): gets every line before it is sent, and whether "/" opened the box.
-- Returning true keeps the line on this screen. A line it takes is never given to Roblox at all.
Chat.hold = nil :: ((text: string, slash: boolean) -> boolean)?
local slashed = false -- the box was opened with the "/" key
local private = false -- the owner's /adminchat: nothing typed is sent

local arrange: () -> ()

local function isOpen(): boolean
	return pinned or typing or holding
end

local function awake(): boolean
	return isOpen() or (pointing and menuAt == nil)
end

local function general(): TextChannel?
	local channels = TextChatService:FindFirstChild("TextChannels")
	return channels and channels:FindFirstChild("RBXGeneral") :: TextChannel?
end

-- how much shows through, from the settings
local function clearness(): number
	return 1 - Settings.get("chatback")
end

-- messages ----------------------------------------------------------------------------

-- the leaderboard's card of one player
local function playerCard(): any
	local card = script.Parent:FindFirstChild("PlayerCard")
	return card and require(card) :: any
end

local function newsOnly(): boolean
	-- once Roblox draws the players' words, our own list only ever holds the arcade's
	return native or (newsTab and isOpen())
end

local function makeRow(entry: ChatLog.Entry): Row
	local layout = at :: HudLayout.Layout
	local line = ChatLine.new(view.list, entry, entry.from and tags[entry.from], { small = layout.compact, scale = Settings.get("chatsize"),
		width = view.listWide })
	if line.name then
		line.name.Activated:Connect(function()
			local card = playerCard()
			if card and entry.from then
				card.open(entry.from)
			end
		end)
	end
	return { line = line, entry = entry, shown = true }
end

local function show(row: Row, on: boolean, seconds: number)
	if row.shown == on then
		return
	end
	row.shown = on
	if on then
		row.line.root.Visible = true
	end
	Anim.fade(row.line.root, on, seconds)
	if not on then
		-- a faded name must not catch a click meant for the world
		task.delay(seconds, function()
			if not row.shown and row.line.root.Parent then
				row.line.root.Visible = false
			end
		end)
	end
end

-- gives the newest `wanted` messages a row and takes it from the others
local function draw()
	local keep = {}
	for _, entry in ChatLog.recent(log, wanted, newsOnly()) do
		keep[entry.id] = true
		if not rows[entry.id] then
			rows[entry.id] = makeRow(entry)
		end
	end
	for id, row in rows do
		if not keep[id] then
			row.line.root:Destroy()
			rows[id] = nil
		end
	end
end

-- "NEW", for what came while reading further up. What is not in use leaves the screen: every outline and frame
-- costs, seen or not, and the SHOP needs them all
local function showMore(on: boolean)
	view.more.Visible, view.more.Parent = on, if on then view.page else nil
end

-- what scrolls out at the top of an open page fades into it
local function veil()
	view.veil.Visible = isOpen() and view.list.CanvasPosition.Y > 1
end

local function toBottom()
	view.stick = true
	showMore(false)
	local canvas = view.list.AbsoluteCanvasSize
	if canvas then
		view.list.CanvasPosition = Vector2.new(0, canvas.Y) -- the engine stops it at the end
	end
end

-- while the chat is shut, only as many of the newest as fit whole: never half a card at the top edge
local function whole()
	if not view or isOpen() or not view.list.AbsoluteSize then
		return
	end
	local layout = at :: HudLayout.Layout
	local shown = {}
	for _, row in rows do
		if row.shown then
			table.insert(shown, row)
		end
	end
	table.sort(shown, function(a, b)
		return a.entry.seq > b.entry.seq
	end)
	local room = layout.chat.news.height - 2
	local used = 0
	for i, row in shown do
		local tall = row.line.root.AbsoluteSize.Y / layout.factor
		if i == 1 then
			room = math.max(room, math.ceil(tall)) -- the newest always shows, however long
			view.list.Size = UDim2.fromOffset(layout.chat.news.width, room)
		end
		row.cut = i > 1 and (row.cut or used + tall > room + 0.5)
		used = if row.cut then math.huge else used + tall + GAP -- and nothing older than one that is left out
		row.line.root.Visible = not row.cut
	end
end

local function phoneQuiet(entry: ChatLog.Entry): boolean
	return at ~= nil and at.compact and entry.kind == "system" and entry.news ~= nil and entry.news ~= "problem"
end

-- shows what should show now: everything while awake, only what is fresh otherwise
local function settle()
	if not view then
		return
	end
	local all, now = awake(), os.clock()
	local wait = math.huge
	for _, row in rows do
		-- a phone has no room for the arcade's bands over the play: they wait on NEWS, which counts them
		if not all and phoneQuiet(row.entry) then
			row.shown, row.line.root.Visible = false, false
			continue
		end
		local left = STAY - (now - row.entry.at)
		if menuAt and not all then
			show(row, false, if row.entry.at >= menuAt then 0 else 0.12)
		else
			show(row, all or left > 0, if all then 0.12 else FADE)
		end
		if isOpen() then
			row.cut = nil
		end
		if row.shown then
			row.line.root.Visible = not row.cut
		end
		if row.line.name then
			row.line.name.Visible = all -- while playing, a click there is a swing
		end
		if not all and left > 0 then
			wait = math.min(wait, left)
		end
	end
	task.delay(0, whole) -- a frame later, when the new rows have their places
	token += 1
	local mine = token
	if wait < math.huge then
		task.delay(wait + 0.02, function()
			if mine == token then
				settle()
			end
		end)
	end
end

local function badge()
	local function count(n: number): string?
		return if n <= 0 or isOpen() then nil elseif n > 9 then "9+" else tostring(n)
	end
	Topbar.count("chat", count(unread))
	Topbar.count("news", count(unseen))
end

-- a touch keyboard is up; how far down the screen it leaves free, in our units
local function keyboard(): number?
	local layout = at :: HudLayout.Layout
	if typing and UserInputService.OnScreenKeyboardVisible then
		local top = (UserInputService.OnScreenKeyboardPosition.Y - (if holder and holder.AbsolutePosition then holder.AbsolutePosition.Y else 0)) / layout.factor
		return if top > 0 then top else nil
	end
	return nil
end

-- how big the page is. It ends above a touch keyboard, text box and all, and on a phone takes the whole width then
local function pageSize(): (number, number)
	local layout = at :: HudLayout.Layout
	local chat = layout.chat
	local wide, height, top = chat.width, chat.open, keyboard()
	if top then
		height = math.clamp(top - chat.top - 6, view.foot + INSET * 2, if layout.compact then math.huge else height)
		if layout.compact then
			wide = layout.screen.w - chat.left * 2
		end
	end
	if native then
		local least = math.ceil(NATIVE / layout.factor)
		wide, height = math.max(wide, least + INSET * 2), math.max(height, least)
	end
	return wide, height
end

-- few messages stand at the bottom of the open chat, right over the text box. Measured, so where Roblox has not
-- laid them out yet they only start at the top
local function sink()
	if not view or view.list.Parent ~= view.page then
		return
	end
	local layout = at :: HudLayout.Layout
	local real = view.lines.AbsoluteContentSize
	local spare = if newsTab or not real or real.Y <= 0 then 0 else math.max(0, view.room - real.Y / layout.factor - 4)
	view.list.Position = UDim2.fromOffset(INSET - 5, INSET - 2 + spare)
	view.list.Size = UDim2.new(1, -INSET * 2 + 10, 0, view.room - spare)
end

-- the size and look for open, pointed at, and playing
arrange = function()
	if not view then
		return
	end
	local layout = at :: HudLayout.Layout
	local chat, open = layout.chat, isOpen()
	if open then
		unseen = 0 -- CHAT has the news as well
		if not newsTab then
			unread = 0
		end
	end
	local roblox = native and open and not newsTab
	local wide, height = pageSize()
	view.page.Size = UDim2.fromOffset(wide, height)
	view.page.Visible = open
	view.input.Visible = not native and not newsTab
	view.listWide = (if open then wide - INSET * 2 + 10 else chat.news.width) - 6
	if open then
		view.room = height - INSET * 2 + 2 - (if view.input.Visible then view.foot + 8 else 0)
		view.list.Parent = view.page
		sink()
	else
		view.list.Parent = view.root
		view.list.Position = UDim2.fromOffset(chat.news.left, chat.news.top + 2)
		view.list.Size = UDim2.fromOffset(chat.news.width, chat.news.height - 2)
	end
	view.list.Visible = not roblox
	if view.window then
		view.window.Visible = roblox
		view.window.Position, view.window.Size = UDim2.fromOffset(INSET, INSET), UDim2.new(1, -INSET * 2, 1, -INSET * 2)
	end
	view.list.ScrollBarThickness = if open then 5 else 0
	view.list.ScrollingEnabled = open
	local state = if not open then "shut" elseif newsTab then "news" else "chat"
	if view.state ~= state then
		local before = view.state
		view.state = state
		Topbar.mark(if open then state else nil)
		if (before == "shut") ~= not open then
			Chat.onOpen(open) -- before the page moves: the menu tray reads where it ends
		end
		if (before == "shut" or before == "") and open then
			Anim.slide(view.page, Vector2.new(0, -14))
		end
	end
	if not awake() then
		wanted = PAGE
	end
	view.root.Visible = not yielding or open
	Topbar.show(onScreen and (not yielding or open))
	draw()
	for _, row in rows do
		row.line.dress(not open)
	end
	if not awake() or view.stick then
		toBottom()
	end
	veil()
	badge()
	settle()
end

-- the top bar's menu opened or shut
local function underMenu(open: boolean)
	if open then
		menuAt = os.clock()
		Chat.shut()
	else
		menuAt = nil
	end
	settle()
end

-- keeps the panel up for a moment that has no focus
local function hold(seconds: number)
	holding = true
	holdToken += 1
	local mine = holdToken
	task.delay(seconds, function()
		if mine == holdToken and holding then
			holding = false
			arrange()
		end
	end)
end

local function wake(on: boolean)
	if on then
		if not pointing then
			for _, row in rows do
				row.cut = nil -- the faded ones come back, as far as there is room
			end
		end
		pointing = true
		arrange()
		return
	end
	local mine = {}
	view.leaving = mine
	task.delay(LINGER, function()
		if view and view.leaving == mine then
			pointing = false
			arrange()
		end
	end)
end

local function add(id: string, new: any)
	local entry, isNew = ChatLog.put(log, id, new)
	if not view then
		return
	end
	local row = rows[entry.id]
	local mine = entry.from == Players.LocalPlayer.UserId
	if row then
		row.line.paint(entry)
	end
	if not isNew then
		settle()
		return
	end
	if entry.from and not mine then
		unread += 1
		if awake() and not view.stick then
			showMore(true)
		end
	end
	if mine then
		view.stick = true
	end
	if entry.news and ChatNews.Kinds[entry.news] and ChatNews.Kinds[entry.news].counts then
		unseen += 1
	end
	arrange()
	row = rows[entry.id]
	if row and not Anim.reduced() then
		Anim.punch(row.line.root, 1.03)
	end
end

local notes = 0
local function system(kind: string?, rich: string, info: ChatNews.Info?)
	notes += 1
	add(`note{notes}`, { at = os.clock(), kind = "system", news = kind, text = rich, info = info })
end

-- a line only this player sees; `text` may carry colors, so never put a player's own words in it unescaped
function Chat.note(text: string)
	system(nil, text)
end

-- a line from the arcade, of a kind in Shared/ChatNews, and what its card shows. Plain words: names in them are safe
function Chat.news(kind: string, text: string, info: ChatNews.Info?)
	system(kind, ChatLog.safe(text), info)
end

-- seconds since a player last said something
function Chat.quietFor(): number
	return os.clock() - said
end

-- From the day Roblox stops giving scripts the words, its own window goes in our panel, input bar and all.
local function handOver()
	if native or not view then
		return
	end
	local ok, window = pcall(function()
		local made = Instance.new("TextChannelWindow" :: any) :: any
		made.Name = "RobloxWindow"
		made.UseDefaultFont = false
		made.FontFace = Theme.Fonts.chat
		made.BackgroundTransparency = 1 -- the page is its background
		made.Visible = false
		made.ZIndex = 2
		made.Target = general()
		return made
	end)
	if ok then
		native = true
		window.Parent = view.page
		view.window = window
		arrange()
	end
end

-- Says once why a message of yours was not sent. Roblox reports it twice, in the message and in a line of its own, and
-- again for each try: SLOW DOWN stays one card for as long as it counts.
local refused: { [string]: number } = {}
local function refuse(status: string)
	local flood = status == "Floodchecked"
	local now, last = os.clock(), refused[status]
	if last and now - last < (if flood then ChatNews.WaitSeconds else 2) then
		return
	end
	refused[status] = now
	Chat.news("problem", ChatLog.problem(status) :: string, if flood then { wait = ChatNews.WaitSeconds } else nil)
end

local function received(message: any)
	local source = message.TextSource
	local status = message.Status and message.Status.Name or "Success"
	local text = message.Text or ""
	if source then
		said = os.clock()
	end
	if source and (native or (text == "" and status == "Success")) then
		handOver()
		if native and source.UserId ~= Players.LocalPlayer.UserId and not isOpen() then
			unread += 1
			badge()
		end
		return
	end
	if message.Translation and message.Translation ~= "" then
		text = message.Translation
	end
	if not source then
		local status = ChatLog.refusal(message.Metadata, text)
		if status then
			refuse(status)
		elseif text ~= "" then
			add(message.MessageId, { at = os.clock(), kind = "system", text = text })
		end
		return
	end
	local player = Players:GetPlayerByUserId(source.UserId)
	if player then
		tags[source.UserId] = PlayerTag.of(player)
	end
	local channel = message.TextChannel
	local whispered = channel ~= nil and string.find(channel.Name, "^RBXWhisper") ~= nil
	local problem = ChatLog.problem(status)
	local me = Players.LocalPlayer
	local plain = ChatLog.plain(text)
	if problem and source.UserId == me.UserId then
		refuse(status)
	end
	if status == "Floodchecked" then
		ChatLog.drop(log, message.MessageId)
		arrange()
		return
	elseif text == "" and not log.byId[message.MessageId] then
		return -- a message Roblox blocked arrives without its words
	end
	add(message.MessageId, { at = os.clock(), kind = if whispered then "whisper" else "player", from = source.UserId, text = plain,
		sending = status == "Sending", failed = problem ~= nil,
		mention = source.UserId ~= me.UserId and ChatLog.mentions(plain, { me.Name, me.DisplayName }) })
	if whispered and not problem and source.UserId ~= me.UserId then
		Fx.play("whisper")
	end
end

-- the text box --------------------------------------------------------------------------

local HINTS = { key = "Press / to chat", touch = "Tap to chat", pad = "Say something..." }
local function hint()
	if not view then
		return
	end
	view.box.TextEditable = allowed or Chat.hold ~= nil
	local words = if private then "Only you see this..."
		elseif not allowed then "Chat is off for you"
		elseif whisperTo then "Private message..."
		else HINTS[Device.current()]
	local color = if whisperTo or private then Color3.fromRGB(190, 30, 150) else Color3.fromRGB(98, 100, 108)
	view.box.PlaceholderText, view.box.PlaceholderColor3 = words, color
end

-- the open chat or NEWS page, nil while it is shut; what flies about rests beside it (client/WorkerNews)
function Chat.panel(): GuiObject?
	return if view and view.page.Visible then view.page else nil
end

-- the owner's /adminchat, which shows in the text box
function Chat.setPrivate(on: boolean)
	private = on
	hint()
end

local function submit(text: string, slash: boolean)
	local line = ChatLog.clean(text)
	if Chat.hold and Chat.hold(line or "", slash) then
		return
	end
	if not allowed then
		return
	end
	if not line then
		-- Enter on an empty box ends a private conversation
		whisperTo = nil
		return
	end
	local channel = whisperTo or general()
	if not channel then
		Chat.news("problem", "Chat is still loading. Try again in a moment.")
		return
	end
	-- it waits for Roblox's filter, which must not hold the screen
	task.spawn(function()
		local ok = pcall(function()
			channel:SendAsync(line)
		end)
		if not ok then
			Chat.news("problem", "That message was not sent.")
		end
	end)
end

-- sends what is in the box, from Enter or the send button
local function send()
	local text, slash = view.box.Text, slashed
	slashed = false
	view.box.Text, draft = "", ""
	submit(text, slash)
	hint()
end

-- Opens the chat ready to type, with `start` already in the box
function Chat.focus(start: string?)
	if not view or not onScreen then
		return
	end
	if native then
		pinned, newsTab = true, false -- Roblox's own box is in there; scripts cannot focus it
		arrange()
		return
	end
	if not (allowed or Chat.hold) then
		return
	end
	if start then
		view.box.Text = start
	end
	newsTab = false
	hold(HOLD) -- a hidden box takes no focus, so the panel comes first
	arrange()
	view.box:CaptureFocus()
end

-- opens "chat" or "news", or shuts it if it is the open one; for the buttons and the keys
function Chat.toggle(page: string)
	if not view or not onScreen then
		return
	end
	local news = page == "news"
	local shut = isOpen() and newsTab == news
	newsTab, pinned, holding = news and not shut, not shut, false
	if typing then
		view.box:ReleaseFocus(false)
		holding = false
	end
	view.stick, wanted = true, PAGE
	showMore(false)
	arrange()
end

-- shuts whichever page is open
function Chat.shut()
	if isOpen() then
		Chat.toggle(if newsTab then "news" else "chat")
	end
end

-- a private message to one player, through Roblox's own whisper command
function Chat.whisper(player: Player)
	Chat.focus(`/w @{player.Name} `)
end

-- the top bar's buttons end before the health bar
local function fitBar(layout: HudLayout.Layout)
	local from = if holder and holder.AbsolutePosition then holder.AbsolutePosition.X else 0
	Topbar.fit(from + ((layout.screen.w - layout.toy.width) / 2 - 4) * layout.factor)
end

-- letters over heads are real pixels: as tall on a phone as on a computer for the size of the screen
local function sizeBubbles()
	if bubbles and at then
		bubbles.MaxBubbles = if at.compact then 1 else 2 -- one more reaches the toy's health bar
		bubbles.TextSize = if at.compact then 15 else math.floor(24 * math.clamp(at.factor, 0.8, 1.4) + 0.5)
		local pad = bubbles:FindFirstChildOfClass("UIPadding")
		if pad then
			local room, side = UDim.new(0, if at.compact then 5 else 10), UDim.new(0, if at.compact then 10 else 14)
			pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = room, room, side, side
		end
	end
end

-- building ------------------------------------------------------------------------------

function Chat.make(parent: Frame, layout: HudLayout.Layout)
	at, holder = layout, parent
	rows, wanted, typing, pointing, holding = {}, PAGE, false, false, false
	local chat, small = layout.chat, layout.compact
	Topbar.start(parent:FindFirstAncestorWhichIsA("ScreenGui") or parent)
	-- an open page lies over whatever is under it
	local root = Ui.clear({ Name = "Chat", Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = parent })
	local mine: any

	-- the page: messages, and the text box under them
	local page = Ui.box({ Name = "Panel", Position = UDim2.fromOffset(chat.left, chat.top), BackgroundColor3 = BACK, BackgroundTransparency = clearness(),
		Visible = false, Active = true, ZIndex = 2, Parent = root }, 14)
	local list = Ui.make("ScrollingFrame", { Name = "Messages",
		BackgroundTransparency = 1, BorderSizePixel = 0, Active = false, Selectable = false, ScrollBarThickness = 0, ScrollBarImageColor3 = C.soft,
		ScrollingDirection = Enum.ScrollingDirection.Y, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 2, Parent = root })
	local lines = Ui.make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, GAP), Parent = list })
	Ui.make("UIPadding", { PaddingRight = UDim.new(0, 6), Parent = list }) -- the scroll bar's
	local top = Ui.box({ Name = "Veil", Size = UDim2.new(1, 0, 0, VEIL), BackgroundColor3 = BACK, Visible = false, ZIndex = 3, Parent = page }, 14)
	Ui.make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new((INSET - 2) / VEIL, 0),
		NumberSequenceKeypoint.new(1, 1) }), Parent = top })

	local foot = math.max(if small then 46 else 48, if layout.kind == "desktop" then 0 else math.ceil(HudLayout.Touch / layout.factor))
	local input = Ui.box({ Name = "Input", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, INSET, 1, -INSET), Size = UDim2.new(1, -INSET * 2, 0, foot),
		BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 3, Parent = page }, 12)
	local box = Ui.make("TextBox", { Name = "TextBox", Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -14 - foot - 4, 1, 0),
		BackgroundTransparency = 1, ClearTextOnFocus = false, TextWrapped = false, MultiLine = false, ClipsDescendants = true, FontFace = Theme.Fonts.chat,
		TextSize = 19, TextColor3 = Color3.fromRGB(26, 26, 31), TextXAlignment = Enum.TextXAlignment.Left, Text = draft, ZIndex = 4, Parent = input })
	local go, plate = Anim.tile({ Name = "Send", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(foot, foot), ZIndex = 4, Parent = input },
		{ hover = 1.06, press = 0.9 })
	plate.BackgroundTransparency = 1
	local key = Ui.box({ Name = "Key", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -10, 1, -10), ZIndex = 4, Parent = plate }, 10)
	if Art.ready("topbar") then
		local info = ArtSheet.topbar
		Art.new("topbar", { Name = "Arrow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.62, 0.62), ZIndex = 5,
			ImageRectOffset = Vector2.new(info.cells.send[1], info.cells.send[2]), ImageRectSize = Vector2.new(info.cell, info.cell), Parent = key })
	else
		Ui.text({ Name = "Arrow", Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.chat, TextSize = 24, Text = ">", ZIndex = 5, Parent = key })
	end
	local function ready()
		key.BackgroundColor3 = if box.Text ~= "" then BLUE else IDLE
	end
	box:GetPropertyChangedSignal("Text"):Connect(ready)
	ready()
	go.Activated:Connect(function()
		if view ~= mine then
			return
		end
		Ui.onPress()
		if box.Text == "" then
			Chat.focus()
			return
		end
		hold(LINGER)
		send()
		arrange()
	end)

	-- something new came while reading further up
	local more = Ui.button({ parent = page, face = "cyan", text = "NEW", size = UDim2.fromOffset(72, 32), anchor = Vector2.new(0.5, 1),
		position = UDim2.new(0.5, 0, 1, -foot - INSET - 8), textSize = 17, glow = false }, function()
		if view == mine then
			toBottom()
		end
	end)
	more.root.Name, more.root.Visible, more.root.ZIndex = "More", false, 5

	view = { root = root, page = page, veil = top, list = list, lines = lines, box = box, input = input, foot = foot, more = more.root, stick = true, state = "", room = 0,
		listWide = chat.news.width - 6 }
	mine = view
	-- a keyboard plugged in, or put away, changes how the box says to start
	Device.watch(root, function()
		if view == mine then
			hint()
		end
	end)
	lines:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		if view == mine then
			sink()
			whole()
		end
	end)

	list:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		local canvas, window = list.AbsoluteCanvasSize, list.AbsoluteSize
		if view == mine then
			veil()
		end
		if view ~= mine or not canvas or not window or not awake() then
			return
		end
		mine.stick = list.CanvasPosition.Y + window.Y >= canvas.Y - NEAR
		if mine.stick then
			showMore(false)
		elseif list.CanvasPosition.Y < 80 and not mine.growing and #ChatLog.recent(log, wanted + 1, newsOnly()) > wanted then
			-- older ones go in on top, so the page moves down by as much as they add
			mine.growing = canvas.Y
			wanted += PAGE
			draw()
			settle()
		end
	end)
	list:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(function()
		if view ~= mine then
			return
		end
		if mine.stick or not awake() then
			toBottom()
		elseif mine.growing and list.AbsoluteCanvasSize.Y > mine.growing then
			local grew = list.AbsoluteCanvasSize.Y - mine.growing
			mine.growing = nil
			list.CanvasPosition += Vector2.new(0, grew)
		end
	end)
	-- a finger resting where the messages go is steering, not reading
	if not UserInputService.TouchEnabled then
		for _, part in { list } do
			part.MouseEnter:Connect(function()
				mine.leaving = nil
				wake(true)
			end)
			part.MouseLeave:Connect(function()
				if view == mine then
					wake(false)
				end
			end)
		end
	end
	box.Focused:Connect(function()
		typing, holding = true, false
		hint()
		arrange()
	end)
	box.FocusLost:Connect(function(entered: boolean)
		typing = false
		draft = box.Text
		if entered then
			send()
		else
			slashed = false
			hint()
			hold(HOLD)
		end
		arrange()
	end)
	fitBar(layout)
	sizeBubbles()
	local wasNative = native
	native = false
	hint()
	arrange()
	if wasNative then
		handOver()
	end
	-- old messages do not flash up again when the screen is rebuilt
	for _, row in rows do
		if not row.shown then
			row.line.root.Visible = false
		end
	end
	if not onScreen then
		view.root.Parent = nil -- Chat.setVisible
	end
end

-- the window changed shape
function Chat.fit(layout: HudLayout.Layout)
	local old = at
	if not old or not view or not holder or not holder.Parent then
		return
	end
	at = layout
	fitBar(layout)
	sizeBubbles()
	local a, b = old.chat, layout.chat
	if old.factor ~= layout.factor or old.screen.w ~= layout.screen.w or a.width ~= b.width or a.open ~= b.open or a.news.height ~= b.news.height
		or a.news.top ~= b.news.top then
		draft = view.box.Text
		view.root:Destroy()
		Chat.make(holder, layout)
	end
end

-- the play screen came or went
function Chat.setVisible(on: boolean)
	if on == onScreen then
		return
	end
	onScreen = on
	if on and view and holder then
		view.root.Parent = holder
	end
	if not on and view then
		pinned, pointing = false, false
		if typing then
			view.box:ReleaseFocus(false)
		end
		holding = false
		arrange()
		view.root.Parent = nil -- the labels' outlines count although nobody sees them, and the SHOP needs them all
	end
	Topbar.show(on and (not yielding or isOpen()))
end

-- a card in the world needs the corner (Hud.giveWay): the buttons and lines step aside, never an open page
function Chat.yield(on: boolean)
	yielding = on
	if view then
		view.root.Visible = not on or isOpen()
	end
	Topbar.show(onScreen and (not on or isOpen()))
end

function Chat.arrive()
	if view then
		Anim.slide(view.root, Vector2.new(-320, 0))
	end
end

function Chat.init()
	local card = playerCard()
	if card then
		card.onMessage = Chat.whisper
	end
	Topbar.onPage, Topbar.onMenu = Chat.toggle, underMenu
	-- Roblox's own window and text box make room for ours
	for class in { ChatWindowConfiguration = true, ChatInputBarConfiguration = true } do
		task.spawn(function()
			local config = TextChatService:WaitForChild(class, 20) :: any
			if config then
				config.Enabled = false
			end
		end)
	end
	-- bubbles over heads stay Roblox's, in our look: big dark letters on white, readable on any background
	task.spawn(function()
		local look = TextChatService:WaitForChild("BubbleChatConfiguration", 20) :: any
		if look then
			look.BackgroundColor3, look.BackgroundTransparency = Color3.new(1, 1, 1), CLEAR
			look.AdorneeName, look.VerticalStudsOffset, look.LocalPlayerStudsOffset = PlayerPlates.Spot, 0, Vector3.zero -- over the name, never on it
			look.TextColor3, look.FontFace = C.ink, Font.new(Theme.Fonts.body.Family, Enum.FontWeight.ExtraBold)
			look.TailVisible, look.BubblesSpacing = true, 6
			look.MaxDistance, look.MinimizeDistance = 130, 70
			Ui.make("UIPadding", { Parent = look })
			Ui.round(16, look)
			-- no picture for an edge: Roblox drew it over the first and last letters (Studio, 2026-12-26)
			bubbles = look
			sizeBubbles()
		end
	end)
	-- the /w command points Roblox's text box at the private channel; ours follows
	task.spawn(function()
		local config = TextChatService:WaitForChild("ChatInputBarConfiguration", 20) :: any
		if config then
			config:GetPropertyChangedSignal("TargetTextChannel"):Connect(function()
				local channel = config.TargetTextChannel
				whisperTo = if channel and string.find(channel.Name, "^RBXWhisper") then channel else nil
				hint()
			end)
		end
	end)
	task.spawn(function()
		local ok, can = pcall(function()
			return TextChatService:CanUserChatAsync(Players.LocalPlayer.UserId)
		end)
		allowed = not ok or can
		hint()
	end)
	-- switched on in Studio, or by Roblox: nobody has to say something first
	pcall(function()
		if (TextChatService :: any).PlatformIntegratedChat.Name == "Enabled" then
			task.defer(handOver)
		end
	end)
	TextChatService.MessageReceived:Connect(received)
	Settings.changed(function(id)
		if (id == "chatsize" or id == "chatback") and view and holder and holder.Parent and at then
			draft = view.box.Text
			view.root:Destroy()
			Chat.make(holder, at)
		end
	end)
	-- several of these change in one go
	local waiting = false
	Topbar.moved(function()
		if waiting then
			return
		end
		waiting = true
		task.defer(function()
			waiting = false
			if at then
				fitBar(at)
			end
		end)
	end)
	for _, name in { "OnScreenKeyboardVisible", "OnScreenKeyboardPosition" } do
		UserInputService:GetPropertyChangedSignal(name):Connect(function()
			if typing then
				arrange()
			end
		end)
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.Slash and onScreen then
			if native and Chat.hold then
				Chat.hold("/", true) -- Roblox's own text box cannot be asked first
				return
			end
			task.wait() -- or the "/" that opened it is typed into it
			slashed = true
			Chat.focus()
		elseif not processed and input.KeyCode == Enum.KeyCode.N and onScreen then
			Chat.toggle("news")
		end
	end)
end

return Chat
