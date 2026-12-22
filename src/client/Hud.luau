-- Everything on screen: coins, side buttons, the toy and bag bars, the tool slots, pop-ups,
-- and which of the windows is open. Layouts follow the UI design:
-- a 1280x720 one for computers and an 844x390 one for phones.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Economy = require(Shared:WaitForChild("Economy"))
local Goals = require(Shared:WaitForChild("Goals"))
local HitsLeft = require(Shared:WaitForChild("HitsLeft"))
local HudLayout = require(Shared:WaitForChild("HudLayout"))
local Notices = require(Shared:WaitForChild("Notices"))
local Rooms = require(Shared:WaitForChild("Rooms"))
local Rules = require(Shared:WaitForChild("Rules"))
local Tools = require(Shared:WaitForChild("Tools"))
local Workers = require(Shared:WaitForChild("Workers"))

local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local Book = require(script.Parent.Book)
local Boosts = require(script.Parent.Boosts)
local ClawMenu = require(script.Parent.ClawMenu)
local ClawPath = require(script.Parent.ClawPath)
local CoinFly = require(script.Parent.CoinFly)
local Hotbar = require(script.Parent.Hotbar)
local Fx = require(script.Parent.Fx)
local Gains = require(script.Parent.Gains)
local HudParts = require(script.Parent.HudParts)
local Icons = require(script.Parent.Icons)
local Inventory = require(script.Parent.Inventory)
local Menu = require(script.Parent.Menu)
local Panorama = require(script.Parent.Panorama)
local Panels = require(script.Parent.Panels)
local Popups = require(script.Parent.Popups)
local Quest = require(script.Parent.Quest)
local Preload = require(script.Parent.Preload)
local Settings = require(script.Parent.Settings)
local Shop = require(script.Parent.Shop)
local Sprint = require(script.Parent.Sprint)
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
-- the game sets this: point the player at a spot
Hud.onShow = function(_target: Vector3?) end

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
local boostRow: Boosts.Boosts
local toyHud: ToyHud.ToyHud
local arriveHud: () -> () = function() end
local quest: Quest.Quest
local layout: HudLayout.Layout
local resize: () -> ()

local busy = false -- the claw machine has the screen
local scaler: UIScale

-- windows ---------------------------------------------------------------------

local placePopups: () -> ()

local function showHud()
	local show = not menuOpen and openPanel == nil and not busy and not talking
	if show and not hud.Visible then
		arriveHud()
	end
	hud.Visible = show
	if not show and quest then
		quest.close()
	end
	-- a window, the title screen or the claw machine takes the counter away, so coins stop there
	if (menuOpen or openPanel ~= nil or busy) and CoinFly.flying() > 0 then
		CoinFly.cancel()
		pending = 0
		Anim.set(coins, known, Ui.number)
	end
	-- selling in a conversation still shows the counter while the coins land; pop-ups and coins go over its black bars
	local flying = CoinFly.flying() > 0
	purse.Visible = show or flying
	gearRoot.Visible = show
	-- on a phone, Roblox's thumbstick and jump button would lie over a window's buttons
	GuiService.TouchControlsEnabled = not (menuOpen or openPanel ~= nil or busy)
	gui.DisplayOrder = if talking then 6 else 0
	placePopups()
	Popups.pause(busy)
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
function placePopups()
	Popups.place({
		x = if menuOpen then 1 else 0.5,
		inset = if menuOpen then (if compact then 24 else 36) else 0,
		top = if menuOpen then (if compact then 54 else 72)
			elseif talking or busy then layout.toy.top
			else toyHud.bottom() + 8,
		low = openPanel ~= nil and not menuOpen,
		-- a conversation fills the lower half of a phone
		max = if talking or openPanel ~= nil then 2 else nil,
	})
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
				Hud.toast("Walk to your claw machine to play.", "warn", { kind = "claw" })
			elseif clawReady() then
				send("play", tier)
			else
				Hud.toast("Your claw machine is still loading. Try again in a moment.", "warn", { kind = "claw" })
			end
		end,
		close = Hud.closePanel,
		menu = function()
			Hud.openMenu()
		end,
		open = function(name: string)
			Hud.open(name)
		end,
		warn = function(message: string, info: { [string]: any }?)
			Hud.toast(message, "warn", info)
		end,
	}
end

-- "shop" (Robux), "upgrades" (coins), "machine", "clawpath" (the sign), "items", "bags" (a page of items), "book" or "settings".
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
		elseif name == "clawpath" then ClawPath.panel(windows, compact, actions())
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
		if state then
			toyHud.hits(HitsLeft.count(state, tool))
		end
	end
	Hotbar.setTool(tool)
end

function Hud.setCooldown(id: string, seconds: number)
	Hotbar.setCooldown(id, seconds)
end

-- the guide card above the tools (Quest.luau); shared/Goals decides what it says
local away = false -- outside their own room
local function drawHint(s: any)
	quest.draw(s, away)
	quest.setVisible(Settings.on("guide"))
end

-- where the trail leads, a point from the server's state
local function goalTarget(s: any): Vector3?
	local goal = Goals.now(s, away)
	return goal and goal.target and s[goal.target]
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
	for _, key in Economy.GearOrder do
		table.insert(parts, if s.upgrades[key] then s.upgrades[key].level else 0)
	end
	for _, tool in Tools.List do
		table.insert(parts, if s.tools[tool.id] then 1 + Rules.toolLevel(s, tool.id) else 0)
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
	toyHud.draw(s.toy, #s.stash, HitsLeft.count(s, Tools.get(held)))
	local can = Panels.affordable(s)
	upgradesBadge(if can > 0 then tostring(can) else nil)
	boostRow.sync(s)
	local rewards = Book.waiting(s)
	bookBadge(if rewards > 0 then tostring(rewards) else nil)
	Hotbar.setState(s)
	drawHint(s)
end

function Hud.setState(s: any)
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
end

-- where the trail leads now, which changes as the player walks in and out of their room
function Hud.target(): Vector3?
	return state and goalTarget(state)
end

-- pop-ups ----------------------------------------------------------------------

-- Small news on a ticket: Hud.toast("Bat unlocked!", "good", { kind = "tool", tool = "bat" }).
-- The kinds, and what else a message may carry, are in src/shared/Notices.luau.
function Hud.toast(message: string, tone: string?, info: { [string]: any }?)
	local data = if info then table.clone(info) else {}
	data.text, data.tone = message, tone
	Popups.notice(data)
end

-- A big moment on the marquee: Hud.banner({ kind = "sold", amount = 120, sub = "coins for your parts" }).
-- Shown as a ticket instead while a window is open, whose title it would cover.
function Hud.banner(data: { [string]: any })
	if openPanel or menuOpen then
		local line = table.clone(data)
		line.text = if data.sub and data.text then `{data.text} {data.sub}` else data.text or data.sub or ""
		Popups.notice(line)
		return
	end
	if data.kind == "sold" and not data.level then
		data = table.clone(data)
		data.level = Notices.saleLevel(data.amount, if state then state.coins else 0, Config.Popups.SaleShares)
	end
	Popups.banner(data)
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
		Fx.play("coin_total")
		showHud()
	elseif now - lastTick >= 0.06 then
		lastTick = now
		Anim.punch(wallet, 1.07)
		Fx.play("coin_tick", 1 + 0.47 * (1 - pending / math.max(1, known)))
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
		Popups.closeBanner()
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
	Gains.update()
	boostRow.update()
	local character = Players.LocalPlayer.Character
	local body = character and character:FindFirstChild("HumanoidRootPart")
	if body and state then
		local outside = not Rooms.contains(state.plot, state.expansion, (body :: BasePart).Position)
		if outside ~= away then
			away = outside
			drawHint(state)
		end
	end
	if quest and hud.Visible and quest.root.Visible then
		local target = state and goalTarget(state)
		quest.near(if body and target then ((body :: BasePart).Position - target).Magnitude else nil)
	end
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

	local boosts = Ui.clear({ Name = "Boosts", AnchorPoint = Vector2.new(1, 0), ZIndex = 3,
		Position = UDim2.new(1, -corner.right, 0, layout.boost.top), Size = UDim2.fromOffset(300, layout.boost.size), Parent = hud })
	boostRow = Boosts.new(boosts, layout.boost.size, compact)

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
		{ text = "MY ARCADE", face = "lime", icon = "room" },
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
		if layer == page and windows then
			placePopups()
		end
	end)

	Sprint.make(hud, layout)

	-- bag and tools along the bottom
	Hotbar.make(hud, layout)
	Gains.make(hud, layout)
	Hotbar.setTool(equipped)
	if state then
		Hotbar.setState(state)
	end
	quest = Quest.new(hud, layout, {
		show = function()
			local target = state and goalTarget(state)
			Hud.onShow(target or (state and state.claw))
		end,
		home = function()
			send("goRoom")
		end,
		open = function(name: string, focus: { tab: string, item: string }?)
			if not (state and state.playing) then
				Hud.open(name, focus)
			end
		end,
	})

	-- what the HUD does each time it comes back into view
	arriveHud = function()
		Anim.slide(purse, Vector2.new(320, 0))
		Anim.stagger(sideBodies, { from = 0.4 })
		Anim.stagger({ gearButton.body }, { from = 0.4 })
		Hotbar.arrive()
		Sprint.arrive()
	end
	windows = Ui.clear({ Name = "Windows", Size = UDim2.fromScale(1, 1), ZIndex = 10, Parent = page })
	Popups.mount(page, layout)
	placePopups()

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
		local fitted = HudLayout.get(size.X, size.Y, UserInputService.TouchEnabled)
		Hotbar.fit(fitted)
		Sprint.fit(fitted)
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

	-- B or Y opens and shuts the backpack; numbers, page keys and the gamepad work the hotbar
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
