-- Everything on screen: coins, side buttons, the toy and bag bars, the tool slots, pop-ups,
-- the claw timing bar, and which of the windows is open. Layouts follow the UI design:
-- a 1280x720 one for computers and an 844x390 one for phones.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rarity = require(Shared:WaitForChild("Rarity"))
local Tools = require(Shared:WaitForChild("Tools"))
local Traits = require(Shared:WaitForChild("Traits"))

local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local Book = require(script.Parent.Book)
local Icons = require(script.Parent.Icons)
local Inventory = require(script.Parent.Inventory)
local Menu = require(script.Parent.Menu)
local Panorama = require(script.Parent.Panorama)
local Panels = require(script.Parent.Panels)
local Settings = require(script.Parent.Settings)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Hud = {}

-- the game sets this: true when the title screen and its camera tour start, false when they end
Hud.onTitle = function(_showing: boolean) end
Hud.resize = function() end

-- how close to the claw machine the server lets a game start
local PLAY_RANGE = 16

local send: (string, any?) -> () = function() end
local equip: (string) -> () = function() end

local state: any = nil
local compact = false
local held = "hammer"
local equipped: any = nil
local coolUntil: { [string]: number } = {}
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
local bagIcon: Frame, shownBag = nil, 0
local bagText: TextLabel, setBag: (number, string?) -> ()
local toyCard: Frame, setToyRim: (Color3) -> (), toyName: TextLabel, setToy: (number, string?) -> ()
local setRarity: (string, Color3) -> Frame
local variantIcons = "" -- the trait and size whose icons are showing
local variantHolder: Frame, setVariant: (string, Color3) -> Frame
local slots: ScrollingFrame
local slotButtons: { [string]: { body: Frame, setRim: (Color3) -> (), cool: TextLabel, order: number } } = {}
local arriveHud: () -> () = function() end
local drawnTool = ""
local qteHiding = false
local slotOwned = ""
local slotStep = 0
local toolLabel: TextLabel
local hint: Frame, hintText: TextLabel, hintIcon: Frame
local shownNext = ""
local toasts: Frame
local TOAST_SECONDS, MAX_TOASTS = 3, 3
type Toast = { message: string, count: number, holder: Frame, card: Frame, label: TextLabel, token: number }
local live: { Toast } = {} -- pop-ups on screen, oldest first
local qte: Frame, qteTitle: TextLabel, qteBar: Frame, qteGood: Frame, qtePerfect: Frame, qteNeedle: Frame
local qteButton: Ui.Button, qteJudge: TextLabel
local banner: Frame, bannerText: TextLabel, bannerArt: ImageLabel?
local bannerToken = 0

local beat: any = nil
local onPress: (() -> ())? = nil

-- windows ---------------------------------------------------------------------

local function showHud()
	local show = not menuOpen and openPanel == nil
	if show and not hud.Visible then
		arriveHud()
	end
	hud.Visible = show
end

function Hud.isPanelOpen(): boolean
	return openPanel ~= nil or menuOpen
end

-- pop-ups come down the middle, but on the title screen that is where the logo is
local function placeToasts()
	toasts.AnchorPoint = Vector2.new(if menuOpen then 1 else 0.5, 0)
	toasts.Position = if menuOpen
		then UDim2.new(1, if compact then -24 else -36, 0, if compact then 96 else 140)
		else UDim2.new(0.5, 0, 0, if compact then 72 else 112)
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

-- "shop" or "machine", the names the server uses, or "items", "book" or "settings"
function Hud.open(name: string)
	if name == "bags" then
		Inventory.show("bags")
		name = "items"
	end
	closeMenu()
	Hud.closePanel()
	local panel = if name == "shop"
		then Panels.shop(windows, compact, actions())
		elseif name == "items" then Inventory.new(windows, compact, actions())
		elseif name == "book" then Book.panel(windows, compact, actions())
		elseif name == "settings" then Panels.settings(windows, compact, actions())
		else Panels.prizes(windows, compact, actions())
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

local function drawSlots()
	if not state then
		return
	end
	local mine = {}
	for _, tool in Tools.List do
		if tool.cost == 0 or state.tools[tool.id] then
			table.insert(mine, tool)
		end
	end
	local ids = {}
	for _, tool in mine do
		table.insert(ids, tool.id)
	end
	local signature = table.concat(ids, ",")
	if signature ~= slotOwned then
		-- many tools share the bar: on computers the slots shrink to fit, on phones they keep a
		-- size a thumb can hit and the bar scrolls
		local full = if compact then 42 else 74
		local room = if compact then 284 else 900
		local gap = if #mine > 8 then (if compact then 4 else 6) else (if compact then 10 else 18)
		local layout = slots:FindFirstChildOfClass("UIListLayout") :: UIListLayout
		layout.Padding = UDim.new(0, gap)
		slotOwned = signature
		for _, child in slots:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		table.clear(slotButtons)
		local size = if compact then full else math.min(full, math.floor((room - gap * (#mine - 1)) / #mine))
		local width = #mine * (size + gap) - gap
		slots.Size = UDim2.fromOffset(math.min(room, width) + 12, slots.Size.Y.Offset)
		slotStep = size + gap
		for i, tool in mine do
			local button, slot = Anim.tile({ Name = "Slot_" .. tool.id, Size = UDim2.fromOffset(size, size),
				LayoutOrder = i, Parent = slots }, { hover = 1.1, press = 0.9, lift = 4 })
			slot.BackgroundColor3 = C.window
			slot.BackgroundTransparency = 0
			Ui.round(9, slot)
			local setRim = Ui.rim(slot, C.edge)
			local icon = Icons.new(tool.id, math.floor(size * 0.75), slot)
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = UDim2.fromScale(0.5, 0.52)
			if not compact then
				local key = Ui.text({ Position = UDim2.fromOffset(5, 5), Size = UDim2.fromOffset(14, 14),
					FontFace = Theme.Fonts.hint, TextSize = 11, Text = if i <= 10 then tostring(i % 10) else "", Parent = slot })
				Theme.outline(key, nil, 0.25)
			end
			local cool = Ui.text({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.dark, BackgroundTransparency = 0.35,
				FontFace = Theme.Fonts.button, TextSize = math.floor(size * 0.35), Visible = false, ZIndex = 3, Parent = slot })
			Ui.round(9, cool)
			slotButtons[tool.id] = { body = slot, setRim = setRim, cool = cool, order = i }
			button.Activated:Connect(function()
				held = tool.id
				equip(tool.id)
			end)
		end
	end
end

local function drawTool()
	for id, slot in slotButtons do
		local on = equipped ~= nil and equipped.id == id
		slot.setRim(if on then C.gold else C.edge)
		local left = (coolUntil[id] or 0) - os.clock()
		-- a bump when a tool is picked, and when it has recharged
		if (on and drawnTool ~= id) or (slot.cool.Visible and left <= 0) then
			Anim.punch(slot.body, 1.2)
		end
		slot.cool.Visible = left > 0
		slot.cool.Text = if left > 0 then tostring(math.ceil(left)) else ""
	end
	local now = if equipped then equipped.id else ""
	if now ~= drawnTool then
		drawnTool = now
		local picked = slotButtons[now]
		if picked then
			-- keep the tool in hand in sight on a bar that scrolls
			local wanted = (picked.order - 0.5) * slotStep - slots.Size.X.Offset / 2
			slots.CanvasPosition = Vector2.new(math.max(0, wanted), 0)
		end
		Anim.punch(toolLabel)
	end
	toolLabel.Visible = equipped ~= nil and not qte.Visible
	if equipped then
		local left = (coolUntil[equipped.id] or 0) - os.clock()
		toolLabel.Text = if left > 0 then `{equipped.name}  •  {math.ceil(left)}s` else equipped.name
		toolLabel.TextColor3 = if left > 0 then C.muted else C.cream
	end
end

function Hud.setTool(tool: any)
	equipped = tool
	if tool then
		held = tool.id
	end
	drawTool()
end

function Hud.setCooldown(id: string, seconds: number)
	coolUntil[id] = os.clock() + seconds
	drawTool()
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
	hintText.Text = words
	hintIcon:ClearAllChildren()
	local icon = target and NEXT_ICONS[target]
	if icon then
		Icons.new(icon, hintIcon.Size.X.Offset, hintIcon)
	end
	if words ~= "" then
		Anim.slide(hint, Vector2.new(0, 16))
	end
end

-- what a window shows; it is only redrawn when this changes
local function shownBy(s: any): string
	local parts = { s.coins, s.tier, s.toyBonus, s.bag }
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
	for _, tier in s.tiers do
		for _, toy in tier.toys do
			table.insert(parts, toy.won)
		end
	end
	return table.concat(parts, ",")
end

local shown = ""
local shownItems = ""

local toyLeft = 0

local function paint(s: any)
	Ui.setCoins(coins, s.coins)
	if menuCoins then
		Ui.setCoins(menuCoins, s.coins)
	end
	local full = s.bagVoxels >= s.capacity
	if s.bag ~= shownBag then
		shownBag = s.bag
		bagIcon:ClearAllChildren()
		Icons.new(Icons.bag(s.bag), bagIcon.Size.X.Offset, bagIcon)
	end
	bagText.Text = `{math.floor(s.bagVoxels + 1e-6)} / {s.capacity}  •  worth {Ui.number(math.floor(s.bagValue))}`
	setBag(s.bagVoxels / s.capacity, if full then "red" else "cyan")
	local hadToy = toyCard.Visible
	toyCard.Visible = s.toy ~= nil
	if s.toy then
		if not hadToy then
			Anim.open(toyCard, { rise = -30 })
		elseif s.toy.left < toyLeft then
			Anim.punch(toyCard, 1.05)
		end
		toyLeft = s.toy.left
		local info = Rarity.Info[s.toy.rarity]
		local color = if info then Color3.fromRGB(info.trim[1], info.trim[2], info.trim[3]) else C.edge
		toyName.Text = s.toy.name
		setToyRim(color)
		setRarity(s.toy.rarity, color)
		local special = Traits.color(s.toy.trait, s.toy.size)
		variantHolder.Visible = special ~= nil
		if special then
			local worth = Traits.value(s.toy.trait, s.toy.size)
			local bonus = if worth ~= 1 then `  x{math.round(worth * 100) / 100}` else ""
			local shown = Traits.key(s.toy.trait, s.toy.size)
			if shown ~= variantIcons then
				variantIcons = shown
				for _, child in variantHolder:GetChildren() do
					if child:GetAttribute("VariantIcon") then
						child:Destroy()
					end
				end
				for i, name in { `size_{s.toy.size or ""}`, `trait_{s.toy.trait or ""}` } do
					if Icons.ready(name) then
						local icon = Icons.new(name, if compact then 22 else 32, variantHolder)
						icon.LayoutOrder = i - 3 -- before the words
						icon:SetAttribute("VariantIcon", true)
					end
				end
			end
			setVariant(Traits.prefix(s.toy.trait, s.toy.size) .. bonus, Color3.fromRGB(special[1], special[2], special[3]))
		end
		setToy(s.toy.left / s.toy.total)
	end
	local can = Panels.affordable(s)
	shopBadge(if can > 0 then tostring(can) else nil)
	local rewards = Book.waiting(s)
	bookBadge(if rewards > 0 then tostring(rewards) else nil)
	drawSlots()
	drawTool()
	drawHint(s)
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

-- QTE --------------------------------------------------------------------------

local function showBar()
	-- only on the way in: between beats the window stays put
	if qteHiding or not qte.Visible then
		qteHiding = false
		Anim.show(qte)
	end
	qteJudge.Text = ""
	drawTool()
end

function Hud.showAim(duration: number, press: () -> ())
	beat = { aim = true, start = Workspace:GetServerTimeNow(), duration = duration }
	onPress = press
	showBar()
	qteBar.Visible = false
	qteButton.label.Text = if compact then "DROP!" else "DROP!  (Space)"
end

function Hud.showBeat(data: any, press: () -> ())
	beat = data
	onPress = press
	showBar()
	qteBar.Visible = true
	qteTitle.Text = `{data.name}  ({data.index}/{data.count})`
	qteButton.label.Text = if compact then "STOP!" else "STOP!  (Space)"
	local center = (data.target - data.start) / data.duration
	local function zone(frame: Frame, window: number)
		local width = window * 2 / data.duration
		frame.Position = UDim2.fromScale(center - width / 2, 0)
		frame.Size = UDim2.fromScale(width, 1)
	end
	zone(qteGood, data.good)
	zone(qtePerfect, data.perfect)
	qteNeedle.Position = UDim2.fromScale(0, 0.5)
end

function Hud.press()
	if onPress then
		local callback = onPress
		onPress = nil
		callback()
	end
end

function Hud.judge(result: string)
	onPress = nil
	beat = nil
	qteJudge.Text = string.upper(result) .. "!"
	qteJudge.TextColor3 = if result == "Perfect" then C.gold elseif result == "Good" then C.green else C.red
	Anim.punch(qteJudge, if result == "Perfect" then 1.7 else 1.35)
	if result == "Miss" then
		Anim.shake(qteJudge)
	end
end

function Hud.hideQte()
	beat = nil
	onPress = nil
	qteHiding = qte.Visible
	Anim.hide(qte)
end

function Hud.update()
	drawTool()
	if not beat then
		return
	end
	local elapsed = Workspace:GetServerTimeNow() - beat.start
	if beat.aim then
		qteTitle.Text = `Line up the claw  ({math.max(0, math.ceil(beat.duration - elapsed))}s)`
	else
		qteNeedle.Position = UDim2.fromScale(math.clamp(elapsed / beat.duration, 0, 1), 0.5)
	end
end

-- build ------------------------------------------------------------------------

local function buildQte(parent: Instance)
	qte = Ui.window({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if compact then -10 else -24),
		Size = if compact then UDim2.fromOffset(360, 160) else UDim2.fromOffset(520, 214), Visible = false, Active = true,
		ZIndex = 6, Parent = parent }, C.blue, 20)
	qteTitle = Ui.text({ Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 26),
		TextSize = if compact then 18 else 24, Text = "", Parent = qte })
	qteBar = Ui.box({ Position = UDim2.fromOffset(24, if compact then 38 else 46), Size = UDim2.new(1, -48, 0, if compact then 30 else 42),
		BackgroundColor3 = C.well, Parent = qte }, 8)
	Ui.border(qteBar, 3)
	qteGood = Ui.box({ BackgroundColor3 = C.green, Parent = qteBar })
	qtePerfect = Ui.box({ BackgroundColor3 = C.gold, Parent = qteBar })
	qteNeedle = Ui.box({ AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(0, 6, 1, 14), BackgroundColor3 = C.text,
		ZIndex = 2, Parent = qteBar })
	Ui.border(qteNeedle, 2)
	qteJudge = Ui.text({ AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, if compact then 87 else 109), Size = UDim2.new(1, -24, 0, 30),
		FontFace = Theme.Fonts.hit, TextSize = if compact then 28 else 38, Text = "", Parent = qte })
	Theme.outline(qteJudge)
	qteButton = Ui.button({ parent = qte, face = "red", text = "STOP!",
		size = if compact then UDim2.fromOffset(200, 48) else UDim2.fromOffset(300, 66), anchor = Vector2.new(0.5, 1),
		position = UDim2.new(0.5, 0, 1, -12), textSize = if compact then 22 else 30 }, function() end)
	-- InputBegan reacts on the press itself; Activated would wait for the release
	qteButton.root.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			Hud.press()
		end
	end)
end

local function build()
	if layer then
		layer:Destroy()
	end
	local reopenSettings = openPanel ~= nil and openPanel.name == "settings"
	openPanel, menuRoot, menuCoins, slotOwned, shown = nil, nil, nil, "", ""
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

	-- toy being smashed
	toyCard, setToyRim = Ui.card({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if compact then 12 else 22),
		Size = if compact then UDim2.fromOffset(250, 54) else UDim2.fromOffset(380, 78), BackgroundColor3 = C.window,
		Visible = false, Parent = hud }, C.edge)
	toyName = Ui.text({ Position = UDim2.fromOffset(14, if compact then 6 else 10), Size = UDim2.new(1, -28, 0, if compact then 22 else 32),
		TextSize = if compact then 17 else 25, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = compact,
		Text = "", Parent = toyCard })
	local plateHolder = Ui.clear({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, if compact then 7 else 12),
		Size = UDim2.fromOffset(140, 30), Parent = toyCard })
	Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Right, Parent = plateHolder })
	setRarity = Ui.plate(plateHolder, if compact then 10 else 14)
	-- trait and size, just under the card
	variantHolder = Ui.clear({ Name = "Variant", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, if compact then 5 else 8),
		Size = UDim2.new(1, 0, 0, if compact then 22 else 32), Visible = false, ZIndex = 3, Parent = toyCard })
	Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center, FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4), Parent = variantHolder })
	variantIcons = ""
	setVariant = Ui.plate(variantHolder, if compact then 10 else 14)
	local _bar
	_bar, setToy = Ui.bar(toyCard, UDim2.fromOffset(14, if compact then 36 else 52),
		UDim2.new(1, -28, 0, if compact then 10 else 16), "red")

	-- bag and tools along the bottom
	local bottom = Ui.clear({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if compact then -14 else -24),
		Size = UDim2.fromOffset(0, if compact then 42 else 74), AutomaticSize = Enum.AutomaticSize.X, Parent = hud })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, if compact then 16 else 34), Parent = bottom })
	local bag = Ui.card({ Name = "Bag", Size = UDim2.fromOffset(if compact then 172 else 266, if compact then 42 else 62),
		BackgroundColor3 = C.window, LayoutOrder = 1, Parent = bottom }, C.edge)
	local art = if compact then 32 else 48
	bagIcon = Ui.clear({ Name = "BagIcon", Position = UDim2.new(0, 6, 0.5, -art / 2), Size = UDim2.fromOffset(art, art), Parent = bag })
	shownBag = 0
	bagText = Ui.text({ Position = UDim2.fromOffset(art + 14, if compact then 5 else 9), Size = UDim2.new(1, -art - 20, 0, if compact then 15 else 20),
		TextSize = if compact then 11 else 17, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false,
		Text = "", Parent = bag })
	Theme.outline(bagText, nil, 0.14)
	local _back
	_back, setBag = Ui.bar(bag, UDim2.fromOffset(art + 17, if compact then 25 else 36),
		UDim2.new(1, -art - 32, 0, if compact then 8 else 13), "cyan")
	-- scrolls sideways when there are more tools than fit
	slots = Ui.make("ScrollingFrame", { Name = "Slots", Size = UDim2.fromOffset(0, if compact then 54 else 86),
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 0, CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.X, ScrollingDirection = Enum.ScrollingDirection.X, LayoutOrder = 2, Parent = bottom })
	Ui.make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), Parent = slots })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, if compact then 10 else 18), Parent = slots })
	table.clear(slotButtons)

	toolLabel = Ui.text({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if compact then -72 else -116),
		Size = UDim2.fromOffset(420, 24), TextSize = if compact then 14 else 19, Text = "", Visible = false, Parent = hud })
	Theme.outline(toolLabel, nil, 0.14)
	-- what to do next: a picture of the place and one line
	local tall = if compact then 28 else 42
	hint = Ui.clear({ Name = "Next", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if compact then -94 else -146),
		Size = UDim2.fromOffset(0, tall), AutomaticSize = Enum.AutomaticSize.X, Visible = false, Parent = hud })
	Ui.card({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.window, Parent = hint }, C.gold)
	local step = Ui.clear({ Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 2, Parent = hint })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), Parent = step })
	Ui.make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 14), Parent = step })
	hintIcon = Ui.clear({ Size = UDim2.fromOffset(tall - 10, tall - 10), LayoutOrder = 1, Parent = step })
	hintText = Ui.text({ Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false,
		TextSize = if compact then 14 else 20, Text = "", LayoutOrder = 2, Parent = step })
	shownNext = ""

	-- what the HUD does each time it comes back into view
	arriveHud = function()
		Anim.slide(wallet, Vector2.new(-260, 0))
		Anim.stagger(sideBodies, { from = 0.4 })
		Anim.stagger({ gearButton.body }, { from = 0.4 })
		Anim.slide(bottom, Vector2.new(0, 110))
	end

	buildQte(page)
	windows = Ui.clear({ Name = "Windows", Size = UDim2.fromScale(1, 1), ZIndex = 10, Parent = page })
	toasts = Ui.clear({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if compact then 98 else 148),
		Size = UDim2.fromOffset(520, 220), ZIndex = 30, Parent = page })
	Ui.make("UIListLayout", { Padding = UDim.new(0, 10), HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = toasts })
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
	if reopenMenu then
		Hud.openMenu()
	elseif reopenSettings then
		Hud.open("settings")
	end
end

-- `useTool` puts a tool the player owns in their hand
function Hud.init(sender: (string, any?) -> (), useTool: (string) -> ())
	send, equip = sender, useTool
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
	local scale = Ui.make("UIScale", { Parent = root })
	local camera = Workspace.CurrentCamera
	local function resize()
		local size = camera.ViewportSize
		local small = size.Y < 500
		local factor = if small then math.min(size.X / 844, size.Y / 390) else math.min(size.X / 1280, size.Y / 720)
		factor = math.clamp(factor, 0.5, 1.6)
		scale.Scale = factor
		root.Size = UDim2.fromScale(1 / factor, 1 / factor)
		-- not in the middle of a claw game, where the bar must stay up
		if small ~= compact and not beat then
			compact = small
			build()
		end
	end
	compact = camera.ViewportSize.Y < 500
	Theme.Shadows = Settings.on("glow")
	Anim.setCalm(Settings.on("calm"))
	Settings.changed(function(id)
		if id == "calm" then
			Anim.setCalm(Settings.on("calm"))
		elseif id == "glow" then
			Theme.Shadows = Settings.on("glow")
			-- glows are made with the screens, so build them again
			if not beat then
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

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or Hud.isPanelOpen() or not state or state.playing then
			return
		end
		local number = table.find({ "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Zero" }, input.KeyCode.Name)
		if not number then
			return
		end
		local index = 0
		for _, tool in Tools.List do
			if tool.cost == 0 or state.tools[tool.id] then
				index += 1
				if index == number then
					held = tool.id
					equip(tool.id)
				end
			end
		end
	end)

	Hud.openMenu()
end

return Hud
