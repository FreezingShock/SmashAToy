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
	local bands: { GuiObject } = {}
	local function band(name: string, y: number, high: number, title: string?, tone: Color3?): (Frame, TextLabel?)
		local box = Ui.clear({ Name = name, Position = UDim2.fromOffset(edge, y), Size = UDim2.fromOffset(inner, high), ZIndex = 2, Parent = window })
		local function fading(props: { [string]: any }): Frame
			local strip = Ui.make("Frame", props)
			strip.BorderSizePixel = 0
			Ui.make("UIGradient", { Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.14, 0), NumberSequenceKeypoint.new(0.86, 0), NumberSequenceKeypoint.new(1, 1),
			}), Parent = strip })
			return strip
		end
		local body = fading({ Name = "Back", Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = box })
		local top = fading({ Name = "Top", Size = UDim2.new(1, 0, 0, size(2, 3)), ZIndex = 2, Parent = box })
		local foot = fading({ Name = "Foot", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, size(2, 3)), ZIndex = 2, Parent = box })
		local tab: Frame?, said: TextLabel? = nil, nil
		if title then
			local wideTab, highTab = size(190, 310), size(17, 26)
			local plate = Ui.box({ Name = "Tab", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0),
				Size = UDim2.fromOffset(wideTab, highTab), ZIndex = 4, Parent = box }, 4)
			Ui.border(plate, size(2, 3), C.ink)
			local label = Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.heading, TextSize = size(12, 18), Text = title, TextWrapped = false, ZIndex = 5, Parent = plate })
			Theme.outline(label, nil, 0.14)
			tab, said = plate, label
		end
		painted(function(colors)
			local hue = tone or colors.main
			body.BackgroundColor3 = if tone then colors.deep:Lerp(tone, 0.16) else colors.deep
			top.BackgroundColor3, foot.BackgroundColor3 = hue, hue
			if tab then
				tab.BackgroundColor3 = hue:Lerp(C.ink, 0.3)
			end
		end)
		table.insert(bands, box)
		return box, said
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
	local crown = Ui.clear({ Name = "Crown", Position = UDim2.fromOffset(wide / 2, size(30, 58)), Size = UDim2.fromOffset(1, 1), ZIndex = 4, Parent = window })
	local title: RebirthTitle.Title? = nil
	local function crownWith(number: number, colors: any)
		if title then
			title.stop()
			title.root:Destroy()
		end
		local made = RebirthTitle.new(crown, `REBIRTH {number - 1}`, size(46, 92), 4,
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

	-- what it pays ------------------------------------------------------------------------------------
	local hero, heroName = band("Pays", size(62, 118), size(42, 90), "NEXT REBIRTH", gold)
	local half = math.floor(inner / 2)
	local starSide = on(hero, { Position = UDim2.fromOffset(0, size(2, 8)), Size = UDim2.fromOffset(half, size(40, 82)) })
	local starRow = on(starSide, { Size = UDim2.fromScale(1, 1), ZIndex = 3 })
	centered(starRow, size(8, 14))
	local art = size(36, 72)
	local starBox = Ui.clear({ Size = UDim2.fromOffset(art, art), LayoutOrder = 1, ZIndex = 3, Parent = starRow })
	rays(starBox, size(92, 180), 1, 0.4)
	local star = Icons.new("star", art, starBox)
	star.ZIndex = 2
	Anim.breathe(star, 1.12, 1.4)
	shine.sparkles(starBox, { count = 6, color = gold, size = size(14, 22) })
	local starCount = words(starRow, 2, Theme.Fonts.value, size(36, 68), C.cream, "+0")
	local starWord = words(starRow, 3, Theme.Fonts.heading, size(17, 30), C.cream, "STARS")

	local forever = on(hero, { Position = UDim2.fromOffset(half, size(2, 16)), Size = UDim2.fromOffset(half, size(37, 74)) })
	local jump = on(forever, { Size = UDim2.new(1, 0, 0.66, 0) })
	centered(jump, size(6, 12))
	Icons.new("coin", size(24, 48), jump).LayoutOrder = 1
	local now = words(jump, 2, Theme.Fonts.value, size(24, 44), C.soft, "+0%")
	Icons.new("next", size(18, 34), jump).LayoutOrder = 3
	local then_ = words(jump, 4, Theme.Fonts.value, size(30, 56), C.green, "+25%")
	Anim.breathe(then_, 1.08, 1.4)
	Ui.text({ Position = UDim2.fromScale(0, 0.66), Size = UDim2.new(1, 0, 0.34, 0), FontFace = Theme.Fonts.body, TextSize = size(13, 17), TextColor3 = C.text,
		Text = "coins from every sale, forever", TextWrapped = false, ZIndex = 3, Parent = forever })
	local divide = on(hero, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.56), Size = UDim2.new(0, size(2, 3), 0.56, 0) })
	divide.BackgroundTransparency, divide.BackgroundColor3 = 0.5, C.text

	-- the run -----------------------------------------------------------------------------------------
	local runHigh = size(40, 74)
	local run = band("Run", size(115, 224), runHigh, "THIS RUN")
	local icon, text = size(22, 36), size(13, 19)
	local function goal(x: number, y: number, name: string, high: number): (TextLabel, Frame, Frame)
		local side = on(run, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(half, high) })
		local row = Ui.clear({ Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = side })
		centered(row, size(6, 10))
		Icons.new(name, icon, row).LayoutOrder = 1
		local said = words(row, 2, Theme.Fonts.name, text, C.text, "")
		local tick = Ui.clear({ Size = UDim2.fromOffset(icon, icon), Visible = false, LayoutOrder = 3, ZIndex = 3, Parent = row })
		Icons.new("check", icon, tick)
		return said, tick, side
	end
	local machineText, machineTick = goal(0, size(10, 22), "machine", size(19, 30))
	local coinText, coinTick = goal(half, size(4, 14), "coin", size(19, 30))
	local barWide, barHigh = size(270, 400), size(12, 20)
	local bar, setBar = Ui.bar(run, UDim2.fromOffset(half + math.floor((half - barWide) / 2), runHigh - barHigh - size(2, 3)), UDim2.fromOffset(barWide, barHigh), "cyan")
	bar.ZIndex = 3
	local barText = Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.value, TextSize = size(12, 18), Text = "", ZIndex = 5, Parent = bar })
	Theme.outline(barText)

	-- what goes and what stays --------------------------------------------------------------------------
	local listHigh = size(52, 84)
	local lists = {
		Over = (band("Over", size(167, 318), listHigh, "STARTS OVER", C.red)),
		Stays = (band("Stays", size(231, 422), listHigh, "YOU KEEP", C.green)),
	}
	local function fill(name: string, rows: { Row })
		local box = lists[name]
		local old = box:FindFirstChild("Rows")
		if old then
			old:Destroy()
		end
		local holder = on(box, { Name = "Rows", Position = UDim2.fromOffset(0, size(7, 12)), Size = UDim2.new(1, 0, 1, -size(9, 15)) })
		local picture = size(22, 42)
		local each = inner / #rows
		for i, row in rows do
			local place = Ui.clear({ Name = "Row", Position = UDim2.fromOffset(math.floor((i - 1) * each), 0), Size = UDim2.new(0, math.floor(each), 1, 0), ZIndex = 3, Parent = holder })
			local art = Icons.new(row.icon, picture, place)
			art.AnchorPoint, art.Position, art.ZIndex = Vector2.new(0, 0.5), UDim2.new(0, size(5, 12), 0.5, 0), 3
			local left = picture + size(10, 22)
			Ui.text({ Position = UDim2.fromOffset(left, 0), Size = UDim2.new(1, -left - size(3, 8), 1, 0), FontFace = Theme.Fonts.body,
				TextSize = size(13, 16), TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left, Text = row.text, ZIndex = 3, Parent = place })
		end
	end

	-- the buttons ---------------------------------------------------------------------------------------
	local last: any = nil
	local sure = 0 -- until when a second press counts
	local goWide, goHigh = size(340, 440), size(50, 74)
	local middle = size(317, 558)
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

	local visit = Ui.button({ parent = window, face = "violet", text = "SPEND STARS", icon = "skill", size = UDim2.fromOffset(size(196, 270), size(50, 66)),
		anchor = Vector2.new(0, 0.5), position = UDim2.fromOffset(edge, middle), textSize = size(17, 26) }, function()
		actions.close()
		actions.send("dive")
	end)
	visit.root.Name, visit.root.ZIndex = "Visit", 4
	local purse = Ui.clear({ Name = "Purse", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromOffset(wide - edge, middle),
		Size = UDim2.fromOffset(size(196, 270), size(50, 66)), ZIndex = 4, Parent = window })
	local purseRow = Ui.clear({ Size = UDim2.fromScale(1, 0.66), Parent = purse })
	centered(purseRow, 0)
	local amount = Ui.clear({ Size = UDim2.fromOffset(size(90, 130), size(30, 44)), Parent = purseRow })
	local _, setPurse = Amount.new(amount, { unit = "star", text = "0", size = size(24, 38), color = gold })
	Ui.text({ Position = UDim2.fromScale(0, 0.68), Size = UDim2.fromScale(1, 0.3), FontFace = Theme.Fonts.hint, TextSize = size(13, 15),
		TextColor3 = C.soft, Text = "TO SPEND", TextWrapped = false, Parent = purse })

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
		coinText.Text = `Earn {Ui.number(want)} coins`
		coinText.TextColor3 = if earned >= want then C.green else C.text
		coinTick.Visible = earned >= want
		setBar(state.run / want, if earned >= want then "lime" else "cyan")
		barText.Text = `{Ui.number(state.run)} / {Ui.number(want)}`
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
		if heroName then
			heroName.Text = `REBIRTH {number} GIVES YOU`
		end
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
						Particles.screen("stars", window, UDim2.fromOffset(wide / 2, size(83, 163)), { color = look.main, z = 6 })
						Particles.screen("confetti", window, UDim2.fromOffset(wide / 2, middle), { color = look.main, accent = look.light, z = 6 })
					end
				end)
			end
		end
	end
	return { name = "rebirth", root = window, draw = draw }
end

return RebirthWindow
