-- The card beside every Arcade's door, on the hall side: its owner, big, then their name on a band,
-- how often they have been reborn, what they have, and a button to their player card. Yours is bigger,
-- gold-rimmed and bobs. A free Arcade has none (its marquee already says OPEN ARCADE).
--
-- It is a BillboardGui sized in studs and depth-tested, so prompts, windows and walls all stay in front
-- of it, and it is put away inside any Arcade, under a window or a machine's camera, and close up.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Layout = require(Shared:WaitForChild("MapLayout"))
local PlayerTag = require(Shared:WaitForChild("PlayerTag"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Rooms = require(Shared:WaitForChild("Rooms"))

local Anim = require(script.Parent.Anim)
local CardKit = require(script.Parent.CardKit)
local Icons = require(script.Parent.Icons)
local PlayerCard = require(script.Parent.PlayerCard)
local Settings = require(script.Parent.Settings)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local OwnerBoards = {}

-- the drawing, in pixels
local PX, PY = 340, 500
-- its height in the world, in studs; yours is YOURS times that
local TALL, YOURS = 13, 1.17
-- beside the door: studs along the wall from its middle (clear of the statue across the belt), how high
-- its middle is, and how far it stands out from the wall
local SIDE, HIGH, OUT = 16.4, 16, 4
-- studs from the camera: shown between NEAR and FAR, and it stops growing on screen nearer than CLOSE
local NEAR, FAR, CLOSE, SPARE = 11, 210, 30, 8
-- head and shoulders: the whole figure ("Avatar") left the face too small to make out from the hall
local FIGURE = "AvatarBust"

type Board = {
	player: Player,
	room: number,
	mine: boolean,
	spot: BasePart,
	gui: BillboardGui,
	page: Frame, -- in the gui only while shown: a hidden card costs the screen nothing
	card: Frame,
	rows: { Frame },
	spin: (number) -> (),
	shown: boolean,
	turn: number, -- so a late hide does not undo a newer show
	stop: () -> (),
}

local boards: { [Player]: Board } = {}
local folder: Folder? = nil

local function home(): Folder
	if folder and folder.Parent then
		return folder
	end
	local made = Instance.new("Folder")
	made.Name = "OwnerBoards"
	made.Parent = Workspace
	folder = made
	return made
end

-- where a room's card hangs
function OwnerBoards.spot(room: number): Vector3
	local lot = Layout.rooms[room]
	local origin = CFrame.new(lot.x, 0, lot.z) * CFrame.Angles(0, math.rad(lot.yaw), 0)
	return origin:PointToWorldSpace(Vector3.new(SIDE, HIGH, Layout.roomSize / 2 + Layout.wall.thickness + OUT))
end

local function words(props: { [string]: any }, size: number, font: Font?): TextLabel
	local label = Ui.text(props)
	label.FontFace = font or Theme.Fonts.button
	label.TextScaled, label.TextWrapped = true, false
	Ui.make("UITextSizeConstraint", { MaxTextSize = size, MinTextSize = 8, Parent = label })
	Theme.outline(label, nil, 0.14)
	return label
end

-- a band across the card, a little wider than it, with a light along the top and a dark foot
local function band(parent: Instance, y: number, height: number, color: Color3): Frame
	local faces = CardKit.faces(color)
	local root = Ui.clear({
		Name = "Band",
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.fromOffset(PX, height),
		ZIndex = 6,
		Parent = parent,
	})
	for _, side in { 0, 1 } do -- the ribbon's folded ends
		local fold = Ui.box(
			{
				Name = "Fold",
				AnchorPoint = Vector2.new(side, 0),
				Position = UDim2.new(side, 0, 0, 12),
				Size = UDim2.fromOffset(30, height - 8),
				BackgroundColor3 = faces[3]:Lerp(C.ink, 0.35),
				ZIndex = 5,
				Parent = root,
			},
			4
		)
		Ui.border(fold, 3)
	end
	local face = Ui.box(
		{
			Name = "Face",
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.fromOffset(PX - 24, height),
			BackgroundColor3 = C.text,
			ZIndex = 6,
			Parent = root,
		},
		8
	)
	Theme.gradient(face, { faces[1], faces[1]:Lerp(faces[3], 0.45), faces[3] })
	Ui.border(face, 4)
	Ui.box({
		Name = "Shine",
		Position = UDim2.fromOffset(10, 5),
		Size = UDim2.new(1, -20, 0, 4),
		BackgroundColor3 = faces[2],
		ZIndex = 6,
		Parent = face,
	})
	Ui.box({
		Name = "Foot",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 6, 1, -4),
		Size = UDim2.new(1, -12, 0, 5),
		BackgroundColor3 = faces[3]:Lerp(C.ink, 0.45),
		ZIndex = 6,
		Parent = face,
	})
	return root
end

local function draw(board: Board)
	local player, mine, card = board.player, board.mine, board.card
	for _, child in card:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local info = PlayerTag.of(player)
	local color = info.color
	local rim = if mine then C.gold else color

	local body = Ui.box(
		{
			Name = "Body",
			Position = UDim2.fromOffset(14, 26),
			Size = UDim2.fromOffset(PX - 28, PY - 30),
			BackgroundColor3 = C.text,
			Parent = card,
		},
		14
	)
	Theme.gradient(body, { color:Lerp(C.ink, 0.45), CardKit.body(color), C.ink })
	Ui.border(body, if mine then 9 else 6, rim)

	-- the owner, the biggest thing on it
	local art = CardKit.art(card, 30, 56, PX - 60, 204)
	art.paint(CardKit.faces(color))
	board.spin = art.spin
	local stand = Icons.new("friends", 130, card) -- until Roblox's picture is here, or if it never is
	stand.Name, stand.AnchorPoint, stand.Position, stand.ZIndex =
		"StandIn", Vector2.new(0.5, 1), UDim2.fromOffset(PX / 2, 250), 4
	local picture = Ui.make("ImageLabel", {
		Name = "Figure",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromOffset(PX / 2, 258),
		Size = UDim2.fromOffset(208, 208),
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		ZIndex = 5,
		-- Studio's test players have ids below zero, and no picture
		Image = if info.userId > 0 then `rbxthumb://type={FIGURE}&id={info.userId}&w=420&h=420` else "",
		Parent = card,
	})
	local function loaded()
		stand.Visible = not picture.IsLoaded
	end
	picture:GetPropertyChangedSignal("IsLoaded"):Connect(loaded)
	loaded()

	local title = band(card, 246, 66, color)
	words(
		{
			Name = "PlayerName",
			Position = UDim2.fromOffset(26, 6),
			Size = UDim2.fromOffset(PX - 52, 50),
			ZIndex = 7,
			Text = info.name,
			Parent = title,
		},
		48
	)

	local ribbon = band(card, 0, if mine then 50 else 40, if mine then C.gold else color)
	ribbon.Name = "Ribbon"
	local room = PlayerTag.place(board.room)
	words(
		{
			Name = "Whose",
			Position = UDim2.fromOffset(26, 5),
			Size = UDim2.new(0, PX - 52, 1, -12),
			ZIndex = 7,
			Text = if mine then "★ YOUR ARCADE ★" else string.upper(room),
			Parent = ribbon,
		},
		if mine then 34 else 26
	)

	local rows: { Frame } = {}

	-- how often they have been reborn
	local reborn = Ui.clear({
		Name = "Reborn",
		Position = UDim2.fromOffset(0, 318),
		Size = UDim2.fromOffset(PX, 50),
		ZIndex = 6,
		Parent = card,
	})
	Ui.make(
		"UIListLayout",
		{
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Parent = reborn,
		}
	)
	Tag.new(reborn, { tag = "rebirth", text = "Rebirth", value = tostring(info.rebirth), theme = "rebirth" }, 28, 48)
	table.insert(rows, reborn)

	local facts = Ui.clear({
		Name = "Facts",
		Position = UDim2.fromOffset(24, 370),
		Size = UDim2.fromOffset(PX - 48, 74),
		ZIndex = 6,
		Parent = card,
	})
	local best = Rarity.Order[player:GetAttribute("Tier") or 1] or Rarity.Order[1]
	local list = {
		{ name = "Coins", icon = "coins", value = Ui.short(player:GetAttribute("Coins") or 0), color = C.gold },
		{ name = "Toys", icon = "toys", value = Ui.number(player:GetAttribute("Found") or 0), color = C.text },
		{ name = "Best", icon = "machine", value = best, color = Tag.rarity(best).color:Lerp(C.text, 0.3) },
	}
	local wide = (PX - 48 - 12) / 3
	for i, fact in list do
		local tile = Ui.box(
			{
				Name = fact.name,
				Position = UDim2.fromOffset((i - 1) * (wide + 6), 0),
				Size = UDim2.fromOffset(wide, 74),
				BackgroundColor3 = C.ink,
				BackgroundTransparency = 0.2,
				ZIndex = 6,
				Parent = facts,
			},
			8
		)
		Ui.border(tile, 2, color:Lerp(C.ink, 0.25))
		local icon = Icons.new(fact.icon, 40, tile)
		icon.AnchorPoint, icon.Position, icon.ZIndex = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 0), 7
		words(
			{
				Name = "Value",
				Position = UDim2.new(0, 3, 0, 40),
				Size = UDim2.new(1, -6, 0, 31),
				TextColor3 = fact.color,
				ZIndex = 7,
				Text = fact.value,
				Parent = tile,
			},
			34,
			Theme.Fonts.value
		)
		table.insert(rows, tile)
	end

	local press = Ui.button(
		{
			parent = card,
			face = if mine then "yellow" else "cyan",
			text = if mine then "MY STATS" else "VIEW",
			size = UDim2.fromOffset(208, 46),
			position = UDim2.fromOffset(PX / 2, 450),
			anchor = Vector2.new(0.5, 0),
			textSize = 32,
			glow = false,
		},
		function()
			PlayerCard.open(player.UserId)
		end
	)
	press.root.Name, press.root.Selectable, press.root.ZIndex = "View", false, 6 -- a gamepad has the player list
	table.insert(rows, press.root :: any)

	-- OWNER and PREMIUM sit on the picture's corners
	for _, spec in PlayerTag.specs(info) do
		if spec.tag ~= "rebirth" then
			local corner = if spec.tag == "owner" then 0 else 1
			local holder = Ui.clear({
				Name = spec.tag,
				AnchorPoint = Vector2.new(corner, 0),
				Position = UDim2.fromOffset(if corner == 0 then 6 else PX - 6, 56),
				Size = UDim2.fromOffset(120, 30),
				ZIndex = 8,
				Parent = card,
			})
			Ui.make(
				"UIListLayout",
				{
					HorizontalAlignment = if corner == 0
						then Enum.HorizontalAlignment.Left
						else Enum.HorizontalAlignment.Right,
					Parent = holder,
				}
			)
			Tag.new(holder, spec :: any, 17, 30)
		end
	end
	board.rows = rows
end

local function remove(player: Player)
	local board = boards[player]
	if board then
		boards[player] = nil
		board.stop()
		board.gui:Destroy()
		board.spot:Destroy()
	end
end

local function build(player: Player, room: number)
	remove(player)
	if not Layout.rooms[room] then
		return
	end
	local mine = player == Players.LocalPlayer
	local spot = Ui.make(
		"Part",
		{
			Name = "Spot" .. room,
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			Transparency = 1,
			Size = Vector3.one,
			CFrame = CFrame.new(OwnerBoards.spot(room)),
			Parent = home(),
		}
	) :: BasePart
	-- in PlayerGui, where a BillboardGui's button takes input
	local gui = Ui.make(
		"BillboardGui",
		{
			Name = "OwnerBoard" .. room,
			Adornee = spot,
			LightInfluence = 0,
			Active = true,
			ResetOnSpawn = false,
			ClipsDescendants = false,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			MaxDistance = FAR + SPARE + 20,
			Enabled = false,
			Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
		}
	) :: BillboardGui
	local page = Ui.clear({
		Name = "Page",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(PX, PY),
	})
	local scale = Ui.make("UIScale", { Parent = page })
	local function fit()
		if gui.AbsoluteSize.Y > 0 then
			scale.Scale = gui.AbsoluteSize.Y / PY
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	local card = Ui.clear({
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		Parent = page,
	})

	local board: Board = {
		player = player,
		room = room,
		mine = mine,
		spot = spot,
		gui = gui,
		page = page,
		card = card,
		rows = {},
		spin = function() end,
		shown = false,
		turn = 0,
		stop = function() end,
	}
	boards[player] = board

	-- redrawn when anything on it changes; several at once draw it once
	local waiting = false
	local function redraw()
		if waiting then
			return
		end
		waiting = true
		task.defer(function()
			waiting = false
			if boards[player] == board then
				draw(board)
			end
		end)
	end
	local connections = {}
	for _, name in { "Coins", "Found", "Tier" } do
		table.insert(connections, player:GetAttributeChangedSignal(name):Connect(redraw))
	end
	table.insert(connections, player:GetPropertyChangedSignal("DisplayName"):Connect(redraw))
	local quiet = PlayerTag.changed(player, function()
		if player:GetAttribute("Room") == board.room then
			redraw()
		end
	end)
	board.stop = function()
		quiet()
		for _, connection in connections do
			connection:Disconnect()
		end
	end
	draw(board)
end

local function watch(player: Player)
	local function moved()
		local room = player:GetAttribute("Room")
		if type(room) ~= "number" then
			remove(player)
		elseif not boards[player] or boards[player].room ~= room then
			build(player, room)
		end
	end
	player:GetAttributeChangedSignal("Room"):Connect(moved)
	moved()
end

function OwnerBoards.init()
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(remove)
	for _, player in Players:GetPlayers() do
		task.spawn(watch, player)
	end
end

-- it grows in with a bounce, then what is under the name follows one by one
local function show(board: Board)
	board.shown, board.turn = true, board.turn + 1
	board.page.Parent, board.gui.Enabled = board.gui, true
	local scale = Anim.scale(board.card)
	if Anim.reduced() then
		scale.Scale = 1
		return
	end
	scale.Scale = 0.2
	Anim.tween(scale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
	Anim.stagger(board.rows :: any, { delay = 0.25, from = 0.5, rise = 14 })
	local ribbon = board.card:FindFirstChild("Ribbon") :: GuiObject?
	if ribbon then
		Anim.stamp(ribbon, 1.8, 0, 0.3)
	end
end

local function hide(board: Board)
	board.shown, board.turn = false, board.turn + 1
	local turn = board.turn
	local function away()
		board.gui.Enabled, board.page.Parent = false, nil
	end
	if Anim.reduced() then
		away()
		return
	end
	Anim.tween(Anim.scale(board.card), 0.16, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	task.delay(0.16, function()
		if board.turn == turn then
			away()
		end
	end)
end

-- true inside any Arcade, grown or not
local function indoors(eye: Vector3): boolean
	for room = 1, #Layout.rooms do
		if Rooms.contains(room, 0, eye) then
			return true
		end
	end
	return false
end

-- `clear` puts them all away: a window, the title screen, a machine's or the fight camera has the view
function OwnerBoards.update(clear: boolean)
	local eye = Workspace.CurrentCamera.CFrame.Position
	local away = clear or indoors(eye)
	local now = os.clock()
	local calm = Settings.on("calm") or Anim.reduced()
	for _, board in boards do
		local distance = (board.spot.Position - eye).Magnitude
		-- the spare keeps it from blinking at the edges
		local spare = if board.shown then SPARE else 0
		local wanted = not away and distance < FAR + spare and distance > NEAR - math.min(spare, 2)
		if wanted and not board.shown then
			show(board)
		elseif not wanted and board.shown then
			hide(board)
		end
		if board.shown then
			local tall = TALL * (if board.mine then YOURS else 1) * math.clamp(distance / CLOSE, 0.3, 1)
			board.gui.Size = UDim2.fromScale(tall * PX / PY, tall)
			board.gui.StudsOffsetWorldSpace =
				Vector3.new(0, if board.mine and not calm then math.sin(now * 1.8) * 0.3 else 0, 0)
			if not calm then
				board.spin(now)
			end
		end
	end
end

return OwnerBoards
