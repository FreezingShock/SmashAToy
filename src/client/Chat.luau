-- The chat, top left. One framed bar beside Roblox's own button and, once open, one framed panel under it with
-- the messages and the text box, in the same frame as the menu tray, which slides down to make room.
--
--   playing   the bar has the chat button and "Say something". New messages show under it and fade
--   open      the bar has the CHAT and NEWS tabs. The newest message is at the bottom, over the text box, as in
--             Roblox's own chat; scrolling up goes back to the start. "/", the bar or the button opens it
--
-- Only the look is ours. Roblox's TextChatService sends, filters, mutes, blocks and delivers every message,
-- as its rules demand, and nothing here may pass words between players in another way. From May 2027 (perhaps
-- February) Roblox draws the messages itself: `handOver` then puts its window inside this panel, and the bar,
-- the frame and the NEWS tab stay. See docs/reference/chat.md.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ChatLog = require(Shared:WaitForChild("ChatLog"))
local HudLayout = require(Shared:WaitForChild("HudLayout"))
local PlayerTag = require(Shared:WaitForChild("PlayerTag"))

local Anim = require(script.Parent.Anim)
local ChatLine = require(script.Parent.ChatLine)
local HudParts = require(script.Parent.HudParts)
local KeyCap = require(script.Parent.KeyCap)
local Pixel = require(script.Parent.Pixel)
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
local ROOM = 100 -- the least "Say something" needs on the bar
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
local newsTab = false
local unread = 0
local said = -math.huge -- when a player last said something
local allowed = true -- this account may chat
local whisperTo: TextChannel? = nil
local native = false -- Roblox draws the messages itself
local token, holdToken = 0, 0
local onScreen = false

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

-- The bar stands beside Roblox's own buttons, whose number and real size change. Returns where it starts, how
-- wide it is, how big its button is, and whether the words and tabs fit beside that.
local function beside(layout: HudLayout.Layout): (number, number, number, boolean)
	local side = if layout.compact then 34 else 38
	local inset = GuiService.TopbarInset
	local left = math.max(layout.chat.left, (if inset and inset.Min.X > 0 then inset.Min.X else 64) / layout.factor + 4)
	local wide = layout.chat.left + layout.chat.width - left
	local fits = wide - side - 22 >= ROOM
	return left, if fits then wide else side + 16, side, fits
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

-- the menu tray's frame with a dark inside, so words read over anything
local function framed(parent: Instance, name: string): Frame
	local frame = Ui.clear({ Name = name, Parent = parent })
	Pixel.box({ Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6), ZIndex = 0, Parent = frame }, C.window, 3)
	HudParts.tray(frame, { Name = "Rim", Size = UDim2.fromScale(1, 1), ZIndex = 0 })
	Pixel.box({ Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -12), ZIndex = 1, Parent = frame }, C.window, 2)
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
	return native or (newsTab and awake())
end

local function makeRow(entry: ChatLog.Entry): Row
	local line = ChatLine.new(view.list, entry, entry.from and tags[entry.from], (at :: HudLayout.Layout).compact)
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

local function toBottom()
	view.stick = true
	view.more.Visible = false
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

-- shows what should show now: everything while awake, only what is fresh otherwise
local function settle()
	if not view then
		return
	end
	local all, now = awake(), os.clock()
	local wait = math.huge
	for _, row in rows do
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
	view.badge(if unread > 0 and not isOpen() then (if unread > 9 then "9+" else tostring(unread)) else nil)
end

-- A phone's keyboard covers the lower half of the screen: the panel ends above it, text box and all
local function panelHeight(): number
	local layout = at :: HudLayout.Layout
	local height = layout.chat.open
	if typing and UserInputService.OnScreenKeyboardVisible then
		local top = UserInputService.OnScreenKeyboardPosition.Y / layout.factor
		if top > 0 then
			height = math.clamp(top - layout.chat.bar - 6, 100, height)
		end
	end
	return if native then math.max(height, math.ceil(NATIVE / layout.factor)) else height
end

-- the size and look for open, pointed at, and playing
arrange = function()
	if not view then
		return
	end
	local layout = at :: HudLayout.Layout
	local chat, open = layout.chat, isOpen()
	if open then
		unread = 0
	end
	local roblox = native and open and not newsTab
	local wide = if native then math.max(chat.width, math.ceil(NATIVE / layout.factor) + 16) else chat.width
	view.panel.Visible = open
	view.panel.Size = UDim2.fromOffset(wide, panelHeight())
	local tabsAbove = open and not view.fits
	local top = 8 + (if tabsAbove then view.side + 4 else 0)
	view.tabs.Visible = open
	view.say.Visible = view.fits and not open
	view.input.Visible = not native and not newsTab
	if open then
		view.list.Parent = view.panel
		view.list.Position = UDim2.fromOffset(8, top)
		view.list.Size = UDim2.new(1, -16, 1, -top - (if view.input.Visible then view.foot + 12 else 8))
	else
		view.list.Parent = view.root
		view.list.Position = UDim2.fromOffset(chat.news.left, chat.news.top + 4)
		view.list.Size = UDim2.fromOffset(chat.news.width, chat.news.height - 4)
	end
	view.list.Visible = not roblox
	if view.window then
		view.window.Visible = roblox
		view.window.Position, view.window.Size = UDim2.fromOffset(8, top), UDim2.new(1, -16, 1, -top - 8)
	end
	view.list.ScrollBarThickness = if awake() then 5 else 0
	view.list.ScrollingEnabled = awake()
	view.bubble.Visible, view.shut.Visible = not open, open
	view.setButton(open)
	view.setTabs()
	if view.wasOpen ~= open then
		view.wasOpen = open
		if open then
			Anim.slide(view.panel, Vector2.new(0, -18))
		end
		Chat.onOpen(open)
	end
	if not awake() then
		wanted = PAGE
	end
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
			view.more.Visible = true
		end
	end
	if mine then
		view.stick = true
	end
	arrange()
	row = rows[entry.id]
	if row and not Anim.reduced() then
		Anim.punch(row.line.root, 1.03)
	end
end

local notes = 0
local function system(kind: string, rich: string)
	notes += 1
	add(`note{notes}`, { at = os.clock(), kind = "system", news = kind, text = rich })
end

-- a line only this player sees; `text` may carry colors, so never put a player's own words in it unescaped
function Chat.note(text: string)
	system("tip", text)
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
		made.BackgroundColor3 = C.window
		made.BackgroundTransparency = 0.3
		made.Visible = false
		made.ZIndex = 2
		made.Target = general()
		return made
	end)
	if ok then
		native = true
		window.Parent = view.panel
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
			add(message.MessageId, { at = os.clock(), kind = "system", news = "tip", text = text })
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
	-- a message begun and left shows on the bar, so it is not forgotten
	view.sayWords.Text = if view.box.Text ~= "" then view.box.Text elseif view.short then string.gsub(words, " .*$", "...") else words
	view.sayWords.TextColor3 = if view.box.Text ~= "" then C.text else color
	if view.cap then
		view.cap.Visible = allowed and view.box.Text == ""
	end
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

-- a private message to one player, through Roblox's own whisper command
function Chat.whisper(player: Player)
	Chat.focus(`/w @{player.Name} `)
end

-- building ------------------------------------------------------------------------------

function Chat.make(parent: Frame, layout: HudLayout.Layout)
	at, holder = layout, parent
	rows, wanted, typing, pointing, holding = {}, PAGE, false, false, false
	local chat, small = layout.chat, layout.compact
	-- an open panel lies over whatever is under it
	local root = Ui.clear({ Name = "Chat", Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = parent })
	local left, wide, side, fits = beside(layout)
	local mine: any

	-- the bar
	local tall = side + 14
	local bar = framed(root, "Bar")
	bar.Position, bar.Size, bar.ZIndex = UDim2.fromOffset(left, math.max(2, math.floor((chat.bar - tall) / 2))), UDim2.fromOffset(wide, tall), 3
	local toggle, body = Anim.tile({ Name = "ChatButton", AnchorPoint = Vector2.new(0.5, 0.5), Selectable = false,
		Position = UDim2.fromOffset(8 + side / 2, tall / 2), Size = UDim2.fromOffset(side, side), ZIndex = 4, Parent = bar },
		{ hover = 1.08, press = 0.9 })
	body.BackgroundTransparency = 1
	if small then
		Ui.reach(toggle, body, HudLayout.reach(layout), HudLayout.reach(layout))
	end
	local _, lip = Pixel.box({ Size = UDim2.fromScale(1, 1), Parent = body }, Theme.Faces.violet[3], 3)
	local _, face = Pixel.box({ Size = UDim2.new(1, 0, 1, -4), Parent = body }, Theme.Faces.violet[1], 3)
	local picture = bubble(body, side - 10)
	local shut = Ui.text({ Name = "Shut", Size = UDim2.new(1, 0, 1, -4), FontFace = Theme.Fonts.button, TextSize = side - 12, Text = "X", Visible = false,
		ZIndex = 3, Parent = body })
	Theme.outline(shut, nil, 0.12)

	-- playing: the way in, drawn as the text box it opens
	local say, setSay = Pixel.box({ Name = "Say", Position = UDim2.fromOffset(side + 14, 8), Size = UDim2.new(1, -side - 22, 1, -16), ZIndex = 3,
		Parent = bar }, C.well, 3)
	local short = small or wide < 250
	local sayWords = Ui.text({ Name = "Hint", Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, if short then -16 else -54, 1, 0), TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd, FontFace = Theme.Fonts.body, TextSize = if small then 18 else 20, TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 4, Parent = say })
	local sayButton = Ui.make("TextButton", { Name = "SayButton", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, AutoButtonColor = false,
		Selectable = false, Text = "", ZIndex = 6, Parent = say })
	local cap: GuiObject? = nil
	if not short and not UserInputService.TouchEnabled then
		local key = KeyCap.new({ parent = say, text = "/", size = 34, anchor = Vector2.new(1, 0.5), position = UDim2.new(1, -5, 0.5, 0),
			zIndex = 4, accent = Theme.Faces.violet[3] })
		key.bind({ Enum.KeyCode.Slash })
		cap = key.root
	end

	-- open: messages, and the text box under them
	local panel = framed(root, "Panel")
	panel.Position, panel.Visible, panel.Active, panel.ZIndex = UDim2.fromOffset(chat.left, chat.bar), false, true, 2
	local list = Ui.make("ScrollingFrame", { Name = "Messages",
		BackgroundTransparency = 1, BorderSizePixel = 0, Active = false, Selectable = false, ScrollBarThickness = 0, ScrollBarImageColor3 = Theme.Faces.violet[2],
		ScrollingDirection = Enum.ScrollingDirection.Y, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 2, Parent = root })
	Ui.make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2), Parent = list })

	local foot = if small then math.max(36, HudLayout.reach(layout)) else 38
	local input = Ui.clear({ Name = "Input", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -8), Size = UDim2.new(1, -16, 0, foot), ZIndex = 3,
		Parent = panel })
	local sendWide = if small then 58 else 64
	local well, setWell = Pixel.box({ Name = "Well", Size = UDim2.new(1, -sendWide - 6, 1, 0), ZIndex = 2, Parent = input }, C.well, 3)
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
	local more = Ui.button({ parent = panel, face = "cyan", text = "NEW", size = UDim2.fromOffset(72, 32), anchor = Vector2.new(0.5, 1),
		position = UDim2.new(0.5, 0, 1, -foot - 18), textSize = 17, glow = false }, function()
		if view == mine then
			toBottom()
		end
	end)
	more.root.Name, more.root.Visible, more.root.ZIndex = "More", false, 5

	-- the tabs: on the bar, or on top of the messages where the bar has no room
	local tabs = Ui.clear({ Name = "Tabs", Visible = false, ZIndex = 4, Parent = if fits then bar else panel })
	tabs.Position = if fits then UDim2.fromOffset(side + 14, 8) else UDim2.fromOffset(8, 8)
	tabs.Size = if fits then UDim2.new(1, -side - 22, 1, -16) else UDim2.new(1, -16, 0, side)
	local tabWide = math.floor(((if fits then wide - side - 22 else chat.width - 16) - 6) / 2)
	local function tab(name: string, text: string, x: number, news: boolean): Ui.Button
		local button = Ui.button({ parent = tabs, face = "grey", text = text, size = UDim2.fromOffset(tabWide, side - 2), position = UDim2.fromOffset(x, 0),
			textSize = if small then 17 else 20, glow = false }, function()
			if newsTab ~= news and view == mine then
				newsTab = news
				mine.stick, wanted = true, PAGE
				if typing then
					pinned = true -- the box goes away with its page
					box:ReleaseFocus(false)
				end
				arrange()
			end
		end)
		button.root.Name = name
		return button
	end
	local chatTab, newsTab_ = tab("ChatTab", "CHAT", 0, false), tab("NewsTab", "NEWS", tabWide + 6, true)

	view = { root = root, panel = panel, list = list, box = box, cap = cap, input = input, foot = foot, side = side, fits = fits, short = short,
		tabs = tabs, say = say, sayWords = sayWords, more = more.root, bubble = picture, shut = shut, stick = true, wasOpen = false, left = left, wide = wide,
		badge = Ui.badge(toggle, if small then 20 else 22, UDim2.fromScale(0.95, 0.08)),
		setButton = function(open: boolean)
			local colors = Theme.Faces[if open then "red" else "violet"]
			lip(colors[3])
			face(colors[1])
			setWell(if typing then C.card else C.well)
		end,
		setTabs = function()
			chatTab.setFace(if newsTab then "grey" else "violet")
			newsTab_.setFace(if newsTab then "yellow" else "grey")
		end }
	mine = view

	list:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		local canvas, window = list.AbsoluteCanvasSize, list.AbsoluteSize
		if view ~= mine or not canvas or not window or not awake() then
			return
		end
		mine.stick = list.CanvasPosition.Y + window.Y >= canvas.Y - NEAR
		if mine.stick then
			more.root.Visible = false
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
		for _, part in { list, bar } do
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
		sayButton.MouseEnter:Connect(function()
			setSay(C.card)
		end)
		sayButton.MouseLeave:Connect(function()
			setSay(C.well)
		end)
	end
	sayButton.Activated:Connect(function()
		Ui.onPress()
		if UserInputService.TouchEnabled then
			pinned = true -- a phone has no key to come back with, so it stays until the X
		end
		if allowed or Chat.hold then
			Chat.focus()
		else
			pinned = true
			arrange()
		end
	end)
	toggle.Activated:Connect(function()
		Ui.onPress()
		pinned = not isOpen()
		if not pinned then
			holding = false
			if typing then
				box:ReleaseFocus(false)
				holding = false
			end
		end
		mine.stick = true
		arrange()
	end)
	box:GetPropertyChangedSignal("Text"):Connect(hint)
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
	if not old or not view or not holder or not holder.Parent then
		return
	end
	local a, b = old.chat, layout.chat
	local left, wide = beside(layout)
	if view.left ~= left or view.wide ~= wide or old.factor ~= layout.factor or a.width ~= b.width or a.open ~= b.open
		or a.news.height ~= b.news.height or a.news.top ~= b.news.top then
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
	if not on and view then
		pinned, pointing = false, false
		if typing then
			view.box:ReleaseFocus(false)
		end
		holding = false
		arrange()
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
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(function()
		if at then
			Chat.fit(at)
		end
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
		end
	end)
end

return Chat
