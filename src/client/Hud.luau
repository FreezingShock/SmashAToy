-- Coins, bag, toy progress, hints, menus, the QTE bar and result banners.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tools = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Tools"))
local Ui = require(script.Parent.Ui)
local C = Ui.Colors
local make, text, card, button = Ui.make, Ui.text, Ui.card, Ui.button

local Hud = {}

local send: (string, any?) -> () = function() end
local state: any = nil
local openPanel: string? = nil

local gui: ScreenGui, scale: UIScale
local coins: TextLabel, bagText: TextLabel, bagFill: Frame
local toyCard: Frame, toyText: TextLabel, toyFill: Frame
local hint: TextLabel
local toasts: Frame
local panel: Frame, panelTitle: TextLabel, panelBody: ScrollingFrame
local qte: Frame, qteTitle: TextLabel, qteBar: Frame, qteGood: Frame, qtePerfect: Frame, qteNeedle: Frame
local qteButton: TextButton, qteJudge: TextLabel
local banner: TextLabel
local toolLabel: TextLabel
local equipped: any = nil
local coolUntil: { [string]: number } = {}

local UPGRADES = {
	{ key = "hammer", name = "Hammer", about = "Knocks off more voxels per swing", show = "%d power" },
	{ key = "claw", name = "Claw", about = "Wider timing windows", show = "±%.3fs perfect" },
	{ key = "bag", name = "Parts bag", about = "Carry more before selling", show = "%d parts" },
	{ key = "buyer", name = "Buyer deal", about = "Every sale pays more", show = "x%.1f price" },
}

local function bar(parent: Instance, position: UDim2, size: UDim2, color: Color3): Frame
	local back = make("Frame", {
		Position = position,
		Size = size,
		BackgroundColor3 = C.stroke,
		BorderSizePixel = 0,
		Parent = parent,
	}, { Ui.round(6) })
	return make("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Parent = back,
	}, { Ui.round(6) })
end

function Hud.isPanelOpen(): boolean
	return openPanel ~= nil
end

function Hud.closePanel()
	openPanel = nil
	panel.Visible = false
end

local function clearBody()
	for _, child in panelBody:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function row(height: number, order: number): Frame
	local frame = card({
		Size = UDim2.new(1, -12, 0, height),
		BackgroundColor3 = C.card,
		LayoutOrder = order,
		Parent = panelBody,
	})
	return frame
end

local function drawShop()
	panelTitle.Text = "Factory upgrades"
	for i, info in UPGRADES do
		local upgrade = state.upgrades[info.key]
		local frame = row(84, i)
		text({ Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -170, 0, 24), TextXAlignment = Enum.TextXAlignment.Left,
			Text = `{info.name}  •  Lv {upgrade.level}/{upgrade.max}`, Parent = frame })
		text({ Position = UDim2.fromOffset(14, 34), Size = UDim2.new(1, -170, 0, 20), TextXAlignment = Enum.TextXAlignment.Left,
			Text = info.about, TextSize = 15, TextColor3 = C.muted, Parent = frame })
		text({ Position = UDim2.fromOffset(14, 56), Size = UDim2.new(1, -170, 0, 20), TextXAlignment = Enum.TextXAlignment.Left,
			Text = "Now: " .. string.format(info.show, state.stats[info.key]), TextSize = 15, TextColor3 = C.gold, Parent = frame })
		local cost = upgrade.cost
		button({
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0),
			Size = UDim2.fromOffset(136, 48),
			BackgroundColor3 = if cost and state.coins >= cost then C.green else C.locked,
			Text = if cost then `🪙 {Ui.number(cost)}` else "MAXED",
			Parent = frame,
		}, function()
			if cost then
				send("buy", info.key)
			end
		end)
	end
end

local function drawMachine()
	panelTitle.Text = `Prize shelves  •  toy bonus +{math.round(state.toyBonus * 1000) / 10}%`
	for i, tier in state.tiers do
		local frame = row(96, i)
		local unlocked = i <= state.tier
		local names = {}
		for _, toy in tier.toys do
			table.insert(names, if toy.won > 0 then `{toy.name} ✓{toy.won}` else `{toy.name} (new: +{math.round(toy.bonus * 1000) / 10}%)`)
		end
		text({ Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -170, 0, 24), TextXAlignment = Enum.TextXAlignment.Left,
			Text = `{tier.rarity} toys`, Parent = frame })
		text({ Position = UDim2.fromOffset(14, 34), Size = UDim2.new(1, -170, 0, 36), TextXAlignment = Enum.TextXAlignment.Left,
			Text = table.concat(names, ", "), TextSize = 15, TextColor3 = C.muted, Parent = frame })
		text({ Position = UDim2.fromOffset(14, 72), Size = UDim2.new(1, -170, 0, 18), TextXAlignment = Enum.TextXAlignment.Left,
			Text = `Parts worth about 🪙 {Ui.number(tier.value)}`, TextSize = 14, TextColor3 = C.gold, Parent = frame })
		local nextUp = i == state.tier + 1
		button({
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0),
			Size = UDim2.fromOffset(136, 48),
			BackgroundColor3 = if unlocked then C.blue elseif nextUp and state.coins >= tier.unlockCost then C.green else C.locked,
			Text = if unlocked then "PLAY" elseif nextUp then `Unlock 🪙 {Ui.number(tier.unlockCost)}` else "LOCKED",
			TextSize = if unlocked then 22 else 17,
			Parent = frame,
		}, function()
			if unlocked then
				Hud.closePanel()
				send("play", i)
			elseif nextUp then
				send("unlock", i)
			end
		end)
	end
end

local function drawTools()
	panelTitle.Text = "Smash tools"
	for i, tool in Tools.List do
		local frame = row(72, i)
		local owned = tool.cost == 0 or state.tools[tool.id] == true
		text({ Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -170, 0, 24), TextXAlignment = Enum.TextXAlignment.Left,
			Text = tool.name, Parent = frame })
		local recharge = if tool.cooldown > 0 then `  •  {tool.cooldown}s recharge` else ""
		text({ Position = UDim2.fromOffset(14, 40), Size = UDim2.new(1, -170, 0, 20), TextXAlignment = Enum.TextXAlignment.Left,
			Text = tool.about .. recharge, TextSize = 14, TextColor3 = C.muted, Parent = frame })
		button({
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0),
			Size = UDim2.fromOffset(136, 48),
			BackgroundColor3 = if owned then C.blue elseif state.coins >= tool.cost then C.green else C.locked,
			Text = if owned then "OWNED" else `🪙 {Ui.number(tool.cost)}`,
			Parent = frame,
		}, function()
			if not owned then
				send("buyTool", tool.id)
			end
		end)
	end
end

local function redraw()
	if not openPanel or not state then
		return
	end
	local scroll = panelBody.CanvasPosition
	clearBody()
	if openPanel == "shop" then
		drawShop()
	elseif openPanel == "tools" then
		drawTools()
	else
		drawMachine()
	end
	panelBody.CanvasPosition = scroll
end

function Hud.open(name: string)
	openPanel = name
	panel.Visible = true
	panelBody.CanvasPosition = Vector2.zero
	redraw()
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

function Hud.setState(s: any): Vector3?
	local previous = state
	state = s
	coins.Text = `🪙 {Ui.number(s.coins)}`
	bagText.Text = `Bag {math.floor(s.bagVoxels + 1e-6)}/{s.capacity}  •  worth 🪙 {Ui.number(math.floor(s.bagValue))}`
	bagFill.Size = UDim2.fromScale(math.clamp(s.bagVoxels / s.capacity, 0, 1), 1)
	bagFill.BackgroundColor3 = if s.bagVoxels >= s.capacity then C.red else C.green
	toyCard.Visible = s.toy ~= nil
	if s.toy then
		toyText.Text = `{s.toy.name}  •  {s.toy.rarity}`
		toyFill.Size = UDim2.fromScale(math.clamp(s.toy.left / s.toy.total, 0, 1), 1)
	end
	local message, target = objective(s)
	hint.Text = message
	hint.Visible = message ~= ""
	-- redraw menus only when something they show has changed
	local bought = false
	for id in s.tools do
		bought = bought or not (previous and previous.tools[id])
	end
	if not previous or bought or previous.coins ~= s.coins or previous.tier ~= s.tier then
		redraw()
	end
	return target and s[target]
end

function Hud.toast(message: string, tone: string?)
	local label = card({ Size = UDim2.fromOffset(420, 44), Parent = toasts })
	text({ Size = UDim2.new(1, -16, 1, 0), Position = UDim2.fromOffset(8, 0), Text = message, TextSize = 17,
		TextColor3 = if tone == "warn" then C.gold elseif tone == "good" then C.green else C.text, Parent = label })
	task.delay(3, function()
		label:Destroy()
	end)
end

function Hud.banner(message: string, color: Color3, seconds: number?)
	banner.Text = message
	banner.TextColor3 = color
	banner.Visible = true
	banner.TextTransparency = 0
	banner.Position = UDim2.fromScale(0.5, 0.36)
	TweenService:Create(banner, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Position = UDim2.fromScale(0.5, 0.3) }):Play()
	local token = os.clock()
	banner:SetAttribute("Token", token)
	task.delay(seconds or 1.6, function()
		if banner:GetAttribute("Token") == token then
			banner.Visible = false
		end
	end)
end

-- the name of the tool in hand, with its recharge
local function drawTool()
	toolLabel.Visible = equipped ~= nil and not qte.Visible
	if equipped then
		local left = (coolUntil[equipped.id] or 0) - os.clock()
		toolLabel.Text = if left > 0 then `{equipped.name}  •  {math.ceil(left)}s` else `{equipped.name}  •  ready`
		toolLabel.TextColor3 = if left > 0 then C.muted else C.gold
	end
end

function Hud.setTool(tool: any)
	equipped = tool
	drawTool()
end

function Hud.setCooldown(id: string, seconds: number)
	coolUntil[id] = os.clock() + seconds
	drawTool()
end

-- QTE ---------------------------------------------------------------------

local beat: any = nil
local onPress: (() -> ())? = nil

function Hud.showAim(duration: number, press: () -> ())
	beat = { aim = true, start = Workspace:GetServerTimeNow(), duration = duration }
	onPress = press
	qte.Visible = true
	qteBar.Visible = false
	qteJudge.Text = ""
	qteButton.Text = "DROP!  (Space)"
end

function Hud.showBeat(data: any, press: () -> ())
	beat = data
	onPress = press
	qte.Visible = true
	qteBar.Visible = true
	qteJudge.Text = ""
	qteTitle.Text = `{data.name}  ({data.index}/{data.count})`
	qteButton.Text = "STOP!  (Space)"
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
end

function Hud.hideQte()
	beat = nil
	onPress = nil
	qte.Visible = false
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

-- build -------------------------------------------------------------------

function Hud.init(sender: (string, any?) -> ())
	send = sender
	gui = make("ScreenGui", {
		Name = "FactoryHud",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	scale = make("UIScale", { Parent = gui })
	-- a full-screen root that stays full-screen after UIScale shrinks it on phones
	local root = make("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })
	scale.Parent = root
	local camera = Workspace.CurrentCamera
	local function resize()
		local size = camera.ViewportSize
		local factor = math.clamp(math.min(size.X / 960, size.Y / 600), 0.55, 1.25)
		scale.Scale = factor
		root.Size = UDim2.fromScale(1 / factor, 1 / factor)
	end
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(resize)
	resize()

	local wallet = card({ Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(280, 92), Parent = root })
	coins = text({ Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -28, 0, 34), TextSize = 30,
		TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left, Text = "🪙 0", Parent = wallet })
	bagText = text({ Position = UDim2.fromOffset(14, 42), Size = UDim2.new(1, -28, 0, 20), TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left, Text = "Bag", Parent = wallet })
	bagFill = bar(wallet, UDim2.fromOffset(14, 68), UDim2.new(1, -28, 0, 12), C.green)

	button({ Position = UDim2.fromOffset(12, 112), Size = UDim2.fromOffset(130, 42), BackgroundColor3 = C.blue,
		Text = "TOOLS", Parent = root }, function()
		if state and not state.playing then
			if openPanel == "tools" then
				Hud.closePanel()
			else
				Hud.open("tools")
			end
		end
	end)
	toolLabel = text({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -128),
		Size = UDim2.fromOffset(420, 26), Text = "", TextSize = 18, TextStrokeTransparency = 0.2, Visible = false,
		Parent = root })

	toyCard = card({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.fromOffset(300, 58), Visible = false, Parent = root })
	toyText = text({ Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 24), Text = "", Parent = toyCard })
	toyFill = bar(toyCard, UDim2.fromOffset(14, 36), UDim2.new(1, -28, 0, 12), C.red)

	hint = text({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -92),
		Size = UDim2.fromOffset(520, 32), Text = "", TextSize = 19, TextStrokeTransparency = 0.2, Parent = root })

	toasts = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 82),
		Size = UDim2.fromOffset(420, 200), BackgroundTransparency = 1, Parent = root }, {
		make("UIListLayout", { Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Center }),
	})

	panel = card({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromOffset(520, 450), Visible = false, ZIndex = 5, Parent = root })
	panelTitle = text({ Position = UDim2.fromOffset(18, 10), Size = UDim2.new(1, -80, 0, 36), TextSize = 28,
		TextXAlignment = Enum.TextXAlignment.Left, Parent = panel })
	button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 10), Size = UDim2.fromOffset(38, 38),
		BackgroundColor3 = C.red, Text = "X", Parent = panel }, Hud.closePanel)
	panelBody = make("ScrollingFrame", { Position = UDim2.fromOffset(12, 56), Size = UDim2.new(1, -18, 1, -68),
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = panel }, {
		make("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
		make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingBottom = UDim.new(0, 6) }),
	})

	qte = card({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24),
		Size = UDim2.fromOffset(480, 196), Visible = false, Parent = root })
	qteTitle = text({ Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 28), TextSize = 24, Parent = qte })
	qteBar = make("Frame", { Position = UDim2.fromOffset(24, 48), Size = UDim2.new(1, -48, 0, 40),
		BackgroundColor3 = C.stroke, BorderSizePixel = 0, Parent = qte }, { Ui.round(8) })
	qteGood = make("Frame", { BackgroundColor3 = C.green, BorderSizePixel = 0, Parent = qteBar })
	qtePerfect = make("Frame", { BackgroundColor3 = C.gold, BorderSizePixel = 0, Parent = qteBar })
	qteNeedle = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(0, 6, 1, 14),
		BackgroundColor3 = C.text, BorderSizePixel = 0, ZIndex = 2, Parent = qteBar }, { Ui.stroke(2) })
	qteJudge = text({ Position = UDim2.fromOffset(12, 94), Size = UDim2.new(1, -24, 0, 30), TextSize = 26, Text = "", Parent = qte })
	qteButton = button({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.fromOffset(260, 54), BackgroundColor3 = C.red, TextSize = 24, Text = "STOP!", Parent = qte }, function() end)
	-- InputBegan reacts on the press itself; Activated would wait for the release
	qteButton.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			Hud.press()
		end
	end)

	banner = text({ AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(760, 90), TextSize = 44,
		TextStrokeTransparency = 0, Visible = false, Text = "", ZIndex = 8, Parent = root })
end

return Hud
