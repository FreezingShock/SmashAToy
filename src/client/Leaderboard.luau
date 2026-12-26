-- The player list: everyone in the server in the bottom right corner, most rebirths first, with the Arcade
-- they are standing in. Rest on a row for the short card, press it for the whole one (PlayerCard.luau).
-- Tab or its header folds it away. A phone has no room for it beside everything else, so there it is one
-- button that opens it. The places are in shared/HudLayout.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local HudLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HudLayout"))
local PlayerTag = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PlayerTag"))

local Device = require(script.Parent.Device)
local Anim = require(script.Parent.Anim)
local AvatarStage = require(script.Parent.AvatarStage)
local Icons = require(script.Parent.Icons)
local KeyCap = require(script.Parent.KeyCap)
local PlayerCard = require(script.Parent.PlayerCard)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Leaderboard = {}

type Row = { player: Player, button: TextButton, draw: () -> (), stop: () -> () }

local at: any = nil -- the layout it was built for
local holder: Frame? = nil
local above: Frame? = nil -- where a phone's list goes: over the coins and everything else in the corner
local root: Frame? = nil -- the list
local chip: TextButton? = nil -- a phone's button
local met = true -- false while a new player has not got as far as the list (shared/Stages)
local list: Frame
local count: TextLabel
local arrow: TextLabel?
local rows: { [Player]: Row } = {}
local open: { [string]: boolean } = { desktop = true, tablet = true, phone = false } -- each kind of screen remembers its own

local function rank(a: Player, b: Player): boolean
	local x, y = a:GetAttribute("Rebirth") or 0, b:GetAttribute("Rebirth") or 0
	if x ~= y then
		return x > y
	end
	return string.lower(a.DisplayName) < string.lower(b.DisplayName)
end

-- who is on it, in order; you are always on it, even in a server fuller than the list
local function ranked(most: number): { Player }
	local all = Players:GetPlayers()
	table.sort(all, rank)
	local me = table.find(all, Players.LocalPlayer)
	if me and me > most then
		table.insert(all, most, table.remove(all, me) :: Player)
	end
	for i = #all, most + 1, -1 do
		all[i] = nil
	end
	return all
end

local function newRow(player: Player, spot: any, kind: string): Row
	local me = player == Players.LocalPlayer
	local tall = spot.row
	local button, body = Anim.tile({ Name = "Player_" .. player.Name, Size = UDim2.new(1, 0, 0, tall), Parent = list }, { hover = 1.03, press = 0.96 })
	body.BackgroundColor3 = if me then C.card:Lerp(C.edge, 0.35) else C.card
	body.BackgroundTransparency = if me then 0.05 else 0.3
	Ui.round(4, body)
	local stripe = Ui.box({ Name = "Stripe", Size = UDim2.new(0, 4, 1, 0), Parent = body }, 0)
	local face, setFace = PlayerCard.portrait(body, tall - 2, "AvatarHeadShot")
	face.Position = UDim2.fromOffset(6, 1)
	local back, flat = PlayerCard.stage(face)
	AvatarStage.head(back, player, function()
		flat.Visible = false
	end)
	local left = tall + 8
	local small = kind == "phone"
	local top = math.floor(tall * 0.54)
	local function line(name: string, y: number, height: number, size: number, font: Font): TextLabel
		return Ui.text({ Name = name, Position = UDim2.fromOffset(left, y), Size = UDim2.new(1, -left - 6, 0, height), FontFace = font, TextSize = size,
			TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left, Parent = body })
	end
	local name = line("PlayerName", 1, top, if small then 13 else 16, Theme.Fonts.name)
	local where = line("Where", top, tall - top - 2, if small then 10 else 12, Theme.Fonts.body)
	Theme.outline(name, nil, 0.1)

	-- the labels sit at the right in two lines: OWNER or PREMIUM, then the rest
	local tags = Ui.clear({ Name = "Tags", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -5, 0.5, 0), Size = UDim2.new(0, 90, 1, 0), Parent = body })
	Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 1), Parent = tags })

	local shown = ""
	local function draw()
		local info = PlayerTag.of(player)
		stripe.BackgroundColor3 = info.color
		setFace(info)
		name.Text = info.name
		where.Text, where.TextColor3 = PlayerCard.whereabouts(info)
		local specs = PlayerTag.specs(info, true)
		local key = `{info.owner}{info.premium}{info.rebirth}`
		if key == shown then
			return
		end
		shown = key
		for _, child in tags:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local height = math.floor((tall - 4) / 2)
		local lower: Frame? = nil
		if #specs > 2 then
			lower = Ui.clear({ Name = "Lower", Size = UDim2.new(1, 0, 0, height), LayoutOrder = 2, Parent = tags })
			Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right,
				SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2), Parent = lower })
		end
		for i, spec in specs do
			if spec.tag == "premium" and not info.owner then
				spec.text = "Premium" -- there is room for the word
			end
			Tag.new(if lower and i > 1 then lower else tags, spec :: any, if small then 9 else 11, height).LayoutOrder = i
		end
		-- the name keeps clear of them
		local room = if info.owner then (if small then 58 else 68) elseif info.premium then (if small then 66 else 78) elseif info.rebirth > 0 then (if small then 42 else 50) else 0
		name.Size = UDim2.new(1, -left - 6 - room, 0, top)
		where.Size = UDim2.new(1, -left - 6 - (if #specs > 1 then room else 0), 0, tall - top - 2)
	end
	draw()
	button.Activated:Connect(function()
		PlayerCard.open(player.UserId)
	end)
	Tooltip.attach(button, function()
		return PlayerCard.tip(player)
	end, { side = "left" })
	return { player = player, button = button, draw = draw, stop = PlayerTag.changed(player, function()
		Leaderboard.refresh()
	end) }
end

local function heightFor(many: number): number
	local spot = at.players
	local folded = not open[at.kind]
	return spot.pad * 2 + spot.head + (if folded or many == 0 then 0 else many * (spot.row + spot.gap) - (if spot.head > 0 then 0 else spot.gap))
end

-- brings the rows up to date in place
function Leaderboard.refresh()
	if not root or not at then
		return
	end
	local spot = at.players
	local all = Players:GetPlayers()
	local order = ranked(spot.most)
	for player, row in rows do
		if not table.find(order, player) then
			row.stop()
			row.button:Destroy()
			rows[player] = nil
		end
	end
	for i, player in order do
		local row = rows[player]
		if row then
			row.draw()
		else
			row = newRow(player, spot, at.kind)
			rows[player] = row
		end
		row.button.LayoutOrder = i
	end
	count.Text = tostring(#all)
	root.Size = UDim2.fromOffset(spot.width, heightFor(#order))
end

local function setOpen(on: boolean)
	open[at.kind] = on
	if at.players.chip then
		if on then
			Anim.show(root :: Frame, { from = 0.7 })
		else
			Anim.hide(root :: Frame)
		end
	else
		list.Visible = on
		if on then
			local bodies = {}
			for _, player in ranked(at.players.most) do
				local row = rows[player]
				local body = row and row.button:FindFirstChild("Body")
				if body then
					table.insert(bodies, body)
				end
			end
			Anim.stagger(bodies, { from = 0.7 })
		end
		if arrow then
			arrow.Text = if on then "–" else "+"
		end
	end
	Leaderboard.refresh()
end

function Leaderboard.toggle()
	if root and met then
		setOpen(not open[at.kind])
	end
end

local function clear()
	for player, row in rows do
		row.stop()
		rows[player] = nil
	end
end

local function countOn(parent: Instance, props: { [string]: any }): TextLabel
	local label = Ui.text(props)
	label.Name, label.FontFace, label.TextWrapped = "Count", Theme.Fonts.value, false
	label.Parent = parent
	Theme.outline(label, nil, 0.1)
	return label
end

function Leaderboard.make(parent: Frame, layout: any, over: Frame?)
	clear()
	at, holder, above = layout, parent, over
	local spot = layout.players
	local frame = Ui.box({ Name = "Leaderboard", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -spot.right, 1, -spot.bottom),
		Size = UDim2.fromOffset(spot.width, 0), BackgroundColor3 = C.window, BackgroundTransparency = if spot.chip then 0.04 else 0.22, Active = true,
		Parent = if spot.chip and over then over else parent }, 9)
	root = frame
	Ui.rim(frame, Theme.Faces.violet[1])
	list = Ui.clear({ Name = "List", Position = UDim2.fromOffset(spot.pad, spot.pad + spot.head), Size = UDim2.new(1, -spot.pad * 2, 1, -spot.pad * 2 - spot.head),
		ZIndex = 2, Parent = frame })
	Ui.make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, spot.gap), Parent = list })
	arrow, chip = nil, nil

	if spot.chip then
		local place = spot.chip
		local button, body = Anim.tile({ Name = "PlayersButton", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -place.right, 1, -place.bottom),
			Size = UDim2.fromOffset(place.width, place.height), Selectable = false, Parent = parent }, { hover = 1.04, press = 0.94 })
		local reach = HudLayout.reach(layout)
		Ui.reach(button, body, reach, reach)
		body.BackgroundColor3, body.BackgroundTransparency = C.window, 0.1
		Ui.round(9, body)
		Ui.rim(body, Theme.Faces.violet[1])
		Icons.new("leaderboard", 28, body).Position = UDim2.fromOffset(4, 5)
		count = countOn(body, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -6, 1, -3), Size = UDim2.fromOffset(20, 20), TextSize = Ui.valueSize(15),
			TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4 })
		button.Activated:Connect(Leaderboard.toggle)
		Tooltip.attach(button, Tips.players, { side = "top" })
		chip = button
		frame.Visible = open[layout.kind]
	else
		local header, body = Anim.tile({ Name = "Header", Position = UDim2.fromOffset(spot.pad, spot.pad - 1), Size = UDim2.new(1, -spot.pad * 2, 0, spot.head),
			ZIndex = 3, Parent = frame }, { hover = 1.02, press = 0.97 })
		body.BackgroundTransparency = 1
		Icons.new("leaderboard", spot.head - 6, body).Position = UDim2.fromOffset(4, 2)
		local title = Ui.text({ Name = "PlayersTitle", Position = UDim2.fromOffset(spot.head + 4, 0), Size = UDim2.new(0, 88, 1, -2), FontFace = Theme.Fonts.button, TextSize = 19,
			TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, Text = "PLAYERS", Parent = body })
		Theme.outline(title, nil, 0.12)
		count = countOn(body, { Position = UDim2.fromOffset(spot.head + 70, 0), Size = UDim2.new(0, 30, 1, -2), TextSize = Ui.valueSize(17), TextColor3 = C.gold,
			TextXAlignment = Enum.TextXAlignment.Left })
		local sign = Ui.text({ Name = "Arrow", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 0), Size = UDim2.new(0, 16, 1, -2), TextSize = 22,
			TextColor3 = C.muted, TextWrapped = false, Text = if open[layout.kind] then "–" else "+", Parent = body })
		arrow = sign
		local cap = KeyCap.new({ parent = body, text = "Tab", size = 34, anchor = Vector2.new(1, 0.5), position = UDim2.new(1, -28, 0.5, -2), zIndex = 3,
			accent = Theme.Faces.violet[3] })
		cap.bind({ Enum.KeyCode.Tab })
		Device.watch(cap.root, function(device)
			cap.root.Visible = device == "key"
		end)
		header.Activated:Connect(Leaderboard.toggle)
		Tooltip.attach(header, Tips.players, { side = "left" })
		list.Visible = open[layout.kind]
	end
	Leaderboard.show(met)
	Leaderboard.refresh()
end

function Leaderboard.show(on: boolean)
	local came = on and not met
	met = on
	if not root then
		return
	end
	if chip then
		chip.Visible, root.Visible = on, on and open[at.kind]
	else
		root.Visible = on
	end
	if came then
		Leaderboard.arrive()
	end
end

-- the window changed shape
function Leaderboard.fit(layout: any)
	local old = at
	if not old or not root or not holder or not holder.Parent then
		return
	end
	local same = old.kind == layout.kind
	for key, value in layout.players do
		same = same and (type(value) == "table" or old.players[key] == value)
	end
	if same then
		at = layout
		return
	end
	root:Destroy()
	if chip then
		chip:Destroy()
	end
	Leaderboard.make(holder, layout, above)
end

function Leaderboard.arrive()
	if chip then
		Anim.slide(chip, Vector2.new(320, 0))
	elseif root then
		Anim.slide(root, Vector2.new(320, 0))
	end
end

-- puts a phone's list away; elsewhere it stays as the player left it
function Leaderboard.fold()
	if at and at.players.chip and open[at.kind] then
		setOpen(false)
	end
end

-- how far it reaches from the right edge and from the bottom, and how far up when folded to its header
function Leaderboard.reach(): (number, number, number)
	if not root or not met or not at or at.players.chip then
		return 0, 0, 0
	end
	local spot = at.players
	return spot.right + spot.width, spot.bottom + root.Size.Y.Offset, spot.bottom + spot.pad * 2 + spot.head
end

-- folds to its header while a card stands over it (`who`: a deal, the UPGRADE card), and opens again after the last
local tucked: string? = nil
local over: { [string]: boolean } = {}
function Leaderboard.tuck(on: boolean, who: string?)
	over[who or "deal"] = if on then true else nil
	on = next(over) ~= nil
	if on and at and not at.players.chip and open[at.kind] then
		if tucked then
			open[tucked] = true -- the screen changed kind meanwhile
		end
		tucked = at.kind
		setOpen(false)
	elseif not on and tucked then
		if at and at.kind == tucked and not open[tucked] then
			setOpen(true)
		end
		open[tucked], tucked = true, nil
	end
end

function Leaderboard.init()
	Players.PlayerAdded:Connect(function()
		Leaderboard.refresh()
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(Leaderboard.refresh) -- once they are out of the list
	end)
end

return Leaderboard
