-- The title screen, over the camera tour of the arcade (Panorama.luau). Everything sits in one
-- centred column: the logo, a very big PLAY, SHOP and REWARDS, then a row of small tiles. The
-- rest of the menus wait on the play screen's tray (Dock.luau). A window opens on top of it and
-- shuts back to it; only PLAY goes into the game. Someone who has not played yet gets the logo,
-- PLAY with a tapping hand, and a gear in the corner (`newcomer`).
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
local TapHand = require(script.Parent.TapHand)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Menu = {}

-- the two big buttons under PLAY. `opens`: the window its tooltip tells about (Tips.menu)
local MAIN = {
	{ id = "shop", text = "SHOP", face = "pink", icon = "shop", opens = "shop" },
	{ id = "rewards", text = "REWARDS", face = "mint", icon = "gift", opens = "rewards" },
}

-- the title's own pages, along the bottom: small and all one color, so PLAY stands out
local PAGES = {
	{ id = "howto", text = "HOW TO PLAY", short = "GUIDE", icon = "help" },
	{ id = "progress", text = "PROGRESS", short = "PROGRESS", icon = "trophy" },
	{ id = "settings", text = "SETTINGS", short = "SETTINGS", icon = "gear" },
	{ id = "changelog", text = "CHANGELOG", short = "NEWS", icon = "quests" },
}

-- every height and place in the column, for a computer and for a phone
local function measures(compact: boolean)
	if compact then
		return { width = 700, height = 340, logo = 104, play = 108, playWide = 380, playHigh = 82, playText = 56,
			main = 202, mainHigh = 60, pages = 272, tileHigh = 54, gap = 12, slim = 190 }
	end
	return { width = 900, height = 614, logo = 220, play = 234, playWide = 580, playHigh = 142, playText = 96,
		main = 402, mainHigh = 100, pages = 520, tileHigh = 82, gap = 14, slim = 376 }
end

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
	update: (state: any) -> (),
	select: () -> (), -- hands a gamepad the PLAY button
	leave: () -> (), -- PLAY: the pieces fly off, the shade lifts, and the title is gone
}

-- used until the logo picture is uploaded
local function plainLogo(parent: Instance, compact: boolean)
	local size = if compact then 52 else 104
	local smash = Ui.text({ Name = "Smash", Size = UDim2.new(1, 0, 0, size * 1.05), FontFace = Theme.Fonts.button, TextSize = size,
		Text = "SMASH", TextWrapped = false, Rotation = -3, Parent = parent })
	Theme.marquee(smash)
	local toy = Ui.text({ Name = "Toy", Position = UDim2.fromOffset(0, size * 1.05), Size = UDim2.new(1, 0, 0, size * 0.8),
		FontFace = Theme.Fonts.button, TextSize = size * 0.75, Text = "A TOY", TextColor3 = C.blue, TextWrapped = false,
		Parent = parent })
	Theme.outline(toy)
end

local function logo(parent: Instance, compact: boolean)
	local height = measures(compact).logo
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

-- a button's picture: its crest, or its icon while that loads or where there is none
local function crest(parent: Instance, info: any, size: number): GuiObject
	if not Art.ready("crest_" .. info.id) then
		return Icons.new(info.icon, math.floor(size * 0.8), parent)
	end
	local art = Art.new("crest_" .. info.id, { Size = UDim2.fromOffset(size, size), Parent = parent })
	Preload.cover(art :: ImageLabel, function(label)
		local icon = Icons.new(info.icon, math.floor(size * 0.7), label)
		icon.AnchorPoint, icon.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
		return icon
	end)
	return art
end

-- a wide button: its picture standing out of the left end, its name in the rest
local function mainButton(parent: Instance, compact: boolean, order: number, info: any, onClick: () -> ()): (Ui.Button, (string?) -> ())
	local m = measures(compact)
	local width, height = (m.playWide - m.gap) / 2, m.mainHigh
	local holder = Ui.clear({ Name = "Holder", LayoutOrder = order, Size = UDim2.fromOffset(width, height), Parent = parent })
	local button = Ui.button({ parent = holder, face = info.face, size = UDim2.fromOffset(width, height),
		textSize = if compact then 24 else 40, text = info.text }, onClick)
	button.root.Name = "Title_" .. info.id
	local size = height + (if compact then 8 else 16)
	button.label.Position = UDim2.fromOffset(size - (if compact then 8 else 12), 0)
	button.label.Size = UDim2.new(1, -size + (if compact then 2 else 4), 1, -math.floor(height / 10))
	button.label.ZIndex = 3
	local art = crest(button.body, info, size)
	art.AnchorPoint = Vector2.new(0, 0.5)
	art.Position = UDim2.new(0, if compact then 2 else 4, 0.5, if compact then -6 else -10)
	art.ZIndex = 2
	Tooltip.attach(button.root, function()
		return Tips.menu(info)
	end, { side = "top" })
	button.root.MouseEnter:Connect(function()
		Anim.wiggle(art)
	end)
	return button, Ui.badge(button.body, if compact then 26 else 38)
end

-- a small tile: its icon over its name
local function tile(parent: Instance, compact: boolean, order: number, info: any, onClick: () -> ()): Ui.Button
	local m = measures(compact)
	local width, height = (m.playWide - m.gap * (#PAGES - 1)) / #PAGES, m.tileHigh
	local holder = Ui.clear({ Name = "Holder", LayoutOrder = order, Size = UDim2.fromOffset(width, height), Parent = parent })
	local button = Ui.button({ parent = holder, face = "violet", size = UDim2.fromOffset(width, height),
		textSize = if compact then 15 else 20, text = if compact then info.short else info.text }, onClick)
	button.root.Name = "Title_" .. info.id
	button.label.AnchorPoint = Vector2.new(0, 1)
	button.label.Position = UDim2.new(0, 0, 1, if compact then -7 else -10)
	button.label.Size = UDim2.new(1, 0, 0, if compact then 17 else 24)
	local icon = Icons.new(info.icon, if compact then 26 else 42, button.body)
	icon.AnchorPoint, icon.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, if compact then 3 else 6)
	icon.ZIndex = 2
	return button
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

-- builds the title into `parent`; `choose` gets "play" or the id of a window in MAIN or PAGES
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
		Size = UDim2.fromOffset(measures(compact).width, measures(compact).height), Parent = content })

	local m = measures(compact)
	logo(column, compact)

	-- PLAY breathes on a holder of its own: the button's own size answers the pointer
	local playAt = Ui.clear({ Name = "PlayHolder", AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, m.play + m.playHigh / 2), Size = UDim2.fromOffset(m.playWide, m.playHigh), Parent = column })
	local play = Ui.button({ parent = playAt, face = "lime", text = "PLAY", icon = "play", together = true,
		size = UDim2.fromOffset(m.playWide, m.playHigh), textSize = m.playText }, function()
		choose("play")
	end)
	play.root.Name = "Title_play"
	KeyControls.badge(play, "action", { press = function()
		choose("play")
	end })
	Tooltip.attach(play.root, Tips.play)
	Anim.breathe(playAt, 1.04, 1.3)

	local logoHolder = column:FindFirstChild("Logo") :: GuiObject
	local pieces: { Piece } = {
		{ thing = logoHolder, away = Vector2.new(0, -420), after = 0.02 },
		{ thing = play.root, from = 0, after = 0 },
	}
	local badges: { [string]: (string?) -> () } = {}
	local arriving: { GuiObject } = { play.body }
	local function row(name: string, at: number, height: number): Frame
		local frame = Ui.clear({ Name = name, Position = UDim2.fromOffset(0, at), Size = UDim2.new(1, 0, 0, height), Parent = column })
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, m.gap), Parent = frame })
		return frame
	end
	local main = row("Main", m.main, m.mainHigh)
	for i, info in MAIN do
		local button, badge = mainButton(main, compact, i, info, function()
			choose(info.id)
		end)
		badges[info.id] = badge
		table.insert(arriving, button.body)
		table.insert(pieces, { thing = button.root, away = Vector2.new(if i == 1 then -900 else 900, 0), after = 0.03 })
	end

	local pages = row("Pages", m.pages, m.tileHigh)
	local holders: { [string]: GuiObject } = {}
	for i, info in PAGES do
		local button = tile(pages, compact, i, info, function()
			choose(info.id)
		end)
		holders[info.id] = button.root.Parent :: GuiObject
		Tooltip.attach(button.root, function()
			return if info.id == "settings" then Tips.settings() else Tips.title(info.id, Changelog.Version)
		end, { side = "top" })
		table.insert(arriving, button.body)
		table.insert(pieces, { thing = button.root, away = Vector2.new(0, 300), after = i * 0.02 })
	end

	-- a newcomer's SETTINGS is only a gear in the top right corner, where the coins will be
	local corner = Ui.clear({ Name = "Corner", Size = UDim2.fromScale(1, 1), Parent = content })
	local gearSize = if compact then 48 else 64
	local gear = Ui.button({ parent = corner, face = "violet", icon = "gear", anchor = Vector2.new(1, 0),
		position = UDim2.new(1, if compact then -16 else -36, 0, if compact then 12 else 28),
		size = UDim2.fromOffset(gearSize, gearSize) }, function()
		choose("settings")
	end)
	gear.root.Name = "Title_gear"
	Tooltip.attach(gear.root, Tips.settings, { side = "bottom" })
	table.insert(arriving, gear.body)
	table.insert(pieces, { thing = gear.root, away = Vector2.new(320, 0), after = 0.04 })

	-- and a hand that taps PLAY, for someone who does not read
	local hand = TapHand.new(play.root, if compact then 3 else 5)
	hand.Position = UDim2.fromScale(0.8, 0.62)

	-- NEW on the changelog's button until this update's news was seen
	local news = holders.changelog
	local fresh = Ui.box({ Name = "NewTag", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -8, 0, 2),
		Size = UDim2.fromOffset(if compact then 44 else 58, if compact then 20 else 26), BackgroundColor3 = C.red, Rotation = 8,
		Visible = false, ZIndex = 6, Parent = news }, 6)
	Ui.border(fresh, 2)
	Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.button, TextSize = if compact then 14 else 19, Text = "NEW",
		TextWrapped = false, ZIndex = 7, Parent = fresh })

	-- top right: the coins; under the logo's left, which part of the arcade is on show
	local extras = Ui.clear({ Name = "Extras", Size = UDim2.fromScale(1, 1), Parent = content })
	local wallet = Ui.clear({ Name = "Wallet", AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, if compact then -16 else -36, 0, if compact then 12 else 28),
		Size = UDim2.fromOffset(240, 56), Parent = extras })
	Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Right, Parent = wallet })
	local pill, coins = Ui.coins(wallet, if compact then 18 else 28)
	Tooltip.attach(pill, Tips.coins, { side = "bottom", tap = true })
	pill.Visible = false -- until the server says how many
	local stop = sign(extras, compact)
	table.insert(pieces, { thing = wallet, away = Vector2.new(320, 0), after = 0.04 })
	table.insert(pieces, { thing = extras:FindFirstChild("NowShowing") :: GuiObject, away = Vector2.new(-380, 0), after = 0.04 })

	-- slim: nothing but the logo, PLAY, its hand and the gear
	local function slim(on: boolean)
		main.Visible, pages.Visible, extras.Visible = not on, not on, not on
		corner.Visible, hand.Visible = on, on
		column.Size = UDim2.fromOffset(m.width, if on then m.slim else m.height)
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
		update = function(state: any)
			if not known and not newcomer(state) then
				known = true
				slim(false)
			end
			pill.Visible = true
			Ui.setCoins(coins, state.coins)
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
