-- Everything on screen: coins, side buttons, the toy and bag bars, the tool slots, pop-ups,
-- and which of the windows is open. Layouts follow the UI design:
-- a 1280x720 one for computers and an 844x390 one for phones.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DevFlags = require(Shared:WaitForChild("DevFlags"))
local Builds = require(Shared:WaitForChild("Builds"))
local CoinFlight = require(Shared:WaitForChild("CoinFlight"))
local Config = require(Shared:WaitForChild("Config"))
local Goals = require(Shared:WaitForChild("Goals"))
local HitsLeft = require(Shared:WaitForChild("HitsLeft"))
local HudLayout = require(Shared:WaitForChild("HudLayout"))
local Notices = require(Shared:WaitForChild("Notices"))
local Rooms = require(Shared:WaitForChild("Rooms"))
local Tools = require(Shared:WaitForChild("Tools"))

local Anim = require(script.Parent.Anim)
local Book = require(script.Parent.Book)
local Boosts = require(script.Parent.Boosts)
local CannonMenu = require(script.Parent.CannonMenu)
local Chat = require(script.Parent.Chat)
local ChatFeed = require(script.Parent.ChatFeed)
local ClawMenu = require(script.Parent.ClawMenu)
local Coop = require(script.Parent.Coop)
local Dock = require(script.Parent.Dock)
local DropMenu = require(script.Parent.DropMenu)
local Hotbar = require(script.Parent.Hotbar)
local Fx = require(script.Parent.Fx)
local Gains = require(script.Parent.Gains)
local Icons = require(script.Parent.Icons)
local Inventory = require(script.Parent.Inventory)
local Leaderboard = require(script.Parent.Leaderboard)
local Menu = require(script.Parent.Menu)
local Panorama = require(script.Parent.Panorama)
local Panels = require(script.Parent.Panels)
local PlayerCard = require(script.Parent.PlayerCard)
local Popups = require(script.Parent.Popups)
local Prompts = require(script.Parent.Prompts)
local Purse = require(script.Parent.Purse)
local Tickets = require(script.Parent.Tickets)
local Capsules = require(script.Parent.Capsules)
local Fuses = require(script.Parent.Fuses)
local Quest = require(script.Parent.Quest)
local Preload = require(script.Parent.Preload)
local Settings = require(script.Parent.Settings)
local Sprint = require(script.Parent.Sprint)
local Stages = require(Shared:WaitForChild("Stages"))
local Theme = require(script.Parent.Theme)
local ToyHud = require(script.Parent.ToyHud)
local ToyPreview = require(script.Parent.ToyPreview)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)
local Windows = require(script.Parent.Windows)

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
local overlay: Frame -- what opens over the coins too: a phone's player list
local under: Frame -- under the chat and the menu tray, over the rest of the play screen: what flies about
local purse: Frame -- the top right corner, which also shows while coins fly to it
local gearRoot: GuiObject
local menuRoot: Frame?
local menu: Menu.Controls? -- the title screen's own pieces, while it is up
local openAs = "" -- the name the open window was built by, to build it again
local upgradesBadge: (string?) -> ()
local bookBadge: (string?) -> ()
local rewardsBadge: (string?) -> ()
local boostRow: Boosts.Boosts
local toyHud: ToyHud.ToyHud
local arriveHud: () -> () = function() end
local quest: Quest.Quest
local dealing = false -- a small deal card is on screen
local chatOpen = false
local taken = false -- a card in the world has the buttons' corner (Hud.giveWay)
local layout: HudLayout.Layout
local resize: () -> ()

local busy = false -- the claw machine has the screen
local covered: (() -> ())? = nil -- a purchase's reveal has the screen; what a gamepad's B does to it
local talkEnded = -math.huge -- Q leaves a conversation, and that press is spent
local scaler: UIScale

-- windows ---------------------------------------------------------------------

local placePopups: () -> ()
local recentHits: () -> number

local function showHud()
	local show = not menuOpen and openPanel == nil and not busy and not talking and not covered
	if show and not hud.Visible then
		arriveHud()
	end
	hud.Visible = show
	overlay.Visible = show
	if not show and quest then
		quest.close()
	end
	-- a window, the title screen or the claw machine takes the counter away, so coins stop there
	if menuOpen or openPanel ~= nil or busy then
		Purse.settle()
	end
	-- selling in a conversation still shows the counter while the coins land; pop-ups and coins go over its black bars
	purse.Visible = show or (Purse.flying() and not covered)
	gearRoot.Visible = show
	Chat.setVisible(show)
	if show and state then
		ChatFeed.greet(Stages.of(state).tickets)
	end
	-- on a phone, Roblox's thumbstick and jump button would lie over a window's buttons
	GuiService.TouchControlsEnabled = not (menuOpen or openPanel ~= nil or busy or covered ~= nil)
	gui.DisplayOrder = if talking then 6 else 0
	placePopups()
	Popups.pause(busy or covered ~= nil)
end

-- the name of the window that is open, if any
function Hud.panelName(): string?
	return if openPanel then openPanel.name else nil
end

function Hud.isPanelOpen(): boolean
	return openPanel ~= nil or menuOpen or talking or covered ~= nil
end

-- whether the window of this name (Windows.luau) is the open one
function Hud.isWindow(name: string): boolean
	return openPanel ~= nil and openAs == name
end

-- Whether a full-screen reveal may open now. A window is fine, also over the title screen, since that is where
-- things are bought; a machine, a show, a conversation and the bare title screen are not.
function Hud.canCover(): boolean
	return state ~= nil and not state.playing and not busy and not talking and not covered and (openPanel ~= nil or not menuOpen)
end

-- one of your own hits landed in the last few seconds
function Hud.fighting(): boolean
	return recentHits() > 0
end

-- A reveal takes the screen: the play screen steps aside, an open window stays under it. `back` is what a
-- gamepad's B does meanwhile; nil gives the screen back.
function Hud.cover(back: (() -> ())?)
	covered = back
	showHud()
end

-- the HUD steps aside for a conversation
function Hud.setTalking(on: boolean)
	if talking and not on then
		talkEnded = os.clock()
	end
	talking = on
	if on then
		Hud.closePanel()
	end
	showHud()
end

-- Pop-ups come down the middle, under the toy's health bar. While a window is open they go to the
-- bottom, clear of its header, or where the window keeps room for them, and on the title screen to the right of the logo.
function placePopups()
	local onTitle = menuOpen and openPanel == nil -- a window over the title places them as any window does
	Popups.place({
		x = if onTitle then 1 else 0.5,
		inset = if onTitle then (if compact then 16 else 36) else 0,
		top = if onTitle then (if compact then 66 else 108) -- under the coins
			elseif talking or busy then layout.toy.top
			else toyHud.bottom() + 8,
		low = openPanel ~= nil,
		quiet = openPanel ~= nil and openPanel.quiet,
		-- a phone's window sits a little lower than the middle
		slot = if openPanel and openPanel.notices then openPanel.notices + Vector2.new(0, HudLayout.windowDip(layout, 350)) else nil,
		-- a conversation fills the lower half of a phone
		max = if talking or openPanel ~= nil then 2 elseif onTitle and compact then 1 else nil, -- (a second lies on PLAY)
	})
end

-- `flight` flies the camera into the character (PLAY); everything else cuts
local function closeMenu(flight: boolean?)
	local character = Players.LocalPlayer.Character
	local body = character and character:FindFirstChild("HumanoidRootPart")
	local fly = flight == true and menuOpen and body ~= nil and not Anim.reduced()
	if fly then
		Panorama.fly((body :: BasePart).CFrame, function()
			Hud.onTitle(false)
		end)
	elseif menuOpen then
		Panorama.stop()
		Hud.onTitle(false)
	end
	menuOpen = false
	if menuRoot then
		if fly and menu then
			menu.leave()
		else
			Anim.close(menuRoot)
		end
		menuRoot, menu = nil, nil
	end
	showHud()
end

Hud.closeMenu = closeMenu

-- A dim over the whole glass behind a window: under a phone's notch, Dynamic Island and home bar
-- too, where nothing else goes. It takes the presses that miss the window, so none swings a weapon.
local shade: GuiButton? = nil

local function shadeOn(on: boolean)
	local old = shade
	if on and not (old and old.Parent) then
		local made = Ui.make("TextButton", { Name = "Shade", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(Ui.Cover, Ui.Cover), BackgroundColor3 = Theme.Colors.dark, BackgroundTransparency = 1,
			BorderSizePixel = 0, AutoButtonColor = false, Selectable = false, Text = "", ZIndex = 1, Parent = windows })
		Anim.tween(made, 0.2, { BackgroundTransparency = 0.45 })
		shade = made
	elseif not on and old then
		shade = nil
		old:Destroy()
	end
end

function Hud.closePanel()
	shadeOn(false)
	if openPanel then
		Fx.play("window_shut")
		Anim.close(openPanel.root)
		openPanel = nil
		-- back to the title screen, if the window was open over it
		if menu then
			menu.show(true)
			menu.select()
		end
	end
	showHud()
end

-- ROLL ANYWHERE: the machines by the key of their prompt, and how close the server wants a player without the pass
local RANGE = { claw = PLAY_RANGE, drop = Config.Drop.PlayRange, cannon = Config.Cannon.PlayRange, chute = Config.Chute.PlayRange }
local SOUGHT = 45 -- seconds the trail leads to the machine after the deal is closed
local sought: { play: string, ends: number }? = nil

local function beside(play: string): boolean
	local character = Players.LocalPlayer.Character
	local body = character and character:FindFirstChild("HumanoidRootPart")
	return body ~= nil and state ~= nil and state[play] ~= nil and ((body :: BasePart).Position - state[play]).Magnitude <= RANGE[play]
end

-- the player owns the pass
function Hud.anywhere(): boolean
	return state ~= nil and state.store ~= nil and state.store.passes.roll_anywhere == true
end

-- the way to a machine: the trail leads there for a while, and the camera turns to it
function Hud.seek(play: string)
	if state and state[play] then
		sought = { play = play, ends = os.clock() + SOUGHT }
		Hud.onShow(state[play])
	end
end

-- Set by Deals.luau: offers the pass to someone who pressed PLAY too far off. False when it can't be sold now.
Hud.onAway = function(_: () -> ()): boolean
	return false
end

-- A press on PLAY or RIDE. `go` starts it and `walk` is what a player without the pass got before there was one.
local function roll(play: string, fromTitle: boolean, go: () -> (), walk: () -> ())
	if beside(play) or Hud.anywhere() then
		sought = nil
		go()
		return
	end
	local offered = Hud.onAway(function()
		if fromTitle then
			send("goRoom")
		end
		Hud.seek(play)
	end)
	if not offered then
		walk()
	end
end

local function actions(): Panels.Actions
	return {
		send = send,
		equip = function(id: string)
			if state and state.resting and state.resting[id] then
				send("keepTool", id) -- taken back out by hand: it stays on the hotbar
			end
			held = id
			equip(id)
		end,
		held = function()
			return held
		end,
		play = function(tier: number)
			-- playing leaves the title screen, and from there it takes the player home first
			local fromTitle = menuOpen
			closeMenu()
			Hud.closePanel()
			local function go()
				-- the machine is always loaded for its owner (server/Join), but its moving parts may still be coming
				if clawReady() then
					send("play", tier)
				else
					Hud.toast("Machine still loading. Try again", "warn", { kind = "claw" })
				end
			end
			roll("claw", fromTitle, go, function()
				if fromTitle then
					send("goRoom")
				end
				Hud.toast("Go to your claw machine", "warn", { kind = "claw" })
			end)
		end,
		roll = function(play: string, go: () -> ())
			local fromTitle = menuOpen
			closeMenu()
			Hud.closePanel()
			roll(play, fromTitle, go, go) -- the server answers one who is too far off
		end,
		close = Hud.closePanel,
		menu = function()
			Hud.openMenu()
		end,
		open = Hud.open,
		warn = function(message: string, info: { [string]: any }?)
			Hud.toast(message, "warn", info)
		end,
	}
end

-- PLAY at a toy machine: the same as the PLAY button of that machine's ODDS window
function Hud.playMachine(play: string)
	if not state or state.playing then
		return
	end
	local machine = if play == "drop" then DropMenu elseif play == "cannon" then CannonMenu else ClawMenu
	machine.offer(state, actions()).press()
end

-- opens a window of Windows.luau by name; "bags" is a page of "items". Over the title screen it
-- stays there: the title steps aside and comes back when the window shuts.
function Hud.open(name: string, focus: Windows.Focus?)
	if name == "bags" then
		Inventory.show("bags")
		name = "items"
	end
	if name == "upgrades" and focus and focus.tab == "workers" then
		name = "workers"
	end
	Preload.first(name)
	if openPanel then -- one window to the next is a tab, not a shut and an open
		Fx.play("tab")
		Anim.close(openPanel.root)
		openPanel = nil
	else
		Fx.play("window_open")
	end
	if menuOpen and name == "settings" then
		focus = { tab = "title" } -- its button says BACK
	end
	local panel = Windows.build(name, windows, compact, actions(), focus)
	openPanel, openAs = panel, name
	shadeOn(not menuOpen) -- the title screen has its own
	if menu then
		menu.show(false)
		-- the panel comes up over the title as the title's pieces leave
		Anim.open(panel.root, { from = 0.6, rise = 60, seconds = 0.34 })
	end
	showHud()
	panel.draw(state)
end

-- each menu button's keyboard key, and the window it opens ("" goes home)
local OPENS: { [string]: string } = {}
for _, info in Windows.Buttons do
	OPENS[info.key] = info.opens or ""
end

local function toggle(name: string)
	if state and state.playing then
		return
	end
	Hud.open(name)
end

-- the BOOK on one toy's page: the collection shelves' prompts
function Hud.openToy(id: string)
	if not (state and state.playing) then
		Hud.open("book", { tab = "toys", item = id })
	end
end

-- and on its charms: the charm cabinet's
function Hud.openCharms()
	if not (state and state.playing) then
		Hud.open("book", { tab = "charms" })
	end
end

function Hud.openMenu()
	if state and state.playing then
		return
	end
	if menuOpen then
		Hud.closePanel() -- a window over it: go back to the title
		return
	end
	Hud.closePanel()
	menuOpen = true
	local controls: Menu.Controls
	menuRoot, controls = Menu.build(windows, compact, function(choice: string)
		if choice == "play" then
			send("titlePlay") -- for the funnels
			closeMenu(true)
		else
			if choice == "changelog" then
				send("seenNews")
			end
			Hud.open(choice)
		end
	end)
	menu = controls
	Hud.onTitle(true)
	Panorama.start(controls.screen, function()
		return if state then state.plot else 1, if state then state.expansion else 0
	end, function(index: number)
		send("tour", index)
	end)
	if state then
		controls.update(state)
	end
	controls.select()
	showHud()
end

-- HUD --------------------------------------------------------------------------

-- the state as the health bar needs it: in an Arcade the player helps in, with that toy and pad
local function atToy(s: any): any
	local visit = Coop.visit()
	return if visit then setmetatable({ toy = visit.toy or false, pad = visit.pad, stash = {} }, { __index = s }) :: any else s
end

function Hud.setTool(tool: any)
	equipped = tool
	if tool then
		held = tool.id
		if state then
			toyHud.hits(HitsLeft.count(atToy(state), tool))
		end
	end
	Hotbar.setTool(tool)
end

function Hud.setCooldown(id: string, seconds: number)
	Hotbar.setCooldown(id, seconds)
end

-- the guide card above the tools (Quest.luau); shared/Goals decides what it says
local away = false -- outside their own room
local cart = false -- and Rusty's cart is the closer place to sell
local atPad = true -- set by watchPad, below

-- A phone's view is raised for the first smash (client/FirstView), which puts the character where
-- the guide card sits, so the card stays off until the toy is broken or they walk away.
local tucked = false
local stepped = false -- aside: an UPGRADE card is open, where the guide card would lie over its corner
local function tuck(s: any): boolean
	return stepped or (compact and (dealing or (atPad and s.toy ~= nil and Stages.firstRound(s)))) -- a phone has no room for both
end

local function drawHint(s: any)
	tucked = tuck(s) or (compact and chatOpen) -- a phone has no room for both
	quest.draw(s, away, cart)
	quest.setVisible(Settings.on("guide") and not tucked)
end

local function spotOf(s: any, goal: Goals.Goal?): Vector3?
	if goal and goal.build then
		return Builds.spot(s.plot, goal.build)
	end
	return goal and goal.target and s[goal.target]
end

-- where the trail leads, a point from the server's state
local function goalTarget(s: any): Vector3?
	return spotOf(s, Goals.now(s, away, cart))
end

local shown = ""
local shownItems = ""

-- The toy's health bar and smash meter show near the smash pad, and for a moment after one of your own
-- hits from farther off (a shot reaches 70 studs). The claw is 37 studs and the counter 46.6 from the
-- pad's middle and a toy is smashed or grabbed from within 30; the gap between the two distances stops
-- the bar flickering at the edge.
local PAD_SHOW, PAD_HIDE = 30, 34
local HIT_SHOWS = 4 -- seconds
local hits = 0 -- of yours, still recent enough to keep the bar up
local awaited = false -- a new player's first toy has not dropped onto the pad yet
function recentHits()
	return hits
end
local function watchPad(s: any)
	local character = Players.LocalPlayer.Character
	local body = character and character:FindFirstChild("HumanoidRootPart")
	if body and s and s.pad then
		local off = (body :: BasePart).Position - s.pad
		local flat = Vector2.new(off.X, off.Z).Magnitude
		atPad = flat <= (if atPad then PAD_HIDE else PAD_SHOW)
	end
	toyHud.near(not awaited and (atPad or hits > 0))
end

-- the number of this player's own room
function Hud.plot(): number?
	return state and state.plot
end

function Hud.nearPad(): boolean
	return atPad
end

-- keeps the health bar away until the first toy is there to be seen
function Hud.awaitToy(on: boolean)
	awaited = on
	if state then
		watchPad(atToy(state))
	end
end

-- one of your own hits landed
function Hud.struck()
	hits += 1
	if state then
		watchPad(atToy(state))
		if quest and tuck(state) ~= tucked then
			drawHint(state)
		end
	end
	task.delay(HIT_SHOWS, function()
		hits -= 1
	end)
end

-- what a new player has not met yet stays off the screen
local dockRoot: GuiObject
local dock: Dock.Dock
local beenOut = false
local menuShown = true

local function reveal(s: any)
	local shown = Stages.of(s)
	Purse.show(shown.money)
	Hotbar.showBag(shown.money)
	if shown.menu and not menuShown then
		Anim.slide(dockRoot, Vector2.new(-320, 0))
	end
	dock.show(function(opens: string?)
		return Stages.button(s, opens)
	end)
	menuShown, dockRoot.Visible = shown.menu, shown.menu and not ((chatOpen or taken) and compact)
	local tickets = Tickets.frame()
	if tickets then
		if shown.chips and not tickets.Visible then
			Anim.slide(tickets, Vector2.new(0, -48)) -- drops in with a bounce
		end
		tickets.Visible = shown.chips
	end
	Sprint.show(shown.sprint)
	Leaderboard.show(shown.players)
end

local function paintToy(s: any)
	local at = atToy(s)
	watchPad(at)
	toyHud.draw(at.toy or nil, if Coop.visit() then nil else #s.stash, HitsLeft.count(at, Tools.get(held)), Coop.smashers())
	Tips.setToy(if Coop.visit() then at else nil)
end

-- another toy to smash, or somebody joined in
function Hud.coop()
	if state then
		paintToy(state)
	end
end

local function paint(s: any)
	Purse.draw(s.coins)
	paintToy(s)
	local can = Panels.affordable(s)
	upgradesBadge(if can > 0 then tostring(can) else nil)
	boostRow.sync(s)
	local rewards = Book.waiting(s)
	bookBadge(if rewards > 0 then tostring(rewards) else nil)
	local timed = if s.rewards then s.rewards.ready else 0
	rewardsBadge(if timed > 0 then tostring(timed) else nil)
	Tips.setState(s, { buys = can, rewards = rewards })
	if menu then
		menu.update(s)
	end
	Hotbar.setState(s)
	Tickets.setState(s)
	Capsules.setState(s)
	reveal(s)
	Fuses.setState(s)
	drawHint(s)
end

-- the last state the server sent; nil before the first
function Hud.state(): any
	return state
end

function Hud.setState(s: any)
	state = s
	Popups.firstSale(Stages.firstRound(s))
	for _, toy in s.stash or {} do
		ToyPreview.warm(toy.id, toy.trait)
	end
	paint(s)
	Players.LocalPlayer:SetAttribute("TitleReady", true) -- the loading screen (src/first) lifts
	if s.playing then
		closeMenu()
		Panorama.stop() -- the claw machine wants the camera: end a flight now
	end
	local now = Windows.shownBy(s)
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

-- Where the trail leads now, which changes as the player walks in and out of their room, and
-- which step of the loop colors it (Guide.luau).
function Hud.goal(): { spot: Vector3, kind: string, target: string, build: string?, room: number, level: number }?
	local wanted = sought
	if wanted and state then
		if os.clock() < wanted.ends and not beside(wanted.play) and not state.playing and not Hud.anywhere() then
			return { spot = state[wanted.play], kind = "win", target = wanted.play, room = state.plot, level = state.expansion }
		end
		sought = nil
	end
	local goal = state and Goals.now(state, away, cart)
	local spot = spotOf(state, goal)
	if not goal or not spot then
		return nil
	end
	return { spot = spot, kind = if goal.target == "door" then "door" elseif goal.grab then "grab" else Goals.Steps[goal.step].id, target = goal.target, build = goal.build, room = state.plot, level = state.expansion }
end

-- pop-ups ----------------------------------------------------------------------

-- Small news on a ticket: Hud.toast("Bat unlocked!", "good", { kind = "tool", tool = "bat" }).
-- The kinds, and what else a message may carry, are in src/shared/Notices.luau.
-- Set by Deals.luau: the coins missing for something; true when it opened a deal.
Hud.onShort = function(_: number): boolean
	return false
end

function Hud.toast(message: string, tone: string?, info: { [string]: any }?)
	local data = if info then table.clone(info) else {}
	-- short on coins: a deal may open instead, which says the same
	if data.kind == "broke" and data.amount and not data.earn and Hud.onShort(data.amount) then
		return
	end
	data.text, data.tone = message, tone
	Popups.notice(data)
end

-- A big moment on the marquee: Hud.banner({ kind = "sold", amount = 120, sub = "coins for your parts" }).
-- Shown as a ticket instead while a window is open, whose title it would cover. During a round at a machine
-- (a worker or a friend can smash your toy meanwhile) that ticket waits for the end.
function Hud.banner(data: { [string]: any })
	local playing = busy and data.kind ~= "upgraded" -- the machine's own show has one too
	-- what waits for the first sale goes as a ticket, which can be held
	if openPanel or menuOpen or playing or Popups.holds(data.kind) then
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

-- The toy on the pad has broken: its health bar says so (ToyHud), in place of a pop-up. See ToyHud.Break.
function Hud.smashed(info: ToyHud.Break)
	toyHud.smashed(info)
end

-- Where a worker's news is drawn and what it flies into (client/WorkerNews): the layer, the screen's
-- UIScale, whether it is the phone layout, the coin counter or the ITEMS button, and what is open over
-- the layer, to rest beside. Nil while a window, a machine or a conversation has the screen.
function Hud.newsSpot(kind: string): (GuiObject?, number, boolean, GuiObject?, { GuiObject })
	if not state or not hud.Visible then
		return nil, 1, compact, nil, {}
	end
	local target: GuiObject? = purse:FindFirstChild("Coins") :: any
	if kind == "items" then
		local button = dockRoot:FindFirstChild("Side_items", true) :: GuiObject?
		if button and button.Visible and dockRoot.Visible and not dock.folded() then
			target = button
		end
	end
	local over: { GuiObject } = {}
	if dockRoot.Visible and not dock.folded() then
		table.insert(over, dockRoot)
	end
	local chat = Chat.panel()
	if chat then
		table.insert(over, chat)
	end
	return under, scaler.Scale, compact, target or purse, over
end

-- selling -----------------------------------------------------------------------

-- the coins in the last state from the server
function Hud.coins(): number
	return if state then state.coins else 0
end

-- the counter waits where it is for coins that are still to be thrown (Purse.hold)
function Hud.holdCoins()
	Purse.hold(Hud.coins())
end

function Hud.releaseCoins()
	Purse.release()
end

-- A sale of `earned` coins, leaving `total`; `size` is how big a show it gets (CoinFlight.size) and
-- `wait` the seconds before the first coin. With Reduce Motion or particles off, or the counter
-- covered, the counter just rolls up when the new total arrives.
function Hud.sale(earned: number, total: number?, size: number?, wait: number?)
	local amount = Settings.get("particles")
	if not state or busy or menuOpen or openPanel or Anim.reduced() or amount <= 0 then
		return
	end
	if Purse.throw(earned, total, { size = size or CoinFlight.size(earned), wait = wait or 0, share = amount, scale = scaler.Scale }) then
		showHud()
	end
end

-- claw machine -------------------------------------------------------------------

-- a new player who has not touched their first toy yet
function Hud.freshStart(): boolean
	local toy = state and state.toy
	return toy ~= nil and Stages.firstRound(state) and toy.left >= toy.total
end

-- the lowest pixel of the toy's health bar and smash meter
function Hud.barBottom(): number
	return (layout.toy.top + layout.toy.height + layout.toy.meter) * scaler.Scale
end

-- the top pixel of the guide card with its strip or road, over the hotbar, and half how wide they are
function Hud.floor(): (number, number)
	local hint = layout.hint
	local taken = (hint.bottom + hint.height + hint.strip) * scaler.Scale
	-- by the window as it is now: `layout` is only made again when the play screen is rebuilt
	local view = Workspace.CurrentCamera.ViewportSize
	local floor, half = view.Y - taken, math.max(layout.bar.maxWidth, hint.width) * scaler.Scale / 2
	local left, right, top = Quest.spot() -- what is really up: the road stands higher and wider than the card
	if left then
		local middle = view.X / 2
		floor, half = math.min(floor, top), math.max(half, middle - left, right - middle)
	end
	return floor, half
end

-- how far down the screen is taken: `barBottom` while the health bar is up, else nothing
function Hud.ceiling(): number
	return if toyHud.root.Visible then Hud.barBottom() else 0
end

-- until the first sale
function Hud.firstRound(): boolean
	return state ~= nil and Stages.firstRound(state)
end

-- the play screen is there, with no machine, show or conversation over it
function Hud.free(): boolean
	return state ~= nil and not state.playing and not busy and not menuOpen and not talking and not covered
end

-- the smash meter under the toy's health bar; nil puts it away. `left` is the seconds left of a frenzy
function Hud.meter(share: number?, left: number?, calm: boolean?, team: boolean?)
	toyHud.meter(share, left, calm, team)
end

-- a round at a machine has the screen
function Hud.busy(): boolean
	return busy
end

-- clears the screen for the claw machine and its reveal, and brings everything back after
function Hud.setBusy(on: boolean)
	if on then
		closeMenu()
		Panorama.stop()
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

-- how far in from the left the menu buttons reach
function Hud.menuEdge(): number
	return layout.dock.left + layout.dock.width
end

-- how far in from the right the top-right column reaches, and the boost cards beside it when there are any
function Hud.purseEdge(): number
	local columns = boostRow.columns()
	if columns == 0 then
		return layout.corner.right + layout.corner.width
	end
	return layout.boost.right + columns * (layout.boost.width + layout.boost.gap) - layout.boost.gap
end

-- the small deal card (Deals.luau) ---------------------------------------------

-- where it goes: the play screen, whether that is the phone layout, and its place
function Hud.dealSlot(): (Frame, boolean, any)
	return hud, compact, layout.deal
end

-- one is on screen: the player list folds to its header, and on a phone the guide card steps aside
function Hud.dealing(on: boolean)
	if on == dealing then
		return
	end
	dealing = on
	Leaderboard.tuck(on)
	if state then
		drawHint(state)
	end
end

-- On a phone a card at a thing reaches the corner where the chat and menu buttons stand, and the screen would
-- draw over it. The buttons step aside for as long as it does.
function Hud.giveWay(covers: (Vector2, Vector2) -> boolean)
	local on = false
	if compact and not chatOpen then
		local f, tray, chat = layout.factor, layout.dock, layout.chat
		local spare = Vector2.one * (if taken then 16 else 0) -- it bobs, so it has to clear by more than it came
		local function over(left: number, top: number, right: number, bottom: number): boolean
			return covers(Vector2.new(left, top) * f - spare, Vector2.new(right, bottom) * f + spare)
		end
		on = over(chat.left, 0, (layout.screen.w - layout.toy.width) / 2, chat.bar)
			or (menuShown and over(if dock.folded() then 0 else tray.left, tray.top, dock.reach(), tray.top + tray.height))
	end
	if on == taken then
		return
	end
	taken = on
	if dockRoot then
		dockRoot.Visible = menuShown and not (compact and (chatOpen or taken))
	end
	Chat.yield(taken)
end

-- an UPGRADE card is open or gone: the guide card makes room for it
function Hud.guideAside(on: boolean)
	if on == stepped then
		return
	end
	stepped = on
	if state then
		drawHint(state)
	end
end

-- nothing is going on over the play screen
function Hud.quiet(): boolean
	return state ~= nil and hud.Visible and not state.playing and not Purse.flying() and not Popups.bannerSpot()
end

-- hits the toy on the player's own pad still needs with the weapon in hand
function Hud.hitsLeft(): number?
	return if state and state.toy and not state.toy.keeper and not Coop.visit() then HitsLeft.count(state, Tools.get(held)) else nil
end

function Hud.update()
	Hotbar.update()
	Gains.update()
	boostRow.update()
	boostRow.aside(compact and Popups.showing())
	if state then
		watchPad(atToy(state))
	end
	local character = Players.LocalPlayer.Character
	local body = character and character:FindFirstChild("HumanoidRootPart")
	if body and state then
		local outside = not Rooms.contains(state.plot, state.expansion, (body :: BasePart).Position)
		-- it takes a clear lead to change the seller, so the goal does not flip half way
		local at = (body :: BasePart).Position
		local lead = if state.cart and state.sell then (at - state.sell).Magnitude - (at - state.cart).Magnitude else -math.huge
		local closer = outside and lead > (if cart then -20 else 20)
		if outside ~= away or closer ~= cart then
			away, cart = outside, closer
			drawHint(state)
		end
		-- not behind the title, where the character may not have been stood in their Arcade yet
		if outside and not beenOut and not menuOpen then
			beenOut = true
			reveal(state)
		end
	end
	if quest and hud.Visible and quest.root.Visible then
		local target = state and goalTarget(state)
		quest.near(if body and target then ((body :: BasePart).Position - target).Magnitude else nil)
	end
end

-- build ------------------------------------------------------------------------

local function build()
	Purse.reset()
	if layer then
		layer:Destroy()
	end
	-- the settings window comes back, and the ODDS, and so does any window that was open over the title
	local reopen = if openPanel and (menuOpen or openAs == "settings" or openAs == "machine" or openAs == "drop" or openAs == "cannon") then openAs else nil
	openPanel, menuRoot, menu, shown, shade = nil, nil, nil, "", nil
	local reopenMenu = menuOpen
	menuOpen = false
	local page = Ui.clear({ Name = "Layer", Size = UDim2.fromScale(1, 1), Parent = root })
	layer = page
	hud = Ui.clear({ Name = "Hud", Size = UDim2.fromScale(1, 1), Parent = page })
	local view = Workspace.CurrentCamera.ViewportSize
	layout = HudLayout.get(view.X, view.Y, UserInputService.TouchEnabled)

	-- top right: the coins, the settings gear beside them, and the one-use buys and boosts left of the counts
	local corner = layout.corner
	-- not inside `hud`: it sits above the flying coins and can show without the rest
	purse = Purse.make(page, layout, compact, showHud)

	local boosts = Ui.clear({ Name = "Boosts", AnchorPoint = Vector2.new(1, 0), ZIndex = 3,
		Position = UDim2.new(1, -layout.boost.right, 0, layout.boost.top), Size = UDim2.fromOffset(layout.boost.width, 0), Parent = hud })
	boostRow = Boosts.new(boosts, layout.boost, compact, function(id: string)
		send("useCharge", id)
	end)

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
	Ui.reach(gearButton.root, gearButton.body, HudLayout.reach(layout), HudLayout.reach(layout))
	gearButton.root.Name = "SettingsButton"
	gearRoot = gearButton.root
	Tooltip.attach(gearButton.root, Tips.settings, { side = "bottom" })
	local gear = Icons.new("gear", gearSize - 14, gearButton.body)
	gear.Position = UDim2.fromOffset(7, 4)
	gear.ZIndex = 3

	-- left: the menu tray, a button for each window and the way home
	dock = Dock.new(hud, layout, compact, function(opens: string?)
		if opens then
			toggle(opens)
		else
			send("goRoom")
		end
	end)
	upgradesBadge, bookBadge, rewardsBadge = dock.badges.upgrades, dock.badges.book, dock.badges.rewards
	dockRoot = dock.root

	-- the toy being smashed
	toyHud = ToyHud.new(hud, layout, function()
		if layer == page and windows then
			placePopups()
		end
	end)

	Sprint.make(hud, layout)
	overlay = Ui.clear({ Name = "Overlay", Size = UDim2.fromScale(1, 1), ZIndex = 29, Parent = page })
	under = Ui.clear({ Name = "Under", Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = hud })
	dockRoot.ZIndex = 5 -- with the chat, over what flies about
	Leaderboard.make(hud, layout, overlay)
	chatOpen = false
	Chat.onOpen = function(open: boolean)
		chatOpen = open
		dock.cover(if open then Chat.panel() else nil)
		dockRoot.Visible = menuShown and not ((open or taken) and compact)
		if compact and state then
			drawHint(state)
		end
		if quest then -- the chat settles once before the card is built
			quest.aside(open and layout.compact)
		end
	end
	Chat.make(hud, layout)

	-- bag and tools along the bottom
	Hotbar.make(hud, layout)
	Gains.make(hud, layout)
	Tickets.make(hud, layout, page)
	Capsules.make(hud, layout, page)
	Fuses.make(hud, layout, page)
	Hotbar.setTool(equipped)
	if state then
		Hotbar.setState(state)
		Tickets.setState(state)
		Capsules.setState(state)
		Fuses.setState(state)
	end
	quest = Quest.new(hud, layout, {
		play = function()
			if not state or state.playing then
				return
			end
			local tier = state.tiers[state.tier]
			-- a play that costs coins goes through the ODDS window, where the chances are on show first
			if tier.ticket or tier.playCost == 0 then
				actions().play(state.tier)
			elseif state.coins < tier.playCost and state.tiers[1].playCost == 0 then
				actions().play(1)
			else
				Hud.open("machine")
			end
		end,
		show = function(named: string?)
			local target = state and (if named then state[named] else goalTarget(state))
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
		opened = function(on: boolean)
			if on then
				Popups.cardOpened()
			end
			-- on a wide phone the open drawer reaches under the boost cards: they step aside
			local boost, top = layout.boost, quest.drawerTop()
			boosts.Visible = not (compact and top and top < boost.top + boost.per * (boost.height + boost.gap)
				and (layout.screen.w + layout.hint.width) / 2 > layout.screen.w - boost.right - boost.width)
		end,
	})

	-- what the HUD does each time it comes back into view
	arriveHud = function()
		Anim.slide(purse, Vector2.new(320, 0))
		dock.arrive()
		Anim.stagger({ gearButton.body }, { from = 0.4 })
		Hotbar.arrive()
		Sprint.arrive()
		Leaderboard.arrive()
		Chat.arrive()
	end
	windows = Ui.clear({ Name = "Windows", Size = UDim2.fromScale(1, 1), ZIndex = 10, Parent = page })
	Popups.mount(page, layout)
	Popups.card(quest.drawerTop, quest.close, quest.roadTop)
	placePopups()

	if state then
		paint(state)
	end
	if dealing then
		Leaderboard.tuck(true)
	end
	showHud()
	if reopenMenu then
		Hud.openMenu()
	end
	if reopen then
		Hud.open(reopen)
	end
end

-- fits the layout to the window, swapping between the computer and phone ones
resize = function()
	local size = Workspace.CurrentCamera.ViewportSize
	local small = size.Y < 500
	local factor = if small then math.min(size.X / 844, size.Y / 390) else math.min(size.X / 1280, size.Y / 720)
	factor = math.clamp(factor, 0.5, 1.6)
	-- A claw game keeps the layout it started with. Should the window change kind under it (a desktop dragged
	-- phone small), that layout is shrunk until it fits, or GRAB ends up off the screen.
	if busy then
		factor = if compact then math.min(size.X / 844, size.Y / 390) else math.min(size.X / 1280, size.Y / 720)
		factor = math.clamp(factor, 0.3, 1.6)
	end
	scaler.Scale = factor
	root.Size = UDim2.fromScale(1 / factor, 1 / factor)
	if busy then
		return
	end
	local fitted = HudLayout.get(size.X, size.Y, UserInputService.TouchEnabled)
	-- Some phones report a tiny window while joining. The health bar and guide card take their widths
	-- from it when they are built, so they are built again once those widths change. So are the menu buttons,
	-- which are more units wide on a smaller phone to stay as big as a thumb.
	local narrowed = fitted.toy.width ~= layout.toy.width or fitted.hint.width ~= layout.hint.width
		or fitted.dock.button ~= layout.dock.button
	-- an open window is not thrown away just because the game's window was dragged narrower
	if small ~= compact or (narrowed and openPanel == nil) then
		compact = small
		build()
	else
		Hotbar.fit(fitted)
		Sprint.fit(fitted)
		Leaderboard.fit(fitted)
		Chat.fit(fitted)
	end
end

-- `ready` says whether this client can show the claw machine, asked before any coins are spent
function Hud.setClawReady(ready: () -> boolean)
	clawReady = ready
end

-- `useTool` puts a tool the player owns in their hand
function Hud.init(sender: (string, any?) -> (), useTool: (string) -> ())
	send, equip = sender, useTool
	PlayerCard.show = function(userId: number)
		if not busy and not talking and not (state and state.playing) then
			Leaderboard.fold()
			Hud.open("player", { tab = tostring(userId) })
		end
	end
	Leaderboard.init()
	Hotbar.init({
		use = function(id: string)
			held = id
			equip(id)
		end,
		openBag = function()
			toggle("items")
		end,
		spot = function()
			local over, scale, _, target = Hud.newsSpot("items")
			return over, scale, target
		end,
		rested = function(ids: { string })
			local tool = Tools.get(ids[1])
			Popups.notice({ kind = "rested", tool = ids[1],
				text = if #ids == 1 and tool then `{tool.name} moved to ITEMS` else `{#ids} weak weapons moved to ITEMS` })
		end,
	})
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
	gui = Ui.make("ScreenGui", {
		Name = "FactoryHud",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ClipToDeviceSafeArea = false, -- lets full-screen covers (Ui.cover) reach a phone's edges, beside the notch
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = playerGui,
	})
	-- a full-screen root that stays full-screen after UIScale resizes the layout
	root = Ui.clear({ Name = "Root", Size = UDim2.fromScale(1, 1), Parent = gui })
	scaler = Ui.make("UIScale", { Parent = root })
	local camera = Workspace.CurrentCamera
	compact = camera.ViewportSize.Y < 500
	Tooltip.mount(root, scaler, function()
		return compact
	end)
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
		elseif (id == "guide" or id == "road") and state then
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

	-- B or Y opens and shuts the backpack; numbers, page keys and the gamepad work the hotbar.
	-- The gamepad's B shuts whichever window is open.
	UserInputService.InputBegan:Connect(function(input, processed)
		if not state then
			return
		end
		local key = input.KeyCode.Name
		-- B on a gamepad shuts whichever window is open, in the hall or over the title screen. Before
		-- `processed`: with a button of the window selected, Roblox may claim the press
		if covered then
			if key == "ButtonB" then
				covered()
			end
			return
		end
		if key == "ButtonB" and openPanel and (menuOpen or not (state.playing or busy)) then
			Hud.closePanel()
			return
		end
		if processed or state.playing or busy then
			return
		end
		local inItems = openPanel ~= nil and openPanel.name == "items"
		if inItems and (key == "B" or key == "ButtonY") then
			Hud.closePanel()
		elseif key == "ButtonB" and openPanel ~= nil and openPanel.name == "player" then
			Hud.closePanel()
		elseif openPanel ~= nil and openAs == OPENS[key] and OPENS[key] ~= nil then
			Hud.closePanel() -- its own key shuts it too
		elseif Hud.isPanelOpen() then
			return
		elseif key == "Tab" then
			Leaderboard.toggle()
		elseif key == "Z" then
			if dockRoot.Visible then
				dock.fold()
			end
		elseif key == "B" or (key == "ButtonY" and not Prompts.upgrading()) then
			toggle("items")
		elseif (key == "Q" or key == "E") and (Prompts.holds(input.KeyCode) or os.clock() - talkEnded < 0.2) then
			return -- the prompt in reach, or the conversation just left, has this press
		elseif OPENS[key] ~= nil then
			if dockRoot.Visible and not Prompts.holds(input.KeyCode) then
				if OPENS[key] == "" then
					send("goRoom")
				else
					toggle(OPENS[key])
				end
			end
		else
			Hotbar.key(input.KeyCode)
		end
	end)

	if not DevFlags.skip("menu") then
		Hud.openMenu()
	end
end

return Hud
