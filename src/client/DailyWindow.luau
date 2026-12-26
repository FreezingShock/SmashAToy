-- DAILY CHESTS: the seven chests for coming back (shared/Daily), all on one page. It comes up by itself on joining
-- while today's is shut (client/Messages/Daily), and from REWARDS at any time. One press opens today's: the big
-- button or the chest itself. After that it shuts by itself, back to the game. The server decides and pays.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Daily = require(Shared:WaitForChild("Daily"))
local HudLayout = require(Shared:WaitForChild("HudLayout"))
local Rewards = require(Shared:WaitForChild("Rewards"))

local Controls = require(script.Parent.Controls)
local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local BookParts = require(script.Parent.BookParts)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local LootReveal = require(script.Parent.LootReveal)
local Panels = require(script.Parent.Panels)
local PrismShow = require(script.Parent.PrismShow)
local RewardParts = require(script.Parent.RewardParts)
local RewardStage = require(script.Parent.RewardStage)
local Shine = require(script.Parent.Shine)
local StatRow = require(script.Parent.StatRow)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local ToyPreview = require(script.Parent.ToyPreview)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local DailyWindow = {}

-- `band` is the title's, `last` the width of the seventh day, `head` each card's own band
type Look = { wide: number, tall: number, pad: number, gap: number, edge: number, band: number, title: number, last: number, head: number, foot: number, button: number }
local DESKTOP: Look = { wide = 980, tall = 580, pad = 26, gap = 12, edge = 16, band = 72, title = 50, last = 300, head = 34, foot = 34, button = 68 }
local PHONE: Look = { wide = 720, tall = 344, pad = 16, gap = 7, edge = 9, band = 40, title = 28, last = 206, head = 20, foot = 21, button = 48 }

local STAY = 0.75 -- seconds the page stays after a chest, to see it ticked off
local DIM = Color3.fromRGB(112, 104, 152)

local PLAIN = Theme.hex("6A74C8")

-- a day with a toy wears its rarity's color; the others share one, so that those stand out
local HUES: { Color3 } = {}
for i, day in Daily.Days do
	HUES[i] = if day.toy then Tag.rarity(day.toy).color :: Color3 else PLAIN
end

export type Opened = { day: number, rows: { Rewards.Row }, toy: { id: string, name: string, rarity: string, trait: string? }? }

local scene: LootReveal.Scene? = nil

-- a chest is being opened right now
function DailyWindow.opening(): boolean
	return scene ~= nil and scene.root.Parent ~= nil
end

-- the server paid
function DailyWindow.opened(data: Opened)
	local now = scene
	if not now then
		return
	end
	local prizes = {}
	local won = data.toy
	if won then
		table.insert(prizes, { id = "toy", icon = "toys", name = won.name, value = won.rarity, rarity = won.rarity, color = Tag.rarity(won.rarity).color :: Color3, toy = { id = won.id, trait = won.trait } })
	end
	for _, row in data.rows do
		table.insert(prizes, RewardParts.words(row))
	end
	now.give(prizes)
end

-- every state comes past (Messages/Windows); Messages/Daily decides whether the window comes up
DailyWindow.onState = function(_state: any) end

-- the blocks of what the page shows, made ahead of time and spread out, so that it opens without a hitch
local warmed = ""
function DailyWindow.warm(daily: any)
	local key = ""
	for _, toy in daily.toys do
		key ..= if toy then `{toy.id}:{toy.trait};` else ";"
	end
	if key == warmed then
		return
	end
	warmed = key
	for at, day in Daily.Days do
		RewardStage.warm(day.model)
		local toy = daily.toys[at]
		if toy then
			ToyPreview.warm(toy.id, toy.trait)
		end
	end
end

-- the title's band: the bright one of a SHOP card, in all seven colors
local function band(parent: Frame, look: Look, compact: boolean, shine: Shine.Group)
	local block = if compact then 2 else 3
	local back = Ui.box({ Name = "Band", Position = UDim2.fromOffset(look.edge, look.edge), Size = UDim2.new(1, -look.edge * 2, 0, look.band), BackgroundColor3 = C.text, ZIndex = 2, Parent = parent }, 0)
	local dark = {}
	for i, color in PrismShow.Colors do
		dark[i] = ColorSequenceKeypoint.new((i - 1) / (#PrismShow.Colors - 1), color:Lerp(C.ink, 0.34))
	end
	Ui.make("UIGradient", { Color = ColorSequence.new(dark), Parent = back })
	if Art.ready("stripes") then
		local clip = Ui.clear({ Size = UDim2.fromScale(1, 1), ClipsDescendants = true, Parent = back })
		Art.tile("stripes", { Position = UDim2.fromOffset(-64, 0), Size = UDim2.new(1, 64, 1, 0), ImageTransparency = 0.75, Parent = clip })
	end
	Ui.box({ Size = UDim2.new(1, 0, 0, block), BackgroundColor3 = C.text, BackgroundTransparency = 0.35, ZIndex = 2, Parent = back }, 0)
	Ui.box({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, block), BackgroundColor3 = C.ink, BackgroundTransparency = 0.4, ZIndex = 2, Parent = back }, 0)
	local title = Ui.text({ Name = "Title", Size = UDim2.new(1, 0, 1, -block), FontFace = Theme.Fonts.button, TextSize = look.title, TextWrapped = false, Text = "DAILY CHESTS", ZIndex = 4, Parent = back })
	Theme.outline(title, nil, 0.13)
	shine.glint(back, { every = 5, strength = 0.4, zIndex = 3 })
	return back
end

function DailyWindow.panel(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	local look = if compact then PHONE else DESKTOP
	local view = Workspace.CurrentCamera.ViewportSize
	local dip = if compact then HudLayout.windowDip(HudLayout.get(view.X, view.Y, true), 350) else 0
	local window = Ui.window({ Name = "Daily", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, dip), Size = UDim2.fromOffset(look.wide, look.tall),
		Active = true, ZIndex = 10, Parent = parent }, Theme.Faces.violet[1], if compact then 20 else 30)
	local shine = Shine.group(window)
	local top = band(window, look, compact, shine)
	for _, piece in window:GetChildren() do -- the cabinet's corner pieces stay over the band
		if piece.Name == "Art_cap" then
			(piece :: GuiObject).ZIndex = 5
		end
	end
	local x = if compact then 38 else 54
	local close = Ui.button({ parent = window, face = "red", text = "X", size = UDim2.fromOffset(x, x), anchor = Vector2.new(1, 0.5),
		position = UDim2.new(1, if compact then -34 else -50, 0, look.edge + look.band / 2), textSize = if compact then 22 else 30 }, actions.close)
	Controls.badge(close, "back", { press = actions.close, corner = "bottomLeft", scale = 0.85 })
	close.root.Name, close.root.ZIndex = "Close", 6
	Ui.reach(close.root, close.body, 50, 50)

	local cardsTop = look.edge + look.band + look.gap
	local footTop = look.tall - look.edge - look.button - (if compact then 2 else 8)
	local area = footTop - look.gap - cardsTop
	local page = Ui.clear({ Name = "Days", Position = UDim2.fromOffset(look.pad, cardsTop), Size = UDim2.fromOffset(look.wide - look.pad * 2, area), ZIndex = 2, Parent = window })
	local foot = Ui.clear({ Name = "Foot", Position = UDim2.fromOffset(look.pad, footTop), Size = UDim2.fromOffset(look.wide - look.pad * 2, look.button), ZIndex = 3, Parent = window })

	local last: any = nil
	local arrived = false -- the cards came in one after another once
	local ticked = 0 -- the day whose tick is stamped on at the next drawing
	local clocks: { [TextLabel]: boolean } = {} -- they say how long until the next chest
	local draw: (state: any) -> ()

	local function start(at: number)
		if DailyWindow.opening() then
			return
		end
		Tooltip.hide()
		local day = Daily.Days[at]
		local grand = at == Daily.Last
		scene = LootReveal.new(window, compact, {
			name = day.name,
			color = if grand then PrismShow.Colors[7]:Lerp(C.text, 0.25) else HUES[at],
			strength = at / Daily.Last,
			rarity = if grand then nil else day.toy,
			star = day.toy ~= nil,
			brisk = true,
			away = if grand then 1.1 elseif day.toy then 0.7 else 0.4,
			dress = if grand then 7 else nil,
			grand = if grand then PrismShow.new else nil,
			tag = { tag = "daily", text = `Day {at}`, icon = "gift", color = if grand then C.gold else HUES[at] },
			auto = 0.3, -- it was already pressed once: that is enough
			button = function()
				return "PLAY!"
			end,
			thing = function(holder)
				local chest = RewardStage.new(holder, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.5, 1) }, day.model, { room = if grand then 1.02 else 1.16 })
				return { lid = chest.open }
			end,
			ask = function()
				ticked = at
				actions.send("openDaily")
				-- nothing under the scene moves or is drawn while it plays
				task.delay(0.2, function()
					if DailyWindow.opening() then
						page.Visible, foot.Visible, top.Visible, close.root.Visible = false, false, false, false
					end
				end)
			end,
			failed = function()
				ticked = 0
				actions.warn("That took too long. Try it again.", { kind = "info" })
			end,
			leaving = function()
				scene = nil
				if window.Parent then
					page.Visible, foot.Visible, top.Visible, close.root.Visible = true, true, true, true
					draw(last)
				end
			end,
			done = function()
				if not window.Parent then
					return
				end
				if last and not last.rewards.daily.ready then
					task.delay(STAY, function()
						if window.Parent and not DailyWindow.opening() then
							actions.close()
						end
					end)
				end
			end,
		})
	end

	-- one day; `big` is the seventh, which stands over both rows
	local function card(at: number, spot: UDim2, wide: number, tall: number, opened: number, ready: boolean, toy: any): GuiObject
		local day, big = Daily.Days[at], at == Daily.Last
		local color = HUES[at]
		local following = not ready and (at == opened + 1 or opened == Daily.Last and at == 1)
		local done, now = at <= opened and not following, ready and at == opened + 1
		local block = if compact then 2 else 3
		local edge = block * 2
		local tile, body = Anim.tile({ Name = "Day_" .. at, Position = spot, Size = UDim2.fromOffset(wide, tall), Parent = page }, { hover = 1.03, press = 0.96 })
		body.BackgroundTransparency = 1
		local cardShine = Shine.group(body)
		tile.Activated:Connect(function()
			Ui.onPress()
			if now then
				start(at)
			else
				Anim.shake(body)
				Fx.play("news_no")
			end
		end)
		if big and not done then -- a second frame round it, with the seven colors going round
			local out = if compact then 2 else 4
			local rim = Ui.box({ Name = "Rainbow", Position = UDim2.fromOffset(-out, -out), Size = UDim2.new(1, out * 2, 1, out * 2), Parent = body }, if compact then 5 else 9)
			PrismShow.paint(rim, cardShine, 0.1, 80)
			Theme.glow(rim, PrismShow.Colors[7], if compact then 16 else 30, 0.35)
		end
		local face = if big then C.ink:Lerp(PrismShow.Colors[6], 0.22) else C.well:Lerp(color, if done then 0.06 elseif now then 0.36 else 0.2)
		local rim = if done then C.edge elseif now then C.green elseif big then C.ink else color
		local panel = BookParts.panel({ Name = "Panel", Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = body }, rim, face, if compact then 3 else 5, block)
		local root = panel.root
		if now then
			Theme.glow(root, C.green, if compact then 14 else 26, 0.25)
		end

		-- the band: DAY 3
		local head = if big then math.floor(look.head * 1.5) else look.head
		local strip = Ui.box({ Name = "Head", Position = UDim2.fromOffset(edge, edge), Size = UDim2.new(1, -edge * 2, 0, head), BackgroundColor3 = C.text, ZIndex = 2, Parent = root }, 0)
		if big and not done then
			Ui.make("UIGradient", { Color = PrismShow.spectrum(0.05), Parent = strip })
		else
			local lit = if done then C.edge elseif now then C.green else color
			Theme.gradient(strip, { lit:Lerp(C.ink, 0.1), lit:Lerp(C.ink, 0.4) })
		end
		local name = Ui.text({ Name = "Name", Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.button, TextSize = math.floor(head * 0.84), TextWrapped = false,
			TextColor3 = if done then C.soft else C.text, Text = if now then (if big then "DAY 7: TODAY!" else "TODAY!") else `DAY {at}`, ZIndex = 4, Parent = strip })
		Theme.outline(name, nil, 0.14)

		-- the chest
		local rows = Rewards.rows(day.contents, last.tier)
		local list = if big then (if compact then 44 else 74) else look.foot
		local artTop = edge + head
		local art = tall - artTop - list - edge - (if compact then 3 else 5)
		local middle = UDim2.new(0.5, 0, 0, artTop + art / 2)
		-- on a day with a toy it is the picture, with its rarity written under it
		local sign = if not toy then 0 elseif big then (if compact then 30 else 50) else (if compact then 22 else 36)
		if Art.ready("burst") and not done then
			local reach = if big then art * 1.35 else art * 1.5
			local clip = Ui.clear({ Name = "Light", Position = UDim2.fromOffset(edge, artTop), Size = UDim2.new(1, -edge * 2, 0, art), ClipsDescendants = true, ZIndex = 2, Parent = root })
			local rays = Art.new("burst", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(reach, reach),
				ImageColor3 = if big then C.text elseif now and not toy then C.green else color, ImageTransparency = if big then 0.25 elseif now then 0.35 elseif toy then 0.4 else 0.8, Parent = clip })
			if big then
				Ui.make("UIGradient", { Color = PrismShow.spectrum(), Rotation = 35, Parent = rays })
			end
			if big or now then
				cardShine.run(function(time)
					rays.Rotation = time * 12 % 360
				end)
			end
		end
		local chestAt = if big and toy and not done then UDim2.new(0.5, 0, 0, artTop + (art - sign) * 0.74) else middle
		local stand = if toy and not big and not done then nil else RewardStage.new(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = chestAt, Size = UDim2.fromOffset(math.min(wide - edge * 2, art * 1.7), art), ZIndex = 3,
			ImageColor3 = if done then DIM else C.text }, day.model, { open = if done then 1 else 0, empty = done, room = if done then 1.16 elseif big then 1.5 else 0.98 })
		local hero: GuiObject? = if stand then stand.root else nil
		if toy and not done then
			local height = if big then (art - sign) * 0.72 else art - sign * 0.45 -- the sign lies over a small one's feet
			local wideAs = math.min(height * (if big then 1.16 else 1.42), wide - edge * 2)
			local picture = ToyPreview.new(toy.id, root, toy.trait)
			picture.Name = "Toy"
			picture.AnchorPoint, picture.Position, picture.ZIndex = Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 0, artTop + height / 2 + (if big then 2 else 0)), 4
			picture.Size = UDim2.fromOffset(wideAs, wideAs)
			hero = picture
			local row = Ui.clear({ Name = "Rarity", Position = UDim2.fromOffset(0, artTop + art - sign), Size = UDim2.new(1, 0, 0, sign), ZIndex = 6, Parent = root })
			Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Parent = row })
			local spec = Tag.rarity(day.toy :: string)
			spec.text ..= " toy"
			Tag.new(row, spec, if big then (if compact then 15 else 26) else (if compact then 12 else 20))
		end
		if now or big and not done then
			if now and stand and not toy then -- only one 3D picture is ever redrawn; the rest cost nothing
				cardShine.run(function(time)
					stand.turn(24 + math.sin(time * 0.9) * 14)
				end)
			end
			cardShine.sparkles(root, { count = if big then 9 else 4, color = if big then C.text else color, size = if compact then 11 else 20 })
			cardShine.glint(root, { every = if now then 2.4 else 3.6, strength = 0.55, zIndex = 6 })
		end
		if big and not done then
			for i, tone in PrismShow.Colors do -- motes of every color rising
				cardShine.motes(root, { count = if i % 2 == 1 or not compact then 1 else 0, color = tone, size = if compact then 5 else 8 })
			end
		end
		if now then
			if hero then
				Anim.breathe(hero, 1.07, 0.9)
			end
			cardShine.chase(root, wide, tall, { count = 2, color = C.green, block = if compact then 3 else 5 })
		end

		-- what is in it, or how long until it can be opened
		local size = if compact then 15 else 24
		local tint = if done then C.muted else C.cream
		if big then
			local each = math.floor((list - 4) / 2)
			local parts = {}
			for i, row in rows do
				local words = RewardParts.words(row)
				parts[i] = `\{{words.icon}} {string.gsub(string.sub(words.value, if row.kind == "boost" then 1 else 2), " min", "m")}`
			end
			local lines = { `{parts[1]}  {parts[2]}`, `{parts[3]}  {parts[4]}` }
			for i, line in lines do
				local write = StatRow.flow(root, { Name = "Inside", Position = UDim2.new(0, 0, 1, -list - edge - 2 + (i - 1) * each), Size = UDim2.new(1, 0, 0, each), ZIndex = 4 },
					math.floor(size * 1.12), Theme.Fonts.value, Enum.HorizontalAlignment.Center, 0.12)
				write(line, tint)
			end
		elseif done then
			local tick = Icons.new("check", if compact then 34 else 62, root)
			tick.AnchorPoint, tick.Position, tick.ZIndex = Vector2.new(0.5, 0.5), middle, 6
			if ticked == at then
				Anim.stamp(tick, 3, -24, 0.15)
				Fx.play("reveal_land")
			end
		end
		if big and done then
			local tick = Icons.new("check", if compact then 60 else 110, root)
			tick.AnchorPoint, tick.Position, tick.ZIndex = Vector2.new(0.5, 0.5), middle, 6
			if ticked == at then
				Anim.stamp(tick, 3, -24, 0.15)
				Fx.play("reveal_land")
			end
		end
		if not big then
			local line = Ui.clear({ Name = "Inside", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -edge - (if compact then 2 else 4)), Size = UDim2.new(1, 0, 0, look.foot), ZIndex = 4, Parent = root })
			-- big rewards shrink the row to the card. In Studio a digit or comma is about 0.53 of the size wide,
			-- a picture 1.35, with a quarter of the size between pieces
			local words = RewardParts.line(rows)
			local plain, pictures = string.gsub(words, "{[%w_]+}", "")
			plain = string.gsub(plain, "%s", "")
			local need = size * (#plain * 0.55 + pictures * 1.35 + math.max(0, pictures * 2 - 1) * 0.25)
			StatRow.flow(line, { Size = UDim2.fromScale(1, 1) }, size, Theme.Fonts.value, Enum.HorizontalAlignment.Center, 0.12)(words, tint, math.min(1, (wide - edge) / need))
		end
		if following then
			local plate = BookParts.panel({ Name = "Next", AnchorPoint = Vector2.new(0.5, 0.5), Position = if not toy then middle elseif big then chestAt else UDim2.new(0.5, 0, 1, -edge - look.foot / 2 - 2), Size = UDim2.fromOffset(math.min(wide - edge * 4, if compact then 112 else 164), if compact then 26 else 44), ZIndex = 6, Parent = root },
				C.gold, C.ink, 0, block)
			local clock = Ui.text({ Name = "Clock", Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.value, TextSize = if compact then 20 else 34, TextColor3 = C.gold, TextWrapped = false, Text = "", ZIndex = 4, Parent = plate.root })
			clocks[clock] = true
		end
		return body
	end

	local function beat()
		local left = RewardParts.clock(Rewards.untilDay(Workspace:GetServerTimeNow()))
		for clock in clocks do
			if clock.Parent then
				clock.Text = left
			else
				clocks[clock] = nil
			end
		end
	end

	local shown = ""
	local cards: { [number]: { key: string, body: GuiObject } } = {}
	local footShine: Shine.Group
	draw = function(state: any)
		if not state or not state.rewards or not state.rewards.daily then
			return
		end
		last = state
		local daily = state.rewards.daily
		local key = `{daily.opened}:{daily.ready}:{state.tier}`
		if DailyWindow.opening() or key == shown then
			return
		end
		shown = key
		foot:ClearAllChildren()
		footShine = Shine.group(Ui.clear({ Name = "Shine", Parent = foot }))
		local gap = look.gap
		local all = look.wide - look.pad * 2
		local small = (all - look.last - gap * 3) / 3
		local tall = (area - gap) / 2
		local bodies = {}
		for at = 1, Daily.Last do
			local toy = daily.toys[at]
			-- only the cards that changed are made again: after a chest, that one and the next
			local due = if at <= daily.opened and not (daily.opened == Daily.Last and at == 1 and not daily.ready) then "done"
				elseif at == daily.opened % Daily.Last + 1 then (if daily.ready then "now" else "next") else "later"
			local key = `{due}:{state.tier}:{if toy then toy.id else ""}`
			local old = cards[at]
			if not old or old.key ~= key then
				if old then
					old.body.Parent:Destroy()
				end
				local column, row = (at - 1) % 3, (at - 1) // 3
				local body = if at == Daily.Last then card(at, UDim2.fromOffset(all - look.last, 0), look.last, area, daily.opened, daily.ready, toy)
					else card(at, UDim2.fromOffset(column * (small + gap), row * (tall + gap)), small, tall, daily.opened, daily.ready, toy)
				cards[at] = { key = key, body = body }
			end
			bodies[at] = cards[at].body
		end
		if not arrived then
			arrived = true
			Anim.stagger(bodies, { from = 0.5 })
		end

		-- one big button: open it, or back to the game
		local wide = if compact then 330 else 460
		if daily.ready then
			local at = daily.opened + 1
			local later = if compact then 120 else 170
			local open = Ui.button({ parent = foot, face = "lime", text = `OPEN DAY {at}`, icon = "gift", size = UDim2.fromOffset(wide, look.button), anchor = Vector2.new(0.5, 0), position = UDim2.fromScale(0.5, 0),
				textSize = if compact then 27 else 42 }, function()
				start(at)
			end)
			open.root.Name = "OpenDaily"
			Controls.badge(open, "action", { press = function()
				start(at)
			end })
			Anim.breathe(open.body, 1.04, 1.1)
			footShine.glint(open.body, { every = 2.2, strength = 0.8 })
			Ui.button({ parent = foot, face = "grey", text = "LATER", glow = false, size = UDim2.fromOffset(later, look.button - (if compact then 4 else 14)), anchor = Vector2.new(1, 0.5), position = UDim2.fromScale(1, 0.5),
				textSize = if compact then 20 else 28 }, actions.close).root.Name = "Later"
			Ui.select(open.root)
		else
			local play = Ui.button({ parent = foot, face = "lime", text = "PLAY!", icon = "play", size = UDim2.fromOffset(wide, look.button), anchor = Vector2.new(0.5, 0), position = UDim2.fromScale(0.5, 0),
				textSize = if compact then 27 else 42 }, actions.close)
			play.root.Name = "BackToGame"
			Controls.badge(play, "action", { press = actions.close })
			Ui.select(play.root)
		end
		ticked = 0
		beat()
	end

	local since = 0
	local ticking = RunService.RenderStepped:Connect(function(dt: number)
		since += dt
		if since >= 0.25 then
			since = 0
			beat()
		end
	end)
	window.Destroying:Connect(function()
		ticking:Disconnect()
		scene = nil
	end)
	Tooltip.attach(top, function()
		return { title = "Daily Chests", kicker = "Come back for more", icon = "gift", color = C.gold,
			text = "One chest a day, in order. Miss a day and yours just waits. After day 7 they start again.", hint = Tips.press("OPEN") }
	end, { side = "bottom" })
	return { name = "daily", root = window, draw = draw }
end

return DailyWindow
