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
local Art = require(script.Parent.Art)
local Book = require(script.Parent.Book)
local ClawMenu = require(script.Parent.ClawMenu)
local CoinFly = require(script.Parent.CoinFly)
local Hotbar = require(script.Parent.Hotbar)
local Fx = require(script.Parent.Fx)
local HudParts = require(script.Parent.HudParts)
local Icons = require(script.Parent.Icons)
local Inventory = require(script.Parent.Inventory)
local Menu = require(script.Parent.Menu)
local Panorama = require(script.Parent.Panorama)
local Panels = require(script.Parent.Panels)
local Preload = require(script.Parent.Preload)
local Settings = require(script.Parent.Settings)
local Shop = require(script.Parent.Shop)
local Theme = require(script.Parent.Theme)
local ToyHud = require(script.Parent.ToyHud)
local ToyPreview = require(script.Parent.ToyPreview)
local Ui = require(script.Parent.Ui)
local Upgrades = require(script.Parent.Upgrades)
local C = Theme.Colors

local Hud = {}

-- the game sets this: true when the title screen and its camera tour start, false when they end
Hud.onTitle = function(_showing: boolean) end
Hud.resize = function() end

-- how close to the claw machine the server lets a game start
local PLAY_RANGE = Config.Claw.PlayRange

local send: (string, any?) -> () = function() end
local equip: (string) -> () = function() end
local clawReady: () -> boolean = function()
	return true
end

local state: any = nil
local compact = false
local held = "hammer"
local equipped: any = nil
local openPanel: Panels.Panel? = nil
local menuOpen = false
local talking = false -- a conversation is on screen (Talk.luau)

local gui: ScreenGui
local root: Frame
local layer: Frame? = nil -- everything that is rebuilt when the layout changes
local hud: Frame, windows: Frame
local coins: TextLabel
local purse: Frame, wallet: Frame -- the top right corner, which also shows while coins fly to it
local gearRoot: GuiObject
local known = 0 -- the coins the server last told us about
local pending = 0 -- of those, the coins still in the air, not on the counter yet
local lastTick = 0
local menuRoot: Frame?
local upgradesBadge: (string?) -> ()
local bookBadge: (string?) -> ()
local setBoosts: (any?) -> ()
local toyHud: ToyHud.ToyHud
local arriveHud: () -> () = function() end
local hint: Frame, setHint: (string, string?) -> ()
local layout: HudLayout.Layout
local shownNext = ""
local toasts: Frame
local TOAST_SECONDS, MAX_TOASTS = 3, 3
type Toast = { message: string, count: number, holder: Frame, card: Frame, label: TextLabel, token: number }
local live: { Toast } = {} -- pop-ups on screen, oldest first
local banner: Frame, bannerText: TextLabel, bannerArt: ImageLabel?
local bannerToken = 0
local resize: () -> ()

local busy = false -- the claw machine has the screen
local scaler: UIScale

-- windows ---------------------------------------------------------------------

local placeToasts: () -> ()

local function showHud()
	local show = not menuOpen and openPanel == nil and not busy and not talking
	if show and not hud.Visible then
		arriveHud()
	end
	hud.Visible = show
	-- a window, the title screen or the claw machine takes the counter away, so coins stop there
	if (menuOpen or openPanel ~= nil or busy) and CoinFly.flying() > 0 then
		CoinFly.cancel()
		pending = 0
		Anim.set(coins, known, Ui.number)
	end
	-- selling in a conversation still shows the counter while the coins land, over its black bars
	local flying = CoinFly.flying() > 0
	purse.Visible = show or flying
	gearRoot.Visible = show
	gui.DisplayOrder = if talking and flying then 6 else 0
	toasts.Visible = not busy
	placeToasts()
end

function Hud.isPanelOpen(): boolean
	return openPanel ~= nil or menuOpen or talking
end

-- the HUD steps aside for a conversation
function Hud.setTalking(on: boolean)
	talking = on
	if on then
		Hud.closePanel()
	end
	showHud()
end

-- Pop-ups come down the middle, under the toy's health bar. While a window is open they go to the
-- bottom, clear of its header, and on the title screen to the right of the logo.
function placeToasts()
	local low = openPanel ~= nil and not menuOpen
	toasts.AnchorPoint = Vector2.new(if menuOpen then 1 else 0.5, if low then 1 else 0)
	toasts.Position = if menuOpen
		then UDim2.new(1, if compact then -24 else -36, 0, if compact then 54 else 72)
		elseif low then UDim2.new(0.5, 0, 1, -8)
		else UDim2.new(0.5, 0, 0, toyHud.bottom() + 8)
	local list = toasts:FindFirstChildOfClass("UIListLayout")
	if list then
		list.VerticalAlignment = if low then Enum.VerticalAlignment.Bottom else Enum.VerticalAlignment.Top
	end
end

local function closeMenu()
	if menuOpen then
		Panorama.stop()
		Hud.onTitle(false)
	end
	menuOpen = false
	if menuRoot then
		Anim.close(menuRoot)
		menuRoot = nil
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
			if not atClaw() then
				Hud.toast("Walk to your claw machine to play.", "warn")
			elseif clawReady() then
				send("play", tier)
			else
				Hud.toast("Your claw machine is still loading. Try again in a moment.", "warn")
			end
		end,
		close = Hud.closePanel,
		menu = function()
			Hud.openMenu()
		end,
		open = function(name: string)
			Hud.open(name)
		end,
		warn = function(message: string)
			Hud.toast(message, "warn")
		end,
	}
end

-- "shop" (Robux), "upgrades" (coins), "machine", "items", "bags" (a page of items), "book" or "settings".
-- `focus` opens UPGRADES on a section and one item in it: the walk-in shop's stands use it
function Hud.open(name: string, focus: { tab: string, item: string? }?)
	if name == "bags" then
		Inventory.show("bags")
		name = "items"
	end
	Preload.first(name)
	closeMenu()
	Hud.closePanel()
	local panel = if name == "shop"
		then Shop.panel(windows, compact, actions())
		elseif name == "upgrades" then Upgrades.panel(windows, compact, actions(), focus and focus.tab, focus and focus.item)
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
	menuRoot, screen = Menu.build(windows, compact, function(choice: string)
		closeMenu()
		if choice ~= "play" then
			Hud.open(if choice == "prizes" then "machine" else choice)
		end
	end)
	Hud.onTitle(true)
	Panorama.start(screen, function()
		return if state then state.plot else 1, if state then state.expansion else 0
	end, function(index: number)
		send("tour", index)
	end)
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

local NEXT_ICONS = { sell = "coin", pad = "hammer", claw = "claw" }

-- the step to do next, on a small card above the tools
local function drawHint(s: any)
	local words, target = objective(s)
	hint.Visible = Settings.on("guide") and words ~= ""
	if words == shownNext then
		return
	end
	shownNext = words
	setHint(words, target and NEXT_ICONS[target])
	if words ~= "" then
		Anim.slide(hint, Vector2.new(0, 16))
	end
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
	known = s.coins
	if CoinFly.flying() > 0 then
		Anim.set(coins, math.max(0, known - pending), Ui.number)
	else
		Ui.setCoins(coins, known)
	end
	toyHud.draw(s.toy)
	local can = Panels.affordable(s)
	upgradesBadge(if can > 0 then tostring(can) else nil)
	setBoosts(s)
	local rewards = Book.waiting(s)
	bookBadge(if rewards > 0 then tostring(rewards) else nil)
	Hotbar.setState(s)
	drawHint(s)
end

function Hud.setState(s: any): Vector3?
	state = s
	for _, toy in s.stash or {} do
		ToyPreview.warm(toy.id, toy.trait)
	end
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

local function endToast(toast: Toast)
	local at = table.find(live, toast)
	if not at then
		return
	end
	table.remove(live, at)
	Anim.close(toast.card, function()
		toast.holder:Destroy()
	end)
end

local function endToastLater(toast: Toast)
	toast.token += 1
	local token = toast.token
	task.delay(TOAST_SECONDS, function()
		if toast.token == token then
			endToast(toast)
		end
	end)
end

-- Three at most: a new one pushes the oldest out, and a repeat counts up on the one already there.
function Hud.toast(message: string, tone: string?)
	for _, toast in live do
		if toast.message == message then
			toast.count += 1
			toast.label.Text = `{message}  x{toast.count}`
			Anim.punch(toast.card, 1.06)
			endToastLater(toast)
			return
		end
	end
	if #live >= MAX_TOASTS then
		endToast(live[1])
	end
	local rim = if tone == "warn" then C.gold elseif tone == "good" then C.green else C.blue
	local holder = Ui.clear({ Size = UDim2.fromOffset(if compact then 344 else 520, if compact then 36 else 52),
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
	local label = Ui.text({ Size = UDim2.new(1, -left - 8, 1, 0), Position = UDim2.fromOffset(left, 0), Text = message,
		TextSize = if compact then 14 else 20, Parent = card })
	Anim.open(card, { from = 0.6, rise = -24, seconds = Anim.Time.popup })
	local toast: Toast = { message = message, count = 1, holder = holder, card = card, label = label, token = 0 }
	table.insert(live, toast)
	endToastLater(toast)
end

function Hud.banner(message: string, color: Color3, seconds: number?)
	bannerText.Text = message
	bannerText.TextColor3 = color
	if bannerArt then
		bannerArt.ImageColor3 = color
	end
	Anim.show(banner, { from = 0.5, rise = 40, seconds = Anim.Time.popup })
	bannerToken += 1
	local token = bannerToken
	task.delay(seconds or 1.6, function()
		if bannerToken == token then
			Anim.hide(banner)
		end
	end)
end

-- selling -----------------------------------------------------------------------

-- coins reaching the counter: it ticks up, bumps and clinks, higher as the shower goes on
local function onCoins(worth: number, last: boolean)
	pending = if last then 0 else math.max(0, pending - worth)
	Anim.set(coins, math.max(0, known - pending), Ui.number)
	local now = os.clock()
	if last then
		Anim.punch(wallet, 1.16)
		local pile = coins.Parent and coins.Parent:FindFirstChildOfClass("ImageLabel")
		if pile then
			Anim.wiggle(pile)
		end
		Fx.play("ping", 1.9)
		showHud()
	elseif now - lastTick >= 0.06 then
		lastTick = now
		Anim.punch(wallet, 1.07)
		Fx.play("pickup", 1.5 + 0.7 * (1 - pending / math.max(1, known)))
	end
end

-- A sale of `earned` coins, leaving `total`: coins burst from the middle of the screen
-- and the counter ticks up as they land. With Reduce Motion or particles off the
-- counter just rolls up when the new total arrives.
function Hud.sale(earned: number, total: number?)
	local amount = Settings.get("particles")
	if not state or busy or menuOpen or openPanel or Anim.reduced() or amount <= 0 then
		return
	end
	local camera = Workspace.CurrentCamera.ViewportSize
	local page = layer :: Frame
	local real = if page.AbsoluteSize.X > 0 then page.AbsoluteSize else camera
	local width, height = real.X / scaler.Scale, real.Y / scaler.Scale
	local corner = layout.corner
	-- the counter's coin pile, worked out from the layout so a sliding counter does not matter
	local to = Vector2.new(width - corner.right - corner.width + corner.height * 0.7, corner.top + corner.height / 2)
	local thrown = CoinFly.throw(earned, Vector2.new(width / 2, height / 2), to, compact, height * 0.42, amount)
	if thrown <= 0 then
		return
	end
	known = total or known + earned
	pending += thrown
	Anim.set(coins, math.max(0, known - pending), Ui.number)
	showHud()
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
	CoinFly.cancel()
	pending = 0
	if layer then
		layer:Destroy()
	end
	local reopenSettings = openPanel ~= nil and openPanel.name == "settings"
	openPanel, menuRoot, shown = nil, nil, ""
	local reopenMenu = menuOpen
	menuOpen = false
	local page = Ui.clear({ Name = "Layer", Size = UDim2.fromScale(1, 1), Parent = root })
	layer = page
	hud = Ui.clear({ Name = "Hud", Size = UDim2.fromScale(1, 1), Parent = page })
	local view = Workspace.CurrentCamera.ViewportSize
	layout = HudLayout.get(view.X, view.Y, UserInputService.TouchEnabled)

	-- top right: the coins, the settings gear beside them and running boosts under them
	local corner = layout.corner
	-- not inside `hud`: it sits above the flying coins and can show without the rest
	purse = Ui.clear({ Name = "Corner", ZIndex = 28, AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -corner.right, 0, corner.top),
		Size = UDim2.fromOffset(corner.width + corner.gap + corner.gear, corner.height), Parent = page })
	CoinFly.make(page, 27, onCoins)
	wallet, coins = HudParts.wallet(purse, layout)
	wallet.AnchorPoint = Vector2.new(1, 0)
	wallet.Position = UDim2.fromScale(1, 0)

	local boosts = Ui.clear({ Name = "Boosts", AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -corner.right, 0, corner.top + corner.height + corner.bag + 16), Size = UDim2.fromOffset(300, 30), Parent = hud })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 8), Parent = boosts })
	setBoosts = Shop.boostPills(boosts, compact)

	local gearSize = corner.gear
	local gearButton = Ui.button({ parent = purse, face = "violet", size = UDim2.fromOffset(gearSize, gearSize),
		anchor = Vector2.new(0, 0.5), position = UDim2.fromScale(0, 0.5) },
		function()
			-- a second press closes it again
			if openPanel and openPanel.name == "settings" then
				Hud.closePanel()
			else
				toggle("settings")
			end
		end)
	gearButton.root.Name = "SettingsButton"
	gearRoot = gearButton.root
	local gear = Icons.new("gear", gearSize - 14, gearButton.body)
	gear.Position = UDim2.fromOffset(7, 4)
	gear.ZIndex = 3

	-- left: the menu tray, a button for each window and the way home
	local dock = layout.dock
	local tray = HudParts.tray(hud, { Name = "Side", Size = UDim2.fromOffset(dock.width, dock.height),
		AnchorPoint = Vector2.new(0, if compact then 0 else 0.5),
		Position = if compact then UDim2.fromOffset(dock.left, dock.top) else UDim2.new(0, dock.left, 0.5, 0) })
	local size, gap, pad = dock.button, dock.gap, dock.pad
	local nav = Ui.clear({ Name = "Grid", Position = UDim2.fromOffset(pad, pad),
		Size = UDim2.new(1, -pad * 2, 1, -pad * 2), Parent = tray })
	Ui.make("UIGridLayout", { CellSize = UDim2.fromOffset(size, size), CellPadding = UDim2.fromOffset(gap, gap),
		SortOrder = Enum.SortOrder.LayoutOrder, Parent = nav })
	local badges: { [string]: (string?) -> () } = {}
	for i, info in {
		{ text = "SHOP", face = "pink", icon = "shop", opens = "shop" },
		{ text = "UPGRADES", face = "yellow", icon = "up", opens = "upgrades" },
		{ text = "PRIZES", face = "cyan", icon = "claw", opens = "machine" },
		{ text = "BOOK", face = "violet", icon = "book", opens = "book" },
		{ text = "ITEMS", face = "orange", icon = "bag", opens = "items" },
		{ text = "MY ROOM", face = "lime", icon = "room" },
	} do
		local _button
		_button, badges[info.text] = Ui.sideButton({ parent = nav, face = info.face, size = size, icon = info.icon, text = info.text,
			order = i }, function()
			if info.opens then
				toggle(info.opens)
			else
				send("goRoom")
			end
		end)
	end
	upgradesBadge, bookBadge = badges.UPGRADES, badges.BOOK

	local sideBodies: { GuiObject } = {}
	for _, child in nav:GetChildren() do
		local body = child:FindFirstChild("Body")
		if body then
			table.insert(sideBodies, body :: GuiObject)
		end
	end

	-- the toy being smashed
	toyHud = ToyHud.new(hud, layout, function()
		if toasts then
			placeToasts()
		end
	end)

	-- bag and tools along the bottom
	Hotbar.make(hud, layout)
	Hotbar.setTool(equipped)
	if state then
		Hotbar.setState(state)
	end
	hint, setHint = HudParts.nextStep(hud, layout)
	shownNext = ""

	-- what the HUD does each time it comes back into view
	arriveHud = function()
		Anim.slide(purse, Vector2.new(320, 0))
		Anim.stagger(sideBodies, { from = 0.4 })
		Anim.stagger({ gearButton.body }, { from = 0.4 })
		Hotbar.arrive()
	end
	windows = Ui.clear({ Name = "Windows", Size = UDim2.fromScale(1, 1), ZIndex = 10, Parent = page })
	toasts = Ui.clear({ Size = UDim2.fromOffset(520, 220), ZIndex = 30, Parent = page })
	Ui.make("UIListLayout", { Padding = UDim.new(0, 10), HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder, Parent = toasts })
	placeToasts()
	table.clear(live)
	banner = Ui.clear({ Name = "Banner", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromOffset(if compact then 600 else 860, if compact then 84 else 132), Visible = false, ZIndex = 25, Parent = page })
	bannerArt = if Art.ready("ribbon") then Art.new("ribbon", { Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Stretch,
		Parent = banner }) else nil
	bannerText = Ui.text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.84, 0.8),
		FontFace = Theme.Fonts.button, TextSize = if compact then 30 else 46, Text = "", ZIndex = 2, Parent = banner })
	Theme.outline(bannerText, nil, 0.1)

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

-- `ready` says whether this client can show the claw machine, asked before any coins are spent
function Hud.setClawReady(ready: () -> boolean)
	clawReady = ready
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
