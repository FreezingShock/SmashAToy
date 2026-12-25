-- The card in the middle of every Arcade's archway, for its owner. From far off it is only their name on
-- a band with them peeking over it; closer, its back and top bar grow in; closer still, what they have
-- and a button to their player card. Walking up to the door puts it away. Yours is bigger, gold and bobs.
-- A free Arcade has none (its marquee already says OPEN ARCADE).
--
-- It is a BillboardGui sized in studs and depth-tested, so prompts, windows and walls all stay in front
-- of it, and it is put away inside any Arcade and under a window or a machine's camera.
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
-- its whole height in studs, which fits the archway; yours is YOURS times that
local TALL, YOURS = 10, 1.15
-- studs along the floor from your character to the archway: all of it nearer than FULL, the back and top bar
-- nearer than OPEN, only the name and the owner beyond. SPARE keeps a stage from blinking at its edge.
local FULL, OPEN, SPARE = 32, 60, 5
local FAR = 480 -- studs from the camera: nothing at all beyond this, which is the hall end to end
-- put away when the camera or your character is this near the archway, before it can cover the way in
local CAMERA_NEAR, BODY_NEAR = 16, 14
-- with only the name and the owner it is drawn this much bigger, this many pixels lower: mid-archway
local ALONE, DROP = 1.5, 69
-- the back ends just under the name until what goes below it comes
local SHORT, LONG = UDim2.fromOffset(PX - 28, 306), UDim2.fromOffset(PX - 28, PY - 30)
-- A giant statue stands across the belt from each door, taller than the arch. The card is drawn toward
-- you, past its front, and smaller to match: it looks to be in the arch still, and the statue is behind it.
-- FRONT is how far a statue reaches from its pedestal's middle; KEEP, the nearest it comes to the camera.
local FRONT, KEEP = 7, 16
-- However far it is, it is never drawn smaller than this on screen, so the name can be read: the owner and
-- band (ALONE_PY of the drawing) take SHARE of the screen's height, on a narrow screen of 0.6 of its
-- width, and at least LEAST pixels.
local SHARE, LEAST, ALONE_PY = 0.2, 96, 262
-- pixels left between two cards that would have overlapped (the farther one moves aside), and kept clear
-- at the top of the screen, where Roblox's buttons are
local GAP, TOP = 6, 48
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
	back: Frame, -- its parts by stage: 2 adds `back` and `top`, 3 adds `info`
	top: Frame,
	info: Frame,
	body: Frame, -- the back's plate, which lengthens for `info`
	spin: (number) -> (),
	stage: number,
	grow: number, -- how much bigger it is drawn now, between ALONE and 1
	shift: Vector2, -- pixels it is moved now, to clear a nearer card
	ticket: { [Frame]: number }, -- so a late close does not undo a newer open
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

-- where a room's card hangs: the middle of its archway
function OwnerBoards.spot(room: number): Vector3
	local lot = Layout.rooms[room]
	local origin = CFrame.new(lot.x, 0, lot.z) * CFrame.Angles(0, math.rad(lot.yaw), 0)
	return origin:PointToWorldSpace(
		Vector3.new(0, Layout.door.height / 2, Layout.roomSize / 2 + Layout.wall.thickness / 2)
	)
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
		local fold = Ui.box({
			Name = "Fold",
			AnchorPoint = Vector2.new(side, 0),
			Position = UDim2.new(side, 0, 0, 12),
			Size = UDim2.fromOffset(30, height - 8),
			BackgroundColor3 = faces[3]:Lerp(C.ink, 0.35),
			ZIndex = 5,
			Parent = root,
		}, 4)
		Ui.border(fold, 3)
	end
	local face = Ui.box({
		Name = "Face",
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.fromOffset(PX - 24, height),
		BackgroundColor3 = C.text,
		ZIndex = 6,
		Parent = root,
	}, 8)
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

	-- each layer grows from the name band
	local function layer(name: string, z: number): Frame
		return Ui.clear({
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.55),
			Position = UDim2.fromScale(0.5, 0.55),
			Size = UDim2.fromScale(1, 1),
			ZIndex = z,
			Visible = false,
			Parent = card,
		})
	end
	local back, top, facing = layer("Back", 1), layer("Top", 8), layer("Info", 7)
	board.back, board.top, board.info = back, top, facing

	local body = Ui.box({
		Name = "Body",
		Position = UDim2.fromOffset(14, 26),
		Size = if board.stage >= 3 then LONG else SHORT,
		BackgroundColor3 = C.text,
		Parent = back,
	}, 14)
	Theme.gradient(body, { color:Lerp(C.ink, 0.45), CardKit.body(color), C.ink })
	Ui.border(body, if mine then 9 else 6, rim)
	board.body = body

	-- the owner, the biggest thing on it
	local art = CardKit.art(back, 30, 56, PX - 60, 204)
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
	words({
		Name = "PlayerName",
		Position = UDim2.fromOffset(26, 6),
		Size = UDim2.fromOffset(PX - 52, 50),
		ZIndex = 7,
		Text = info.name,
		Parent = title,
	}, 48)

	local ribbon = band(top, 0, if mine then 50 else 40, if mine then C.gold else color)
	ribbon.Name = "Ribbon"
	local room = PlayerTag.place(board.room)
	words({
		Name = "Whose",
		Position = UDim2.fromOffset(26, 5),
		Size = UDim2.new(0, PX - 52, 1, -12),
		ZIndex = 7,
		Text = if mine then "★ YOUR ARCADE ★" else string.upper(room),
		Parent = ribbon,
	}, if mine then 34 else 26)

	local rows: { Frame } = {}

	-- how often they have been reborn
	local reborn = Ui.clear({
		Name = "Reborn",
		Position = UDim2.fromOffset(0, 318),
		Size = UDim2.fromOffset(PX, 50),
		ZIndex = 6,
		Parent = facing,
	})
	Ui.make("UIListLayout", {
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Parent = reborn,
	})
	Tag.new(reborn, { tag = "rebirth", text = "Rebirth", value = tostring(info.rebirth), theme = "rebirth" }, 28, 48)
	table.insert(rows, reborn)

	local facts = Ui.clear({
		Name = "Facts",
		Position = UDim2.fromOffset(24, 370),
		Size = UDim2.fromOffset(PX - 48, 74),
		ZIndex = 6,
		Parent = facing,
	})
	local best = Rarity.Order[player:GetAttribute("Tier") or 1] or Rarity.Order[1]
	local list = {
		{ name = "Coins", icon = "coins", value = Ui.short(player:GetAttribute("Coins") or 0), color = C.gold },
		{ name = "Toys", icon = "toys", value = Ui.number(player:GetAttribute("Found") or 0), color = C.text },
		{ name = "Best", icon = "machine", value = best, color = Tag.rarity(best).color:Lerp(C.text, 0.3) },
	}
	local wide = (PX - 48 - 12) / 3
	for i, fact in list do
		local tile = Ui.box({
			Name = fact.name,
			Position = UDim2.fromOffset((i - 1) * (wide + 6), 0),
			Size = UDim2.fromOffset(wide, 74),
			BackgroundColor3 = C.ink,
			BackgroundTransparency = 0.2,
			ZIndex = 6,
			Parent = facts,
		}, 8)
		Ui.border(tile, 2, color:Lerp(C.ink, 0.25))
		local icon = Icons.new(fact.icon, 40, tile)
		icon.AnchorPoint, icon.Position, icon.ZIndex = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 0), 7
		words({
			Name = "Value",
			Position = UDim2.new(0, 3, 0, 40),
			Size = UDim2.new(1, -6, 0, 31),
			TextColor3 = fact.color,
			ZIndex = 7,
			Text = fact.value,
			Parent = tile,
		}, 34, Theme.Fonts.value)
		table.insert(rows, tile)
	end

	local press = Ui.button({
		parent = facing,
		face = if mine then "yellow" else "cyan",
		text = if mine then "MY STATS" else "VIEW",
		size = UDim2.fromOffset(208, 46),
		position = UDim2.fromOffset(PX / 2, 450),
		anchor = Vector2.new(0.5, 0),
		textSize = 32,
		glow = false,
	}, function()
		PlayerCard.open(player.UserId)
	end)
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
				Parent = top,
			})
			Ui.make("UIListLayout", {
				HorizontalAlignment = if corner == 0
					then Enum.HorizontalAlignment.Left
					else Enum.HorizontalAlignment.Right,
				Parent = holder,
			})
			Tag.new(holder, spec :: any, 17, 30)
		end
	end
	board.rows = rows
	-- a redraw keeps what was open
	back.Visible, top.Visible, facing.Visible = board.stage >= 2, board.stage >= 2, board.stage >= 3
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
	local spot = Ui.make("Part", {
		Name = "Spot" .. room,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Transparency = 1,
		Size = Vector3.one,
		CFrame = CFrame.new(OwnerBoards.spot(room)),
		Parent = home(),
	}) :: BasePart
	-- in PlayerGui, where a BillboardGui's button takes input
	local gui = Ui.make("BillboardGui", {
		Name = "OwnerBoard" .. room,
		Adornee = spot,
		LightInfluence = 0,
		ResetOnSpawn = false,
		ClipsDescendants = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		MaxDistance = FAR + SPARE + 20,
		Enabled = false,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	}) :: BillboardGui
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
		back = card, -- until it is drawn
		top = card,
		info = card,
		body = card,
		spin = function() end,
		stage = 1,
		grow = ALONE,
		shift = Vector2.zero,
		ticket = {},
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

-- grows a layer in, or shrinks it away
local function open(board: Board, part: Frame, on: boolean)
	local ticket = (board.ticket[part] or 0) + 1
	board.ticket[part] = ticket
	local scale = Anim.scale(part)
	if Anim.reduced() then
		scale.Scale, part.Visible = 1, on
	elseif on then
		scale.Scale, part.Visible = 0.3, true
		Anim.tween(scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	else
		Anim.tween(scale, 0.18, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		task.delay(0.18, function()
			if board.ticket[part] == ticket then
				part.Visible = false
			end
		end)
	end
end

-- 1: the owner and their name. 2: with the back and top bar. 3: everything
local function setStage(board: Board, stage: number)
	local was = board.stage
	board.stage = stage
	board.gui.Active = stage == 3 -- only its button may take a click or a tap
	if (stage >= 2) ~= (was >= 2) then
		open(board, board.back, stage >= 2)
		open(board, board.top, stage >= 2)
		local at = UDim2.new(0.5, 0, 0.5, if stage >= 2 then 0 else DROP)
		if Anim.reduced() then
			board.card.Position = at
		else
			Anim.tween(board.card, 0.3, { Position = at }, Enum.EasingStyle.Quart)
		end
	end
	if (stage == 3) ~= (was == 3) then
		local size = if stage == 3 then LONG else SHORT
		if Anim.reduced() then
			board.body.Size = size
		else
			Anim.tween(board.body, 0.3, { Size = size }, Enum.EasingStyle.Back)
		end
		open(board, board.info, stage == 3)
		if stage == 3 then
			Anim.stagger(board.rows :: any, { delay = 0.1, from = 0.4, rise = 14 })
		end
	end
end

-- it arrives far off as it would at any distance: a bounce, then the layers its distance calls for
local function show(board: Board, stage: number)
	board.shown, board.turn = true, board.turn + 1
	board.page.Parent, board.gui.Enabled = board.gui, true
	board.stage, board.grow, board.shift = 1, if stage == 1 then ALONE else 1, Vector2.zero
	board.back.Visible, board.top.Visible, board.info.Visible = false, false, false
	board.body.Size = SHORT
	board.card.Position = UDim2.new(0.5, 0, 0.5, DROP)
	setStage(board, stage)
	local scale = Anim.scale(board.card)
	if Anim.reduced() then
		scale.Scale = 1
		return
	end
	scale.Scale = 0.2
	Anim.tween(scale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
end

local function hide(board: Board)
	board.shown, board.turn = false, board.turn + 1
	local turn = board.turn
	board.gui.Active = false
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

-- the stage for a distance; `now` is the one it is in, which holds on a little past its edge
local function stageAt(distance: number, now: number): number
	if distance < FULL + (if now == 3 then SPARE else 0) then
		return 3
	end
	return if distance < OPEN + (if now >= 2 then SPARE else 0) then 2 else 1
end

-- which Arcade a point is inside, grown or not
local function inside(point: Vector3): number?
	for room = 1, #Layout.rooms do
		if Rooms.contains(room, 0, point) then
			return room
		end
	end
	return nil
end

-- how far along the line from the arch to `eye` to draw the card (0 in the arch, 1 at the camera): past
-- its own side's statue, or the one across the hall too when you stand beyond that one
local function pull(spot: Vector3, eye: Vector3, distance: number): number
	local side = math.sign(spot.Z)
	local out = (spot.Z - eye.Z) * side -- studs the camera is out from the wall
	local near = math.abs(spot.Z) - Layout.statuePedestals.z - FRONT
	if out <= near then
		return 0 -- already in front of the statue
	end
	local far = math.abs(spot.Z) + Layout.statuePedestals.z - FRONT
	local past = math.abs(spot.Z) + (if out > far then 1 else -1) * Layout.statuePedestals.z + FRONT
	return math.clamp(past / out, 0, math.max(0, 1 - KEEP / distance))
end

type Place = {
	board: Board,
	spot: Vector3,
	eye: Vector3,
	distance: number,
	tall: number, -- studs high, were it drawn in the arch
	forward: number, -- see `pull`
	x: number, -- where its middle lands on screen, and how much of it is showing there, in pixels
	y: number,
	wide: number,
	high: number,
	per: number, -- pixels to a stud at the arch
}

-- how far each card must move on screen so that none covers a nearer one: to the closest spot beside,
-- above or below the others that is free and still on screen
local function shifts(places: { Place }, view: Vector2): { [Board]: Vector2 }
	table.sort(places, function(a, b)
		return a.distance < b.distance
	end)
	local taken: { Place } = {}
	local moved = {}
	for _, place in places do
		local function free(x: number, y: number): boolean
			for _, other in taken do
				if
					math.abs(x - other.x) < (place.wide + other.wide) / 2 + GAP - 0.5
					and math.abs(y - other.y) < (place.high + other.high) / 2 + GAP - 0.5
				then
					return false
				end
			end
			return true
		end
		local best, x, y = math.huge, place.x, place.y
		if not free(x, y) then
			local across, down = { place.x }, { place.y }
			for _, other in taken do
				local wide, high = (place.wide + other.wide) / 2 + GAP, (place.high + other.high) / 2 + GAP
				table.insert(across, other.x - wide)
				table.insert(across, other.x + wide)
				table.insert(down, other.y - high)
				table.insert(down, other.y + high)
			end
			for _, tryX in across do
				for _, tryY in down do
					local off = (tryX - place.x) ^ 2 + (tryY - place.y) ^ 2
					-- moved, it stays wholly on screen
					local kept = (tryX == place.x or (tryX >= place.wide / 2 and tryX <= view.X - place.wide / 2))
						and (tryY == place.y or (tryY >= TOP + place.high / 2 and tryY <= view.Y - place.high / 2))
					if off < best and kept and free(tryX, tryY) then
						best, x, y = off, tryX, tryY
					end
				end
			end
		end
		moved[place.board] = Vector2.new(x - place.x, y - place.y)
		place.x, place.y = x, y
		table.insert(taken, place)
	end
	return moved
end

local last = 0

-- `clear` puts them all away: a window, the title screen, a machine's or the fight camera has the view
function OwnerBoards.update(clear: boolean)
	local camera = Workspace.CurrentCamera
	local eye = camera.CFrame.Position
	local view = camera.ViewportSize
	-- pixels to a stud, a stud away
	local focal = view.Y / 2 / math.tan(math.rad(camera.FieldOfView) / 2)
	-- pixels to a pixel of the drawing, at the least
	local least = math.max(LEAST, SHARE * math.min(view.Y, view.X * 0.6)) / ALONE_PY
	local places: { Place } = {}
	local away = clear or inside(eye) ~= nil
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local body = root and root.Position
	local within = body and inside(body)
	local now = os.clock()
	local step = math.clamp(now - last, 0, 0.1)
	last = now
	local calm = Settings.on("calm") or Anim.reduced()
	for _, board in boards do
		local spot = board.spot.Position
		local distance = (spot - eye).Magnitude
		-- how far you still have to walk
		local walk = (((body or eye) - spot) * Vector3.new(1, 0, 1)).Magnitude
		local spare = if board.shown then 0 else 3
		local wanted = not away
			and within ~= board.room
			and distance < FAR + (if board.shown then SPARE else 0)
			and distance > CAMERA_NEAR + spare
			and walk > BODY_NEAR + spare
		if wanted and not board.shown then
			show(board, stageAt(walk, 1))
		elseif not wanted and board.shown then
			hide(board)
		elseif wanted then
			local stage = stageAt(walk, board.stage)
			if stage ~= board.stage then
				setStage(board, stage)
			end
		end
		if board.shown then
			local target = if board.stage == 1 then ALONE else 1
			board.grow += (target - board.grow) * math.min(1, step * 10)
			local point = camera:WorldToViewportPoint(spot)
			local per = focal / math.max(point.Z, 1)
			local mine = if board.mine then YOURS else 1
			local tall = math.max(TALL * board.grow, least * PY / per) * mine
			local drawn = tall * per / PY -- pixels to a pixel of the drawing
			table.insert(places, {
				board = board,
				spot = spot,
				eye = eye,
				distance = distance,
				tall = tall,
				forward = pull(spot, eye, distance),
				x = point.X,
				y = point.Y,
				wide = PX * drawn,
				high = (if board.stage == 1 then ALONE_PY else PY) * drawn,
				per = per,
			})
			if not calm and board.stage >= 2 then
				board.spin(now)
			end
		end
	end
	local moved = shifts(places, view)
	for _, place in places do
		local board, forward = place.board, place.forward
		board.shift += (moved[board] - board.shift) * math.min(1, step * 10)
		local aside = camera.CFrame.RightVector * (board.shift.X / place.per)
			- camera.CFrame.UpVector * (board.shift.Y / place.per)
		local bob = if board.mine and not calm then math.sin(now * 1.8) * 0.2 else 0
		local tall = place.tall * (1 - forward)
		board.gui.Size = UDim2.fromScale(tall * PX / PY, tall)
		board.gui.StudsOffsetWorldSpace = (place.eye - place.spot) * forward
			+ (aside + Vector3.new(0, bob, 0)) * (1 - forward)
	end
end

return OwnerBoards
