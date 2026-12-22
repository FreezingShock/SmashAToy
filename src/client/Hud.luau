-- Everything on screen: coins, side buttons, the toy and bag bars, the tool slots, pop-ups,
-- and which of the windows is open. Layouts follow the UI design:
-- a 1280x720 one for computers and an 844x390 one for phones.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local HudLayout = require(Shared:WaitForChild("HudLayout"))
local Tools = require(Shared:WaitForChild("Tools"))
local Workers = require(Shared:WaitForChild("Workers"))

local Anim = require(script.Parent.Anim)
local Book = require(script.Parent.Book)
local ClawMenu = require(script.Parent.ClawMenu)
local Hotbar = require(script.Parent.Hotbar)
local Icons = require(script.Parent.Icons)
local Inventory = require(script.Parent.Inventory)
local Menu = require(script.Parent.Menu)
local Panorama = require(script.Parent.Panorama)
local Panels = require(script.Parent.Panels)
local Settings = require(script.Parent.Settings)
local Shop = require(script.Parent.Shop)
local Theme = require(script.Parent.Theme)
local ToyHud = require(script.Parent.ToyHud)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Hud = {}

-- the game sets this: true when the title screen and its camera tour start, false when they end
Hud.onTitle = function(_showing: boolean) end
Hud.resize = function() end

-- how close to the claw machine the server lets a game start
local PLAY_RANGE = Config.Claw.PlayRange

local send: (string, any?) -> () = function() end
local equip: (string) -> () = function() end

local state: any = nil
local compact = false
local held = "hammer"
local equipped: any = nil
local openPanel: Panels.Panel? = nil
local menuOpen = false

local gui: ScreenGui
local root: Frame
local layer: Frame? = nil -- everything that is rebuilt when the layout changes
local hud: Frame, windows: Frame
local coins: TextLabel, menuCoins: TextLabel?
local menuRoot: Frame?
local shopBadge: (string?) -> ()
local bookBadge: (string?) -> ()
local setBoosts: (any?) -> ()
local toyHud: ToyHud.ToyHud
local arriveHud: () -> () = function() end
local toasts: Frame
local banner: TextLabel
local bannerToken = 0
local resize: () -> ()

local busy = false -- the claw machine has the screen
local scaler: UIScale

-- windows ---------------------------------------------------------------------

local function showHud()
	local show = not menuOpen and openPanel == nil and not busy
	if show and not hud.Visible then
		arriveHud()
	end
	hud.Visible = show
	toasts.Visible = not busy
end

function Hud.isPanelOpen(): boolean
	return openPanel ~= nil or menuOpen
end

-- pop-ups come down the middle, but on the title screen that is where the logo is
local function placeToasts()
	toasts.AnchorPoint = Vector2.new(if menuOpen then 1 else 0.5, 0)
	toasts.Position = if menuOpen
		then UDim2.new(1, if compact then -24 else -36, 0, if compact then 96 else 140)
		-- under the toy's health bar
		else UDim2.new(0.5, 0, 0, toyHud.bottom() + 8)
end

local function closeMenu()
	if menuOpen then
		Panorama.stop()
		Hud.onTitle(false)
	end
	menuOpen = false
	placeToasts()
	if menuRoot then
		Anim.close(menuRoot)
		menuRoot, menuCoins = nil, nil
	end
	showHud()
end

function Hud.closePanel()
	if openPanel then
		Anim.close(openPanel.root)
		openPanel = nil
	end
	showHud()
end

local function atClaw(): boolean
	local character = Players.LocalPlayer.Character
	local body = character and character:FindFirstChild("HumanoidRootPart")
	if not body or not state or not state.claw then
		return false
	end
	return ((body :: BasePart).Position - state.claw).Magnitude <= PLAY_RANGE
end

local function actions(): Panels.Actions
	return {
		send = send,
		equip = function(id: string)
			held = id
			equip(id)
		end,
		held = function()
			return held
		end,
		play = function(tier: number)
			Hud.closePanel()
			if atClaw() then
				send("play", tier)
			else
				Hud.toast("Walk to your claw machine to play.", "warn")
			end
		end,
		close = Hud.closePanel,
		menu = function()
			Hud.openMenu()
		end,
		open = function(name: string)
			Hud.open(name)
		end,
	}
end

-- "shop" or "machine", the names the server uses, or "tools" (that part of the shop), "items", "book" or "settings".
-- `focus` opens the shop on a section and one item in it: the walk-in shop's stands use it
function Hud.open(name: string, focus: { tab: string, item: string? }?)
	if name == "bags" then
		Inventory.show("bags")
		name = "items"
	end
	closeMenu()
	Hud.closePanel()
	local panel = if name == "shop"
		then Shop.panel(windows, compact, actions(), focus and focus.tab, focus and focus.item)
		elseif name == "tools" then Shop.panel(windows, compact, actions(), "tools")
		elseif name == "items" then Inventory.new(windows, compact, actions())
		elseif name == "book" then Book.panel(windows, compact, actions())
		elseif name == "settings" then Panels.settings(windows, compact, actions())
		else ClawMenu.panel(windows, compact, actions())
	openPanel = panel
	showHud()
	panel.draw(state)
end

local function toggle(name: string)
	if state and state.playing then
		return
	end
	Hud.open(name)
end

function Hud.openMenu()
	if menuOpen or (state and state.playing) then
		return
	end
	Hud.closePanel()
	menuOpen = true
	local screen: Panorama.Screen
	menuRoot, menuCoins, screen = Menu.build(windows, compact, function(choice: string)
		closeMenu()
		if choice == "shop" then
			Hud.open("shop")
		elseif choice == "prizes" then
			Hud.open("machine")
		elseif choice == "settings" then
			Hud.open("settings")
		elseif choice == "book" then
			Hud.open("book")
		elseif choice == "items" then
			Hud.open("items")
		end
	end)
	placeToasts()
	Hud.onTitle(true)
	Panorama.start(screen, function()
		return if state then state.plot else 1, if state then state.expansion else 0
	end, function(index: number)
		send("tour", index)
	end)
	if state and menuCoins then
		Ui.setCoins(menuCoins, state.coins)
	end
	showHud()
end

-- HUD --------------------------------------------------------------------------

function Hud.setTool(tool: any)
	equipped = tool
	if tool then
		held = tool.id
	end
	Hotbar.setTool(tool)
end

function Hud.setCooldown(id: string, seconds: number)
	Hotbar.setCooldown(id, seconds)
end

-- what the player should do next
local function objective(s: any): (string, string?)
	if s.playing then
		return "", nil
	end
	if s.bagVoxels >= s.capacity then
		return "Your bag is full. Sell at the counter.", "sell"
	end
	if s.toy then
		return "Smash the toy with your tool (click or tap it).", "pad"
	end
	if s.loose > 0 then
		return "Walk over the loose parts to pick them up.", "pad"
	end
	if s.bagValue >= 1 then
		return "Sell your parts at the counter.", "sell"
	end
	return "Play the claw machine to win a toy.", "claw"
end

-- what a window shows; it is only redrawn when this changes
local function shownBy(s: any): string
	local parts = { s.coins, s.tier, s.toyBonus, s.bag, Shop.shownBy(s) }
	for _, found in { s.seen, s.claimed } do
		local count = 0
		for _ in found do
			count += 1
		end
		table.insert(parts, count)
	end
	for _, key in { "hammer", "claw", "bag", "buyer" } do
		table.insert(parts, s.upgrades[key].level)
	end
	for _, tool in Tools.List do
		table.insert(parts, if s.tools[tool.id] then 1 else 0)
	end
	for _, worker in Workers.List do
		table.insert(parts, s.workers[worker.id] or 0)
		table.insert(parts, if s.resting[worker.id] then 1 else 0)
	end
	for _, tier in s.tiers do
		for _, toy in tier.toys do
			table.insert(parts, toy.won)
		end
	end
	return table.concat(parts, ",")
end

local shown = ""
local shownItems = ""

local function paint(s: any)
	Ui.setCoins(coins, s.coins)
	if menuCoins then
		Ui.setCoins(menuCoins, s.coins)
	end
	toyHud.draw(s.toy)
	local can = Panels.affordable(s)
	shopBadge(if can > 0 then tostring(can) else nil)
	setBoosts(s)
	local rewards = Book.waiting(s)
	bookBadge(if rewards > 0 then tostring(rewards) else nil)
	Hotbar.setState(s)
	local next = (objective(s))
	Hotbar.setHint(next, Settings.on("guide") and next ~= "")
end

function Hud.setState(s: any): Vector3?
	state = s
	paint(s)
	if s.playing then
		closeMenu()
	end
	local now = shownBy(s)
	-- the inventory also follows toys and parts; the others are left alone while you smash
	local items = Inventory.shownBy(s)
	local itemsChanged = items ~= shownItems
	shownItems = items
	if now ~= shown or (itemsChanged and openPanel ~= nil and openPanel.name == "items") then
		shown = now
		if openPanel then
			openPanel.draw(s)
		end
	end
	local _, target = objective(s)
	return target and s[target]
end

-- pop-ups ----------------------------------------------------------------------

function Hud.toast(message: string, tone: string?)
	local rim = if tone == "warn" then C.gold elseif tone == "good" then C.green else C.blue
	local holder = Ui.clear({ Size = UDim2.fromOffset(if compact then 320 else 460, if compact then 36 else 52),
		Parent = toasts })
	local card = Ui.card({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.window, Parent = holder }, rim)
	Theme.glow(card, rim, 14, 0.5)
	local sign = if tone == "warn" then "bell" elseif tone == "good" then "check" else "info"
	local left = 8
	if Icons.ready(sign) then
		local art = if compact then 26 else 38
		Icons.new(sign, art, card).Position = UDim2.new(0, 8, 0.5, -art / 2)
		left += art + 4
	end
	Ui.text({ Size = UDim2.new(1, -left - 8, 1, 0), Position = UDim2.fromOffset(left, 0), Text = message,
		TextSize = if compact then 14 else 20, Parent = card })
	Anim.open(card, { from = 0.6, rise = -24, seconds = Anim.Time.popup })
	task.delay(3, function()
		Anim.close(card, function()
			holder:Destroy()
		end)
	end)
end

function Hud.banner(message: string, color: Color3, seconds: number?)
	banner.Text = message
	banner.TextColor3 = color
	Anim.show(banner, { from = 0.5, rise = 40, seconds = Anim.Time.popup })
	bannerToken += 1
	local token = bannerToken
	task.delay(seconds or 1.6, function()
		if bannerToken == token then
			Anim.hide(banner)
		end
	end)
end

-- claw machine -------------------------------------------------------------------

-- the smash meter's row in the toy's health bar; nil puts it away
function Hud.meter(share: number?, text: string?, color: Color3?)
	toyHud.meter(share, text, color)
end

-- clears the screen for the claw machine and its reveal, and brings everything back after
function Hud.setBusy(on: boolean)
	if on then
		closeMenu()
		Hud.closePanel()
		banner.Visible = false
	end
	busy = on
	showHud()
	if not on then
		resize()
	end
end

-- where the claw machine draws: the full-screen root, whether it is the phone layout, the scale
function Hud.stage(): (Frame, boolean, UIScale)
	return root, compact, scaler
end

function Hud.update()
	Hotbar.update()
end

-- build ------------------------------------------------------------------------

local function build()
	if layer then
		layer:Destroy()
	end
	local reopenSettings = openPanel ~= nil and openPanel.name == "settings"
	openPanel, menuRoot, menuCoins, shown = nil, nil, nil, ""
	local reopenMenu = menuOpen
	menuOpen = false
	local page = Ui.clear({ Name = "Layer", Size = UDim2.fromScale(1, 1), Parent = root })
	layer = page
	hud = Ui.clear({ Name = "Hud", Size = UDim2.fromScale(1, 1), Parent = page })

	local edge = if compact then 26 else 30
	local wallet = Ui.clear({ Position = UDim2.fromOffset(edge, if compact then 54 else 72),
		Size = UDim2.fromOffset(220, 60), Parent = hud })
	local _
	_, coins = Ui.coins(wallet, if compact then 18 else 30)

	-- running boosts, beside the coins on a phone and under them on a computer
	local boosts = Ui.clear({ Name = "Boosts", Position = if compact then UDim2.fromOffset(edge + 130, 60) else UDim2.fromOffset(edge, 134),
		Size = UDim2.fromOffset(300, 30), Parent = hud })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8), Parent = boosts })
	setBoosts = Shop.boostPills(boosts, compact)

	local size = if compact then 60 else 92
	local gap = if compact then 20 else 28
	local nav = Ui.clear({ Name = "Side", Position = UDim2.fromOffset(edge, if compact then 112 else 190),
		Size = UDim2.fromOffset(size * 2 + gap, size * 3 + gap * 2), Parent = hud })
	Ui.make("UIGridLayout", { CellSize = UDim2.fromOffset(size, size), CellPadding = UDim2.fromOffset(gap, gap),
		SortOrder = Enum.SortOrder.LayoutOrder, Parent = nav })
	local _shop
	_shop, shopBadge = Ui.sideButton({ parent = nav, face = "pink", size = size, icon = "shop", text = "SHOP", order = 1 },
		function()
			toggle("shop")
		end)
	Ui.sideButton({ parent = nav, face = "cyan", size = size, icon = "claw", text = "PRIZES", order = 2 }, function()
		toggle("machine")
	end)
	local _book
	_book, bookBadge = Ui.sideButton({ parent = nav, face = "violet", size = size, icon = "book", text = "BOOK", order = 3 },
		function()
			toggle("book")
		end)
	Ui.sideButton({ parent = nav, face = "violet", size = size, icon = "room", text = "MY ROOM", order = 5 }, function()
		send("goRoom")
	end)
	Ui.sideButton({ parent = nav, face = "orange", size = size, icon = "bag", text = "ITEMS", order = 4 }, function()
		toggle("items")
	end)

	local sideBodies: { GuiObject } = {}
	for _, child in nav:GetChildren() do
		local body = child:FindFirstChild("Body")
		if body then
			table.insert(sideBodies, body :: GuiObject)
		end
	end

	local gearSize = if compact then 44 else 60
	local gearButton = Ui.button({ parent = hud, face = "violet", size = UDim2.fromOffset(gearSize, gearSize),
		anchor = Vector2.new(1, 0), position = UDim2.new(1, if compact then -24 else -36, 0, if compact then 16 else 72) },
		function()
			-- a second press closes it again
			if openPanel and openPanel.name == "settings" then
				Hud.closePanel()
			else
				toggle("settings")
			end
		end)
	gearButton.root.Name = "SettingsButton"
	local gear = Icons.new("gear", gearSize - 16, gearButton.body)
	gear.Position = UDim2.fromOffset(8, 5)
	gear.ZIndex = 3

	-- the toy being smashed
	local view = Workspace.CurrentCamera.ViewportSize
	toyHud = ToyHud.new(hud, HudLayout.get(view.X, view.Y, UserInputService.TouchEnabled), function()
		if toasts then
			placeToasts()
		end
	end)

	-- bag and tools along the bottom
	local viewport = Workspace.CurrentCamera.ViewportSize
	Hotbar.make(hud, HudLayout.get(viewport.X, viewport.Y, UserInputService.TouchEnabled))
	Hotbar.setTool(equipped)
	if state then
		Hotbar.setState(state)
	end

	-- what the HUD does each time it comes back into view
	arriveHud = function()
		Anim.slide(wallet, Vector2.new(-260, 0))
		Anim.stagger(sideBodies, { from = 0.4 })
		Anim.stagger({ gearButton.body }, { from = 0.4 })
		Hotbar.arrive()
	end
	windows = Ui.clear({ Name = "Windows", Size = UDim2.fromScale(1, 1), ZIndex = 10, Parent = page })
	toasts = Ui.clear({ Size = UDim2.fromOffset(460, 220), ZIndex = 30, Parent = page })
	placeToasts()
	Ui.make("UIListLayout", { Padding = UDim.new(0, 10), HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = toasts })
	banner = Ui.text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.3),
		Size = UDim2.fromOffset(if compact then 600 else 820, if compact then 80 else 120), FontFace = Theme.Fonts.button,
		TextSize = if compact then 32 else 52, Visible = false, Text = "", ZIndex = 25, Parent = page })
	Theme.outline(banner, nil, 0.1)

	if state then
		paint(state)
	end
	showHud()
	if reopenMenu then
		Hud.openMenu()
	elseif reopenSettings then
		Hud.open("settings")
	end
end

-- fits the layout to the window, swapping between the computer and phone ones
resize = function()
	local size = Workspace.CurrentCamera.ViewportSize
	local small = size.Y < 500
	local factor = if small then math.min(size.X / 844, size.Y / 390) else math.min(size.X / 1280, size.Y / 720)
	factor = math.clamp(factor, 0.5, 1.6)
	scaler.Scale = factor
	root.Size = UDim2.fromScale(1 / factor, 1 / factor)
	-- not in the middle of a claw game, which keeps the layout it started with
	if small ~= compact and not busy then
		compact = small
		build()
	elseif not busy then
		Hotbar.fit(HudLayout.get(size.X, size.Y, UserInputService.TouchEnabled))
	end
end

-- `useTool` puts a tool the player owns in their hand
function Hud.init(sender: (string, any?) -> (), useTool: (string) -> ())
	send, equip = sender, useTool
	Hotbar.init({
		use = function(id: string)
			held = id
			equip(id)
		end,
		openBag = function()
			toggle("items")
		end,
	})
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
	gui = Ui.make("ScreenGui", {
		Name = "FactoryHud",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = playerGui,
	})
	-- a full-screen root that stays full-screen after UIScale resizes the layout
	root = Ui.clear({ Name = "Root", Size = UDim2.fromScale(1, 1), Parent = gui })
	scaler = Ui.make("UIScale", { Parent = root })
	local camera = Workspace.CurrentCamera
	compact = camera.ViewportSize.Y < 500
	Theme.Shadows = Settings.on("glow")
	Anim.setCalm(Settings.on("calm"))
	Settings.changed(function(id)
		if id == "calm" then
			Anim.setCalm(Settings.on("calm"))
		elseif id == "glow" then
			Theme.Shadows = Settings.on("glow")
			-- glows are made with the screens, so build them again
			if not busy then
				build()
			end
		elseif id == "guide" and state then
			paint(state)
		end
		if openPanel and openPanel.name == "settings" then
			openPanel.draw(state)
		end
	end)
	build()
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(resize)
	Hud.resize = resize -- for the previewer (tools/ui-preview)
	resize()

	-- B or Y opens and shuts the backpack; numbers and L1/R1 pick tools
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not state or state.playing then
			return
		end
		local key = input.KeyCode.Name
		local inItems = openPanel ~= nil and openPanel.name == "items"
		if inItems and (key == "B" or key == "ButtonY" or key == "ButtonB") then
			Hud.closePanel()
		elseif Hud.isPanelOpen() then
			return
		elseif key == "B" or key == "ButtonY" then
			toggle("items")
		else
			Hotbar.key(input.KeyCode)
		end
	end)

	Hud.openMenu()
end

return Hud
