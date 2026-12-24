-- The card that upgrades a machine. It opens when the player walks up to their claw, Toy Drop or
-- Toy Cannon (the machine's own prompt, which Prompts leaves to this), beside the machine on a
-- computer and along the bottom on a phone. It says what the next step brings, buys one with a tap,
-- as many as the coins reach with MAX, and opens the whole path from the link under them.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Economy"))
local Pool = require(Shared:WaitForChild("Pool"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Rules = require(Shared:WaitForChild("Rules"))

local Anim = require(script.Parent.Anim)
local BuyButton = require(script.Parent.BuyButton)
local ClawPath = require(script.Parent.ClawPath)
local Fx = require(script.Parent.Fx)
local Hud = require(script.Parent.Hud)
local Panorama = require(script.Parent.Panorama)
local Prompts = require(script.Parent.Prompts)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local UpgradeCard = {}

-- a tap this soon after the card opens is ignored: walking up must not spend coins
local ARM = 0.4
local MAX_KEY, MAX_PAD = Enum.KeyCode.R, Enum.KeyCode.ButtonY

local FULL = { w = 440, h = 386, pad = 18, title = 20, name = 38, line = 22, sub = 17, button = 76, max = 66, pips = 12 }
local SMALL = { w = 516, h = 196, pad = 12, title = 15, name = 24, line = 15, sub = 13, button = 62, max = 62, pips = 8 }

local send: (string, any?) -> () = function() end
local state: any = nil
local near: { [ProximityPrompt]: boolean } = {} -- offered by Roblox: in reach
local open: {
	prompt: ProximityPrompt, id: string, root: Frame, compact: boolean, since: number, drawn: string?,
	buy: BuyButton.Button?, max: BuyButton.Button?,
}? = nil

local function colorOf(rarity: string): Color3
	local trim = Rarity.Info[rarity].trim
	return Color3.fromRGB(trim[1], trim[2], trim[3])
end

local function close()
	if open then
		open.root:Destroy()
		open = nil
	end
end

local function armed(): boolean
	return open ~= nil and os.clock() - open.since >= ARM
end

-- buys one step, or everything up to `index`
local function buy(index: number?)
	if not open or not armed() or not state then
		return
	end
	local machine = ClawPath.Machines[open.id]
	local path = machine.path(state)
	local stop = path[1]
	for _, step in path do
		if step.index == index then
			stop = step
		end
	end
	local made = if index then open.max else open.buy
	if not stop then
		return
	end
	if state.coins < stop.total then
		if made then
			Anim.shake(made.body)
		end
		Hud.toast("This upgrade still needs", "warn", { kind = "broke", amount = math.ceil(stop.total - state.coins) })
		return
	end
	Fx.play("bought")
	send(machine.buys, stop.index)
end

local function reachIndex(): number?
	local reach = open and state and ClawPath.Machines[open.id].reach(state)
	return reach and reach.index
end

-- the chance of `rarity` or better from a machine of a level, 0 to 1
local function atLeast(tier: number, stage: number, rarity: number): number
	local sum = 0
	for i, percent in Pool.odds(Economy, tier, stage) do
		sum += if i >= rarity then percent else 0
	end
	return sum / 100
end

-- what the next step brings, in one line, and a second about what changes with it
local function words(id: string, stop: any, tier: number, stage: number): (string, string)
	local machine = ClawPath.Machines[id]
	local newRarity = stop.tier > tier
	if tier < 1 then
		return machine.extra(stop), ""
	end
	-- a new machine is about its own rarity, a stage about the one above
	local rarity = math.min(if newRarity then stop.tier else stop.tier + 1, #Rarity.Order)
	-- both sides of the arrow read the same way: percents, or counts when either is rarer than 1 in 100
	local now, after = atLeast(tier, stage, rarity), atLeast(stop.tier, stop.stage, rarity)
	local say = if math.min(now, after) < 0.01 then Pool.oneIn else Pool.said
	local said = `{Rarity.Order[rarity]}{if rarity < #Rarity.Order then " or better" else ""}: {say(now)} > {say(after)}`
	if id == "claw" and newRarity then
		return said, `Coin plays go from {Ui.number(Pool.price(Economy, tier, stage))} to {Ui.number(Pool.price(Economy, stop.tier, stop.stage))}`
	end
	return said, machine.extra(stop)
end

local function draw()
	local card = open
	if not card or not state then
		return
	end
	local machine = ClawPath.Machines[card.id]
	local path, reach = machine.path(state), machine.reach(state)
	local tier, stage = machine.here(state)
	if card.id == "cannon" and state.cannonTier == 0 then
		tier, stage = 0, 0 -- under its cover
	end
	local stop = path[1]
	local short = stop ~= nil and state.coins < stop.total
	local key = `{tier} {stage} {stop and stop.index} {reach and reach.index} {short} {state.tier}`
	if card.drawn == key then
		return
	end
	local first = card.drawn == nil
	card.drawn, card.buy, card.max = key, nil, nil

	local root = card.root
	root:ClearAllChildren()
	local size = if card.compact then SMALL else FULL
	local body = Ui.window({ Name = "Card", Size = UDim2.fromScale(1, 1), Parent = root }, machine.rim, 16)
	local pad = size.pad
	local left = if card.compact then 270 else size.w - pad * 2 -- the words' width
	local y = pad
	local function line(name: string, said: string, textSize: number, color: Color3, height: number)
		Ui.text({ Name = name, Position = UDim2.fromOffset(pad, y), Size = UDim2.fromOffset(left, height), TextSize = textSize, TextColor3 = color,
			TextXAlignment = Enum.TextXAlignment.Left, TextScaled = true, Text = said, Parent = body })
		y += height
	end
	line("Title", `UPGRADE {machine.title}`, size.title, C.soft, size.title + 4)

	-- now, and what comes next
	local nowName = if tier < 1 then "NOT BUILT" else ClawPath.nameOf(tier, stage)
	-- one line that shrinks to fit: LEGENDARY I > LEGENDARY II is wider than the card
	local function tinted(said: string, color: Color3): string
		return `<font color="#{color:ToHex()}">{said}</font>`
	end
	local said = tinted(nowName, if tier < 1 then C.muted else colorOf(Rarity.Order[tier]))
	if stop then
		said ..= `  {tinted(">", C.text)}  {tinted(ClawPath.nameOf(stop.tier, stop.stage), colorOf(Rarity.Order[stop.tier]))}`
	end
	local step = Ui.text({ Name = "Step", Position = UDim2.fromOffset(pad, y), Size = UDim2.fromOffset(left, size.name + 6), RichText = true,
		TextScaled = true, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, Text = said, Parent = body })
	Ui.make("UITextSizeConstraint", { MaxTextSize = size.name, Parent = step })
	Theme.outline(step, nil, 0.1)
	y += size.name + 8

	if stop then
		local said, more = words(card.id, stop, tier, stage)
		line("Gets", said, size.line, C.text, size.line + 6)
		line("More", more, size.sub, C.soft, size.sub + 4)
		-- a pip a stage, and one for the next rarity
		local stages = #Economy.StageValue
		local pips = Ui.clear({ Name = "Pips", Position = UDim2.fromOffset(pad, y + 4), Size = UDim2.fromOffset(left, size.pips), Parent = body })
		local wide = (left - 6 * stages) / (stages + 1)
		local lit = if tier < 1 then 0 else stage
		for i = 1, stages + 1 do
			local color = if i <= lit then colorOf(Rarity.Order[math.max(tier, 1)]) elseif i == lit + 1 then C.green else C.card
			Ui.box({ Name = "Pip" .. i, Position = UDim2.fromOffset((i - 1) * (wide + 6), 0), Size = UDim2.fromOffset(wide, size.pips), BackgroundColor3 = color, Parent = pips }, 4)
		end
		y += size.pips + 12
	else
		line("Gets", machine.ended(state), size.line, C.green, (size.line + 6) * 2)
	end

	if stop then
		local function button(name: string, face: string, label: string, price: number, height: number, at: UDim2, width: number, ready: boolean, to: number?)
			local made = BuyButton.new({ parent = body, face = if ready then face else "grey", text = label, size = UDim2.fromOffset(width, height), position = at,
				textSize = math.floor(height * 0.34) }, function()
				buy(to)
			end)
			made.root.Name = name
			made.price(price, ready)
			return made
		end
		local key1 = if card.compact then "" else "E  "
		local key2 = if card.compact then "" else "R  "
		if card.compact then
			local x = pad + left + 10
			card.buy = button("Buy", "lime", "UPGRADE", stop.total, size.button, UDim2.fromOffset(x, pad), size.w - x - pad, not short, nil)
			if reach and reach.index ~= stop.index then
				card.max = button("Max", "violet", `MAX x{reach.index - (stop.index - 1)}`, reach.total, size.max,
					UDim2.fromOffset(x, pad + size.button + 8), size.w - x - pad, true, reach.index)
			end
		else
			card.buy = button("Buy", "lime", key1 .. "UPGRADE", stop.total, size.button, UDim2.fromOffset(pad, y), left, not short, nil)
			y += size.button + 8
			if reach and reach.index ~= stop.index then
				card.max = button("Max", "violet", `{key2}MAX: {reach.index - stop.index + 1} UPGRADES`, reach.total, size.max,
					UDim2.fromOffset(pad, y), left, true, reach.index)
			end
		end
	end

	-- every rarity, those reached lit and the one the machine is at named in full
	local first = machine.first
	local count = #Rarity.Order - first + 1
	local strip = if card.compact then left else size.w - pad * 2
	local each = (strip - 4 * (count - 1)) / count
	local rarities = Ui.clear({ Name = "Rarities", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, pad, 1, -size.sub - 14),
		Size = UDim2.fromOffset(strip, size.pips + 12), Parent = body })
	for i = first, #Rarity.Order do
		local rarity = Rarity.Order[i]
		local chip = Ui.box({ Name = rarity, Position = UDim2.fromOffset((i - first) * (each + 4), 0), Size = UDim2.fromOffset(each, size.pips + 12),
			BackgroundColor3 = if i <= tier then colorOf(rarity):Lerp(C.window, 0.35) else C.card, Parent = rarities }, 4)
		if i == tier then
			Ui.rim(chip, C.text)
		end
		Ui.text({ Size = UDim2.fromScale(1, 1), TextSize = size.pips + 4, TextColor3 = if i <= tier then C.text else colorOf(rarity),
			Text = string.sub(rarity, 1, 3), Parent = chip })
	end

	-- the whole path: skipping ahead, and every rarity's price
	local all = Ui.make("TextButton", { Name = "Every", BackgroundTransparency = 1, AutoButtonColor = false, Text = "SEE EVERY STEP",
		FontFace = Theme.Fonts.body, TextSize = size.sub, TextColor3 = C.soft, AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, pad, 1, -4), Size = UDim2.fromOffset(left, size.sub + 8), Parent = body })
	all.Activated:Connect(function()
		Hud.open(card.id == "claw" and "clawpath" or `{card.id}path`)
	end)

	if first then
		Anim.show(body, { from = 0.7 })
	else
		Anim.punch(body, 1.03)
	end
end

function UpgradeCard.setState(s: any)
	state = s
end

-- true while the card is up, for tests
function UpgradeCard.open(): string?
	return open and open.id
end

local function positionOf(prompt: ProximityPrompt): Vector3?
	local part = prompt.Parent
	return if part and part:IsA("BasePart") then part.Position else nil
end

-- the machine in reach that the player stands nearest
local function wanted(): ProximityPrompt?
	local character = Players.LocalPlayer.Character
	local body = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local best, distance = nil, math.huge
	for prompt in near do
		local at = positionOf(prompt)
		if at and body and prompt.Enabled ~= nil then
			local d = (at - body.Position).Magnitude
			if d < distance then
				best, distance = prompt, d
			end
		end
	end
	return best
end

-- beside the machine, never off the screen
local function place(card: any, prompt: ProximityPrompt)
	local root = card.root
	if card.compact then
		root.AnchorPoint, root.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -66)
		return
	end
	local camera = Workspace.CurrentCamera
	local at = positionOf(prompt)
	local _, _, scaler = Hud.stage()
	if not camera or not at then
		return
	end
	local screen = camera.ViewportSize / scaler.Scale
	local point = camera:WorldToViewportPoint(at + camera.CFrame.RightVector * 7 + Vector3.new(0, 3, 0))
	local x = if point.Z > 0 then point.X / scaler.Scale else screen.X * 0.72
	local y = if point.Z > 0 then point.Y / scaler.Scale else screen.Y * 0.45
	root.AnchorPoint = Vector2.new(0, 0.5)
	root.Position = UDim2.fromOffset(math.clamp(x, 16, math.max(16, screen.X - FULL.w - 16)),
		math.clamp(y, FULL.h / 2 + 70, math.max(FULL.h / 2 + 70, screen.Y - FULL.h / 2 - 110)))
end

function UpgradeCard.update()
	local prompt = wanted()
	local shown = prompt ~= nil and Hud.free() and not Hud.isPanelOpen() and not Panorama.active() and not Prompts.quiet()
	if not shown or (open and open.prompt ~= prompt) then
		close()
	end
	if not shown or not prompt then
		return
	end
	if not open then
		local parent, compact = Hud.stage()
		local size = if compact then SMALL else FULL
		local root = Ui.clear({ Name = "UpgradeCard", Size = UDim2.fromOffset(size.w, size.h), ZIndex = 8, Parent = parent })
		open = { prompt = prompt, id = prompt:GetAttribute("UpgradeCard"), root = root, compact = compact, since = os.clock() }
	end
	draw()
	if open then
		place(open, prompt)
	end
end

function UpgradeCard.init(sender: (string, any?) -> ())
	send = sender
	ProximityPromptService.PromptShown:Connect(function(prompt)
		-- Prompts turns other players' rooms off; only one's own machines offer a card
		if prompt:GetAttribute("UpgradeCard") and prompt.Enabled then
			local node: Instance? = prompt
			while node and node:GetAttribute("Owner") == nil do
				node = node.Parent
			end
			if not node or node:GetAttribute("Owner") == Players.LocalPlayer.UserId then
				near[prompt] = true
			end
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		near[prompt] = nil
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if open and open.prompt == prompt then
			buy(nil)
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or UserInputService:GetFocusedTextBox() or not open then
			return
		end
		local index = reachIndex()
		if (input.KeyCode == MAX_KEY or input.KeyCode == MAX_PAD) and index then
			buy(index)
		end
	end)
end

return UpgradeCard
