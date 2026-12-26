-- The chat, top left: plain and see-through like Roblox's own, with two buttons beside Roblox's, CHAT and NEWS.
--
--   playing   only the buttons. New messages show under them and fade
--   open      the pressed button grows into the head of its page, pushes the button right of it along, and one
--             outline runs round head and page. CHAT has everything and the text box, newest at the bottom;
--             NEWS has only what the arcade says. "/" opens CHAT, N opens or shuts NEWS. The menu tray slides down
--
-- Only the look is ours. Roblox's TextChatService sends, filters, mutes, blocks and delivers every message,
-- as its rules demand, and nothing here may pass words between players in another way. From May 2027 (perhaps
-- February) Roblox draws the messages itself: `handOver` then puts its window inside this page, and the
-- buttons, the outline and NEWS stay. See docs/reference/chat.md.
local GuiService = game:GetService("GuiService")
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
local BookParts = require(script.Parent.BookParts)
local ChatLine = require(script.Parent.ChatLine)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local KeyCap = require(script.Parent.KeyCap)
local Pixel = require(script.Parent.Pixel)
local Settings = require(script.Parent.Settings)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Chat = {}

local STAY = 7 -- seconds a new message stays while playing
local LINGER = 1.2 -- after the pointer leaves
local HOLD = 0.6 -- the panel outlives the text box's focus this long, so SEND can still be pressed
local FADE = 0.35
local PAGE = 30 -- messages drawn at a time; scrolling up draws the next ones
local NEAR = 40 -- this close to the bottom counts as reading the newest
local LINE = 3 -- the outline, and one step of its corners
local GAP = 6 -- between the two buttons
local NAME = 62 -- what an open button's name takes
local NATIVE = 206 -- real pixels: Roblox's own window draws nothing when smaller than about 200

type Row = { line: ChatLine.Line, entry: ChatLog.Entry, shown: boolean, cut: boolean? }

local log = ChatLog.new()
local tags: { [number]: PlayerTag.Info } = {} -- by UserId, so a name stays when its player has left
local rows: { [string]: Row } = {}
local raised = 0 -- studs that the bubbles over heads sit higher
local bubbles: any = nil -- Roblox's settings for them
local wanted = PAGE -- how many of the newest messages have a row
local view: any = nil
local at: HudLayout.Layout? = nil
local holder: Frame? = nil
local draft = ""
local pinned = false -- opened with the button
local holding = false -- about to be typed in, or just was
local typing, pointing = false, false
local newsTab = false -- NEWS is the page, not CHAT
local unread, unseen = 0, 0 -- messages, and news worth a number
local said = -math.huge -- when a player last said something
local allowed = true -- this account may chat
local whisperTo: TextChannel? = nil
local native = false -- Roblox draws the messages itself
local token, holdToken = 0, 0
local onScreen = false
local yielding = false -- aside for a card in the world

-- the play screen sets this: the menu tray slides under the open chat, or steps aside on a phone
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
	return isOpen() or pointing
end

local function general(): TextChannel?
	local channels = TextChatService:FindFirstChild("TextChannels")
	return channels and channels:FindFirstChild("RBXGeneral") :: TextChannel?
end

type Place = { left: number, side: number, closed: number, right: number, drop: number }

-- The part of the top strip Roblox leaves free, from its own buttons (menu, microphone, camera, whatever it adds)
-- to the right, in real pixels from our screen's corner. Read off a frame that Roblox keeps inside that part, so
-- a notch, a wider strip or another button all count; `GuiService.TopbarInset` until that frame has a size.
local probe: Frame? = nil
local function free(): (number, number, number)
	local spot, size = probe and probe.AbsolutePosition, probe and probe.AbsoluteSize
	local from = holder and holder.AbsolutePosition
	if spot and size and from and size.Y > 0 then
		return spot.X - from.X, spot.X - from.X + size.X, spot.Y - from.Y + size.Y
	end
	local inset = GuiService.TopbarInset
	if inset and inset.Max.X > 0 then
		return inset.Min.X, inset.Max.X, inset.Max.Y
	end
	return 64, math.huge, 0
end

-- The buttons stand beside Roblox's own. `closed` is how wide one is with its key on it, `right` where the page
-- ends. Without room for both before the health bar they stand in a row under Roblox's, `drop` lower, beside the
-- menu tray where that starts right there (a phone).
local function beside(layout: HudLayout.Layout): Place
	local chat = layout.chat
	-- on a big screen Roblox's strip is fewer of our units
	local side = math.min(math.max(if layout.compact then 40 elseif UserInputService.TouchEnabled then 52 else 44, HudLayout.reach(layout)), chat.bar - 5)
	local from, to, low = free()
	local left = math.max(chat.left, math.ceil(from / layout.factor) + 4)
	local limit = math.min((layout.screen.w - layout.toy.width) / 2 - 4, to / layout.factor)
	local both = side * 2 + GAP
	local right = chat.left + chat.width
	if left + both > limit then
		left = if layout.compact then layout.dock.left + layout.dock.width + 8 else chat.left
		return { left = left, side = side, closed = side, right = math.max(right, left + both),
			drop = side + 4 + math.max(0, math.ceil(low / layout.factor) - chat.bar) }
	end
	-- Roblox's buttons push the page's end along too, as far as the health bar lets it, so the head keeps its name
	right = math.max(math.min(right, limit), math.min(left + both + side + NAME, limit))
	local keys = not layout.compact and Device.current() == "key" and left + (side + 38) * 2 + GAP <= right
	return { left = left, side = side, closed = if keys then side + 38 else side, right = right, drop = 0 }
end

local function bubble(parent: Instance, size: number): Frame
	local unit = math.max(2, math.floor(size / 9))
	local art = Ui.clear({ Name = "Bubble", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -1),
		Size = UDim2.fromOffset(unit * 9, unit * 8), ZIndex = 3, Parent = parent })
	local function bit(x: number, y: number, w: number, h: number, color: Color3)
		Ui.box({ Position = UDim2.fromOffset(x * unit, y * unit), Size = UDim2.fromOffset(w * unit, h * unit), BackgroundColor3 = color,
			ZIndex = 3, Parent = art })
	end
	bit(1, 0, 7, 6, C.text)
	bit(0, 1, 9, 4, C.text)
	bit(2, 6, 2, 1, C.text)
	bit(2, 7, 1, 1, C.text)
	for i = 0, 2 do
		bit(2 + i * 2, 2, 1, 2, Theme.Faces.violet[3])
	end
	return art
end

-- seven rows of the cross: where each run of blocks starts, and how long it is
local CROSS = { { { 0, 2 }, { 5, 2 } }, { { 0, 3 }, { 4, 3 } }, { { 1, 5 } }, { { 2, 3 } }, { { 1, 5 } }, { { 0, 3 }, { 4, 3 } }, { { 0, 2 }, { 5, 2 } } }

-- The X that shuts a page: a red pixel key with a drawn cross that spins when pointed at. Pressed anywhere in
-- its `side` square.
local function cross(parent: Instance, side: number, press: () -> ()): TextButton
	local red = Theme.Faces.red
	local size = math.max(side - 12, 28)
	local turn: Frame
	local button, body = Anim.tile({ Name = "Shut", Selectable = false, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(side, side), Visible = false, ZIndex = 5, Parent = parent }, { hover = 1.12, press = 0.86, onHover = function(on: boolean)
		Anim.tween(turn, Anim.Time.open, { Rotation = if on and not Anim.reduced() then 90 else 0 }, Enum.EasingStyle.Back)
	end })
	body.BackgroundTransparency = 1
	local key = BookParts.panel({ Name = "Key", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 1), Size = UDim2.fromOffset(size, size),
		ZIndex = 5, Parent = body }, red[2], red[1], 2, 2)
	local unit = math.max(2, math.floor(size / 14))
	turn = Ui.clear({ Name = "Cross", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -1), Size = UDim2.fromOffset(unit * 9, unit * 9),
		ZIndex = 6, Parent = key.root })
	-- the dark edge first, then the white blocks on it
	for layer, color in { C.ink, C.text } do
		local out = if layer == 1 then 1 else 0
		for row, runs in CROSS do
			for _, run in runs do
				Ui.box({ Position = UDim2.fromOffset((run[1] + 1 - out) * unit, (row - out) * unit), Size = UDim2.fromOffset((run[2] + out * 2) * unit, (1 + out * 2) * unit),
					BackgroundColor3 = color, ZIndex = 5 + layer, Parent = turn })
			end
		end
	end
	button.Activated:Connect(function()
		Ui.onPress()
		press()
	end)
	return button
end

-- how much shows through, from the settings
local function clearness(): number
	return 1 - Settings.get("chatback")
end

-- A see-through block with an outline along the given sides ("t", "l", "r", "b") and a step out of each corner
-- between two of them. Two of these side by side, open toward each other, read as one shape; nothing overlaps,
-- or the see-through parts would show darker there.
local function shell(parent: Instance, name: string, sides: string, color: Color3): Frame
	local frame = Ui.clear({ Name = name, Parent = parent })
	local function has(side: string): number
		return if string.find(sides, side, 1, true) then LINE else 0
	end
	local t, l, r, b = has("t"), has("l"), has("r"), has("b")
	Ui.box({ Name = "Fill", Position = UDim2.fromOffset(l, t), Size = UDim2.new(1, -l - r, 1, -t - b), BackgroundColor3 = C.dark,
		BackgroundTransparency = clearness(), ZIndex = 0, Parent = frame })
	local function line(position: UDim2, size: UDim2)
		Ui.box({ Name = "Line", Position = position, Size = size, BackgroundColor3 = color, ZIndex = 1, Parent = frame })
	end
	if t > 0 then
		line(UDim2.fromOffset(l, 0), UDim2.new(1, -l - r, 0, LINE))
	end
	if b > 0 then
		line(UDim2.new(0, l, 1, -LINE), UDim2.new(1, -l - r, 0, LINE))
	end
	if l > 0 then
		line(UDim2.fromOffset(0, t), UDim2.new(0, LINE, 1, -t - b))
	end
	if r > 0 then
		line(UDim2.new(1, -LINE, 0, t), UDim2.new(0, LINE, 1, -t - b))
	end
	return frame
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

local function toBottom()
	view.stick = true
	showMore(false)
	local canvas = view.list.AbsoluteCanvasSize
	if canvas then
		view.list.CanvasPosition = Vector2.new(0, canvas.Y) -- the engine stops it at the end
	end
end

-- while playing, only as many of the newest as fit whole
local function whole()
	if not view or awake() then
		return
	end
	local list = view.list.AbsoluteSize
	if not list or list.Y <= 0 then
		return
	end
	local shown = {}
	for _, row in rows do
		if row.shown then
			table.insert(shown, row)
		end
	end
	table.sort(shown, function(a, b)
		return a.entry.seq > b.entry.seq
	end)
	local used = 0
	for i, row in shown do
		used += row.line.root.AbsoluteSize.Y + 2
		row.cut = i > 1 and (row.cut or used > list.Y + 3)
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
		show(row, all or left > 0, if all then 0.12 else FADE)
		if all then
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
	local function count(n: number, hidden: boolean): string?
		return if n <= 0 or hidden then nil elseif n > 9 then "9+" else tostring(n)
	end
	view.chat.badge(count(unread, isOpen()))
	view.news.badge(count(unseen, isOpen()))
end

-- A phone's keyboard covers the lower half of the screen: the panel ends above it, text box and all
local function panelHeight(): number
	local layout = at :: HudLayout.Layout
	local drop = view.place.drop
	local height = layout.chat.open - drop
	if typing and UserInputService.OnScreenKeyboardVisible then
		local top = UserInputService.OnScreenKeyboardPosition.Y / layout.factor
		if top > 0 then
			height = math.clamp(top - layout.chat.bar - drop - 6, 100, height)
		end
	end
	return if native then math.max(height, math.ceil(NATIVE / layout.factor)) else height
end

local function pageWide(): number
	local layout = at :: HudLayout.Layout
	return math.max(view.place.right - layout.chat.left, if native then math.ceil(NATIVE / layout.factor) + 16 else 0)
end

-- the size and look for open, pointed at, and playing
arrange = function()
	if not view then
		return
	end
	local layout = at :: HudLayout.Layout
	local chat, place, open = layout.chat, view.place :: Place, isOpen()
	if open then
		unseen = 0 -- CHAT has the news as well
		if not newsTab then
			unread = 0
		end
	end
	local roblox = native and open and not newsTab
	local wide = pageWide()
	view.page.Visible = open
	view.page.Size = UDim2.fromOffset(wide, panelHeight())
	view.input.Visible = not native and not newsTab
	view.send.Parent = if open and view.input.Visible then view.input else nil
	view.listWide = (if open then wide - 16 else chat.news.width) - 6
	local drop = if layout.compact then 0 else place.drop -- a phone's messages show further down anyway
	if open then
		view.list.Parent = view.page
		view.list.Position = UDim2.fromOffset(8, 6)
		view.list.Size = UDim2.new(1, -13, 1, -6 - (if view.input.Visible then view.foot + 14 else 8))
	else
		view.list.Parent = view.root
		view.list.Position = UDim2.fromOffset(chat.news.left, chat.news.top + 2 + drop)
		view.list.Size = UDim2.fromOffset(chat.news.width, chat.news.height - 2 - drop)
	end
	view.list.Visible = not roblox
	if view.window then
		view.window.Visible = roblox
		view.window.Position, view.window.Size = UDim2.fromOffset(8, 6), UDim2.new(1, -16, 1, -14)
	end
	view.list.ScrollBarThickness = if awake() then 5 else 0
	view.list.ScrollingEnabled = awake()
	local state = if not open then "shut" elseif newsTab then "news" else "chat"
	if view.state ~= state then
		local before = view.state
		view.state = state
		view.dress(state, wide)
		if (before == "shut") ~= not open then
			Chat.onOpen(open)
		end
	end
	if not awake() then
		wanted = PAGE
	end
	view.root.Visible = not yielding or isOpen()
	draw()
	if not awake() or view.stick then
		toBottom()
	end
	badge()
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
	if entry.news and ChatNews.Kinds[entry.news] and ChatNews.Kinds[entry.news].title and entry.news ~= "welcome" then
		unseen += 1
	end
	arrange()
	row = rows[entry.id]
	if row and not Anim.reduced() then
		Anim.punch(row.line.root, 1.03)
	end
end

local notes = 0
local function system(kind: string?, rich: string)
	notes += 1
	add(`note{notes}`, { at = os.clock(), kind = "system", news = kind, text = rich })
end

-- a line only this player sees; `text` may carry colors, so never put a player's own words in it unescaped
function Chat.note(text: string)
	system(nil, text)
end

-- a line from the arcade, of a kind in Shared/ChatNews. Plain words: names in it are safe
function Chat.news(kind: string, text: string)
	system(kind, ChatLog.safe(text))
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
		made.FontFace = Theme.Fonts.body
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
		if text ~= "" then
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
	add(message.MessageId, { at = os.clock(), kind = if whispered then "whisper" else "player", from = source.UserId, text = plain,
		sending = status == "Sending", failed = problem ~= nil,
		mention = source.UserId ~= me.UserId and ChatLog.mentions(plain, { me.Name, me.DisplayName }) })
	if whispered and not problem and source.UserId ~= me.UserId then
		Fx.play("whisper")
	end
	if problem and source.UserId == me.UserId then
		Chat.news("problem", problem)
	end
end

-- the text box --------------------------------------------------------------------------

local function hint()
	if not view then
		return
	end
	view.box.TextEditable = allowed or Chat.hold ~= nil
	local words = if private then "Only you see this..."
		elseif not allowed then "Chat is off for you"
		elseif whisperTo then "Private message..."
		else "Say something..."
	local color = if whisperTo or private then C.pink else C.muted
	view.box.PlaceholderText, view.box.PlaceholderColor3 = words, color
end

-- the owner's /adminchat, which shows in the text box
-- the open chat or NEWS page, nil while it is shut; what flies about rests beside it (client/WorkerNews)
function Chat.panel(): GuiObject?
	return if view and view.page.Visible then view.page else nil
end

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

-- sends what is in the box, from Enter or the SEND button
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

-- a private message to one player, through Roblox's own whisper command
function Chat.whisper(player: Player)
	Chat.focus(`/w @{player.Name} `)
end

-- building ------------------------------------------------------------------------------

function Chat.make(parent: Frame, layout: HudLayout.Layout)
	at, holder = layout, parent
	rows, wanted, typing, pointing, holding = {}, PAGE, false, false, false
	local chat, small = layout.chat, layout.compact
	-- an open page lies over whatever is under it
	local root = Ui.clear({ Name = "Chat", Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = parent })
	local place = beside(layout)
	local side = place.side
	-- where the page starts, and the buttons
	local function edge(): (number, number)
		local under = chat.bar + place.drop
		return under, if place.drop > 0 then under - side - 2 else math.max(3, math.floor((chat.bar - side) / 2))
	end
	local mine: any

	-- the page: messages, and the text box under them
	local page = Ui.clear({ Name = "Panel", Position = UDim2.fromOffset(chat.left, (edge())), Visible = false, Active = true, ZIndex = 2, Parent = root })
	local list = Ui.make("ScrollingFrame", { Name = "Messages",
		BackgroundTransparency = 1, BorderSizePixel = 0, Active = false, Selectable = false, ScrollBarThickness = 0, ScrollBarImageColor3 = C.soft,
		ScrollingDirection = Enum.ScrollingDirection.Y, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 2, Parent = root })
	Ui.make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2), Parent = list })
	Ui.make("UIPadding", { PaddingRight = UDim.new(0, 6), Parent = list }) -- the scroll bar's

	local foot = if small then math.max(36, HudLayout.reach(layout)) else 38
	local input = Ui.clear({ Name = "Input", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -9), Size = UDim2.new(1, -16, 0, foot), ZIndex = 3,
		Parent = page })
	local sendWide = if small then 58 else 64
	local well = Pixel.box({ Name = "Well", Size = UDim2.new(1, -sendWide - 6, 1, 0), ZIndex = 2, Parent = input }, C.well, 3)
	local box = Ui.make("TextBox", { Name = "TextBox", Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0),
		BackgroundTransparency = 1, ClearTextOnFocus = false, TextWrapped = false, MultiLine = false, ClipsDescendants = true, FontFace = Theme.Fonts.body,
		TextSize = if small then 18 else 20, TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left, Text = draft, ZIndex = 4,
		Parent = well })
	local go = Ui.button({ parent = input, face = "lime", text = "SEND", size = UDim2.fromOffset(sendWide, foot), anchor = Vector2.new(1, 0),
		position = UDim2.fromScale(1, 0), textSize = if small then 17 else 19, glow = false }, function()
		if view == mine and box.Text ~= "" then
			hold(LINGER)
			send()
			arrange()
		end
	end)
	go.root.Name = "Send"

	-- something new came while reading further up
	local more = Ui.button({ parent = page, face = "cyan", text = "NEW", size = UDim2.fromOffset(72, 32), anchor = Vector2.new(0.5, 1),
		position = UDim2.new(0.5, 0, 1, -foot - 18), textSize = 17, glow = false }, function()
		if view == mine then
			toBottom()
		end
	end)
	more.root.Name, more.root.Visible, more.root.ZIndex = "More", false, 5

	-- One of the two buttons. `spread` makes it the head of the open page: its outline opens downward, its name
	-- shows, and an X at its end shuts it.
	local function opener(name: string, text: string, face: string, key: string, code: Enum.KeyCode, paint: (Instance, number) -> ())
		local color = Theme.Faces[face][1]
		local button, body = Anim.tile({ Name = name .. "Button", Selectable = false, AnchorPoint = Vector2.new(0, 0.5), ZIndex = 4, Parent = root },
			{ hover = 1.04, press = 0.96 })
		body.BackgroundTransparency = 1
		local art = Ui.clear({ Name = "Art", Size = UDim2.fromOffset(side, side), ZIndex = 3, Parent = body })
		paint(art, side - 14)
		local cap: any = nil
		if not small then
			cap = KeyCap.new({ parent = body, text = key, size = math.min(34, side - 6), anchor = Vector2.new(1, 0.5), position = UDim2.new(1, -7, 0.5, 0), zIndex = 4,
				accent = Theme.Faces[face][3] })
			cap.bind({ code })
		end
		local title = Ui.text({ Name = "HeadName", Position = UDim2.fromOffset(side + 4, 0), Size = UDim2.new(1, -side - 4, 0, side), FontFace = Theme.Fonts.heading,
			TextSize = if small then 21 else 26, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, Text = text, ZIndex = 3, Parent = body })
		Theme.gradient(title, { C.text, Theme.Faces[face][2] })
		Theme.outline(title)
		local function press()
			if view == mine then
				Chat.toggle(string.lower(name))
			end
		end
		local shut = cross(body, side, press)
		local cover: Frame? = nil
		button.Activated:Connect(function()
			Ui.onPress()
			press()
		end)
		local one = { button = button, badge = Ui.badge(button, if small then 20 else 22, UDim2.new(1, -5, 0, 4)) }
		-- `glide` is off the first time, when there is nothing to move from
		function one.set(x: number, y: number, wide: number, spread: boolean, glide: boolean)
			local under, top = edge()
			local tall = if spread then under - top else side
			local spot, size = UDim2.fromOffset(x, y + tall / 2), UDim2.fromOffset(wide, tall)
			if glide and not Anim.reduced() then
				Anim.moveTo(button, spot)
				Anim.tween(button, Anim.Time.open, { Size = size }, Enum.EasingStyle.Quart)
			else
				Anim.stop(button)
				button.Position, button.Size = spot, size
			end
			if cover then
				cover:Destroy()
			end
			local new = shell(body, "Cover", if spread then "tlr" else "tlrb", if spread then color else C.edge)
			new.Size, new.ZIndex = UDim2.fromScale(1, 1), 1
			cover = new
			title.Parent = if spread and wide >= side * 2 + NAME then body else nil
			shut.Visible = spread
			art.Visible = not spread or wide >= side * 2 -- the X alone where both do not fit
		end
		function one.key(on: boolean)
			if cap then
				cap.root.Parent = if on and onScreen and Device.current() == "key" then body else nil
			end
		end
		return one
	end
	local chatOne = opener("Chat", "CHAT", "violet", "/", Enum.KeyCode.Slash, bubble)
	local newsOne = opener("News", "NEWS", "yellow", "N", Enum.KeyCode.N, function(art, size)
		local bell = Icons.new("bell", size + 4, art)
		bell.AnchorPoint, bell.Position, bell.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 3
	end)

	local function keys(state: string)
		for _, one in { chatOne, newsOne } do
			one.key(state == "shut" and place.closed > side)
		end
	end

	-- puts both buttons and the page's outline where `state` ("shut", "chat" or "news") wants them
	local edges: Frame? = nil
	local first = true
	local function dress(state: string, wide: number, settled: boolean?)
		local _, top = edge()
		local glide = not first
		first = false
		local right = chat.left + wide
		local x, gap, closed = place.left, GAP, place.closed
		if place.drop > 0 and state ~= "shut" then
			x = chat.left -- the menu tray has stepped aside, so there is room for the name
		end
		local headLeft, headWide = x, closed
		if state == "chat" then
			headWide = right - side - gap - x
			chatOne.set(x, top, headWide, true, glide)
			newsOne.set(right - side, top, side, false, glide)
		elseif state == "news" then
			headLeft = x + side + gap
			headWide = right - headLeft
			chatOne.set(x, top, side, false, glide)
			newsOne.set(headLeft, top, headWide, true, glide)
		else
			chatOne.set(x, top, closed, false, glide)
			newsOne.set(x + closed + gap, top, closed, false, glide)
		end
		-- a small button has no room for its key
		view.keys(state)
		if edges then
			edges:Destroy()
			edges = nil
		end
		if state == "shut" then
			return
		end
		local color = Theme.Faces[if state == "news" then "yellow" else "violet"][1]
		local new = shell(page, "Edges", "lrb", color)
		new.Size, new.ZIndex = UDim2.fromScale(1, 1), 0
		-- the page's own top edge, left and right of the head
		for _, span in { { LINE, headLeft - chat.left + LINE }, { headLeft + headWide - chat.left - LINE, wide - LINE } } do
			if span[2] - span[1] > LINE then
				Ui.box({ Name = "Shoulder", Position = UDim2.fromOffset(span[1], 0), Size = UDim2.fromOffset(span[2] - span[1], LINE), BackgroundColor3 = color,
					ZIndex = 1, Parent = new })
			end
		end
		edges = new
		if not settled then
			Anim.slide(page, Vector2.new(0, -14))
		end
	end

	view = { root = root, page = page, list = list, box = box, input = input, foot = foot, more = more.root, send = go.root, stick = true, state = "", place = place,
		listWide = chat.news.width - 6, chat = chatOne, news = newsOne, dress = dress, keys = keys }
	mine = view
	-- Roblox's own buttons came, went or grew: ours glide to their new place, and whatever is open or half typed stays
	view.move = function(new: Place)
		for key, value in new :: any do
			(place :: any)[key] = value
		end
		page.Position = UDim2.fromOffset(chat.left, (edge()))
		if view.state ~= "" then
			dress(view.state, pageWide(), true)
		end
		arrange()
	end
	-- a keyboard plugged in, or put away, brings the key caps or takes them
	Device.watch(root, function()
		if view == mine then
			view.move(beside(layout))
		end
	end)

	list:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		local canvas, window = list.AbsoluteCanvasSize, list.AbsoluteSize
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
end

-- the window changed shape
function Chat.fit(layout: HudLayout.Layout)
	local old = at
	if not old or not view or not view.root.Parent or not holder or not holder.Parent then
		return
	end
	local a, b = old.chat, layout.chat
	local place, was = beside(layout), view.place :: Place
	if was.side ~= place.side or old.factor ~= layout.factor or a.width ~= b.width or a.open ~= b.open or a.news.height ~= b.news.height
		or a.news.top ~= b.news.top then
		draft = view.box.Text
		view.root:Destroy()
		Chat.make(holder, layout)
	elseif was.left ~= place.left or was.right ~= place.right or was.drop ~= place.drop or was.closed ~= place.closed then
		view.move(place)
	end
end

-- the play screen came or went
function Chat.setVisible(on: boolean)
	if on == onScreen then
		return
	end
	onScreen = on
	if not on and view then
		pinned, pointing = false, false
		if typing then
			view.box:ReleaseFocus(false)
		end
		holding = false
		arrange()
	end
	if view then
		view.keys(view.state)
	end
end

-- a card in the world needs the corner (Hud.giveWay): the buttons and lines step aside, never an open page
function Chat.yield(on: boolean)
	yielding = on
	if view then
		view.root.Visible = not on or isOpen()
	end
end

function Chat.arrive()
	if view then
		Anim.slide(view.root, Vector2.new(-320, 0))
	end
end

-- lifts the bubbles over heads clear of the name plates, which are `studs` tall
function Chat.raise(studs: number)
	raised = studs
	if bubbles then
		bubbles.VerticalStudsOffset = studs
	end
end

function Chat.init()
	local card = playerCard()
	if card then
		card.onMessage = Chat.whisper
	end
	-- Roblox's own window and text box make room for ours
	for class in { ChatWindowConfiguration = true, ChatInputBarConfiguration = true } do
		task.spawn(function()
			local config = TextChatService:WaitForChild(class, 20) :: any
			if config then
				config.Enabled = false
			end
		end)
	end
	-- bubbles over heads stay Roblox's, in the game's colors
	task.spawn(function()
		local look = TextChatService:WaitForChild("BubbleChatConfiguration", 20) :: any
		if look then
			look.BackgroundColor3, look.BackgroundTransparency = C.window, 0.1
			look.TextColor3, look.FontFace = C.text, Theme.Fonts.body
			bubbles = look
			Chat.raise(raised)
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
	local function moved()
		if waiting then
			return
		end
		waiting = true
		task.defer(function()
			waiting = false
			if at then
				Chat.fit(at)
			end
		end)
	end
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(moved)
	task.spawn(function()
		local gui = Players.LocalPlayer:WaitForChild("PlayerGui")
		local strip = Ui.make("ScreenGui", { Name = "TopbarProbe", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets, Parent = gui })
		local frame = Ui.clear({ Name = "Free", Size = UDim2.fromScale(1, 1), Parent = strip })
		probe = frame
		frame:GetPropertyChangedSignal("AbsolutePosition"):Connect(moved)
		frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(moved)
		moved()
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
