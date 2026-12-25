-- The title screen, over the camera tour of the arcade (Panorama.luau). Everything sits in one
-- centred column: the logo, PLAY, the STORE and MY STUFF shelves, then the title's own pages.
-- A window opens on top of it and shuts back to it; only PLAY goes into the game. Someone who
-- has not played yet gets PLAY and SETTINGS alone (`newcomer`).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Economy"))
local Tour = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Tour"))

local KeyControls = require(script.Parent.Controls)
local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local Changelog = require(script.Parent.Changelog)
local Icons = require(script.Parent.Icons)
local Panorama = require(script.Parent.Panorama)
local Preload = require(script.Parent.Preload)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Menu = {}

-- the picture buttons, on their shelves. `opens`: the window its tooltip tells about (Tips.menu)
local SHELVES = {
	{ title = "STORE", face = "pink", buttons = {
		{ id = "shop", text = "SHOP", face = "pink", icon = "shop", opens = "shop" },
		{ id = "upgrades", text = "UPGRADES", face = "yellow", icon = "up", opens = "upgrades" },
	} },
	{ title = "MY STUFF", face = "cyan", buttons = {
		{ id = "prizes", text = "ODDS", face = "cyan", icon = "claw", opens = "machine" },
		{ id = "items", text = "ITEMS", face = "orange", icon = "bag", opens = "items" },
		{ id = "book", text = "BOOK", face = "violet", icon = "book", opens = "book" },
		{ id = "rewards", text = "REWARDS", face = "mint", icon = "gift", opens = "rewards" },
	} },
}

-- the title's own pages, along the bottom
local PAGES = {
	{ id = "howto", text = "HOW TO PLAY", short = "GUIDE", face = "cyan", icon = "help" },
	{ id = "progress", text = "PROGRESS", short = "PROGRESS", face = "lime", icon = "trophy" },
	{ id = "settings", text = "SETTINGS", short = "SETTINGS", face = "violet", icon = "gear" },
	{ id = "changelog", text = "CHANGELOG", short = "NEWS", face = "violet", icon = "quests" },
}

-- nothing won, no claw plays, no coins sold for: the rest of the title waits for later
local function newcomer(state: any): boolean
	return next(state.won or {}) == nil and (state.grabs or 0) == 0 and (state.rebirths or 0) == 0
		and state.coins == Economy.Start.coins
end

-- a thing on the title and where it goes while a window is up: `away` in pixels, or `from` to shrink to
type Piece = { thing: GuiObject, away: Vector2?, from: number?, after: number }

export type Controls = {
	screen: Panorama.Screen,
	show: (boolean) -> (), -- false while a window is over the title
	update: (state: any, buys: number, books: number) -> (),
	select: () -> (), -- hands a gamepad the PLAY button
	leave: () -> (), -- PLAY: the pieces fly off, the shade lifts, and the title is gone
}

-- used until the logo picture is uploaded
local function plainLogo(parent: Instance, compact: boolean)
	local size = if compact then 58 else 118
	local smash = Ui.text({ Name = "Smash", Size = UDim2.new(1, 0, 0, size * 1.05), FontFace = Theme.Fonts.button, TextSize = size,
		Text = "SMASH", TextWrapped = false, Rotation = -3, Parent = parent })
	Theme.marquee(smash)
	local toy = Ui.text({ Name = "Toy", Position = UDim2.fromOffset(0, size * 1.05), Size = UDim2.new(1, 0, 0, size * 0.8),
		FontFace = Theme.Fonts.button, TextSize = size * 0.75, Text = "A TOY", TextColor3 = C.blue, TextWrapped = false,
		Parent = parent })
	Theme.outline(toy)
end

local function logo(parent: Instance, compact: boolean)
	local height = if compact then 116 else 250
	local holder = Ui.clear({ Name = "Logo", Size = UDim2.new(1, 0, 0, height), Parent = parent })
	if not Art.ready("logo") then
		plainLogo(holder, compact)
		return
	end
	local width = height * Art.aspect("logo")
	local back = Art.new("burst", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width * 1.25, width * 1.25), ImageColor3 = C.pink, ImageTransparency = 0.5, Parent = holder })
	Anim.shimmer(back, 15, 24)
	local picture = Art.new("logo", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width, height), ZIndex = 2, Parent = holder })
	Preload.cover(picture, function(label)
		local words = Ui.clear({ Name = "Words", Size = UDim2.fromScale(1, 1), Parent = label })
		plainLogo(words, compact)
		return words
	end)
	Anim.open(picture, { from = 0.55, seconds = 0.5 })
	Anim.sway(picture, 1.2, 4.5)
end

-- a button with its picture standing on it and its name along the bottom; returns its body and its badge
local function pictureButton(parent: Instance, compact: boolean, order: number, info: any, onClick: () -> ()): (GuiObject, (string?) -> ())
	local width, height = if compact then 84 else 130, if compact then 72 else 118
	local button = Ui.button({ parent = parent, face = info.face, order = order, size = UDim2.fromOffset(width, height),
		textSize = if compact then 15 else 24, text = info.text }, onClick)
	button.root.Name = "Title_" .. info.id
	local strip = if compact then 24 else 38
	button.label.AnchorPoint = Vector2.new(0, 1)
	button.label.Position = UDim2.new(0, 0, 1, if compact then -7 else -12)
	button.label.Size = UDim2.new(1, 0, 0, strip)
	button.label.ZIndex = 3
	local size = if compact then 60 else 102 -- kept clear of the shelf's name
	local art: GuiObject
	if Art.ready("crest_" .. info.id) then
		art = Art.new("crest_" .. info.id, { Size = UDim2.fromOffset(size, size), Parent = button.body })
		Preload.cover(art :: ImageLabel, function(label)
			local icon = Icons.new(info.icon, math.floor(size * 0.7), label)
			icon.AnchorPoint, icon.Position = Vector2.new(0.5, 1), UDim2.fromScale(0.5, 1)
			return icon
		end)
	else
		size = math.floor(size * 0.85)
		art = Icons.new(info.icon, size, button.body)
	end
	art.AnchorPoint = Vector2.new(0.5, 1)
	art.Position = UDim2.new(0.5, 0, 1, if compact then -23 else -36)
	art.ZIndex = 2
	Tooltip.attach(button.root, function()
		return Tips.menu(info)
	end, { side = "top" })
	button.root.MouseEnter:Connect(function()
		Anim.wiggle(art)
	end)
	return button.body, Ui.badge(button.body, if compact then 24 else 34)
end

-- one shelf: a lit card with its name, holding its picture buttons
local function shelf(parent: Instance, compact: boolean, order: number, info: any, choose: (string) -> (),
	badges: { [string]: (string?) -> () }, arriving: { GuiObject }): GuiObject
	local width, height = if compact then 84 else 130, if compact then 72 else 118
	local gap, pad = if compact then 8 else 12, if compact then 8 else 14
	local head = if compact then 26 else 46
	local count = #info.buttons
	local color = Theme.Faces[info.face][1]
	local card = Ui.card({ Name = "Shelf_" .. info.title, LayoutOrder = order, BackgroundTransparency = 0.25,
		Size = UDim2.fromOffset(count * width + (count - 1) * gap + pad * 2, head + height + pad) }, color)
	-- the row places the holder; the card inside it is free to fly off
	local holder = Ui.clear({ Name = "Holder", LayoutOrder = order, Size = card.Size, Parent = parent })
	card.Parent = holder
	local title = Ui.text({ Position = UDim2.fromOffset(0, if compact then 2 else 5), Size = UDim2.new(1, 0, 0, if compact then 18 else 28),
		FontFace = Theme.Fonts.heading, TextSize = if compact then 14 else 21, Text = info.title, TextWrapped = false,
		Parent = card })
	Theme.neon(title, color)
	local row = Ui.clear({ Position = UDim2.fromOffset(pad, head), Size = UDim2.new(1, -pad * 2, 0, height), Parent = card })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, gap), Parent = row })
	for i, button in info.buttons do
		local body, badge = pictureButton(row, compact, i, button, function()
			choose(button.id)
		end)
		badges[button.id] = badge
		table.insert(arriving, body)
	end
	return card
end

-- the picture and color of each stop of the camera tour (shared/Tour), by its name
local STOPS = {
	["ARCADE HALL"] = { "map", "cyan" },
	["CLAW MACHINE"] = { "claw", "pink" },
	["THE GREAT TREE"] = { "star", "mint" },
	["THE BIG SMASH"] = { "hammer", "orange" },
	["TOOL SHOP"] = { "shop", "violet" },
	["SMASH PAD"] = { "power", "orange" },
	["YOUR ARCADE"] = { "room", "lime" },
}

-- the corner card that says which part of the arcade is on show: its picture, its name on a band in its
-- color, and a block for each stop, the one showing filling as the camera moves
local function sign(parent: Instance, compact: boolean): (number, number, string) -> ()
	local width, height = if compact then 176 else 284, if compact then 42 else 64
	local tile = height
	local holder = Ui.clear({ Name = "NowShowing",
		Position = UDim2.fromOffset(if compact then 16 else 36, if compact then 62 else 76),
		Size = UDim2.fromOffset(width, height), Parent = parent })
	local card, rim = Ui.card({ Name = "Card", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.window, Parent = holder }, C.gold)
	local band = Ui.box({ Name = "Band", Position = UDim2.fromOffset(tile - 8, 4), Size = UDim2.new(1, -tile + 4, 0, height - (if compact then 18 else 26)),
		BackgroundColor3 = C.text, ZIndex = 2, Parent = card })
	local shade = Theme.gradient(band, { C.text, C.text })
	local name = Ui.text({ Name = "Place", Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -18, 1, 0), FontFace = Theme.Fonts.button,
		TextSize = if compact then 15 else 23, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd, Text = "", ZIndex = 3, Parent = band })
	Theme.outline(name)
	local picture = Ui.clear({ Name = "Picture", Position = UDim2.fromOffset(-4, -6), Size = UDim2.fromOffset(tile + 6, tile + 6), ZIndex = 4, Parent = card })
	local dots = Ui.clear({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, tile + 8, 1, if compact then -4 else -8),
		Size = UDim2.new(1, -tile - 10, 0, if compact then 6 else 9), ZIndex = 2, Parent = card })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, if compact then 3 else 5), Parent = dots })
	local lights: { Frame } = {}
	local shown: GuiObject? = nil
	return function(at: number, count: number, title: string)
		local stop = STOPS[title] or { "map", "cyan" }
		local face = Theme.Faces[stop[2]]
		rim(face[1])
		shade.Color = ColorSequence.new(face[1]:Lerp(face[3], 0.35), face[3])
		name.Text = title
		if shown then
			shown:Destroy()
		end
		local icon = Icons.new(stop[1], tile + 4, picture)
		icon.ZIndex = 4
		shown = icon
		while #lights < count do
			local light = Ui.box({ Size = UDim2.fromOffset(6, 6), LayoutOrder = #lights, BackgroundColor3 = C.edge, Parent = dots })
			Ui.box({ Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.gold, Parent = light })
			table.insert(lights, light)
		end
		for i, light in lights do
			local here = i == at
			light.Size = UDim2.fromOffset(if here then (if compact then 24 else 36) else (if compact then 6 else 9), if compact then 6 else 9)
			local fill = light:FindFirstChild("Fill") :: Frame
			fill.Visible = here
			if here then
				-- the block fills while the camera makes its move, and the name slides in with the new view
				fill.Size = UDim2.fromScale(if Anim.reduced() then 1 else 0, 1)
				if not Anim.reduced() then
					Anim.tween(fill, Tour.Seconds, { Size = UDim2.fromScale(1, 1) })
					name.Position = UDim2.fromOffset(width, 0)
					Anim.tween(name, 0.35, { Position = UDim2.fromOffset(14, 0) })
					Anim.wiggle(icon)
				end
			end
		end
		band.ClipsDescendants = true
	end
end

-- builds the title into `parent`; `choose` gets "play" or the id of a window in SHELVES or PAGES
function Menu.build(parent: Instance, compact: boolean, choose: (string) -> ()): (Frame, Controls)
	local root = Ui.clear({ Name = "Menu", Size = UDim2.fromScale(1, 1), Active = true, ZIndex = 1, Parent = parent })
	local fade = Ui.cover({ Name = "Fade", BackgroundColor3 = C.dark, Parent = root })
	-- the world dims behind the column, darker at the foot, and darker again behind a window
	local dim = Ui.cover({ Name = "Dim", BackgroundColor3 = C.dark, BackgroundTransparency = 0.6, Parent = root })
	-- hung over the screen's edges, and as dark as it gets all the way out to them, beside a phone's notch
	local foot = Ui.box({ Name = "Shade", Position = UDim2.fromScale(-Ui.Over, 0.45), Size = UDim2.fromScale(Ui.Cover, 0.55 + Ui.Over),
		BackgroundColor3 = C.dark, Parent = root })
	Ui.make("UIGradient", { Rotation = -90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(Ui.Over / (Ui.Over + 0.55), 0.25), NumberSequenceKeypoint.new(1, 1) }), Parent = foot })

	local content = Ui.clear({ Name = "Content", Size = UDim2.fromScale(1, 1), Parent = root })
	local column = Ui.clear({ Name = "Column", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(if compact then 700 else 900, if compact then 340 else 614), Parent = content })

	logo(column, compact)

	local play = Ui.button({ parent = column, face = "lime", text = "PLAY", icon = "play",
		anchor = Vector2.new(0.5, 0), position = UDim2.new(0.5, 0, 0, if compact then 120 else 260),
		size = if compact then UDim2.fromOffset(270, 52) else UDim2.fromOffset(440, 92),
		textSize = if compact then 34 else 62 }, function()
		choose("play")
	end)
	play.root.Name = "Title_play"
	KeyControls.badge(play, "action", { press = function()
		choose("play")
	end })
	Tooltip.attach(play.root, Tips.play)
	Anim.sway(play.body, 1, 1.8)

	local logoHolder = column:FindFirstChild("Logo") :: GuiObject
	local pieces: { Piece } = {
		{ thing = logoHolder, away = Vector2.new(0, -420), after = 0.02 },
		{ thing = play.root, from = 0, after = 0 },
	}
	local badges: { [string]: (string?) -> () } = {}
	local arriving: { GuiObject } = { play.body }
	local shelves = Ui.clear({ Name = "Shelves", Position = UDim2.fromOffset(0, if compact then 178 else 364),
		Size = UDim2.new(1, 0, 0, if compact then 106 else 178), Parent = column })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, if compact then 10 else 18), Parent = shelves })
	for i, info in SHELVES do
		local card = shelf(shelves, compact, i, info, choose, badges, arriving)
		table.insert(pieces, { thing = card, away = Vector2.new(if i == 1 then -900 else 900, 0), after = 0.03 })
	end

	local pages = Ui.clear({ Name = "Pages", Position = UDim2.fromOffset(0, if compact then 294 else 558),
		Size = UDim2.new(1, 0, 0, if compact then 46 else 56), Parent = column })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, if compact then 10 else 14), Parent = pages })
	local holders: { [string]: GuiObject } = {}
	for i, info in PAGES do
		local size = if compact then UDim2.fromOffset(150, 44) else UDim2.fromOffset(if info.id == "howto" then 232 else 204, 54)
		local holder = Ui.clear({ Name = "Holder", LayoutOrder = i, Size = size, Parent = pages })
		holders[info.id] = holder
		local button = Ui.button({ parent = holder, face = info.face, icon = info.icon,
			text = if compact then info.short else info.text, size = size,
			textSize = if compact then 17 else 24 }, function()
			choose(info.id)
		end)
		button.root.Name = "Title_" .. info.id
		Tooltip.attach(button.root, function()
			return if info.id == "settings" then Tips.settings() else Tips.title(info.id, Changelog.Version)
		end, { side = "top" })
		table.insert(arriving, button.body)
		table.insert(pieces, { thing = button.root, away = Vector2.new(0, 300), after = i * 0.02 })
	end

	-- NEW on the changelog's button until this update's news was seen
	local news = holders.changelog
	local fresh = Ui.box({ Name = "NewTag", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -8, 0, 2),
		Size = UDim2.fromOffset(if compact then 44 else 58, if compact then 20 else 26), BackgroundColor3 = C.red, Rotation = 8,
		Visible = false, ZIndex = 6, Parent = news }, 6)
	Ui.border(fresh, 2)
	Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.button, TextSize = if compact then 14 else 19, Text = "NEW",
		TextWrapped = false, ZIndex = 7, Parent = fresh })

	-- top right: the coins; under the logo's left, which part of the arcade is on show
	local wallet = Ui.clear({ Name = "Wallet", AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, if compact then -16 else -36, 0, if compact then 12 else 28),
		Size = UDim2.fromOffset(240, 56), Parent = content })
	Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Right, Parent = wallet })
	local pill, coins = Ui.coins(wallet, if compact then 18 else 28)
	Tooltip.attach(pill, Tips.coins, { side = "bottom", tap = true })
	pill.Visible = false -- until the server says how many
	local stop = sign(content, compact)
	table.insert(pieces, { thing = wallet, away = Vector2.new(320, 0), after = 0.04 })
	table.insert(pieces, { thing = content:FindFirstChild("NowShowing") :: GuiObject, away = Vector2.new(-380, 0), after = 0.04 })

	-- slim: the shelves and the other pages are put away, and SETTINGS moves up under PLAY
	local function slim(on: boolean)
		shelves.Visible = not on
		wallet.Visible = not on
		for id, holder in holders do
			holder.Visible = not on or id == "settings"
		end
		pages.Position = UDim2.fromOffset(0, if on then (if compact then 186 else 388) else (if compact then 294 else 558))
		column.Size = UDim2.fromOffset(if compact then 700 else 900,
			if on then (if compact then 232 else 444) else (if compact then 340 else 614))
	end
	local known = false -- the full title never goes back to the slim one
	slim(true)

	Anim.stagger(arriving, { delay = 0.25 })

	local up = true
	local controls: Controls
	controls = {
		screen = { fade = fade, stop = stop },
		show = function(on: boolean)
			if up == on then
				return
			end
			up = on
			-- a button on its way out answers no second press
			for _, object in content:GetDescendants() do
				if object:IsA("GuiButton") then
					object.Interactable = on
				end
			end
			for _, piece in pieces do
				local move = { offset = piece.away, from = piece.from, keep = piece.away ~= nil,
					delay = if on then 0.05 + piece.after else piece.after, seconds = if on then nil else 0.2 }
				if piece.thing == play.root then -- at once, so a gamepad can be handed it
					move.delay, move.keep = 0, false
				end
				if on then
					Anim.enter(piece.thing, move)
				else
					Anim.exit(piece.thing, move)
					-- an exit leaves a kept piece off the screen; put it out of sight once it is there
					local gone = if Anim.reduced() then 0 else piece.after + 0.2
					task.delay(gone, function()
						if not up and content.Parent then
							piece.thing.Visible = false
						end
					end)
				end
			end
		end,
		update = function(state: any, buys: number, books: number)
			if not known and not newcomer(state) then
				known = true
				slim(false)
			end
			pill.Visible = true
			Ui.setCoins(coins, state.coins)
			badges.upgrades(if buys > 0 then tostring(buys) else nil)
			badges.book(if books > 0 then tostring(books) else nil)
			local ready = if state.rewards then state.rewards.ready else 0
			badges.rewards(if ready > 0 then tostring(ready) else nil)
			fresh.Visible = state.news == true
		end,
		select = function()
			Ui.select(play.root)
		end,
		leave = function()
			controls.show(false)
			root.Active = false
			for _, shade in { fade, dim, foot } do
				Anim.tween(shade, 0.35, { BackgroundTransparency = 1 })
			end
			task.delay(0.45, function()
				root:Destroy()
			end)
		end,
	}
	return root, controls
end

return Menu
