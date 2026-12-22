-- The title screen: logo, PLAY, SHOP, PRIZES, BOOK and SETTINGS. Shown on joining and from the settings window.
local Anim = require(script.Parent.Anim)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Menu = {}

local function logo(parent: Instance, compact: boolean)
	local column = Ui.clear({ Size = UDim2.fromOffset(if compact then 300 else 580, if compact then 185 else 340),
		LayoutOrder = 1, Parent = parent })
	-- TextSize stops at 100, so the big title is scaled up instead
	local smash = Ui.text({ Name = "Smash", Size = UDim2.fromOffset(360, 110), FontFace = Theme.Fonts.button,
		TextSize = 100, Text = "SMASH", TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left,
		Rotation = -3, Parent = column })
	if not compact then
		-- UIScale grows from the label's corner, which keeps the left edge lined up
		Ui.make("UIScale", { Scale = 1.8, Parent = smash })
	end
	Theme.marquee(smash)
	-- it has its own UIScale, so it slides and rocks instead of popping
	Anim.slide(smash, Vector2.new(0, -60))
	Anim.sway(smash, 1.5, 3.2)

	local tile = if compact then 58 else 110
	local top = if compact then 112 else 208
	local a = Ui.text({ Position = UDim2.fromOffset(if compact then 16 else 40, top), Size = UDim2.fromOffset(tile * 0.8, tile),
		FontFace = Theme.Fonts.hit, TextSize = if compact then 58 else 100, Text = "A", Rotation = -8, Parent = column })
	Theme.shadow(a, Theme.Faces.cyan[3], 0, 4, -1)
	Theme.shadow(a, C.blue, 18, 0, -2)
	local tiles: { GuiObject } = {}
	local x = (if compact then 16 else 40) + tile * 0.8 + 8
	for i, letter in { { "T", "cyan", -6 }, { "O", "lime", 4 }, { "Y", "pink", -3 } } do
		local face = Theme.Faces[letter[2] :: string]
		local box = Ui.box({ AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(x + (i - 1) * (tile + 8) + tile / 2, top + tile / 2), Size = UDim2.fromOffset(tile, tile),
			BackgroundColor3 = face[1], Rotation = letter[3], Parent = column }, math.floor(tile / 6))
		Ui.border(box, 4)
		Theme.glow(box, face[1], 18)
		local text = Ui.text({ Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(0, math.floor(tile / 14)),
			FontFace = Theme.Fonts.button, TextSize = math.floor(tile * 0.82), Text = letter[1] :: string, Parent = box })
		Theme.outline(text, nil, 0.12)
		Anim.sway(box, 3, 2 + i * 0.3)
		table.insert(tiles, box)
	end
	Anim.stagger(tiles, { from = 0.2, delay = 0.12 })
end

-- builds the menu into `parent`; `choose` gets "play", "shop", "prizes", "book" or "settings"
function Menu.build(parent: Instance, compact: boolean, choose: (string) -> ()): (Frame, TextLabel)
	local root = Ui.box({ Name = "Menu", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.dark,
		BackgroundTransparency = 0.25, Active = true, ZIndex = 20, Parent = parent })

	local column = Ui.clear({ Position = UDim2.new(0, if compact then 60 else 84, 0, 0), Size = UDim2.new(0, 600, 1, 0),
		Parent = root })
	Ui.make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, if compact then 14 else 30),
		VerticalAlignment = Enum.VerticalAlignment.Center, Parent = column })
	logo(column, compact)

	local play = Ui.button({ parent = column, face = "lime", order = 2, text = "PLAY", icon = "play",
		size = if compact then UDim2.fromOffset(210, 54) else UDim2.fromOffset(380, 96),
		textSize = if compact then 30 else 56 }, function()
		choose("play")
	end)
	Anim.sway(play.body, 1.2, 1.8)
	local arriving: { GuiObject } = { play.body }
	local row = Ui.clear({ Size = UDim2.fromOffset(600, if compact then 44 else 64), LayoutOrder = 3, Parent = column })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, if compact then 10 else 12), Parent = row })
	for i, entry in { { "shop", "SHOP", "pink", "shop" }, { "prizes", "PRIZES", "cyan", "claw" }, { "book", "BOOK", "violet", "book" },
		{ "settings", "SETTINGS", "violet", "gear" } } do
		local button = Ui.button({ parent = row, face = entry[3], order = i, text = entry[2], icon = entry[4],
			size = if compact then UDim2.fromOffset(94, 44) else UDim2.fromOffset(138, 64),
			textSize = if compact then 14 else 20 }, function()
			choose(entry[1])
		end)
		table.insert(arriving, button.body)
	end
	Anim.stagger(arriving, { delay = 0.2 })

	local wallet = Ui.clear({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, if compact then -24 else -36, 0, if compact then 54 else 72),
		Size = UDim2.fromOffset(200, 60), Parent = root })
	Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Right, Parent = wallet })
	local _, coins = Ui.coins(wallet, if compact then 18 else 28)
	Anim.slide(wallet, Vector2.new(80, 0))
	root.BackgroundTransparency = 1
	Anim.tween(root, Anim.Time.open, { BackgroundTransparency = 0.25 })
	return root, coins
end

return Menu
