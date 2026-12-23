-- The title screen, over the camera tour of the arcade (Panorama.luau): the logo, a big PLAY and
-- one picture button for each window, and the changelog in the top corner. Shown on joining and from the settings window.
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

-- `opens`: the window its tooltip tells about (Tips.menu); settings has a tip of its own
local BUTTONS = {
	{ id = "shop", text = "SHOP", face = "pink", icon = "shop", opens = "shop" },
	{ id = "upgrades", text = "UPGRADES", face = "yellow", icon = "up", opens = "upgrades" },
	{ id = "prizes", text = "PRIZES", face = "cyan", icon = "claw", opens = "machine" },
	{ id = "book", text = "BOOK", face = "violet", icon = "book", opens = "book" },
	{ id = "items", text = "ITEMS", face = "orange", icon = "bag", opens = "items" },
	{ id = "settings", text = "SETTINGS", face = "violet", icon = "gear" },
}

-- a dark shade that thins out, so words stay readable over a moving picture
local function shade(parent: Instance, position: UDim2, size: UDim2, rotation: number, strength: number)
	local frame = Ui.box({ Name = "Shade", Position = position, Size = size, BackgroundColor3 = C.dark, Parent = parent })
	Ui.make("UIGradient", { Rotation = rotation, Transparency = NumberSequence.new(1 - strength, 1), Parent = frame })
end

-- used until the logo picture is uploaded
local function plainLogo(parent: Instance, compact: boolean)
	local size = if compact then 72 else 100
	local smash = Ui.text({ Name = "Smash", Size = UDim2.new(1, 0, 0, size * 1.1), FontFace = Theme.Fonts.button, TextSize = size,
		Text = "SMASH", TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, Rotation = -3, Parent = parent })
	Theme.marquee(smash)
	local toy = Ui.text({ Name = "Toy", Position = UDim2.fromOffset(0, size * 1.1), Size = UDim2.new(1, 0, 0, size * 0.9),
		FontFace = Theme.Fonts.button, TextSize = size * 0.8, Text = "A TOY", TextColor3 = C.blue, TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Left, Parent = parent })
	Theme.outline(toy)
end

local function logo(parent: Instance, compact: boolean)
	local height = if compact then 172 else 350
	local holder = Ui.clear({ Name = "Logo", Position = UDim2.fromOffset(if compact then 34 else 40, if compact then 10 else 18),
		Size = UDim2.fromOffset(if compact then 300 else 560, height), Parent = parent })
	if not Art.ready("logo") then
		plainLogo(holder, compact)
		return
	end
	local width = height * Art.aspect("logo")
	local back = Art.new("burst", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(width / 2, height / 2),
		Size = UDim2.fromOffset(width * 1.25, width * 1.25), ImageColor3 = C.pink, ImageTransparency = 0.45, Parent = holder })
	Anim.shimmer(back, 15, 24)
	local picture = Art.new("logo", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(width / 2, height / 2),
		Size = UDim2.fromOffset(width, height), ZIndex = 2, Parent = holder })
	Preload.cover(picture, function(label)
		local words = Ui.clear({ Name = "Words", Size = UDim2.fromScale(1, 1), Parent = label })
		plainLogo(words, compact)
		return words
	end)
	Anim.open(picture, { from = 0.55, seconds = 0.5 })
	Anim.sway(picture, 1.2, 4.5)
end

-- a button with its picture standing on it and its name along the bottom
local function pictureButton(parent: Instance, compact: boolean, order: number, info: any, onClick: () -> ()): GuiObject
	local width, height = if compact then 82 else 130, if compact then 70 else 118
	local button = Ui.button({ parent = parent, face = info.face, order = order, size = UDim2.fromOffset(width, height),
		textSize = if compact then 15 else 24, text = info.text }, onClick)
	button.root.Name = "Title_" .. info.id
	local strip = if compact then 24 else 38
	button.label.AnchorPoint = Vector2.new(0, 1)
	button.label.Position = UDim2.new(0, 0, 1, if compact then -7 else -12)
	button.label.Size = UDim2.new(1, 0, 0, strip)
	button.label.ZIndex = 3
	local size = if compact then 76 else 130
	local art: GuiObject
	if Art.ready("crest_" .. info.id) then
		art = Art.new("crest_" .. info.id, { Size = UDim2.fromOffset(size, size), Parent = button.body })
		Preload.cover(art :: ImageLabel, function(label)
			local icon = Icons.new(info.icon, math.floor(size * 0.7), label)
			icon.AnchorPoint, icon.Position = Vector2.new(0.5, 1), UDim2.fromScale(0.5, 1)
			return icon
		end)
	else
		size = math.floor(size * 0.7)
		art = Icons.new(info.icon, size, button.body)
	end
	art.AnchorPoint = Vector2.new(0.5, 1)
	art.Position = UDim2.new(0.5, 0, 1, if compact then -23 else -36)
	art.ZIndex = 2
	Tooltip.attach(button.root, function()
		return if info.opens then Tips.menu(info) else Tips.settings()
	end, { side = "top" })
	button.root.MouseEnter:Connect(function()
		Anim.wiggle(art)
	end)
	return button.body
end

-- the corner sign that says which part of the arcade is on show
local function sign(parent: Instance, compact: boolean): (number, number, string) -> ()
	local holder = Ui.clear({ Name = "NowShowing", AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, if compact then -24 else -36, 1, if compact then -14 else -34),
		Size = UDim2.fromOffset(if compact then 260 else 420, if compact then 52 else 88), Parent = parent })
	Ui.text({ Size = UDim2.new(1, 0, 0, 14), FontFace = Theme.Fonts.hint, TextSize = if compact then 12 else 16, TextColor3 = C.cream,
		TextXAlignment = Enum.TextXAlignment.Right, Text = "NOW SHOWING", Parent = holder })
	local name = Ui.text({ Position = UDim2.fromOffset(0, if compact then 14 else 20), Size = UDim2.new(1, 0, 0, if compact then 26 else 44),
		FontFace = Theme.Fonts.heading, TextSize = if compact then 22 else 38, TextXAlignment = Enum.TextXAlignment.Right,
		TextWrapped = false, Text = "", Parent = holder })
	Theme.neon(name, C.blue)
	local dots = Ui.clear({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 10), Parent = holder })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6), Parent = dots })
	local lights: { Frame } = {}
	return function(at: number, count: number, title: string)
		while #lights < count do
			table.insert(lights, Ui.box({ Size = UDim2.fromOffset(8, 8), LayoutOrder = #lights, Parent = dots }))
		end
		for i, light in lights do
			light.BackgroundColor3 = if i == at then C.gold else C.edge
			light.Size = if i == at then UDim2.fromOffset(20, 8) else UDim2.fromOffset(8, 8)
		end
		name.Text = title
	end
end

-- builds the title into `parent`; `choose` gets "play", "changelog" or the id of a window in BUTTONS
function Menu.build(parent: Instance, compact: boolean, choose: (string) -> ()): (Frame, Panorama.Screen)
	local root = Ui.clear({ Name = "Menu", Size = UDim2.fromScale(1, 1), Active = true, ZIndex = 20, Parent = parent })
	local fade = Ui.box({ Name = "Fade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.dark, Parent = root })
	shade(root, UDim2.new(), UDim2.fromScale(0.62, 1), 0, 0.88)
	shade(root, UDim2.fromScale(0, 0.55), UDim2.fromScale(1, 0.45), -90, 0.85)

	logo(root, compact)
	local left = if compact then 40 else 60
	local play = Ui.button({ parent = root, face = "lime", text = "PLAY", icon = "play",
		position = UDim2.new(0, left, 1, if compact then -192 else -346),
		size = if compact then UDim2.fromOffset(230, 56) else UDim2.fromOffset(400, 104),
		textSize = if compact then 34 else 64 }, function()
		choose("play")
	end)
	play.root.Name = "Title_play"
	Tooltip.attach(play.root, Tips.play)
	Anim.sway(play.body, 1, 1.8)

	local row = Ui.clear({ Name = "Row", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, left, 1, if compact then -18 else -36),
		Size = UDim2.fromOffset(if compact then 532 else 840, if compact then 70 else 118), Parent = root })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, if compact then 8 else 12), Parent = row })
	local arriving: { GuiObject } = { play.body }
	for i, info in BUTTONS do
		table.insert(arriving, pictureButton(row, compact, i, info, function()
			choose(info.id)
		end))
	end
	-- top right: the version the game is at, and what changed
	local log = Ui.button({ parent = root, face = "violet", text = `v{Changelog.Version}  CHANGELOG`, anchor = Vector2.new(1, 0),
		position = UDim2.new(1, if compact then -24 else -36, 0, if compact then 14 else 28),
		size = if compact then UDim2.fromOffset(210, 44) else UDim2.fromOffset(330, 60),
		textSize = if compact then 18 else 28 }, function()
		choose("changelog")
	end)
	log.root.Name = "Title_changelog"
	table.insert(arriving, log.body)
	Anim.stagger(arriving, { delay = 0.25 })

	return root, { fade = fade, stop = sign(root, compact) }
end

return Menu
