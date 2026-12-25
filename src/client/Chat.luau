-- The chat, top left: a see-through bar behind Roblox's own button that crumbles into blocks, the text box
-- in it, and what people say under it. The newest message is on top and older ones move down.
--
-- While playing, a message fades a few seconds after it came. Pointing at the chat brings them back; "/",
-- the text box or the bubble button opens it over the menu tray, and scrolling down goes back to the start.
--
-- Only the look is ours. Roblox's TextChatService sends, filters, mutes, blocks and delivers every message,
-- as its rules demand, and nothing here may pass words between players in another way. From May 2027 (perhaps
-- February) Roblox draws the messages itself: `handOver` then puts its window inside this frame. See docs/reference/chat.md.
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
local KeyCap = require(script.Parent.KeyCap)
local Pixel = require(script.Parent.Pixel)
local Settings = require(script.Parent.Settings)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Chat = {}

local STAY = 7 -- seconds a new message stays while playing
local LINGER = 1.2 -- after the pointer leaves
local FADE = 0.35
local PAGE = 30 -- messages drawn at a time; scrolling down draws the next ones
local BLOCK = 8
local CLEAR, OPEN_CLEAR = 0.4, 0.2 -- how see-through it is while playing and open

type Row = { root: Frame, head: Frame, label: TextLabel, entry: ChatLog.Entry, shown: boolean, cut: boolean? }

local log = ChatLog.new()
local tags: { [number]: PlayerTag.Info } = {} -- by UserId, so a name stays when its player has left
local rows: { [string]: Row } = {}
local raised = 0 -- studs that the bubbles over heads sit higher
local bubbles: any = nil -- Roblox's settings for them
local drawn = 0 -- how many of the newest messages have a row
local view: any = nil
local at: HudLayout.Layout? = nil
local holder: Frame? = nil
local draft = ""
local pinned = false -- opened with the button
local typing, pointing = false, false
local unread = 0
local allowed = true -- this account may chat
local whisperTo: TextChannel? = nil
local native = false -- Roblox draws the messages itself
local token = 0
local onScreen = false

-- the play screen sets this: the open chat lies over the menu tray, which steps aside
Chat.onOpen = function(_open: boolean) end

-- Set for the owner alone (server/OwnerKit): gets every line before it is sent, and whether "/" opened the box.
-- Returning true keeps the line on this screen. A line it takes is never given to Roblox at all.
Chat.hold = nil :: ((text: string, slash: boolean) -> boolean)?
local slashed = false -- the box was opened with the "/" key
local private = false -- the owner's /adminchat: nothing typed is sent

local function isOpen(): boolean
	return pinned or typing
end

local function awake(): boolean
	return isOpen() or pointing
end

local function general(): TextChannel?
	local channels = TextChatService:FindFirstChild("TextChannels")
	return channels and channels:FindFirstChild("RBXGeneral") :: TextChannel?
end

-- The bar shares its line with Roblox's own buttons, whose number and real size change. Returns where they
-- end, and how far everything moves down when the text box has to go on a line of its own under them.
local ROOM = 90 -- the least a text box can do with
local function beside(layout: HudLayout.Layout): (number, number, number)
	local small = layout.compact
	local box = math.min(layout.chat.bar - 16, if small then 34 else 38)
	local inset = GuiService.TopbarInset
	local taken = (if inset and inset.Min.X > 0 then inset.Min.X else 64) / layout.factor + 6
	local tight = layout.chat.width - taken - box - 22 < ROOM
	return taken, box, if tight then box + 10 else 0
end

-- the bar ---------------------------------------------------------------------------

-- the same speckle every time, so the edge does not change when the HUD is rebuilt
local function speck(x: number, y: number): number
	local n = math.sin(x * 12.9898 + y * 78.233) * 43758.5453
	return n - math.floor(n)
end

-- Rows of blocks under `top` that thin out downward: the pixelated edge. Neighbours are one frame.
local function crumble(parent: Instance, width: number, top: number, chances: { number }, color: Color3, clear: number): { Frame }
	local bits = {}
	local across = math.floor(width / BLOCK)
	for row, chance in chances do
		local from: number? = nil
		for x = 0, across do
			local on = x < across and speck(x, row) < chance
			if on and not from then
				from = x
			elseif from and not on then
				table.insert(bits, Ui.box({ Name = "Bit", Position = UDim2.fromOffset(from * BLOCK, top + (row - 1) * BLOCK),
					Size = UDim2.fromOffset((x - from) * BLOCK, BLOCK), BackgroundColor3 = color, BackgroundTransparency = clear,
					Parent = parent }))
				from = nil
			end
		end
	end
	return bits
end

-- a few blocks of the edge light up in the sender's color
local function twinkle(color: Color3)
	if Anim.reduced() or Settings.on("calm") then
		return
	end
	for i, bit in view.bits do
		if speck(i, log.seq) < 0.3 then
			bit.BackgroundColor3, bit.BackgroundTransparency = color, 0.15
			Anim.tween(bit, 0.9, { BackgroundColor3 = C.window, BackgroundTransparency = view.clear })
		end
	end
end

local function bubble(parent: Instance, size: number)
	local unit = math.floor(size / 9)
	local art = Ui.clear({ Name = "Bubble", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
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
end

-- messages ----------------------------------------------------------------------------

-- the leaderboard's card of one player
local function playerCard(): any
	local card = script.Parent:FindFirstChild("PlayerCard")
	return card and require(card) :: any
end

local function sizes(): (number, number, number)
	local small = (at :: HudLayout.Layout).compact
	return if small then 13 else 17, if small then 14 else 18, if small then 10 else 12
end

local function makeRow(entry: ChatLog.Entry): Row
	local words, headHeight, tagSize = sizes()
	local root = Ui.box({ Name = "Message", LayoutOrder = -entry.seq, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = C.window, BackgroundTransparency = 0.6, Parent = view.list })
	Ui.make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Parent = root })
	Ui.make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 1),
		PaddingBottom = UDim.new(0, if headHeight < 18 then 1 else 3), Parent = root })
	local head = Ui.clear({ Name = "Head", Size = UDim2.new(1, 0, 0, headHeight + (if headHeight < 18 then 0 else 2)), LayoutOrder = 1, Visible = false, Parent = root })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 4), Parent = head })
	local info = entry.from and tags[entry.from]
	if info then
		-- two blocks in the color of their Arcade
		local pip = Ui.clear({ Name = "Pip", Size = UDim2.fromOffset(5, headHeight - 4), LayoutOrder = 1, Parent = head })
		Ui.box({ Size = UDim2.new(1, 0, 0.5, -1), BackgroundColor3 = info.color, Parent = pip })
		Ui.box({ Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0.5, 0), BackgroundColor3 = info.color:Lerp(C.ink, 0.35), Parent = pip })
		for i, spec in PlayerTag.specs(info, true) do
			local tag = Tag.new(head, spec, tagSize, headHeight)
			tag.LayoutOrder = 1 + i
		end
		local name = Ui.make("TextButton", { Name = "PlayerName", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1),
			BackgroundTransparency = 1, AutoButtonColor = false, Selectable = false, RichText = true, Text = PlayerTag.rich(info), TextColor3 = C.text,
			FontFace = Theme.Fonts.name, TextSize = words, LayoutOrder = 20, Parent = head })
		Theme.outline(name, nil, 0.12)
		name.MouseEnter:Connect(function()
			name.Text = `<u>{PlayerTag.rich(info)}</u>`
		end)
		name.MouseLeave:Connect(function()
			name.Text = PlayerTag.rich(info)
		end)
		name.Activated:Connect(function()
			local card = playerCard()
			if card then
				card.open(info.userId)
			end
		end)
		if entry.kind == "whisper" then
			Ui.text({ Name = "Private", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), Text = "PRIVATE", TextWrapped = false,
				FontFace = Theme.Fonts.hint, TextSize = tagSize, TextColor3 = C.pink, LayoutOrder = 21, Parent = head })
		end
	end
	local label = Ui.text({ Name = "Words", Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2,
		FontFace = Theme.Fonts.body, TextSize = words, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true,
		-- players' words are never rich text, so nobody can color or resize them
		RichText = entry.kind == "system", Parent = root })
	Theme.outline(label, nil, 0.1)
	return { root = root, head = head, label = label, entry = entry, shown = true }
end

local function paint(row: Row)
	local entry = row.entry
	row.label.Text = entry.text
	row.label.TextColor3 = if entry.failed then C.red elseif entry.kind == "system" then C.muted
		elseif entry.kind == "whisper" then C.pink:Lerp(C.text, 0.6) elseif entry.sending then C.muted else C.text
end

-- the name shows over the newest message of each run
local function heads()
	local newer: ChatLog.Entry? = nil
	for i = 1, drawn do
		local entry = ChatLog.newest(log, i)
		local row = entry and rows[entry.id]
		if entry and row then
			row.head.Visible = entry.from ~= nil and not ChatLog.joined(newer, entry)
		end
		newer = entry
	end
end

local function show(row: Row, on: boolean, seconds: number)
	if row.shown == on then
		return
	end
	row.shown = on
	if on then
		row.root.Visible = true
	end
	Anim.fade(row.root, on, seconds)
	if not on then
		-- a faded name must not catch a click meant for the world
		task.delay(seconds, function()
			if not row.shown and row.root.Parent then
				row.root.Visible = false
			end
		end)
	end
end

local function drawTo(count: number)
	count = math.min(count, #log.entries)
	while drawn < count do
		drawn += 1
		local entry = ChatLog.newest(log, drawn) :: ChatLog.Entry
		if not rows[entry.id] then
			local row = makeRow(entry)
			rows[entry.id] = row
			paint(row)
		end
	end
	heads()
end

local function trim()
	while drawn > PAGE do
		local entry = ChatLog.newest(log, drawn) :: ChatLog.Entry
		local row = rows[entry.id]
		if row then
			row.root:Destroy()
			rows[entry.id] = nil
		end
		drawn -= 1
	end
end

-- while playing, a message that only half fits is left out
local function whole()
	if awake() or not view then
		return
	end
	local list = view.list
	local bottom = list.AbsolutePosition.Y + list.AbsoluteSize.Y + 1
	for _, row in rows do
		if row.shown then
			local top = row.root.AbsolutePosition.Y
			-- newer ones only push it further down, so it stays out until the chat is opened or pointed at
			row.cut = row.cut or (top + row.root.AbsoluteSize.Y > bottom and row.entry.seq ~= log.seq)
			row.root.Visible = not row.cut
		end
	end
end

-- shows what should show now: everything while awake, only what is fresh otherwise
local function settle()
	if not view or native then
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
			row.root.Visible = not row.cut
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
	view.badge(if unread > 0 and not isOpen() and (at :: HudLayout.Layout).compact then (if unread > 9 then "9+" else tostring(unread)) else nil)
end

-- the size and backing for open, pointed at, and playing
local function arrange()
	if not view then
		return
	end
	local chat = (at :: HudLayout.Layout).chat
	local open = isOpen()
	local left, top, width, height = chat.news.left, chat.news.top, chat.news.width, chat.news.height
	if open then
		left, top, width, height = 0, chat.bar, chat.width, chat.open
		unread = 0
	end
	local small = (at :: HudLayout.Layout).compact
	if open or not small then
		top += view.drop
		height -= view.drop
	end
	-- on a phone the menu tray is where the second line goes, so it is there only while open
	local second = view.drop == 0 or not small or open
	view.well.Visible = second and not native
	for _, piece in view.second do
		piece.Visible = second
	end
	for _, bit in view.bits do
		bit.Visible = second
	end
	view.area.Position, view.area.Size = UDim2.fromOffset(left, top), UDim2.fromOffset(width, height)
	view.back.Visible = open
	-- clear of the bar's crumbling edge, which a phone's messages only meet while open
	local gap = if not (at :: HudLayout.Layout).compact then 10 elseif open then 18 else 2
	view.list.Position, view.list.Size = UDim2.fromOffset(6, gap), UDim2.new(1, -12, 1, -gap - (if open then 4 else 0))
	Chat.onOpen(open)
	view.list.ScrollBarThickness = if awake() then 4 else 0
	view.list.ScrollingEnabled = awake()
	view.setWell(if typing then C.card else C.well)
	for _, piece in view.solid do
		Anim.tween(piece, 0.15, { BackgroundTransparency = if open then OPEN_CLEAR else CLEAR })
	end
	if not awake() then
		view.list.CanvasPosition = Vector2.zero
		trim()
	end
	badge()
	settle()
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

-- newest first, so something said while reading further down must not push the page away
local function keepPlace(change: () -> ())
	local list = view.list
	local before, spot = view.stack.AbsoluteContentSize, list.CanvasPosition
	change()
	if before and spot.Y > 4 then
		task.defer(function()
			if list.Parent and awake() then
				list.CanvasPosition = spot + Vector2.new(0, view.stack.AbsoluteContentSize.Y - before.Y)
			end
		end)
	end
end

local function add(id: string, new: any)
	local entry, isNew = ChatLog.put(log, id, new)
	if not view then
		return
	end
	local row = rows[id]
	if row then
		paint(row)
	elseif isNew then
		keepPlace(function()
			drawn += 1
			row = makeRow(entry)
			rows[id] = row :: Row
			paint(row :: Row)
			heads()
		end)
		local info = entry.from and tags[entry.from]
		twinkle(if info then info.color else C.blue)
		if not Anim.reduced() then
			Anim.punch((row :: Row).root, 1.04)
		end
		if entry.from and entry.from ~= Players.LocalPlayer.UserId then
			unread += 1
		end
		if not awake() then
			trim()
		end
		arrange()
	end
end

local notes = 0
-- a line only this player sees
function Chat.note(text: string)
	notes += 1
	add(`note{notes}`, { at = os.clock(), kind = "system", text = text })
end

-- From the day Roblox stops giving scripts the words, its own window goes in our frame, input bar and all.
local function handOver()
	if native then
		return
	end
	local ok, window = pcall(function()
		local made = Instance.new("TextChannelWindow" :: any) :: any
		made.Target = general()
		made.UseDefaultFont = false
		made.FontFace = Theme.Fonts.body
		made.BackgroundColor3 = C.window
		made.BackgroundTransparency = 0.45
		made.Size = UDim2.fromScale(1, 1)
		return made
	end)
	if ok then
		native = true
		view.list.Visible, view.well.Visible = false, false
		window.Parent = view.area
	end
end

local function received(message: any)
	local source = message.TextSource
	local status = message.Status and message.Status.Name or "Success"
	local text = message.Text
	if source and text == "" and status == "Success" then
		handOver()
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
	local private = channel ~= nil and string.find(channel.Name, "^RBXWhisper") ~= nil
	local problem = ChatLog.problem(status)
	add(message.MessageId, { at = os.clock(), kind = if private then "whisper" else "player", from = source.UserId, text = ChatLog.plain(text),
		sending = status == "Sending", failed = problem ~= nil })
	if problem and source.UserId == Players.LocalPlayer.UserId then
		Chat.note(problem)
	end
end

-- the text box --------------------------------------------------------------------------

local function hint()
	if not view then
		return
	end
	local small = (at :: HudLayout.Layout).compact
	view.box.TextEditable = allowed or Chat.hold ~= nil
	local short = small or view.well.Size.X.Offset < 190
	view.box.PlaceholderText = if private then (if short then "Only you" else "Only you see this...")
		elseif not allowed then (if short then "Chat is off" else "Chat is off for you")
		elseif whisperTo then (if short then "Private..." else "Private message...")
		elseif short then "Chat" else "Say something..."
	view.box.PlaceholderColor3 = if whisperTo or private then C.pink else C.muted
	if view.cap then
		view.cap.Visible = allowed and not typing and view.box.Text == ""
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
		Chat.note("Chat is still loading. Try again in a moment.")
		return
	end
	local ok = pcall(function()
		channel:SendAsync(line)
	end)
	if not ok then
		Chat.note("That message was not sent.")
	end
end

-- Opens the chat ready to type, with `start` already in the box
function Chat.focus(start: string?)
	if not view or not onScreen or native or not (allowed or Chat.hold) then
		return
	end
	if start then
		view.box.Text = start
	end
	view.well.Visible = true -- a hidden box takes no focus
	view.box:CaptureFocus()
end

-- a private message to one player, through Roblox's own whisper command
function Chat.whisper(player: Player)
	Chat.focus(`/w @{player.Name} `)
end

-- building ------------------------------------------------------------------------------

function Chat.make(parent: Frame, layout: HudLayout.Layout)
	at, holder = layout, parent
	rows, drawn, native, typing, pointing = {}, 0, false, false, false
	local chat, small = layout.chat, layout.compact
	local clear = CLEAR
	-- over the menu tray while open
	local root = Ui.clear({ Name = "Chat", Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = parent })

	-- the bar: solid at the left edge, crumbling to the right and downward
	local strip = Ui.clear({ Name = "Bar", Size = UDim2.fromOffset(chat.width, chat.bar), ZIndex = 2, Parent = root })
	local solid = {}
	local taken, boxHeight, drop = beside(layout)
	local deep = chat.bar + drop
	local lines = math.floor(deep / BLOCK)
	local second = {} -- the lines under Roblox's buttons
	for i = 1, lines do
		local short = math.floor(speck(i, 40) * 4) * BLOCK
		local top = (i - 1) * BLOCK
		local line = Ui.box({ Name = "Line", Position = UDim2.fromOffset(0, top),
			Size = UDim2.fromOffset(chat.width - short, if i == lines then deep - top else BLOCK), BackgroundColor3 = C.window,
			BackgroundTransparency = clear, Parent = strip })
		table.insert(solid, line)
		if top >= chat.bar then
			table.insert(second, line)
		end
	end
	local bits = crumble(strip, chat.width - BLOCK * 2, deep, if small then { 0.6, 0.25 } else { 0.7, 0.35 }, C.window, clear)
	-- loose lighter blocks, so the whole bar reads as pixels and not as a grey strip
	for i, color in { Theme.Faces.violet[1], C.blue, C.pink } do
		for x = 0, math.floor(chat.width / BLOCK) - 4 do
			for y = 0, math.floor(chat.bar / BLOCK) do
				if speck(x + i * 31, y + i * 17) < 0.05 then
					Ui.box({ Name = "Fleck", Position = UDim2.fromOffset(x * BLOCK, y * BLOCK), Size = UDim2.fromOffset(BLOCK, BLOCK),
						BackgroundColor3 = color, BackgroundTransparency = 0.62, Parent = strip })
				end
			end
		end
	end

	-- the text box starts after whatever Roblox has at the left of its bar
	local side = boxHeight
	local well, setWell = Pixel.box({ Name = "Well", ZIndex = 2, Parent = strip }, C.well, 3)
	if drop > 0 then
		well.Position = UDim2.fromOffset(8, chat.bar)
		well.Size = UDim2.fromOffset(chat.width - 16 - (if small then 0 else side + 14), boxHeight)
	else
		well.Position = UDim2.fromOffset(taken, math.floor((chat.bar - boxHeight) / 2))
		well.Size = UDim2.fromOffset(chat.width - taken - side - 22, boxHeight)
	end
	local box = Ui.make("TextBox", { Name = "TextBox", Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0),
		BackgroundTransparency = 1, ClearTextOnFocus = false, TextWrapped = false, MultiLine = false, ClipsDescendants = true, FontFace = Theme.Fonts.body,
		TextSize = if small then 14 else 17, TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left, Text = draft, ZIndex = 4,
		Parent = well })
	local cap: GuiObject? = nil
	if not small and not UserInputService.TouchEnabled then
		local key = KeyCap.new({ parent = well, text = "/", size = 34, anchor = Vector2.new(1, 0.5), position = UDim2.new(1, -7, 0.5, 0),
			zIndex = 4, accent = Theme.Faces.violet[3] })
		key.bind({ Enum.KeyCode.Slash })
		cap = key.root
	end
	-- the button ends the text box's line; on a phone without room it stays up, next to Roblox's
	local buttonX, buttonY = chat.width - 12, math.floor(chat.bar / 2)
	if drop > 0 and small then
		buttonX = math.max(buttonX, taken + side)
	elseif drop > 0 then
		buttonY = chat.bar + math.floor(boxHeight / 2)
	end
	local toggle, body = Anim.tile({ Name = "ChatButton", AnchorPoint = Vector2.new(1, 0.5), Selectable = false,
		Position = UDim2.fromOffset(buttonX, buttonY), Size = UDim2.fromOffset(side, side), ZIndex = 3, Parent = strip },
		{ hover = 1.08, press = 0.9 })
	body.BackgroundTransparency = 1
	Pixel.box({ Size = UDim2.fromScale(1, 1), Parent = body }, Theme.Faces.violet[3], 3)
	Pixel.box({ Size = UDim2.new(1, 0, 1, -4), Parent = body }, Theme.Faces.violet[1], 3)
	bubble(body, side - 8)

	-- what people say
	local area = Ui.clear({ Name = "Area", Parent = root })
	local back = Ui.clear({ Name = "Back", Size = UDim2.fromScale(1, 1), Active = true, Visible = false, Parent = area })
	Ui.box({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.window, BackgroundTransparency = OPEN_CLEAR, Parent = back })
	local under = Ui.clear({ Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 0), Parent = back })
	crumble(under, chat.width, 0, if small then { 0.6, 0.25 } else { 0.8, 0.5, 0.25 }, C.window, OPEN_CLEAR)
	local list = Ui.make("ScrollingFrame", { Name = "Messages",
		BackgroundTransparency = 1, BorderSizePixel = 0, Active = false, Selectable = false, ScrollBarThickness = 0, ScrollBarImageColor3 = Theme.Faces.violet[1],
		ScrollingDirection = Enum.ScrollingDirection.Y, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 2, Parent = area })
	local stack = Ui.make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2), Parent = list })

	view = { root = root, area = area, back = back, list = list, stack = stack, well = well, setWell = setWell, box = box, cap = cap,
		bits = bits, solid = solid, clear = clear, badge = Ui.badge(toggle, if small then 18 else 20, UDim2.fromScale(0.95, 0.08)), drop = drop, second = second, taken = taken }
	local mine = view

	list:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		local left = stack.AbsoluteContentSize
		if view == mine and left and awake() and list.CanvasPosition.Y + list.AbsoluteSize.Y > left.Y - 80 then
			drawTo(drawn + PAGE)
		end
	end)
	-- a finger resting where the messages go is steering, not reading
	if not UserInputService.TouchEnabled then
		for _, part in { area, strip } do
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
	toggle.Activated:Connect(function()
		Ui.onPress()
		pinned = not isOpen()
		if not pinned and typing then
			box:ReleaseFocus(false)
		end
		arrange()
	end)
	box.Focused:Connect(function()
		typing = true
		hint()
		arrange()
	end)
	box.FocusLost:Connect(function(entered: boolean)
		local text = box.Text
		if entered then
			box.Text, draft = "", ""
		else
			draft = text
		end
		typing = false
		local slash = slashed
		slashed = false
		hint()
		arrange()
		if entered then
			submit(text, slash)
			if view == mine then
				hint()
			end
		end
	end)
	hint()
	drawTo(PAGE)
	arrange()
	-- old messages do not flash up again when the screen is rebuilt
	for _, row in rows do
		if not row.shown then
			row.root.Visible = false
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
	if view.taken ~= beside(layout) or old.factor ~= layout.factor or a.width ~= b.width or a.open ~= b.open or a.news.height ~= b.news.height or a.news.top ~= b.news.top then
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
	TextChatService.MessageReceived:Connect(received)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(function()
		if at then
			Chat.fit(at)
		end
	end)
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
