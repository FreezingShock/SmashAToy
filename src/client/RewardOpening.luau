-- Opening a timed reward: the glass goes dark, the chest drops in, a press opens it, coins rain into the
-- count and the rest of what was inside lands beside them. It covers the REWARDS window and goes with it.
--
-- The server pays when the chest is pressed, not when this ends, so closing the window loses nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CoinFlight = require(Shared:WaitForChild("CoinFlight"))
local Rewards = require(Shared:WaitForChild("Rewards"))

local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local Particles = require(script.Parent.Particles)
local RewardParts = require(script.Parent.RewardParts)
local RewardStage = require(script.Parent.RewardStage)
local Settings = require(script.Parent.Settings)
local Shine = require(script.Parent.Shine)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local RewardOpening = {}

export type Scene = { id: string, root: Frame, give: (rows: { Rewards.Row }) -> () }

local ANSWER = 6 -- seconds to wait for the server
local RATTLE = 0.45 -- of shaking before the lid flies up
local LIFT = 0.5 -- seconds for the lid
local COINS = { desktop = { total = 130, live = 90 }, phone = { total = 70, live = 45 } }

-- Coins out of the chest and down from above, into (tx, ty) of `layer`. `land` hears what each was worth.
local function rain(layer: Frame, w: number, h: number, tx: number, ty: number, amount: number, size: number, compact: boolean, land: (number, boolean) -> ())
	local share = Settings.get("particles")
	if share <= 0 or Anim.reduced() then
		land(amount, true)
		return
	end
	local limits = if compact then COINS.phone else COINS.desktop
	local count = math.max(8, math.floor(limits.total * share * (0.4 + 0.6 * size)))
	local plan = CoinFlight.plan(amount, size, count, limits.live, w, h, tx, ty, math.random)
	local art = if compact then 26 else 42
	local spare: { GuiObject } = {}
	local flying: { { coin: CoinFlight.Coin, icon: GuiObject } } = {}
	local turn, clock = 1, 0
	local running: RBXScriptConnection
	running = RunService.RenderStepped:Connect(function(dt: number)
		if not layer.Parent then
			running:Disconnect()
			return
		end
		clock += math.min(dt, 0.1)
		while turn <= #plan and plan[turn].born <= clock do
			local icon = table.remove(spare)
			if not icon then
				icon = Icons.new("coin", art, layer)
				icon.AnchorPoint = Vector2.new(0.5, 0.5)
			end
			icon.Visible = true
			table.insert(flying, { coin = plan[turn], icon = icon })
			turn += 1
		end
		local worth, landed = 0, false
		for i = #flying, 1, -1 do
			local one = flying[i]
			local age = clock - one.coin.born
			if age >= one.coin.arrives then
				worth += one.coin.share
				landed = true
				one.icon.Visible = false
				table.insert(spare, one.icon)
				table.remove(flying, i)
			else
				local x, y, scale, wide = CoinFlight.at(one.coin, age)
				one.icon.Position = UDim2.fromOffset(x, y)
				one.icon.Size = UDim2.fromOffset(math.floor(art * scale * wide / 2 + 0.5) * 2, math.floor(art * scale / 2 + 0.5) * 2)
			end
		end
		local last = turn > #plan and #flying == 0
		if last then
			running:Disconnect()
		end
		if landed then
			land(worth, last)
		end
	end)
end

-- `ask` tells the server; `done` runs when the scene has gone
function RewardOpening.new(window: Frame, compact: boolean, stage: Rewards.Stage, ask: () -> (), failed: () -> (), done: () -> ()): Scene
	local wide, tall = if compact then 804 else 1120, if compact then 350 else 620
	local color = RewardParts.color(stage)
	local place = select(2, Rewards.get(stage.id))
	local strength = place / #Rewards.Stages -- how much of a party it is

	local root = Ui.clear({ Name = "Opening", Size = UDim2.fromScale(1, 1), ZIndex = 60, Parent = window })
	local dark = Ui.make("TextButton", { Name = "Dark", Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundColor3 = C.ink:Lerp(color, 0.08), BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(3, 3), ZIndex = 1, Parent = root })
	Anim.tween(dark, 0.25, { BackgroundTransparency = 0.1 })
	local shine = Shine.group(root)

	local middle, side = if compact then 118 else 226, if compact then 206 else 370
	local rays: ImageLabel? = nil
	if Art.ready("burst") then
		local made = Art.new("burst", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(wide / 2, middle), Size = UDim2.fromOffset(side * 2.1, side * 2.1),
			ImageColor3 = color, ImageTransparency = 0.45, ZIndex = 2, Parent = root })
		Anim.drift(made, 60, { Rotation = 240 })
		rays = made
	end
	local motes = Ui.clear({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(wide / 2, middle), Size = UDim2.fromOffset(side * 1.9, side * 1.1), ZIndex = 3, Parent = root })
	shine.motes(motes, { count = 8 + place, color = color, size = if compact then 5 else 8 })
	shine.sparkles(motes, { count = 3 + math.floor(place / 2), color = color, size = if compact then 14 else 24 })

	-- the chest, in a frame of its own so it can drop, shake and bump
	local holder = Ui.clear({ Name = "Chest", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(wide / 2, middle), Size = UDim2.fromOffset(side, side), ZIndex = 4, Parent = root })
	local chest = RewardStage.new(holder, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.5, 1) }, stage.id,
		{ room = if stage.id == "divine" then 1 elseif stage.rarity then 1.16 else 1.05 })

	local title = Ui.text({ Name = "Name", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(wide / 2, if compact then 0 else 4), Size = UDim2.fromOffset(700, if compact then 28 else 48),
		TextSize = if compact then 24 else 42, TextColor3 = color:Lerp(C.text, 0.45), TextWrapped = false, Text = stage.name, ZIndex = 7, Parent = root })
	Theme.outline(title, nil, 0.1)
	if stage.rarity then
		local row = Ui.clear({ Position = UDim2.fromOffset(0, if compact then 28 else 52), Size = UDim2.new(1, 0, 0, 30), ZIndex = 7, Parent = root })
		Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = row })
		Tag.new(row, Tag.rarity(stage.rarity), if compact then 11 else 18)
	end
	local hint = Ui.text({ Name = "Hint", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(wide / 2, if compact then 262 else 474), Size = UDim2.fromOffset(600, if compact then 30 else 50),
		FontFace = Theme.Fonts.button, TextSize = if compact then 24 else 40, TextColor3 = C.cream, TextWrapped = false, Text = Tips.press(if stage.rarity then "OPEN" else "COLLECT"), ZIndex = 7, Parent = root })
	Theme.outline(hint, nil, 0.12)
	Anim.breathe(hint, 1.08, 1.1)
	Anim.enter(holder, { offset = Vector2.new(0, -tall * 0.7), from = 0.7, turn = -8, seconds = 0.5 })
	Anim.enter(title, { offset = Vector2.new(0, -60), delay = 0.15 })
	Fx.play("reveal_fall")
	task.delay(0.42, function()
		if root.Parent then
			Fx.play("reveal_land")
			Anim.punch(holder, 1.08)
			Particles.screen("good", root, UDim2.fromOffset(wide / 2, middle + side * 0.3), { color = color })
		end
	end)

	-- it opens once both the shaking is over and the server has answered
	local pressed, shaken, gone = false, false, false
	local answer: { Rewards.Row }? = nil

	local function leave()
		if gone then
			return
		end
		gone = true
		Anim.close(root, function()
			root:Destroy()
			done()
		end)
	end

	local function burst(rows: { Rewards.Row })
		Anim.stop(hint)
		hint.Visible = false
		Fx.play("news_win")
		local at = UDim2.fromOffset(wide / 2, middle)
		Particles.screen("tierup", root, at, { color = color, accent = C.gold, scale = if compact then 0.5 else 0.8 + strength * 0.3 })
		if place >= 5 then
			Particles.screen("confetti", root, at, { color = color, accent = C.gold, scale = if compact then 0.6 else 1 })
		end
		Anim.punch(holder, 1.2)
		if rays then
			Anim.tween(rays, 0.4, { ImageTransparency = 0.1, Size = UDim2.fromOffset(side * 2.8, side * 2.8) })
		end
		-- the lid flies up a little too far and settles
		if Anim.reduced() then
			chest.open(1)
		else
			local since = 0
			local lifting: RBXScriptConnection
			lifting = RunService.RenderStepped:Connect(function(dt: number)
				since += dt
				local p = math.min(1, since / LIFT) - 1
				if root.Parent then
					chest.open(1 + 2.4 * p ^ 3 + 1.4 * p ^ 2)
				end
				if p >= 0 or not root.Parent then
					lifting:Disconnect()
				end
			end)
		end

		-- what was inside
		local w, h, gap = if compact then 146 else 200, if compact then 58 else 92, if compact then 8 else 14
		local from = (wide - #rows * w - (#rows - 1) * gap) / 2
		local top = if compact then 224 else 420
		local cards: { Frame } = {}
		local coins: { frame: Frame, label: TextLabel, amount: number }? = nil
		for i, row in rows do
			local card, value = RewardParts.prize(root, from + (i - 1) * (w + gap), top, w, h, row, compact)
			card.ZIndex = 8
			table.insert(cards, card)
			shine.glint(card, { every = 2.6, delay = i * 0.3 })
			Anim.enter(card, { offset = Vector2.new((wide / 2) - (from + (i - 0.5) * w + (i - 1) * gap), middle - top), from = 0.2, delay = 0.15 + i * 0.12, seconds = 0.5 })
			if row.kind == "coins" then
				coins = { frame = card, label = value, amount = row.amount }
			end
		end
		if coins then
			local card = coins
			local layer = Ui.clear({ Name = "Rain", Size = UDim2.fromScale(1, 1), ZIndex = 9, Parent = root })
			local total, ticked = 0, 0
			card.label.Text = "+0"
			task.delay(0.2, function()
				rain(layer, wide, tall, card.frame.Position.X.Offset - w / 2 + (if compact then 24 else 42), top + h / 2, card.amount, strength, compact, function(worth, last)
					total += worth
					card.label.Text = "+" .. Ui.number(if last then card.amount else total)
					if last then
						Fx.play("coin_total")
						Anim.punch(card.frame, 1.12)
						Particles.screen("purse_full", root, card.frame.Position, { scale = if compact then 0.6 else 1 })
					elseif os.clock() - ticked > 0.06 then
						ticked = os.clock()
						Fx.play("coin_tick", 0.9 + 0.5 * total / card.amount)
						Anim.punch(card.frame, 1.03)
					end
				end)
			end)
		end
		local take = Ui.button({ parent = root, face = "lime", text = "AWESOME!", size = if compact then UDim2.fromOffset(190, 48) else UDim2.fromOffset(300, 72), anchor = Vector2.new(0.5, 1),
			position = UDim2.fromOffset(wide / 2, tall - (if compact then 8 else 22)), textSize = if compact then 22 else 34 }, leave)
		take.root.Name, take.root.ZIndex = "TakeReward", 10
		take.root.Visible = false
		task.delay(if Anim.reduced() then 0.1 else 0.9, function()
			if root.Parent and not gone then
				take.root.Visible = true
				Anim.stagger({ take.body }, { from = 0.3 })
				Ui.select(take.root)
			end
		end)
	end

	local opened = false
	local function try()
		if shaken and answer and not opened and not gone then
			opened = true
			burst(answer)
		end
	end
	dark.Activated:Connect(function()
		if pressed or gone then
			return
		end
		pressed = true
		ask()
		hint.Text = ""
		Fx.play("reveal_step")
		Anim.shake(holder)
		Particles.screen("tap", root, UDim2.fromOffset(wide / 2, middle), { color = color })
		task.delay(if Anim.reduced() then 0 else RATTLE, function()
			shaken = true
			try()
		end)
		task.delay(ANSWER, function()
			if not answer and not gone and root.Parent then
				failed()
				leave()
			end
		end)
	end)
	Ui.select(dark)

	return { id = stage.id, root = root, give = function(rows)
		answer = rows
		try()
	end }
end

return RewardOpening
