-- The full-screen reveal of anything won or bought: the glass goes dark, the thing drops in, opens, and what was
-- inside lands one after another, coins raining into their count. The timed chests (RewardsWindow.luau) and Robux
-- purchases (PurchaseReveal.luau) both use it, so a change here changes both.
--
--   LootReveal.new(parent, compact, {
--       name = "Boom Box", color = C.pink, strength = 0.6,       -- 0 to 1: how much of a party it is
--       thing = function(holder, side) return {} end,            -- draws what drops in, and maybe its lid
--       prizes = { { id = "coins", icon = "coin", name = "Coins", value = "+500", color = C.gold, coins = 500 } },
--       auto = 1.1,                                              -- opens by itself; leave out to wait for a press
--       done = function() end,                                   -- the scene has gone
--   })
--
-- It only shows. The server has given everything before or while it plays, so leaving early loses nothing.
-- A press opens it, the next one lands everything at once, and one after that ends it.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CoinFlight = require(Shared:WaitForChild("CoinFlight"))
local Effects = require(Shared:WaitForChild("Effects"))
local Rarity = require(Shared:WaitForChild("Rarity"))

local UserInputService = game:GetService("UserInputService")

local Anim = require(script.Parent.Anim)
local Controls = require(script.Parent.Controls)
local Art = require(script.Parent.Art)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local Particles = require(script.Parent.Particles)
local RarityDress = require(script.Parent.RarityDress)
local RewardParts = require(script.Parent.RewardParts)
local Settings = require(script.Parent.Settings)
local Shine = require(script.Parent.Shine)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local ToyPreview = require(script.Parent.ToyPreview)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local LootReveal = {}

export type Prize = RewardParts.Words
export type Thing = {
	lid: ((share: number) -> ())?, -- 0 shut, 1 open
	opened: (() -> ())?, -- the moment it bursts
}
-- a show of its own round the opening (PrismShow.luau)
export type Grand = {
	charge: () -> number, -- pressed: builds up, and says for how many seconds
	burst: () -> (), -- it opens, also when a press cut the charging short
}
export type Show = {
	name: string,
	hidden: string?, -- shown as its name until it opens: "A gift!"
	color: Color3,
	strength: number,
	rarity: string?, -- goes off in this rarity's own way; without one it is a plain burst
	thing: (holder: Frame, side: number) -> Thing,
	grand: ((root: Frame, at: Vector2, side: number, title: TextLabel) -> Grand)?, -- instead of the plain burst
	dress: number?, -- how rich the prizes' cards are (RarityDress), when there is no `rarity`
	tag: Tag.Spec?, -- a label under the name
	opens: string?, -- what a press does, in words: "OPEN"
	auto: number?, -- seconds until it opens by itself
	brisk: boolean?, -- everything in about half the time
	away: number?, -- it goes by itself, this many seconds after the last thing landed
	quick: boolean?, -- one small thing inside: a press ends it instead of only hurrying it
	prizes: { Prize }?, -- left out when the server still has to say (`give`)
	star: boolean?, -- the first prize is a toy, and the point of it all: it comes out big, before the rest
	note: string?, -- a line over the button
	ask: (() -> ())?, -- it was pressed: tell the server
	failed: (() -> ())?, -- which never answered
	button: (() -> string?)?, -- the last button's words, asked when it comes
	use: { text: string, press: () -> () }?, -- a second button, to use what was inside right away
	leaving: (() -> ())?, -- it starts to fade: what is under it comes back into view
	done: (() -> ())?,
}
export type Scene = {
	root: Frame,
	give: (prizes: { Prize }) -> (),
	press: () -> (), -- the same as a press anywhere on it
	count: (text: string) -> (), -- "2 OF 3" in the corner, when several come in a row
}

LootReveal.Wide, LootReveal.Phone = Vector2.new(1120, 620), Vector2.new(804, 350) -- the space it is laid out in

local ANSWER = 6 -- seconds to wait for the server
local RATTLE = 0.45 -- of shaking before it opens
local LIFT = 0.5 -- seconds for the lid
local GUARD = 0.4 -- a press this soon was meant for what was there before
local FIRST, EACH = 0.22, 0.36 -- seconds until the first prize lands, and between two
local BRISK = { rattle = 0.2, lift = 0.35, first = 0.1, each = 0.13, drop = 0.3, coins = 0.12, fall = 1.5 } -- the same, for `brisk`
local STAR = 0.5 -- seconds the first toy has the screen for itself
local ACROSS = 5 -- prizes to a row
local BEHIND = 3 -- the ZIndex of everything that flies: over the rays, under the thing, the words, the cards and the buttons
local COINS = { desktop = { total = 130, live = 90 }, phone = { total = 70, live = 45 } }

-- Coins out of the middle and down from above, into (tx, ty) of `layer`. `land` hears what each was worth.
-- Returns what ends it early: the coins still in the air land at once.
local function rain(layer: Frame, w: number, h: number, tx: number, ty: number, amount: number, size: number, speed: number, compact: boolean, land: (number, boolean) -> ()): () -> ()
	local share = Settings.get("particles")
	if share <= 0 or Anim.reduced() then
		land(amount, true)
		return function() end
	end
	local limits = if compact then COINS.phone else COINS.desktop
	local count = math.max(8, math.floor(limits.total * share * (0.4 + 0.6 * size)))
	local plan = CoinFlight.plan(amount, size, count, limits.live, w, h, tx, ty, math.random)
	local art = if compact then 26 else 42
	local spare: { GuiObject } = {}
	local flying: { { coin: CoinFlight.Coin, icon: GuiObject } } = {}
	local turn, clock = 1, 0
	local due, over = amount, false
	local running: RBXScriptConnection
	running = RunService.RenderStepped:Connect(function(dt: number)
		if not layer.Parent then
			running:Disconnect()
			return
		end
		clock += math.min(dt, 0.1) * speed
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
			over = true
			running:Disconnect()
		end
		if landed then
			due -= worth
			land(worth, last)
		end
	end)
	return function()
		if over then
			return
		end
		over = true
		running:Disconnect()
		for _, one in flying do
			one.icon.Visible = false
		end
		land(due, true)
	end
end

-- the striped rays turn and sway a little for as long as they are there
local TURN, SWAY = 9, 0.7 -- degrees a second, radians of the sway a second
local function turn(root: Frame, rays: GuiObject, at: UDim2, reach: number)
	if Anim.reduced() then
		return
	end
	local clock = 0
	local running: RBXScriptConnection
	running = RunService.RenderStepped:Connect(function(dt: number)
		if not root.Parent then
			running:Disconnect()
			return
		end
		clock += dt
		rays.Rotation = clock * TURN % 360
		rays.Position = at + UDim2.fromOffset(math.sin(clock * SWAY) * reach, math.sin(clock * SWAY * 1.6) * reach * 0.6)
	end)
end

-- where each of `count` prizes stands, by its middle, and how big they are
local function places(count: number, wide: number, compact: boolean): ({ Vector2 }, Vector2)
	local rows = math.ceil(count / ACROSS)
	local across = math.ceil(count / rows)
	local gap = if compact then 8 else 14
	local w = if across <= 3 then (if compact then 190 else 256) else (if compact then 146 else 200)
	local h = if rows > 1 then (if compact then 42 else 70) else (if compact then 58 else 92)
	local bottom = if compact then 284 else 514
	local spots = {}
	for i = 1, count do
		local row = (i - 1) // across
		local here = math.min(across, count - row * across) -- a short last row stands in the middle
		local x = (wide - here * w - (here - 1) * gap) / 2 + ((i - 1) % across) * (w + gap) + w / 2
		spots[i] = Vector2.new(x, bottom - (rows - row) * h - (rows - row - 1) * gap / 2 + h / 2)
	end
	return spots, Vector2.new(w, h)
end
LootReveal.places = places

function LootReveal.new(parent: Instance, compact: boolean, show: Show): Scene
	local space = if compact then LootReveal.Phone else LootReveal.Wide
	local wide, tall = space.X, space.Y
	local color, strength = show.color, show.strength
	local brisk = show.brisk == true
	local before = GuiService.SelectedObject -- a gamepad goes back to it afterwards

	local root = Ui.clear({ Name = "Opening", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(wide, tall), ZIndex = 60, Parent = parent })
	local dark = Ui.make("TextButton", { Name = "Dark", Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundColor3 = C.ink:Lerp(color, 0.08), BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(3, 3), ZIndex = 1, Parent = root })
	Anim.tween(dark, 0.25, { BackgroundTransparency = 0.08 })
	local shine = Shine.group(root)

	local middle, side = if compact then 118 else 226, if compact then 206 else 370
	local at = UDim2.fromOffset(wide / 2, middle)
	local rays: ImageLabel? = nil
	if Art.ready("burst") then
		local made = Art.new("burst", { AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(side * 2.1, side * 2.1),
			ImageColor3 = color, ImageTransparency = 0.45, ZIndex = 2, Parent = root })
		turn(root, made, at, side * 0.03)
		rays = made
	end
	-- lights drifting up behind it all, and glints on whatever it is
	Particles.glitter("motes", root, { color = color, amount = 0.7 + strength * 0.8, scale = if compact then 0.6 else 1, z = BEHIND })
	local sparkling = Ui.clear({ AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(side * 1.3, side * 0.9), ZIndex = BEHIND, Parent = root })
	Particles.glitter("glints", sparkling, { color = color, amount = 0.8 + strength * 1.6, scale = if compact then 0.6 else 1, z = BEHIND })

	-- the thing, in a frame of its own so it can drop, shake and bump
	local holder = Ui.clear({ Name = "Thing", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(side, side), ZIndex = 4, Parent = root })
	local thing = show.thing(holder, side)
	local grand: Grand? = nil

	local title = Ui.text({ Name = "Name", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(wide / 2, if compact then 0 else 4), Size = UDim2.fromOffset(if compact then 560 else 760, if compact then 28 else 48),
		TextSize = if compact then 24 else 42, TextColor3 = color:Lerp(C.text, 0.45), TextWrapped = false, Text = show.hidden or show.name, ZIndex = 7, Parent = root })
	Theme.outline(title, nil, 0.1)
	if show.grand then
		grand = show.grand(root, Vector2.new(wide / 2, middle), side, title)
	end
	local label: Frame? = nil
	if show.tag then
		local row = Ui.clear({ Name = "Label", Position = UDim2.fromOffset(0, if compact then 28 else 52), Size = UDim2.new(1, 0, 0, 30), ZIndex = 7, Parent = root })
		label = row
		Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = row })
		Tag.new(row, show.tag, if compact then 11 else 18)
	end
	local count = Ui.text({ Name = "Count", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(wide - 4, if compact then 4 else 12), Size = UDim2.fromOffset(200, if compact then 20 else 32),
		FontFace = Theme.Fonts.button, TextSize = if compact then 17 else 26, TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Right, Text = "", ZIndex = 7, Parent = root })
	Theme.outline(count, nil, 0.12)
	local hint = Controls.hint(root, { compact = compact, anchor = Vector2.new(0.5, 0.5), position = UDim2.fromOffset(wide / 2, if compact then 262 else 474), zIndex = 7 })
	if not show.auto then
		hint.set({ { "action", "TO " .. (show.opens or "OPEN") } })
		Anim.breathe(hint.root, 1.08, 1.1)
	end
	Anim.enter(holder, { offset = Vector2.new(0, -tall * 0.7), from = 0.7, turn = -8, seconds = if brisk then BRISK.drop else 0.5 })
	Anim.enter(title, { offset = Vector2.new(0, -60), delay = if brisk then 0.05 else 0.15 })
	Fx.play("reveal_fall")

	local born = os.clock()
	local pressed, shaken, opened, gone = false, false, false, false
	local pressedAt = 0
	local finished: number? = nil -- when the last prize had landed and the buttons came
	local answer = show.prizes
	task.delay(if brisk then 0.24 else 0.42, function()
		if root.Parent and not opened then
			Fx.play("reveal_land")
			Anim.punch(holder, 1.08)
			Particles.screen("good", root, UDim2.fromOffset(wide / 2, middle + side * 0.3), { color = color, z = BEHIND })
		end
	end)

	local function leave(after: (() -> ())?)
		if gone then
			return
		end
		gone = true
		if show.leaving then
			show.leaving()
		end
		if before and before:IsDescendantOf(game) then
			Ui.select(before)
		end
		Anim.close(root, function()
			root:Destroy()
			if after then
				after()
			end
			if show.done then
				show.done()
			end
		end)
	end

	local raining = 0 -- coin rains still coming down
	-- a scene that goes by itself: once the buttons are there and the coins are in
	local function goAway()
		if show.away and finished and raining == 0 then
			task.delay(show.away, function()
				if root.Parent then
					leave()
				end
			end)
		end
	end

	-- the buttons, once everything has landed
	local function finish()
		if finished or gone or not root.Parent then
			return
		end
		finished = os.clock()
		goAway()
		local high = if compact then 48 else 72
		local y = tall - (if compact then 8 else 22)
		local use = show.use
		local width = if compact then 190 else 300
		local gap = if compact then 6 else 9
		local take = Ui.button({ parent = root, face = if use then "violet" else "lime", text = show.button and show.button() or "AWESOME!", size = UDim2.fromOffset(width, high), anchor = Vector2.new(if use then 1 else 0.5, 1),
			position = UDim2.fromOffset(wide / 2 - (if use then gap else 0), y), textSize = if use then (if compact then 18 else 28) else (if compact then 22 else 34) }, function()
			leave()
		end)
		take.root.Name, take.root.ZIndex = "TakeReward", 10
		if not use then
			Controls.badge(take, "action") -- SPACE is heard by the whole box
		end
		local bodies = { take.body }
		if use then
			local now = Ui.button({ parent = root, face = "lime", text = use.text, size = UDim2.fromOffset(width, high), anchor = Vector2.new(0, 1),
				position = UDim2.fromOffset(wide / 2 + gap, y), textSize = if compact then 22 else 34 }, function()
				leave(use.press)
			end)
			now.root.Name, now.root.ZIndex = "UseReward", 10
			table.insert(bodies, now.body)
		end
		Anim.stagger(bodies, { from = 0.3 })
		Ui.select(take.root)
	end

	local hurry: () -> () = function() end

	local function burst(prizes: { Prize })
		Anim.stop(hint)
		hint.Visible = false
		Fx.play("chest_open")
		if grand then
			grand.burst()
		elseif show.rarity then
			-- behind the thing, as in the claw's prize chamber
			Particles.screen(Effects.reveal(show.rarity), root, at, { color = color, scale = if compact then 0.56 else 1, amount = if compact then 0.7 else 1, z = BEHIND })
		else
			Particles.screen("tierup", root, at, { color = color, accent = C.gold, scale = if compact then 0.5 else 0.8 + strength * 0.3, z = BEHIND })
			if strength >= 0.45 then
				Particles.screen("confetti", root, at, { color = color, accent = C.gold, scale = if compact then 0.6 else 1, z = BEHIND })
			end
		end
		if Shine.on() then -- a blink of light, never with Reduce flashing
			local flash = Ui.box({ Name = "Flash", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(3, 3), BackgroundColor3 = color:Lerp(C.text, 0.6),
				BackgroundTransparency = 0.55, ZIndex = 3, Parent = root }, 0)
			Anim.tween(flash, 0.35, { BackgroundTransparency = 1 })
		end
		Anim.punch(holder, 1.2)
		if rays then
			Anim.tween(rays, 0.4, { ImageTransparency = if grand then 1 else 0.1, -- a grand one brings its own light
				 Size = UDim2.fromOffset(side * 2.8, side * 2.8) })
		end
		if show.hidden then
			title.Text = show.name
			Anim.punch(title, 1.2)
		end
		if thing.opened then
			thing.opened()
		end
		-- the lid flies up a little too far and settles
		local lid = thing.lid
		if lid and Anim.reduced() then
			lid(1)
		elseif lid then
			local since = 0
			local lifting: RBXScriptConnection
			lifting = RunService.RenderStepped:Connect(function(dt: number)
				since += dt
				local p = math.min(1, since / (if brisk then BRISK.lift else LIFT)) - 1
				if root.Parent then
					lid(1 + 2.4 * p ^ 3 + 1.4 * p ^ 2)
				end
				if p >= 0 or not root.Parent then
					lifting:Disconnect()
				end
			end)
		end

		-- the toy comes up out of the chest, which makes way for it
		local star = if show.star then prizes[1] else nil
		if star and star.toy then
			prizes = table.move(prizes, 2, #prizes, 1, {})
			local rarity = star.rarity
			local shade = star.color
			title.Text = star.name
			if not title:FindFirstChildWhichIsA("UIGradient") then
				title.TextColor3 = shade:Lerp(C.text, 0.3)
			end
			Anim.punch(title, 1.25)
			if label then
				label:Destroy()
			end
			-- says what it is, larger than anything else
			local sign = Ui.clear({ Name = "Rarity", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(wide / 2, if compact then 44 else 82), Size = UDim2.fromOffset(wide, if compact then 34 else 58), ZIndex = 9, Parent = root })
			Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Parent = sign })
			local spec = Tag.rarity(rarity or "Common")
			spec.text ..= " toy"
			Tag.new(sign, spec, if compact then 20 else 36)
			Anim.enter(sign, { from = 2.2, seconds = 0.3, delay = 0.12 })
			local stand = middle + (if compact then 16 else 30)
			local picture = ToyPreview.new(star.toy.id, root, star.toy.trait)
			picture.Name = "Star"
			picture.AnchorPoint, picture.Position, picture.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromOffset(wide / 2, stand), 5
			picture.Size = UDim2.fromOffset(side * 0.84, side * 0.84)
			Theme.glow(picture, shade, if compact then 30 else 60, 0.6)
			Anim.enter(picture, { offset = Vector2.new(0, side * 0.3), from = 0.15, turn = -14, seconds = 0.42 })
			Anim.tween(holder, 0.28, { Position = UDim2.fromOffset(wide / 2, middle + side * 0.44), Size = UDim2.fromOffset(side * 0.5, side * 0.5) })
			Fx.play("reveal_show")
		end

		-- what was inside, in order
		local spots, size = places(#prizes, wide, compact)
		local landed = 0
		local stops: { () -> () } = {}
		local function land(quiet: boolean)
			landed += 1
			local i = landed
			local prize, spot = prizes[i], spots[i]
			local card, value = RewardParts.prize(root, spot.X - size.X / 2, spot.Y - size.Y / 2, size.X, size.Y, prize, compact)
			card.ZIndex = 8
			local tier = if show.rarity then table.find(Rarity.All, show.rarity) else show.dress
			if tier then
				RarityDress.new(card, size.X, size.Y, compact, { front = 2, delay = i * 0.3 })(tier, prize.color)
			else
				shine.glint(card, { every = 2.6, delay = i * 0.3 })
			end
			Anim.enter(card, { offset = Vector2.new(wide / 2 - spot.X, middle - spot.Y), from = 0.2, seconds = if brisk then 0.26 else 0.42 })
			if not quiet then
				Fx.play("reveal_step", 0.9 + 0.12 * math.min(i, 8))
				task.delay(0.26, function()
					if card.Parent and not gone then
						Particles.screen("good", root, card.Position, { color = prize.color, scale = if compact then 0.6 else 1, z = BEHIND })
					end
				end)
			end
			local amount = prize.coins
			if amount then
				local layer = Ui.clear({ Name = "Rain", Size = UDim2.fromScale(1, 1), ZIndex = BEHIND, Parent = root })
				local total, ticked = 0, 0
				value.Text = "+0"
				local target = spot.X - size.X / 2 + (if compact then 24 else 42)
				raining += 1
				local stop = rain(layer, wide, tall, target, spot.Y, amount, if brisk then math.min(strength, BRISK.coins) else strength, if brisk then BRISK.fall else 1, compact, function(worth, last)
					if last then
						raining -= 1
						goAway()
					end
					if not card.Parent then
						return
					end
					total += worth
					value.Text = "+" .. Ui.coinText(if last then amount else total)
					if last then
						Fx.play("coin_total")
						Anim.punch(card, 1.12)
						Particles.screen("purse_full", root, card.Position, { scale = if compact then 0.6 else 1, z = BEHIND })
					elseif os.clock() - ticked > 0.06 then
						ticked = os.clock()
						Fx.play("coin_tick", 0.9 + 0.5 * total / amount)
						Anim.punch(card, 1.03)
					end
				end)
				table.insert(stops, stop)
			end
		end
		if show.note then
			local note = Ui.text({ Name = "Note", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(wide / 2, spots[1].Y - size.Y / 2 - (if compact then 3 else 8)), Size = UDim2.fromOffset(wide, if compact then 16 else 26),
				FontFace = Theme.Fonts.body, TextSize = if compact then 13 else 20, TextColor3 = C.cream, TextWrapped = false, Text = show.note, ZIndex = 8, Parent = root })
			Theme.outline(note, nil, 0.14)
		end
		hurry = function()
			while landed < #prizes do
				land(true)
			end
			for _, stop in stops do
				stop()
			end
			finish()
		end
		if Anim.reduced() then
			hurry()
			return
		end
		task.spawn(function()
			task.wait((if brisk then BRISK.first else FIRST) + (if star then STAR else 0))
			while landed < #prizes and root.Parent and not gone do
				land(false)
				task.wait(if brisk then BRISK.each else EACH)
			end
			finish()
		end)
	end

	-- it opens once both the shaking is over and the server has answered
	local function try()
		if shaken and answer and not opened and not gone and root.Parent then
			opened = true
			burst(answer)
		end
	end
	local function open()
		if pressed or gone or not root.Parent then
			return
		end
		pressed = true
		pressedAt = os.clock()
		if show.ask then
			show.ask()
		end
		hint.set(nil)
		Fx.play("reveal_step")
		Anim.shake(holder)
		Particles.screen("tap", root, at, { color = color })
		if not grand and not brisk and not Anim.reduced() then
			Fx.play("chest_shake")
		end
		local wait = if Anim.reduced() then 0 elseif grand then grand.charge() elseif brisk then BRISK.rattle else RATTLE
		task.delay(wait, function()
			shaken = true
			try()
		end)
		task.delay(ANSWER, function()
			if not answer and not gone and root.Parent then
				if show.failed then
					show.failed()
				end
				leave()
			end
		end)
	end
	local function press()
		local now = os.clock()
		if gone or now - born < GUARD then
			return
		elseif not pressed then
			open()
		elseif not opened then
			if grand and now - pressedAt > GUARD then -- enough of the build-up: open it
				shaken = true
				try()
			end
		elseif not finished then
			hurry()
			if show.quick and not show.use then
				leave()
			end
		elseif now - finished > GUARD and not show.use then
			leave() -- anywhere, not only on the button; a choice needs its buttons
		end
	end
	dark.Activated:Connect(press)
	-- the keyboard's way in; a gamepad presses the selected box by itself
	local space = UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Space and not UserInputService:GetFocusedTextBox() then
			press()
		end
	end)
	root.Destroying:Connect(function()
		space:Disconnect()
	end)
	Ui.select(dark)
	if show.auto then
		task.delay(show.auto, open)
	end

	return { root = root, press = press, count = function(text)
		count.Text = text
	end, give = function(prizes)
		answer = prizes
		try()
	end }
end

return LootReveal
