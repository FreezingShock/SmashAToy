-- A player's card: who they are, how far they have come, and what you can do with them. Opened from the
-- leaderboard and the chat with PlayerCard.open(userId); `tip` is the short version for a hover.
--
-- Friend, block and invite are Roblox's own prompts and "view avatar" is its own window, so nothing
-- happens without the player saying yes to Roblox. A game may not open Roblox's report window (there is
-- no call for it), so REPORT says how to get there instead of pretending to send one.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HudLayout = require(Shared:WaitForChild("HudLayout"))
local PlayerTag = require(Shared:WaitForChild("PlayerTag"))
local Rarity = require(Shared:WaitForChild("Rarity"))

local Controls = require(script.Parent.Controls)
local AvatarStage = require(script.Parent.AvatarStage)
local Icons = require(script.Parent.Icons)
local Pixel = require(script.Parent.Pixel)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local TooltipCard = require(script.Parent.TooltipCard)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local PlayerCard = {}

-- the play screen sets this: puts the card on screen
PlayerCard.show = function(_userId: number) end
-- the chat sets this: starts a private message. Without it there is no MESSAGE button
PlayerCard.onMessage = nil :: ((Player) -> ())?

type Stat = { icon: string, name: string, value: string, color: Color3? }

function PlayerCard.open(userId: number)
	if Players:GetPlayerByUserId(userId) then
		PlayerCard.show(userId)
	end
end

-- a color light enough for words on a dark back
function PlayerCard.light(color: Color3): Color3
	return color:Lerp(C.text, 0.3)
end

-- Their face in a block-cut frame of their Arcade's color. The first letter of the name stands in until
-- Roblox's picture has loaded. Returns the frame and what fills it for another player.
function PlayerCard.portrait(parent: Instance, size: number, picture: string): (Frame, (PlayerTag.Info) -> ())
	local block = if size >= 80 then 4 else 2
	local root = Ui.clear({ Name = "Portrait", Size = UDim2.fromOffset(size, size), Parent = parent })
	Pixel.box({ Size = UDim2.fromScale(1, 1), Parent = root }, C.ink, block)
	local _, rim = Pixel.box({ Position = UDim2.fromOffset(block, block), Size = UDim2.new(1, -block * 2, 1, -block * 2), Parent = root },
		C.edge, block)
	local back = Ui.box({ Name = "Back", Position = UDim2.fromOffset(block * 2, block * 2), Size = UDim2.new(1, -block * 4, 1, -block * 4),
		ZIndex = 2, ClipsDescendants = true, Parent = root }, 0)
	local letter = Ui.text({ Name = "Letter", Size = UDim2.fromScale(1, 1), TextSize = math.floor(size * 0.5), Text = "", ZIndex = 2, Parent = back })
	Theme.outline(letter, nil, 0.12)
	-- shown whole: Roblox frames most heads to the edge, hat included, and a few from far away, so no one crop
	-- fits. AvatarStage.head frames each by its own size.
	local image = Ui.make("ImageLabel", { Name = "Face", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3, Parent = back })
	local function loaded()
		letter.Visible = not image.IsLoaded
	end
	image:GetPropertyChangedSignal("IsLoaded"):Connect(loaded)
	return root, function(info)
		rim(info.color)
		back.BackgroundColor3 = info.color:Lerp(C.window, 0.62)
		letter.Text = string.upper(string.match(info.name, utf8.charpattern) or "?")
		-- Studio's test players have ids below zero, and no picture
		image.Image = if info.userId > 0 then `rbxthumb://type={picture}&id={info.userId}&w=150&h=150` else ""
		loaded()
	end
end

-- Room in a portrait for a 3D one. The flat picture holds the place, in the second frame, until it is there.
function PlayerCard.stage(portrait: Frame): (Frame, Frame)
	local back = portrait:FindFirstChild("Back") :: Frame
	local flat = Ui.clear({ Name = "Flat", Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = back })
	for _, name in { "Letter", "Face" } do
		(back:FindFirstChild(name) :: GuiObject).Parent = flat
	end
	return back, flat
end

local function stats(player: Player, info: PlayerTag.Info): { Stat }
	local rarity = Rarity.Order[player:GetAttribute("Tier") or 1] or Rarity.Order[1]
	return {
		{ icon = "star", name = "Rebirths", value = Ui.number(info.rebirth) },
		{ icon = "coins", name = "Coins", value = Ui.number(player:GetAttribute("Coins") or 0), color = C.gold },
		{ icon = "toys", name = "Toys found", value = Ui.number(player:GetAttribute("Found") or 0) },
		{ icon = "machine", name = "Best machine", value = rarity, color = Tag.rarity(rarity).color:Lerp(C.text, 0.35) },
	}
end

-- where they are now, in words and that place's color
function PlayerCard.whereabouts(info: PlayerTag.Info): (string, Color3)
	if not info.at then
		return "Joining...", C.muted
	end
	local name, color = PlayerTag.place(info.at)
	return name, PlayerCard.light(color)
end

-- what hovering a player says
function PlayerCard.tip(player: Player): TooltipCard.Tip?
	if not player.Parent then
		return nil
	end
	local info = PlayerTag.of(player)
	local where, color = PlayerCard.whereabouts(info)
	local rows: { TooltipCard.Row } = { { icon = "map", name = "Is in", value = where, color = color } }
	if info.room then
		local home, homeColor = PlayerTag.place(info.room)
		table.insert(rows, { icon = "room", name = "Owns", value = home, color = PlayerCard.light(homeColor) })
	end
	for _, stat in stats(player, info) do
		table.insert(rows, { icon = stat.icon, name = stat.name, value = stat.value, color = stat.color })
	end
	local tags = PlayerTag.specs(info)
	return { title = info.name, kicker = "@" .. info.user, icon = if info.owner then "key" else "friends", color = info.color,
		glow = if info.owner then 4 else 2, tags = if #tags > 0 then tags :: any else nil, rows = rows, hint = Tips.press("SEE MORE") }
end

-- Roblox's own answers ---------------------------------------------------------------------

local friends: { [number]: boolean } = {}
local blocked: { [number]: boolean } = {}
local redraw: (() -> ())? = nil -- the card on screen
local listening = false

local function listen()
	if listening then
		return
	end
	listening = true
	local function on(event: string, list: { [number]: boolean }, value: boolean)
		pcall(function()
			(StarterGui:GetCore(event) :: BindableEvent).Event:Connect(function(player: Player)
				list[player.UserId] = value
				if redraw then
					redraw()
				end
			end)
		end)
	end
	on("PlayerFriendedEvent", friends, true)
	on("PlayerUnfriendedEvent", friends, false)
	on("PlayerBlockedEvent", blocked, true)
	on("PlayerUnblockedEvent", blocked, false)
	pcall(function()
		for _, id in StarterGui:GetCore("GetBlockedUserIds") :: { number } do
			blocked[id] = true
		end
	end)
end

-- the window --------------------------------------------------------------------------------

local WIDTH, HEIGHT = 740, 452
local STAGE_WIDTH, STAGE_HEIGHT = 196, 238 -- where their avatar stands
local PHONE = 0.74 -- of that on a phone

type Choice = { name: string, text: string, face: string, icon: string, press: () -> () }

-- a window for Windows.luau. `focus.tab` is the player's id
function PlayerCard.panel(parent: Instance, compact: boolean, actions: any, focus: { tab: string }?): any
	listen()
	local me = Players.LocalPlayer
	local id = tonumber(focus and focus.tab) or me.UserId
	local player = Players:GetPlayerByUserId(id) or me
	local mine = player == me
	local info = PlayerTag.of(player)

	local scale = if compact then PHONE else 1
	-- a phone's card sits a little low, under Roblox's buttons, as the other windows do
	local view = game:GetService("Workspace").CurrentCamera.ViewportSize
	local dip = if compact then HudLayout.windowDip(HudLayout.get(view.X, view.Y, true), HEIGHT * scale + 8) else 0
	local window = Ui.window({ Name = "PlayerCard", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, dip),
		Size = UDim2.fromOffset(WIDTH * scale, HEIGHT * scale), Active = true, ZIndex = 10, Parent = parent }, info.color, if compact then 20 else 30)
	-- one drawing for both sizes; the window's own scale belongs to its entrance
	local page = Ui.clear({ Name = "Page", Size = UDim2.fromOffset(WIDTH, HEIGHT), Parent = window })
	Ui.make("UIScale", { Scale = scale, Parent = page })

	local close = if compact then 68 else 58 -- 50 across once a phone's card is scaled down
	local shut = Ui.button({ parent = page, face = "red", text = "X", size = UDim2.fromOffset(close, close), anchor = Vector2.new(1, 0),
		position = UDim2.fromOffset(WIDTH - 24, 22), textSize = 32 }, actions.close)
	shut.root.Name = "Close"
	Controls.badge(shut, "back", { press = actions.close, corner = "bottomLeft", scale = 0.85 })

	local face, setFace = PlayerCard.portrait(page, STAGE_WIDTH, "Avatar")
	face.Position, face.Size = UDim2.fromOffset(28, 26), UDim2.fromOffset(STAGE_WIDTH, STAGE_HEIGHT)
	local back, flat = PlayerCard.stage(face)
	local picture = flat:FindFirstChild("Face") :: ImageLabel
	picture.ScaleType = Enum.ScaleType.Fit
	AvatarStage.new(back, player, info.color, STAGE_WIDTH - 16, STAGE_HEIGHT - 16, function()
		flat.Visible = false
	end)

	local left = 28 + STAGE_WIDTH + 18
	local name = Ui.text({ Name = "PlayerName", Position = UDim2.fromOffset(left, 24), Size = UDim2.fromOffset(WIDTH - left - 96, 40), TextSize = 36,
		TextScaled = true, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, Text = info.name, Parent = page })
	Ui.make("UITextSizeConstraint", { MaxTextSize = 36, Parent = name })
	Theme.outline(name, nil, 0.1)
	Ui.text({ Name = "User", Position = UDim2.fromOffset(left, 65), Size = UDim2.fromOffset(WIDTH - left - 96, 22), FontFace = Theme.Fonts.body, TextSize = 18,
		TextColor3 = C.muted, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, Text = "@" .. info.user, Parent = page })
	local tags = Ui.clear({ Name = "Tags", Position = UDim2.fromOffset(left, 100), Size = UDim2.fromOffset(WIDTH - left - 28, 34), Parent = page })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8),
		Parent = tags })
	local whereIcon = Icons.new("map", 28, page)
	whereIcon.Position = UDim2.fromOffset(left - 2, 149)
	local where = Ui.text({ Name = "Where", Position = UDim2.fromOffset(left + 32, 149), Size = UDim2.fromOffset(WIDTH - left - 60, 28), TextSize = 20,
		TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, Parent = page })

	-- the numbers, two by two
	local cells: { TextLabel } = {}
	local wide = (WIDTH - left - 28 - 8) / 2
	for i, stat in stats(player, info) do
		local cell = Ui.card({ Name = "Stat" .. i, Position = UDim2.fromOffset(left + (i - 1) % 2 * (wide + 8), 182 + (i - 1) // 2 * 42),
			Size = UDim2.fromOffset(wide, 38), Parent = page }, C.edge)
		Icons.new(stat.icon, 28, cell).Position = UDim2.fromOffset(8, 5)
		Ui.text({ Position = UDim2.fromOffset(42, 0), Size = UDim2.new(0, 90, 1, 0), FontFace = Theme.Fonts.body, TextSize = 14, TextColor3 = C.muted,
			TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, Text = stat.name, Parent = cell })
		local value = Ui.text({ Name = "Value", Position = UDim2.fromOffset(126, 4), Size = UDim2.new(1, -138, 0, 30), FontFace = Theme.Fonts.value, TextSize = 24,
			TextScaled = true, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Right, Parent = cell })
		Ui.make("UITextSizeConstraint", { MaxTextSize = Ui.valueSize(23), Parent = value })
		cells[i] = value
	end

	-- one line under the buttons: what a press did, or how to report
	local note = Ui.text({ Name = "Note", Position = UDim2.fromOffset(28, HEIGHT - 58), Size = UDim2.fromOffset(WIDTH - 56, 40), FontFace = Theme.Fonts.body,
		TextSize = 16, TextColor3 = C.soft, Text = "", Parent = page })
	local function say(text: string, color: Color3?)
		note.Text, note.TextColor3 = text, color or C.soft
	end
	-- a prompt can be missing for a moment after joining, and is for Studio's test players
	local function ask(run: () -> ())
		if not pcall(run) then
			say("Roblox can't open that right now. Try again in a moment.", C.cream)
		end
	end
	local function prompt(core: string): () -> ()
		return function()
			ask(function()
				StarterGui:SetCore(core :: any, player)
			end)
		end
	end

	local grid = Ui.clear({ Name = "Buttons", Position = UDim2.fromOffset(28, 280), Size = UDim2.fromOffset(WIDTH - 56, 112), Parent = page })
	local across, gap, tall = 3, 12, 50
	local function choices(): { Choice }
		local list: { Choice } = {}
		local function add(key: string, text: string, color: string, icon: string, press: () -> ())
			table.insert(list, { name = key, text = text, face = color, icon = icon, press = press })
		end
		local function inspect()
			ask(function()
				GuiService:InspectPlayerFromUserId(player.UserId)
			end)
		end
		if mine then
			add("Home", "MY ARCADE", "lime", "room", function()
				actions.close()
				actions.send("goRoom")
			end)
			add("Invite", "INVITE FRIENDS", "cyan", "friends", function()
				ask(function()
					local Social = game:GetService("SocialService")
					if Social:CanSendGameInviteAsync(me) then
						Social:PromptGameInvite(me)
					else
						say("Roblox doesn't let this account send invites.", C.cream)
					end
				end)
			end)
			add("Avatar", "VIEW AVATAR", "violet", "photo", inspect)
			return list
		end
		add("Visit", "VISIT ARCADE", "lime", "teleport", function()
			actions.close()
			actions.send("visit", player.UserId)
		end)
		if friends[id] then
			add("Friend", "FRIENDS", "grey", "check", prompt("PromptUnfriend"))
		else
			add("Friend", "ADD FRIEND", "cyan", "friends", prompt("PromptSendFriendRequest"))
		end
		local message = PlayerCard.onMessage
		if message and not blocked[id] then
			add("Message", "MESSAGE", "yellow", "edit", function()
				actions.close()
				message(player)
			end)
		end
		add("Avatar", "VIEW AVATAR", "violet", "photo", inspect)
		if blocked[id] then
			add("Block", "UNBLOCK", "grey", "unlock", prompt("PromptUnblockPlayer"))
		else
			add("Block", "BLOCK", "orange", "lock", prompt("PromptBlockPlayer"))
		end
		add("Report", "REPORT", "red", "bell", function()
			local way = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "Tap the Roblox button at the top left"
				else "Press Esc"
			say(`{way}, open Report and pick @{player.Name}. Roblox only takes reports through its own menu.`, C.cream)
		end)
		return list
	end

	-- built again only when a button changes, never by the numbers moving
	local built = ""
	local function buttons()
		local list = choices()
		local key = ""
		for _, choice in list do
			key ..= choice.name .. choice.text
		end
		if key == built then
			return
		end
		built = key
		for _, child in grid:GetChildren() do
			child:Destroy()
		end
		local each = (WIDTH - 56 - (across - 1) * gap) / across
		for i, choice in list do
			local row, column = (i - 1) // across, (i - 1) % across
			Ui.button({ parent = grid, face = choice.face, text = choice.text, icon = choice.icon, size = UDim2.fromOffset(each, tall), glow = false,
				position = UDim2.fromOffset(column * (each + gap), row * (tall + gap)), textSize = 20 }, choice.press).root.Name = choice.name
		end
	end

	local tagged = ""
	local function draw()
		if not player.Parent then
			say(`{info.name} has left the game.`, C.cream)
			return
		end
		info = PlayerTag.of(player)
		setFace(info)
		local words, color = PlayerCard.whereabouts(info)
		where.Text, where.TextColor3 = if mine then `You are in: {words}` else `Is in: {words}`, color
		for i, stat in stats(player, info) do
			cells[i].Text, cells[i].TextColor3 = stat.value, stat.color or C.text
		end
		local specs: { Tag.Spec } = PlayerTag.specs(info) :: any
		if info.room then
			local home, homeColor = PlayerTag.place(info.room)
			table.insert(specs, { tag = "plain", text = home, color = homeColor, icon = "room" })
		end
		local key = ""
		for _, spec in specs do
			key ..= `{spec.text}{spec.value or ""}/`
		end
		if key ~= tagged then
			tagged = key
			for _, child in tags:GetChildren() do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
			for i, spec in specs do
				Tag.new(tags, spec, if #specs > 3 then 15 else 18).LayoutOrder = i
			end
		end
		buttons()
	end
	draw()
	say(if mine then "Invites and your avatar open in Roblox's own windows." else "Friend, block and avatar open Roblox's own windows.", C.muted)

	-- it follows the player while it is open
	redraw = draw
	local connections = { Players.PlayerRemoving:Connect(function(left)
		if left == player then
			task.defer(draw)
		end
	end) }
	for _, attribute in { "Rebirth", "Room", "At", "GameOwner", "Premium", "Coins", "Found", "Tier" } do
		table.insert(connections, player:GetAttributeChangedSignal(attribute):Connect(draw))
	end
	window.Destroying:Connect(function()
		for _, connection in connections do
			connection:Disconnect()
		end
		if redraw == draw then
			redraw = nil
		end
	end)
	if not mine and friends[id] == nil then
		task.spawn(function()
			local ok, yes = pcall(function()
				return me:IsFriendsWithAsync(id)
			end)
			if ok then
				friends[id] = yes
				if redraw == draw then
					draw()
				end
			end
		end)
	end
	return { name = "player", root = window, draw = function() end }
end

return PlayerCard
