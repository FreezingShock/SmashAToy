-- The console's window, one column down the middle: the number of the rebirth the player is on, what
-- the next one pays, how far this run is, what starts over and what stays, and the big button. Each rebirth has its
-- own colors (Theme.Rebirths). The button asks twice, because it can't be undone. With a rebirth behind
-- them a player can also go down just to spend Stars.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Economy"))
local Prestige = require(Shared:WaitForChild("Prestige"))

local Amount = require(script.Parent.Amount)
local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local Music = require(script.Parent.Music)
local Panels = require(script.Parent.Panels)
local Particles = require(script.Parent.Particles)
local RebirthTitle = require(script.Parent.RebirthTitle)
local Shine = require(script.Parent.Shine)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local RebirthWindow = {}

local SURE = 5 -- seconds the second press counts

type Row = { icon: string, text: string }

local function startsOver(state: any): { Row }
	local first = Economy.ToyTiers[math.min(1 + Prestige.perk(state, "startTier"), #Economy.ToyTiers)].rarity
	return {
		{ icon = "coin", text = "Your coins, and the parts in your bag" },
		{ icon = "machine", text = `The claw machine, back to {first}` },
		{ icon = "hammer", text = if Prestige.perk(state, "keepWeapons") > 0 then "Weapons, and half of their levels" else "Weapons and their levels" },
		{ icon = "magnet", text = "Gear upgrades, bags too" },
		{ icon = "gear", text = "Workers go back to level\u{00A0}1" },
	}
end

local function stays(state: any): { Row }
	return {
		{ icon = "star", text = "Stars and everything they bought" },
		{ icon = "book", text = "Your BOOK, and all it has earned" },
		{ icon = "toys", text = if (state.vault or 0) > 0 then `Stored toys; {state.vault} wait for a better machine` else "Stored toys; rare ones wait for a better machine" },
		{ icon = "ticket", text = "Tickets and boosts" },
		{ icon = "deal", text = "Everything bought with Robux" },
	}
end

function RebirthWindow.panel(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	Music.prepare() -- the trip may start in a moment
	local kit = Panels.kit
	local gold = Prestige.Arms.core.color
	local look = Theme.Rebirths[1]
	local window, header = kit.frame(parent, compact, look.main, "", 1)
	local coins = kit.closeAndCoins(header, compact, actions.close)
	local shine = Shine.group(window)

	local wide = if compact then 804 else 1120
	local edge = if compact then 12 else 28
	local inner = wide - edge * 2
	local function size(phone: number, computer: number): number
		return if compact then phone else computer
	end

	-- what takes the rebirth's colors, painted again when the rebirth changes
	local paints: { (any) -> () } = {}
	local function painted(paint: (any) -> ())
		table.insert(paints, paint)
		paint(look)
	end

	-- A picture that turns for as long as the window is open. Still with reduced motion or flashing.
	local function rays(host: GuiObject, side: number, z: number, strength: number): ImageLabel?
		if not Art.ready("burst") then
			return nil
		end
		local picture = Art.new("burst", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(side, side), ImageTransparency = 1 - strength, ZIndex = z, Parent = host })
		Anim.drift(picture, 600, { Rotation = 7200 })
		painted(function(colors)
			picture.ImageColor3 = colors.light
		end)
		return picture
	end

	-- A band across the window with its name on a tab in the middle of its top edge. It fades out at
	-- both ends, so the eye stays in the middle. `tone` is its own color, or the rebirth's without one.
	-- A `quiet` one has thin lines and a small tab: the lists matter less than what a rebirth gives.
	local bands: { GuiObject } = {}
	local TABS: { [string]: string } = { Pays = "star", Run = "timer", Over = "scrap", Stays = "check" }
	local function band(name: string, y: number, high: number, title: string, tone: Color3?, quiet: boolean?): (Frame, TextLabel)
		local box = Ui.clear({ Name = name, Position = UDim2.fromOffset(edge, y), Size = UDim2.fromOffset(inner, high), ZIndex = 2, Parent = window })
		local function fading(props: { [string]: any }): Frame
			local strip = Ui.make("Frame", props)
			strip.BorderSizePixel = 0
			Ui.make("UIGradient", { Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.14, 0), NumberSequenceKeypoint.new(0.86, 0), NumberSequenceKeypoint.new(1, 1),
			}), Parent = strip })
			return strip
		end
		local line = if quiet then size(1, 2) else size(2, 3)
		local body = fading({ Name = "Back", Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = box })
		local top = fading({ Name = "Top", Size = UDim2.new(1, 0, 0, line), ZIndex = 2, Parent = box })
		local foot = fading({ Name = "Foot", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, line), ZIndex = 2, Parent = box })
		-- its tab is a label with its own picture, like the ones over players' heads
		local tab, setTab = Tag.new(box, nil, if quiet then size(12, 14) else size(13, 18), if quiet then size(20, 26) else size(22, 32))
		tab.Name, tab.AnchorPoint, tab.Position, tab.ZIndex = "Tab", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0), 4
		local label = tab:FindFirstChild("Word", true) :: TextLabel
		label.Text = title
		painted(function(colors)
			local hue = tone or colors.main
			body.BackgroundColor3 = C.well:Lerp(hue, if quiet then 0.05 else 0.11)
			top.BackgroundColor3, foot.BackgroundColor3 = hue, hue
			top.BackgroundTransparency, foot.BackgroundTransparency = if quiet then 0.45 else 0, if quiet then 0.45 else 0
			setTab({ tag = "plain", text = label.Text, icon = TABS[name], color = hue:Lerp(C.ink, if quiet then 0.25 else 0.15), sparkle = not quiet })
		end)
		table.insert(bands, box)
		return box, label
	end

	-- a layer over a band for what stands on it
	local function on(box: Frame, props: { [string]: any }): Frame
		props.ZIndex, props.Parent = props.ZIndex or 3, box
		return Ui.clear(props)
	end

	-- a row of things in the middle of its box
	local function centered(holder: GuiObject, gap: number)
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, gap), SortOrder = Enum.SortOrder.LayoutOrder, Parent = holder })
	end

	local function words(holder: GuiObject, order: number, font: Font, textSize: number, color: Color3, text: string): TextLabel
		local label = Ui.text({ Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, FontFace = font, TextSize = textSize,
			TextColor3 = color, Text = text, TextWrapped = false, LayoutOrder = order, ZIndex = 3, Parent = holder })
		Theme.outline(label, nil, 0.1)
		return label
	end

	-- the title: which rebirth the player is on ------------------------------------------------------------
	local crown = Ui.clear({ Name = "Crown", Position = UDim2.fromOffset(wide / 2, size(26, 55)), Size = UDim2.fromOffset(1, 1), ZIndex = 4, Parent = window })
	local title: RebirthTitle.Title? = nil
	local function crownWith(number: number, colors: any)
		if title then
			title.stop()
			title.root:Destroy()
		end
		local made = RebirthTitle.new(crown, `REBIRTH {number - 1}`, size(42, 90), 4,
			{ stops = { Color3.new(1, 1, 1), colors.light, colors.main, colors.main:Lerp(colors.deep, 0.35) }, block = colors.deep, glow = colors.main })
		title = made
		for i, letter in made.letters do
			Anim.stamp(letter, 2.2, 0, i * 0.045)
		end
	end
	window.Destroying:Connect(function()
		if title then
			title.stop()
		end
	end)

	-- what it pays: two stacks alike, a big value over the words that say what it is ----------------------
	local half = math.floor(inner / 2)
	local hero, heroName = band("Pays", size(56, 112), size(47, 94), "NEXT REBIRTH", gold)
	-- one side: the row of its value, and under it the row of its words
	local function stack(x: number): (Frame, Frame)
		local side = on(hero, { Position = UDim2.fromOffset(x, size(6, 16)), Size = UDim2.fromOffset(half, size(38, 74)) })
		local value = on(side, { Size = UDim2.new(1, 0, 0, size(24, 50)) })
		local caption = on(side, { Position = UDim2.fromOffset(0, size(24, 52)), Size = UDim2.new(1, 0, 0, size(14, 22)) })
		centered(value, size(6, 12))
		centered(caption, size(5, 8))
		return value, caption
	end
	local starRow, starCaption = stack(0)
	local art = size(24, 50)
	local starBox = Ui.clear({ Size = UDim2.fromOffset(art, art), LayoutOrder = 1, ZIndex = 3, Parent = starRow })
	rays(starBox, size(64, 130), 1, 0.3)
	local star = Icons.new("star", art, starBox)
	star.ZIndex = 2
	Anim.breathe(star, 1.12, 1.4)
	shine.sparkles(starBox, { count = 6, color = gold, size = size(12, 20) })
	local starCount = words(starRow, 2, Theme.Fonts.value, size(30, 58), C.cream, "+0")
	local starWord = words(starRow, 3, Theme.Fonts.heading, size(15, 28), C.cream, "STARS")
	words(starCaption, 1, Theme.Fonts.body, size(13, 17), C.soft, "to spend on new powers")

	local jump, saleCaption = stack(half)
	local now = words(jump, 1, Theme.Fonts.value, size(24, 42), C.soft, "+0%")
	Icons.new("next", size(16, 30), jump).LayoutOrder = 2
	local then_ = words(jump, 3, Theme.Fonts.value, size(30, 58), C.green, "+25%")
	Anim.breathe(then_, 1.08, 1.4)
	Icons.new("coin", size(14, 22), saleCaption).LayoutOrder = 1
	words(saleCaption, 2, Theme.Fonts.body, size(13, 17), C.soft, "coins from every sale, forever")
	local divide = on(hero, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, size(14, 22)), Size = UDim2.fromOffset(size(2, 3), size(28, 62)) })
	divide.BackgroundTransparency, divide.BackgroundColor3 = 0.7, C.text

	-- the run: two goals alike, its words over its bar -------------------------------------------------
	local run = band("Run", size(110, 222), size(43, 78), "THIS RUN")
	local icon, text = size(17, 28), size(13, 19)
	local barWide, barHigh = size(270, 380), size(12, 20)
	local function goal(x: number, name: string): (TextLabel, Frame, (number, string?) -> (), TextLabel)
		local row = on(run, { Position = UDim2.fromOffset(x, size(5, 15)), Size = UDim2.fromOffset(half, size(17, 28)) })
		centered(row, size(6, 10))
		Icons.new(name, icon, row).LayoutOrder = 1
		local said = words(row, 2, Theme.Fonts.name, text, C.text, "")
		local tick = Ui.clear({ Size = UDim2.fromOffset(icon, icon), Visible = false, LayoutOrder = 3, ZIndex = 3, Parent = row })
		Icons.new("check", icon, tick)
		local bar, set = Ui.bar(run, UDim2.fromOffset(x + math.floor((half - barWide) / 2), size(23, 47)), UDim2.fromOffset(barWide, barHigh), "cyan")
		bar.ZIndex = 3
		local count = Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.value, TextSize = size(12, 18), Text = "", ZIndex = 5, Parent = bar })
		Theme.outline(count)
		return said, tick, set, count
	end
	local machineText, machineTick, setMachine, machineCount = goal(0, "machine")
	local coinText, coinTick, setBar, barText = goal(half, "coin")

	-- what goes and what stays: five columns each, the picture over its words (beside them on a phone) ----
	local listHigh = size(56, 88)
	local lists = {
		Over = (band("Over", size(162, 312), listHigh, "STARTS OVER", C.red, true)),
		Stays = (band("Stays", size(227, 416), listHigh, "YOU KEEP", C.green, true)),
	}
	local function fill(name: string, rows: { Row })
		local box = lists[name]
		local old = box:FindFirstChild("Rows")
		if old then
			old:Destroy()
		end
		local holder = on(box, { Name = "Rows", Position = UDim2.fromOffset(0, size(7, 13)), Size = UDim2.new(1, 0, 1, -size(9, 17)) })
		local picture = size(22, 34)
		local each = math.floor((inner - size(0, 40)) / #rows)
		for i, row in rows do
			local place = Ui.clear({ Name = "Row", Position = UDim2.fromOffset(size(0, 20) + (i - 1) * each, 0), Size = UDim2.new(0, each, 1, 0), ZIndex = 3, Parent = holder })
			local art = Icons.new(row.icon, picture, place)
			art.ZIndex = 3
			local said = Ui.text({ FontFace = Theme.Fonts.body, TextSize = size(13, 15), TextColor3 = C.soft, Text = row.text, ZIndex = 3, Parent = place })
			if compact then
				art.AnchorPoint, art.Position = Vector2.new(0, 0.5), UDim2.new(0, 6, 0.5, 0)
				said.Position, said.Size = UDim2.fromOffset(picture + 12, 0), UDim2.new(1, -picture - 16, 1, 0)
				said.TextXAlignment = Enum.TextXAlignment.Left
			else
				art.AnchorPoint, art.Position = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0)
				said.Position, said.Size = UDim2.fromOffset(12, picture + 2), UDim2.new(1, -24, 1, -picture - 2)
				said.TextYAlignment = Enum.TextYAlignment.Top
			end
		end
	end

	-- the buttons ---------------------------------------------------------------------------------------
	local last: any = nil
	local sure = 0 -- until when a second press counts
	local goWide, goHigh = size(340, 440), size(50, 66)
	local middle = size(316, 557)
	local stage = Ui.clear({ Name = "Stage", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(wide / 2, middle),
		Size = UDim2.fromOffset(goWide + size(12, 20), goHigh + size(12, 20)), ZIndex = 4, Parent = window })
	local halo = rays(stage, size(150, 300), 0, 0.3)
	-- a frame of the rebirth's colors that run round the button, with bulbs chasing over it
	local ring = Ui.box({ Name = "Ring", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, ZIndex = 1, Parent = stage }, 8)
	Ui.border(ring, size(2, 3), C.ink)
	local hues = Theme.gradient(ring, { C.text, C.text }, 0)
	Anim.drift(hues, 600, { Rotation = 36000 })
	painted(function(colors)
		hues.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, colors.main), ColorSequenceKeypoint.new(0.25, C.text),
			ColorSequenceKeypoint.new(0.5, colors.main), ColorSequenceKeypoint.new(0.75, colors.deep), ColorSequenceKeypoint.new(1, colors.main) })
	end)
	local glow = Theme.glow(ring, look.main, size(22, 34), 0.15)
	painted(function(colors)
		if glow then
			glow.Color = colors.main
		end
	end)
	local bulbs = Ui.clear({ Name = "Bulbs", Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = stage })
	shine.chase(bulbs, goWide + size(12, 20), goHigh + size(12, 20), { count = 6, color = gold, block = size(5, 8) })

	local go: Ui.Button
	local stars: { GuiObject } = {}
	local function dress()
		if not last then
			return
		end
		local ready = Prestige.ready(last)
		local asking = ready and os.clock() < sure
		local colors = Theme.Rebirths[math.min(last.rebirths + 1, #Theme.Rebirths)]
		go.setFace(if not ready then "grey" elseif asking then "red" else colors.face)
		go.label.Text = if not ready then "NOT YET" elseif asking then "PRESS AGAIN" else "REBIRTH"
		go.label.TextSize = size(28, 46)
		ring.Visible, bulbs.Visible = ready, ready
		if halo then
			halo.Visible = ready
		end
		for _, one in stars do
			one.Visible = ready and not asking
		end
	end
	go = Ui.button({ parent = stage, face = "grey", text = "", size = UDim2.fromOffset(goWide, goHigh), anchor = Vector2.new(0.5, 0.5),
		position = UDim2.fromScale(0.5, 0.5), textSize = size(28, 46) }, function()
		if not last then
			return
		end
		local ready, missing = Prestige.ready(last)
		if not ready then
			Anim.shake(go.body)
			if missing == "machine" then
				actions.warn(`Get the {Economy.ToyTiers[Prestige.Tier].rarity} claw machine first.`, { kind = "locked" })
			else
				actions.warn("This run still needs", { kind = "broke", amount = math.ceil(Prestige.goal(last.rebirths) - last.run), earn = true })
			end
			return
		end
		if os.clock() < sure then
			actions.close()
			actions.send("rebirth")
			return
		end
		sure = os.clock() + SURE
		actions.send("rebirthAsk")
		Fx.play("news_info")
		dress()
		Anim.punch(go.body, 1.08)
		Particles.screen("stars", window, UDim2.fromOffset(wide / 2, middle), { color = Theme.Rebirths[math.min(last.rebirths + 1, #Theme.Rebirths)].main, z = 3 })
		task.delay(SURE + 0.05, function()
			if go.root.Parent then
				dress()
			end
		end)
	end)
	go.root.Name, go.root.ZIndex = "Rebirth", 2
	for _, x in { 0, 1 } do
		local side = size(28, 48)
		local holder = Ui.clear({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(x, if x == 0 then side else -side, 0.45, 0),
			Size = UDim2.fromOffset(side, side), ZIndex = 3, Parent = go.body })
		Icons.new("star", side, holder)
		Anim.sway(holder, 12, 1.6 + x * 0.3)
		table.insert(stars, holder)
	end
	shine.glint(go.body, { every = 2.6, zIndex = 4 })

	local sideWide, sideHigh = size(176, 220), size(50, 52)
	local purse = Ui.box({ Name = "Purse", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(edge + size(8, 24), middle),
		Size = UDim2.fromOffset(sideWide, sideHigh), BackgroundColor3 = C.well, ZIndex = 4, Parent = window }, 8)
	Ui.rim(purse, gold:Lerp(C.ink, 0.35))
	local purseRow = Ui.clear({ Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = purse })
	centered(purseRow, size(6, 10))
	local amount = Ui.clear({ Size = UDim2.fromOffset(size(60, 80), size(28, 34)), LayoutOrder = 1, Parent = purseRow })
	local _, setPurse = Amount.new(amount, { unit = "star", text = "0", size = size(22, 30), color = gold })
	words(purseRow, 2, Theme.Fonts.hint, size(13, 14), C.soft, "TO SPEND")

	local visit = Ui.button({ parent = window, face = "violet", text = "SPEND STARS", glow = false, size = UDim2.fromOffset(sideWide, sideHigh),
		anchor = Vector2.new(1, 0.5), position = UDim2.fromOffset(wide - edge - size(8, 24), middle), textSize = size(18, 22) }, function()
		actions.close()
		actions.send("dive")
	end)
	visit.root.Name, visit.root.ZIndex = "Visit", 4

	-- the air: lights drifting up behind everything, in the rebirth's color
	local air = Ui.clear({ Name = "Air", Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = window })
	local drifting: any = nil
	local function drift(colors: any)
		if drifting then
			drifting.stop()
		end
		drifting = Particles.glitter("motes", air, { color = colors.main, accent = colors.light, z = 1, scale = if compact then 0.8 else 1.2 })
	end

	-- the cabinet's tube and corners and its glow, which were made before the rebirth was known
	local function cabinet(colors: any)
		for _, child in window:GetChildren() do
			if child.Name == "Art_tube" or child.Name == "Art_cap" or child.Name == "Art_rays" then
				(child :: ImageLabel).ImageColor3 = colors.main
				if child.Name == "Art_rays" then
					(child :: ImageLabel).ImageTransparency = 0.45 -- at full strength gold turns olive on the carpet
				end
			elseif child:IsA("UIShadow") or child:IsA("UIStroke") then
				(child :: any).Color = colors.main
			end
		end
	end

	local changed = Panels.changes()
	local opened = false
	local function draw(state: any)
		if not state then
			return
		end
		last = state
		Ui.setCoins(coins, state.coins)
		local number = state.rebirths + 1
		local fresh = changed("look", number)
		if fresh then
			look = Theme.Rebirths[math.min(number, #Theme.Rebirths)]
			for _, paint in paints do
				paint(look)
			end
			cabinet(look)
			crownWith(number, look)
			drift(look)
		end
		local want, has = Prestige.goal(state.rebirths), state.tier >= Prestige.Tier
		local earned = math.min(state.run, want)
		machineText.Text = `Get the {Economy.ToyTiers[Prestige.Tier].rarity} claw machine`
		machineText.TextColor3 = if has then C.green else C.text
		machineTick.Visible = has
		coinText.Text = `Earn {Ui.priceText(want)} coins`
		coinText.TextColor3 = if earned >= want then C.green else C.text
		coinTick.Visible = earned >= want
		local machine = math.clamp(state.tier, 1, Prestige.Tier)
		setMachine(machine / Prestige.Tier, if has then "lime" else "cyan")
		machineCount.Text = `{Economy.ToyTiers[machine].rarity}   {machine} / {Prestige.Tier}`
		setBar(state.run / want, if earned >= want then "lime" else "cyan")
		barText.Text = `{Ui.coinText(state.run)} / {Ui.priceText(want)}`
		local reward = Prestige.reward(state.rebirths, state.run)
		starWord.Text = if reward == 1 then "STAR" else "STARS"
		local function plus(n: number): string
			return `+{Ui.number(n)}`
		end
		if not opened then
			Anim.set(starCount, 0, plus)
		end
		Anim.count(starCount, reward, plus, 0.4)
		local bonus = math.round(Prestige.SaleBonus * 100)
		now.Text, then_.Text = `+{state.rebirths * bonus}%`, `+{number * bonus}%`
		heroName.Text = `REBIRTH {number} GIVES YOU`
		visit.root.Visible = state.rebirths > 0
		purse.Visible = state.rebirths > 0
		setPurse(tostring(state.stars))
		if changed("lists", state.vault, Prestige.perk(state, "startTier"), Prestige.perk(state, "keepWeapons")) then
			fill("Over", startsOver(state))
			fill("Stays", stays(state))
		end
		if changed("button", Prestige.ready(state), number) then
			dress()
		end
		if not opened then
			opened = true
			for i, one in bands do
				Anim.slide(one, Vector2.new(if i % 2 == 0 then -60 else 60, 0), i * 0.05)
			end
			if Prestige.ready(state) then
				task.delay(0.45, function()
					if window.Parent then
						Particles.screen("stars", window, UDim2.fromOffset(wide / 2, size(78, 156)), { color = look.main, z = 6 })
						Particles.screen("confetti", window, UDim2.fromOffset(wide / 2, middle), { color = look.main, accent = look.light, z = 6 })
					end
				end)
			end
		end
	end
	return { name = "rebirth", root = window, draw = draw }
end

return RebirthWindow
