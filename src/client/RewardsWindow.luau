-- The REWARDS window, whose 7 DAYS button opens DailyWindow.luau: a home page that says what is waiting, and a page each for the timed rewards, Roblox
-- Plus and friends. Rules and amounts come from Shared/Rewards, so the words here can't drift from what is
-- paid. The clock runs on this side between the server's messages.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Daily = require(Shared:WaitForChild("Daily"))
local Economy = require(Shared:WaitForChild("Economy"))
local Rewards = require(Shared:WaitForChild("Rewards"))
local Rules = require(Shared:WaitForChild("Rules"))
local Store = require(Shared:WaitForChild("Store"))

local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local BookParts = require(script.Parent.BookParts)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local Invite = require(script.Parent.Invite)
local LootReveal = require(script.Parent.LootReveal)
local Panels = require(script.Parent.Panels)
local Pixel = require(script.Parent.Pixel)
local RewardParts = require(script.Parent.RewardParts)
local RewardStage = require(script.Parent.RewardStage)
local Rich = require(script.Parent.Rich)
local Shine = require(script.Parent.Shine)
local StatRow = require(script.Parent.StatRow)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local TooltipCard = require(script.Parent.TooltipCard)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors
local COLORS = RewardParts.Colors

local RewardsWindow = {}

local PAGES = {
	{ id = "home", text = "HOME", face = "mint" },
	{ id = "timed", text = "TIMED", face = "yellow" },
	{ id = "daily", text = "7 DAYS", face = "violet" }, -- a window of its own (DailyWindow.luau)
	{ id = "premium", text = "PREMIUM", face = "cyan" },
	{ id = "friends", text = "FRIENDS", face = "lime" },
}
local BEAT = 0.2 -- seconds between looks at the clock

function RewardsWindow.tabs(): { string }
	local ids = {}
	for _, page in PAGES do
		if page.id ~= "daily" then
			table.insert(ids, page.id)
		end
	end
	return ids
end

-- when the server's last state came, so its clock can run on
local cameAt = 0
local cameFrom: any = nil

local function clockOf(state: any): (number, number)
	if cameFrom ~= state.rewards then
		cameFrom, cameAt = state.rewards, os.clock()
	end
	local since = os.clock() - cameAt
	return state.rewards.clock + since, state.rewards.played + since
end

-- the models, made in the background after joining
function RewardsWindow.warm()
	for _, stage in Rewards.Stages do
		RewardStage.warm(stage.id)
	end
	RewardStage.warm(Daily.Days[Daily.Last].model)
end

-- changes when a page has to be drawn again; the clock is not in it
function RewardsWindow.shownBy(s: any): string
	local r = s.rewards
	if not r then
		return ""
	end
	local daily = r.daily or {}
	-- as words at once: a missing one would leave a hole the sort trips over
	local parts = { `{r.ready}`, `{daily.ready}`, `{daily.opened}`, `{r.brought}`, `{s.store.member}`, `{s.tier}` } :: { any }
	for id in r.claimed do
		table.insert(parts, id)
	end
	for _, friend in r.friends do
		table.insert(parts, friend.id)
	end
	for i, part in parts do
		parts[i] = tostring(part) :: any
	end
	table.sort(parts)
	return table.concat(parts, ":")
end

-- a chest was pressed and the server paid
local scene: LootReveal.Scene? = nil
local sceneOf = "" -- the reward it opens
function RewardsWindow.opened(id: string, rows: { Rewards.Row })
	if scene and sceneOf == id then
		local prizes = {}
		for i, row in rows do
			prizes[i] = RewardParts.words(row)
		end
		scene.give(prizes)
	end
end

-- a chest is being opened right now
function RewardsWindow.opening(): boolean
	return scene ~= nil and scene.root.Parent ~= nil
end

local function place(stage: Rewards.Stage): number
	return (select(2, Rewards.get(stage.id)))
end

local function minutes(stage: Rewards.Stage): string
	return `{stage.minutes} MIN`
end

local function tipOf(stage: Rewards.Stage, state: any): TooltipCard.Tip
	local clock = clockOf(state)
	local rows: { StatRow.Row } = {}
	for _, row in Rewards.rows(stage.contents, state.tier) do
		local words = RewardParts.words(row)
		table.insert(rows, { icon = words.icon, name = words.name, value = words.value, color = words.color })
	end
	local left = stage.minutes * 60 - clock
	return { title = stage.name, kicker = "Timed reward", icon = "gift", rarity = stage.rarity, color = if stage.rarity then nil else C.gold, count = `{stage.minutes}m`,
		text = if state.rewards.claimed[stage.id] then "Opened today." elseif left <= 0 then "Ready to open!" else `Opens after {Rich.paint(RewardParts.clock(left), C.gold)} more of playing.`,
		rows = rows, hint = if left <= 0 and not state.rewards.claimed[stage.id] then Tips.press("OPEN") else nil }
end

function RewardsWindow.panel(parent: Frame, compact: boolean, actions: Panels.Actions, tab: string?): Panels.Panel
	local kit = Panels.kit
	local window, header = kit.frame(parent, compact, COLORS.home, "REWARDS", if compact then 214 else 390)
	local coins = kit.closeAndCoins(header, compact, actions.close)
	local pad, top = if compact then 16 else 28, if compact then 66 else 102
	local wide = (if compact then 804 else 1120) - pad * 2
	local tall = (if compact then 350 else 620) - top - (if compact then 14 else 26)
	local gap = if compact then 8 else 16
	local page = Ui.clear({ Name = "Page", Position = UDim2.fromOffset(pad, top), Size = UDim2.fromOffset(wide, tall), Parent = window })

	local last: any = nil
	local shown = if tab and table.find(RewardsWindow.tabs(), tab) then tab else "home"
	local beats: { (clock: number, played: number) -> () } = {} -- what the open page does as time passes
	local shine: Shine.Group
	local draw: (state: any) -> ()
	local go: (id: string) -> ()

	-- the page buttons ------------------------------------------------------------------------------------
	local tabs: { [string]: Ui.Button } = {}
	local tabWide, tabGap = if compact then 75 else 88, if compact then 5 else 7 -- narrow enough to stay off the coin count
	local timedBadge: (string?) -> ()
	local dailyBadge: (string?) -> ()
	for i, info in PAGES do
		local button = Ui.button({ parent = header, face = "grey", text = info.text, glow = false, sound = "tab", size = UDim2.fromOffset(tabWide, if compact then 44 else 52),
			position = UDim2.fromOffset((if compact then 208 else 366) + (i - 1) * (tabWide + tabGap), if compact then 2 else 4), textSize = if compact then 16 else 21 }, function()
			if info.id == "daily" then
				actions.open("daily")
			else
				go(info.id)
			end
		end)
		button.root.Name = "Page_" .. info.id
		tabs[info.id] = button
		if info.id == "timed" then
			timedBadge = Ui.badge(button.body, if compact then 20 else 28)
		elseif info.id == "daily" then
			dailyBadge = Ui.badge(button.body, if compact then 20 else 28)
		end
	end

	local function say(text: string)
		actions.warn(text, { kind = "info" })
	end
	local function invite()
		Invite.open(say)
	end

	-- opens a chest over the window
	local function start(stage: Rewards.Stage)
		if scene and scene.root.Parent then
			return
		end
		Tooltip.hide()
		sceneOf = stage.id
		scene = LootReveal.new(window, compact, {
			name = stage.name,
			color = RewardParts.color(stage),
			strength = place(stage) / #Rewards.Stages,
			rarity = stage.rarity,
			tag = if stage.rarity then Tag.rarity(stage.rarity) else nil,
			opens = if stage.rarity then "OPEN" else "COLLECT",
			thing = function(holder)
				local chest = RewardStage.new(holder, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.5, 1) }, stage.id,
					{ room = if stage.id == "divine" then 1 elseif stage.rarity then 1.16 else 1.05 })
				return { lid = chest.open }
			end,
			ask = function()
				actions.send("openReward", stage.id)
			end,
			failed = function()
				say("That took too long. Try it again.")
			end,
			done = function()
				scene = nil
				if last and window.Parent then
					draw(last)
				end
			end,
		})
	end

	-- home ------------------------------------------------------------------------------------------------
	local function home(state: any)
		local r = state.rewards
		local left = math.floor((wide - gap) * (if compact then 0.5 else 0.52))
		local card = RewardParts.card(page, "Timed", 0, 0, left, tall, { color = COLORS.timed, title = "Timed Rewards", kicker = "Play to open them", icon = "timer", compact = compact })
		local inner, high = left - (if compact then 20 else 40), tall - card.head - (if compact then 20 else 40)
		local clock = (clockOf(state))
		local _, ready = Rewards.waiting(clock, r.claimed)
		local stage: Rewards.Stage = ready or Rewards.coming(clock) or Rewards.Stages[#Rewards.Stages]
		local done = not ready and not Rewards.coming(clock)
		local color = RewardParts.color(stage)

		-- the next one, turning on its rays
		local art = if compact then 128 else 172
		local middle = if compact then art / 2 else inner / 2
		local scenery = Ui.clear({ Name = "Showcase", Position = UDim2.fromOffset(middle - art / 2, 0), Size = UDim2.fromOffset(art, art), ZIndex = 2, Parent = card.body })
		if Art.ready("burst") then
			local rays = Art.new("burst", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(if compact then 1 else 1.5, if compact then 1 else 1.12), ScaleType = Enum.ScaleType.Crop,
				ImageColor3 = color, ImageTransparency = if ready then 0.35 else 0.65, Parent = scenery })
			if ready then
				Anim.breathe(rays, 1.08, 2)
			end
		end
		local stand = RewardStage.new(scenery, { Size = UDim2.fromScale(1, 1), ZIndex = 3, ImageColor3 = if done then Color3.fromRGB(150, 140, 190) else C.text }, stage.id, { room = 1, open = if done then 1 else 0, empty = done })
		if not done then
			shine.sparkles(scenery, { count = if ready then 6 else 3, color = color, size = if compact then 12 else 20 })
			shine.motes(scenery, { count = if ready then 8 else 4, color = color, size = if compact then 4 else 6 })
			if Shine.on() then
				local turn = 24
				shine.run(function(now)
					turn = 24 + math.sin(now * 0.8) * 30
					stand.turn(turn)
				end)
			end
		end
		local textX, textW = if compact then art + 10 else 0, if compact then inner - art - 10 else inner
		local y = if compact then 0 else art + 2
		local name = Ui.text({ Name = "Next", Position = UDim2.fromOffset(textX, y), Size = UDim2.fromOffset(textW, if compact then 20 else 34), TextSize = if compact then 17 else 30, TextColor3 = color:Lerp(C.text, 0.45),
			TextXAlignment = if compact then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center, TextWrapped = false, Text = if done then "All opened!" else stage.name, ZIndex = 3, Parent = card.body })
		Theme.outline(name, nil, 0.1)
		if stage.rarity and not done then
			local tag = Tag.new(card.body, Tag.rarity(stage.rarity), if compact then 9 else 15)
			tag.Position, tag.ZIndex = if compact then UDim2.fromOffset(textX, 22) else UDim2.fromOffset(0, 4), 4
		end
		local write = StatRow.flow(card.body, { Name = "Inside", Position = UDim2.fromOffset(textX, if compact then 46 else y + 34), Size = UDim2.fromOffset(textW, if compact then 20 else 30), ZIndex = 3 },
			if compact then 14 else 23, Theme.Fonts.value, if compact then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Center, 0.12)
		if not done then
			write(RewardParts.line(Rewards.rows(stage.contents, state.tier)), C.cream)
		end
		local barY = if compact then 74 else y + 68
		local bar, fill = Ui.bar(card.body, UDim2.fromOffset(textX + 3, barY), UDim2.fromOffset(textW - 6, if compact then 18 else 28), "yellow")
		bar.ZIndex = 3
		local barText = Ui.text({ Name = "Countdown", Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.button, TextSize = if compact then 13 else 20, TextWrapped = false, Text = "", ZIndex = 6, Parent = bar })
		Theme.outline(barText, nil, 0.14)

		-- time played, and the big button
		local press = if compact then 44 else 64
		local rows = RewardParts.rows(card.body, 0, high - press - (if compact then 32 else 50), inner, 1, compact, COLORS.timed)
		local half = math.floor((inner - gap) * 0.62)
		local open = Ui.button({ parent = card.body, face = if ready then "lime" else "grey", text = if ready then "OPEN IT!" elseif done then "MORE TOMORROW" else "KEEP PLAYING", glow = ready ~= nil,
			size = UDim2.fromOffset(half, press), position = UDim2.fromOffset(0, high - press), textSize = if compact then 18 else 28 }, function()
			if ready then
				start(stage)
			else
				go("timed")
			end
		end)
		open.root.Name, open.root.ZIndex = "OpenNext", 4
		if ready then
			Anim.breathe(open.body, 1.04, 1.2)
			shine.glint(open.body, { every = 2.4 })
		end
		local all = Ui.button({ parent = card.body, face = "yellow", text = "SEE ALL", glow = false, size = UDim2.fromOffset(inner - half - gap, press), position = UDim2.fromOffset(half + gap, high - press),
			textSize = if compact then 18 else 28 }, function()
			go("timed")
		end)
		all.root.Name, all.root.ZIndex = "SeeTimed", 4
		table.insert(beats, function(now, played)
			if done then
				fill(1, "lime")
				barText.Text = `New ones in {RewardParts.clock(Rewards.untilDay(workspace:GetServerTimeNow()))}`
			elseif ready then
				fill(1, "lime")
				barText.Text = "READY TO OPEN"
			else
				local at = place(stage)
				local from = if at > 1 then Rewards.Stages[at - 1].minutes * 60 else 0
				fill((now - from) / (stage.minutes * 60 - from))
				barText.Text = `Opens in {RewardParts.clock(math.ceil(stage.minutes * 60 - now))}`
			end
			rows[1].write({ icon = "timer", name = "Played today", value = if compact then RewardParts.clock(now) else `{RewardParts.clock(now)} / all time {RewardParts.long(played)}`, color = C.cream })
		end)

		-- who is a member, and who is here
		local x, w = left + gap, wide - left - gap
		local half2 = math.floor((tall - gap) / 2)
		local member = state.store.member
		local buttonWide = if compact then 104 else 168
		local plus = RewardParts.card(page, "Premium", x, 0, w, half2, { color = COLORS.premium, title = "Premium Rewards", kicker = "Roblox Plus and Premium", icon = "gem", compact = compact })
		local bodyHigh = half2 - plus.head - (if compact then 20 else 40)
		local rowWide = w - (if compact then 20 else 40) - buttonWide - gap
		local perks = RewardParts.rows(plus.body, 0, 0, rowWide, 3, compact, COLORS.premium)
		perks[1].write({ icon = "gem", name = "Member", value = if member then "Yes" else "Not yet", color = if member then C.green else C.muted })
		perks[2].write({ icon = "ticket", name = "Claw tickets", value = `x{Economy.Tickets.every / Economy.Tickets.premium} speed`, color = if member then C.green else C.pink })
		perks[3].write({ icon = "deal", name = "Shop prices", value = if Store.Open then "-10 to 20%" else "Soon", color = if Store.Open then C.green else C.gold })
		local see = Ui.button({ parent = plus.body, face = "cyan", text = if compact then "PERKS" else "SEE PERKS", glow = false, size = UDim2.fromOffset(buttonWide, math.min(bodyHigh, if compact then 46 else 64)), anchor = Vector2.new(1, 0.5),
			position = UDim2.fromScale(1, 0.5), textSize = if compact then 18 else 26 }, function()
			go("premium")
		end)
		see.root.Name = "SeePremium"
		if member then
			shine.glint(plus.root, { every = 5, strength = 0.35, zIndex = 6 })
			shine.sparkles(plus.root, { count = 3, color = COLORS.premium, size = if compact then 10 else 16 })
		end

		local here = #r.friends
		local crew = RewardParts.card(page, "Friends", x, half2 + gap, w, tall - half2 - gap, { color = COLORS.friends, title = "Friend Rewards", kicker = "Better together", icon = "friends", compact = compact })
		local lines = RewardParts.rows(crew.body, 0, 0, rowWide, 3, compact, COLORS.friends)
		lines[1].write({ icon = "friends", name = "Friends here", value = tostring(here), color = if here > 0 then C.green else C.muted })
		lines[2].write({ icon = "coin", name = "Every sale", value = `+{math.floor(Rewards.friendBonus(here) * 100 + 0.5)}%`, color = if here > 0 then C.green else C.muted })
		lines[3].write({ icon = "gift", name = "Invited", value = `{r.brought} of {Rewards.Friends.invites}`, color = C.cream })
		local each = math.floor((bodyHigh - (if compact then 5 else 10)) / 2)
		for i, info in { { "INVITE", "lime", invite, "InviteHome" }, { "SEE MORE", "cyan", function()
			go("friends")
		end, "SeeFriends" } } :: { any } do
			local button = Ui.button({ parent = crew.body, face = info[2], text = info[1], glow = i == 1, size = UDim2.fromOffset(buttonWide, each), anchor = Vector2.new(1, 0),
				position = UDim2.new(1, 0, 0, (i - 1) * (each + (if compact then 5 else 10))), textSize = if compact then 16 else 26 }, info[3])
			button.root.Name = info[4]
			if i == 1 then
				shine.glint(button.body, { every = 4, delay = 1 })
			end
		end
		Anim.stagger({ card.root, plus.root, crew.root }, { from = 0.9 })
	end

	-- timed -----------------------------------------------------------------------------------------------
	local function timed(state: any)
		local r = state.rewards
		local head = if compact then 30 else 50
		local small = if compact then 13 else 20
		local barWide = math.floor(wide * 0.52)
		local today = Ui.text({ Name = "Today", Size = UDim2.fromOffset(wide * 0.24, head - 8), FontFace = Theme.Fonts.button, TextSize = small + 2, TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = false, Text = "", Parent = page })
		Theme.outline(today, nil, 0.12)
		local bar, fill = Ui.bar(page, UDim2.fromOffset(wide * 0.24, if compact then 2 else 6), UDim2.fromOffset(barWide, if compact then 16 else 26), "yellow")
		for _, stage in Rewards.Stages do -- a mark where each one opens
			if stage.minutes * 60 < Rewards.Last then
				Ui.box({ Name = "Mark", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(stage.minutes * 60 / Rewards.Last, 0), Size = UDim2.new(0, if compact then 2 else 3, 1, 0),
					BackgroundColor3 = RewardParts.color(stage), BackgroundTransparency = 0.25, ZIndex = 3, Parent = bar }, 0)
			end
		end
		local reset = Ui.text({ Name = "Reset", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(wide * 0.23, head - 8), FontFace = Theme.Fonts.button, TextSize = small,
			TextColor3 = C.soft, TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false, Text = "", Parent = page })
		Theme.outline(reset, nil, 0.12)
		table.insert(beats, function(now, _)
			today.Text = `PLAYED TODAY {RewardParts.clock(now)}`
			fill(now / Rewards.Last)
			reset.Text = `NEW ROW IN {RewardParts.clock(Rewards.untilDay(workspace:GetServerTimeNow()))}`
		end)

		-- six and five; the last chest is twice as wide
		local space = if compact then 6 else 12
		local w, h = (wide - space * 5) / 6, (tall - head - space) / 2
		local arriving: { GuiObject } = {}
		for i, stage in Rewards.Stages do
			local color = RewardParts.color(stage)
			local column, row = (i - 1) % 6, (i - 1) // 6
			local broad = if i == #Rewards.Stages then w * 2 + space else w
			local clock = (clockOf(state))
			local opened = r.claimed[stage.id] == true
			local ready = Rewards.isReady(stage, clock, r.claimed)
			local tile, body = Anim.tile({ Name = "Timed_" .. stage.id, Position = UDim2.fromOffset(column * (w + space), head + row * (h + space)), Size = UDim2.fromOffset(broad, h), Parent = page }, { hover = 1.04, press = 0.96 })
			body.BackgroundTransparency = 1
			local rim = if ready then C.green elseif opened then C.edge else color
			local foot = if compact then 25 else 40
			local panel = BookParts.panel({ Size = UDim2.fromScale(1, 1), Parent = body }, rim, C.well:Lerp(color, if opened then 0.08 elseif ready then 0.34 else 0.2), if compact then 4 else 6, if compact then 2 else 3)
			if ready then
				Theme.glow(panel.root, C.green, if compact then 14 else 24, 0.35)
			end
			local art = h - foot - (if compact then 14 else 44)
			if Art.ready("burst") and not opened then
				Art.new("burst", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, art / 2 + (if compact then 12 else 26)), Size = UDim2.fromOffset(math.min(broad - 12, art * 1.5), art),
					ScaleType = Enum.ScaleType.Crop, ImageColor3 = color, ImageTransparency = if ready then 0.4 else 0.78, ZIndex = 2, Parent = panel.root })
			end
			local stand = RewardStage.new(panel.root, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if compact then 12 else 26), Size = UDim2.fromOffset(math.min(broad - 14, art * 1.7), art), ZIndex = 3,
				ImageColor3 = if opened then Color3.fromRGB(120, 112, 160) else C.text }, stage.id, { open = if opened and stage.rarity then 1 else 0, empty = opened, room = if opened and stage.rarity then 1.12 elseif i == #Rewards.Stages then 0.87 else nil })
			local name = Ui.text({ Name = "Name", Position = UDim2.fromOffset(8, if compact then 3 else 7), Size = UDim2.new(1, -16, 0, if compact then 13 else 21), TextSize = if compact then 12 else 19, TextScaled = true,
				TextColor3 = if opened then C.muted else color:Lerp(C.text, 0.5), TextWrapped = false, Text = stage.name, ZIndex = 4, Parent = panel.root })
			Ui.make("UITextSizeConstraint", { MaxTextSize = if compact then 12 else 19, Parent = name })
			Theme.outline(name, nil, 0.12)
			if not compact then
				local write = StatRow.flow(panel.root, { Name = "Inside", Position = UDim2.new(0, 0, 1, -foot - 25), Size = UDim2.new(1, 0, 0, 22), ZIndex = 4 }, 17, Theme.Fonts.value, Enum.HorizontalAlignment.Center, 0.12)
				write(RewardParts.line(Rewards.rows(stage.contents, state.tier)), if opened then C.muted else C.cream)
			end
			-- its foot: when, or OPEN
			local block = if compact then 2 else 3
			local strip = Pixel.box({ Name = "Foot", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if compact then -5 else -11), Size = UDim2.new(1, if compact then -14 else -26, 0, foot - (if compact then 8 else 12)), ZIndex = 4, Parent = panel.root },
				if ready then Theme.Faces.lime[3] elseif opened then C.window else C.ink, block, { 1 })
			local words = Ui.text({ Name = "When", Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.button, TextSize = if compact then 14 else 20, TextWrapped = false, TextColor3 = if ready then C.text elseif opened then C.muted else C.cream,
				Text = "", ZIndex = 5, Parent = strip })
			Theme.outline(words, nil, 0.13)
			if opened then
				words.Text = "OPENED"
				local tick = Icons.new("check", if compact then 26 else 48, panel.root)
				tick.AnchorPoint, tick.Position, tick.ZIndex = Vector2.new(1, 0), UDim2.new(1, if compact then -4 else -8, 0, if compact then 16 else 30), 5
			elseif ready then
				words.Text = "OPEN!"
				Anim.breathe(stand.root, 1.07, 1)
				shine.glint(panel.root, { every = 2.6, delay = i * 0.2, strength = 0.6, zIndex = 6 })
				shine.sparkles(panel.root, { count = 4, color = color, size = if compact then 10 else 18 })
				shine.chase(panel.root, broad, h, { count = 2, color = C.green, block = if compact then 3 else 5 })
			else
				table.insert(beats, function(now, _)
					local wait = stage.minutes * 60 - now
					-- the one being waited for counts down; the others only say when
					words.Text = if Rewards.coming(now) == stage then RewardParts.clock(math.ceil(wait)) else minutes(stage)
				end)
				if place(stage) >= 8 then
					shine.sparkles(panel.root, { count = if place(stage) == 11 then 5 else 2, color = color, size = if compact then 9 else 15 })
				end
				if place(stage) >= 10 then
					shine.glint(panel.root, { every = 5, delay = i, strength = 0.35, zIndex = 6 })
				end
			end
			Tooltip.attach(tile, function()
				return if last then tipOf(stage, last) else nil
			end, { side = if column < 3 then "right" else "left" })
			tile.Activated:Connect(function()
				Ui.onPress()
				if Rewards.isReady(stage, (clockOf(last)), last.rewards.claimed) then
					start(stage)
				else
					Anim.shake(body)
					Fx.play("news_no")
				end
			end)
			table.insert(arriving, body)
		end
		Anim.stagger(arriving, { from = 0.6 })
	end

	-- premium ---------------------------------------------------------------------------------------------
	local function premium(state: any)
		local member = state.store.member
		local high = if compact then 62 else 108
		local block = if compact then 2 else 3
		local banner = BookParts.panel({ Name = "Member", Size = UDim2.fromOffset(wide, high), Parent = page }, COLORS.premium, COLORS.premium:Lerp(C.ink, if member then 0.55 else 0.78), if compact then 5 else 8, block)
		Theme.glow(banner.root, COLORS.premium, if compact then 12 else 22, if member then 0.3 else 0.65)
		local art = high - (if compact then 16 else 26)
		local gem = Icons.new("gem", art, banner.root)
		gem.AnchorPoint, gem.Position, gem.ZIndex = Vector2.new(0.5, 0.5), UDim2.new(0, art / 2 + (if compact then 10 else 20), 0.5, -2), 3
		if member then
			Anim.breathe(gem, 1.1, 1.6)
			shine.chase(banner.root, wide, high, { count = 4, color = COLORS.premium, block = if compact then 3 else 5 })
		end
		shine.glint(banner.root, { every = 4, strength = 0.4, zIndex = 6 })
		shine.sparkles(banner.root, { count = if member then 9 else 4, color = COLORS.premium, size = if compact then 12 else 20 })
		local x = art + (if compact then 22 else 42)
		local said = Ui.text({ Name = "Status", Position = UDim2.fromOffset(x, if compact then 7 else 14), Size = UDim2.new(1, -x - 150, 0, if compact then 22 else 38), TextSize = if compact then 19 else 33,
			TextColor3 = if member then C.text else COLORS.premium:Lerp(C.text, 0.5), TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, Text = if member then "You're a member. Thank you!" else "Not a member yet", ZIndex = 4, Parent = banner.root })
		Theme.outline(said, nil, 0.1)
		RewardParts.note(banner.root, x, if compact then 31 else 54, wide - x - (if compact then 110 else 190), if compact then 26 else 44, if compact then 12 else 18,
			if member then `Your perks are {Rich.paint("on", C.green)}. They work with {Rich.paint("Roblox Plus", C.blue)} and with the older {Rich.paint("Premium", C.gold)}.`
				else `These turn on by themselves with {Rich.paint("Roblox Plus", C.blue)} or the older {Rich.paint("Premium", C.gold)}. You get those from Roblox, not here.`)
		local holder = Ui.clear({ Position = UDim2.new(1, if compact then -100 else -170, 0.5, if compact then -11 else -17), Size = UDim2.fromOffset(150, 34), ZIndex = 4, Parent = banner.root })
		Tag.new(holder, if member then { tag = "premium", text = "Active", theme = "premium" } else { tag = "soon", text = "Locked", color = Theme.Faces.grey[1] }, if compact then 11 else 18)

		local w = (wide - gap * 3) / 4
		local fast, slow = Rules.ticketEvery(Economy, true, state), Rules.ticketEvery(Economy, false, state)
		local on = if member then { tag = "team", text = "On", icon = "check" } else { tag = "premium", text = "Members", theme = "premium", icon = "lock" }
		local later = { tag = "soon", text = if compact then "When it opens" else "When the shop opens" }
		local cards = {
			{ id = "Tickets", icon = "ticket", title = if compact then "Fast Tickets" else "Faster Tickets", color = C.pink, big = `x{math.floor(slow / fast * 10 + 0.5) / 10}`, tag = on,
				note = `A claw ticket every {Rich.paint(RewardParts.clock(fast), C.green)} of play, not every {Rich.paint(RewardParts.clock(slow), C.gold)}.` },
			{ id = "Shop", icon = "deal", title = if compact then "Shop Prices" else "Lower Shop Prices", color = C.gold, big = "-10%", tag = if Store.Open then { tag = "premium", text = "Roblox Plus", theme = "premium" } else later,
				note = if compact
					then `{Rich.paint("10% off", C.green)} everything with {Rich.paint("Roblox Plus", C.blue)}, {Rich.paint("20%", C.green)} from month 3.`
					else `With {Rich.paint("Roblox Plus", C.blue)}, Roblox takes {Rich.paint("10% off", C.green)} the whole Robux shop, and {Rich.paint("20%", C.green)} from the third month.` },
			{ id = "Label", icon = "gem", title = if compact then "Your Label" else "Premium Label", color = COLORS.premium, tag = on,
				note = "By your name: over your head, in the player list and on your card." },
			{ id = "Soon", icon = "gift", title = if compact then "Coming Soon" else "More to Come", color = Theme.Faces.violet[1], tag = { tag = "soon", text = "Coming soon" },
				note = "More member rewards are being built. They will show up right here." },
		} :: { any }
		local arriving = {}
		for i, info in cards do
			local card = RewardParts.card(page, "Perk_" .. info.id, (i - 1) * (w + gap), high + gap, w, tall - high - gap, { color = info.color, title = info.title, icon = info.icon, compact = compact })
			local inner = w - (if compact then 20 else 40)
			local show = if compact then 84 else 150
			local display = Ui.clear({ Name = "Show", Size = UDim2.fromOffset(inner, show), ZIndex = 2, Parent = card.body })
			if Art.ready("burst") then
				Art.new("burst", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(inner + 10, show), ScaleType = Enum.ScaleType.Crop, ImageColor3 = info.color, ImageTransparency = 0.6, Parent = display })
			end
			if info.id == "Label" then
				-- the label itself, as others see it
				local row = Ui.clear({ Position = UDim2.fromScale(0, if compact then 0.5 else 0.42), Size = UDim2.fromScale(1, 0), ZIndex = 3, Parent = display })
				Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, if compact then 2 else 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = row })
				local me = Ui.text({ Size = UDim2.fromOffset(inner, if compact then 16 else 30), TextSize = if compact then 14 else 24, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = 1,
					Text = game:GetService("Players").LocalPlayer.DisplayName or "", Parent = row })
				Theme.outline(me, nil, 0.12)
				Tag.new(row, { tag = "premium", text = "Premium", theme = "premium" }, if compact then 13 else 24).LayoutOrder = 2
			else
				local size = if compact then 50 else 92
				local picture = Icons.new(info.icon, size, display)
				picture.AnchorPoint, picture.Position, picture.ZIndex = Vector2.new(0.5, 0.5), UDim2.new(if info.big then 0.25 else 0.5, 0, 0.5, 0), 3
				if info.id == "Soon" then
					Anim.sway(picture, 6, 2.4)
				end
				if info.big then
					local big = Ui.text({ Name = "Big", Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0.5, 1), FontFace = Theme.Fonts.value, TextSize = if compact then 27 else 44, TextColor3 = info.color:Lerp(C.text, 0.5),
						TextWrapped = false, Text = info.big, ZIndex = 4, Parent = display })
					Theme.outline(big, nil, 0.1)
				end
			end
			shine.sparkles(display, { count = 3, color = info.color, size = if compact then 11 else 18 })
			shine.glint(card.root, { every = 6, delay = i * 0.5, strength = 0.3, zIndex = 6 })
			RewardParts.note(card.body, 0, show + (if compact then 3 else 8), inner, if compact then 58 else 78, if compact then 11.5 else 17, info.note, true)
			local foot = Ui.clear({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, if compact then 23 else 32), Parent = card.body })
			Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Bottom, Parent = foot })
			Tag.new(foot, info.tag, if compact then 10 else 16)
			table.insert(arriving, card.root)
		end
		Anim.stagger(arriving, { from = 0.8 })
	end

	-- friends ---------------------------------------------------------------------------------------------
	local function friends(state: any)
		local r = state.rewards
		local rules = Rewards.Friends
		local left = math.floor((wide - gap) / 2)
		local here = RewardParts.card(page, "Here", 0, 0, left, tall, { color = COLORS.friends, title = "Smash Together", kicker = "While friends are here", icon = "friends", compact = compact })
		local inner = left - (if compact then 20 else 40)
		local high = tall - here.head - (if compact then 20 else 40)
		-- a seat for each friend that counts
		local space = if compact then 8 else 14
		local seat, seatHigh = (inner - space * (rules.most - 1)) / rules.most, if compact then 92 else 176
		for i = 1, rules.most do
			local friend = r.friends[i]
			local tile, body = Anim.tile({ Name = "Seat_" .. i, Position = UDim2.fromOffset((i - 1) * (seat + space), 0), Size = UDim2.fromOffset(seat, seatHigh), ZIndex = 3, Parent = here.body }, { hover = 1.05, press = 0.95 })
			body.BackgroundTransparency = 1
			local panel = BookParts.panel({ Size = UDim2.fromScale(1, 1), Parent = body }, if friend then C.green else C.edge, if friend then C.well:Lerp(C.green, 0.3) else C.well, if compact then 4 else 6, if compact then 2 else 3)
			local art = seatHigh - (if compact then 42 else 74)
			if friend then
				-- a drawn pair stands in until the face has loaded
				local stand = Icons.new("friends", art - 8, panel.root)
				stand.AnchorPoint, stand.Position, stand.ZIndex = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, if compact then 10 else 16), 2
				local head = Ui.make("ImageLabel", { Name = "Head", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if compact then 6 else 12), Size = UDim2.fromOffset(art, art),
					Image = if friend.id > 0 then `rbxthumb://type=AvatarHeadShot&id={friend.id}&w=150&h=150` else "", ZIndex = 3, Parent = panel.root })
				Ui.round(6, head)
				local function loaded()
					stand.Visible = not head.IsLoaded
				end
				head:GetPropertyChangedSignal("IsLoaded"):Connect(loaded)
				loaded()
				shine.sparkles(panel.root, { count = 2, color = C.green, size = if compact then 10 else 16 })
			else
				local plus = Icons.new("plus", math.floor(art * 0.7), panel.root)
				plus.AnchorPoint, plus.Position, plus.ZIndex = Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 0, art / 2 + (if compact then 8 else 14)), 3
				Anim.breathe(plus, 1.08, 1.8)
				tile.Activated:Connect(function()
					Ui.onPress()
					invite()
				end)
			end
			local name = Ui.text({ Name = "Name", Position = UDim2.fromOffset(6, seatHigh - (if compact then 34 else 58)), Size = UDim2.new(1, -12, 0, if compact then 14 else 22), TextSize = if compact then 12 else 18, TextWrapped = false,
				TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = if friend then C.text else C.muted, Text = if friend then friend.name else "Invite", ZIndex = 3, Parent = panel.root })
			Theme.outline(name, nil, 0.12)
			local worth = Ui.text({ Name = "Worth", Position = UDim2.fromOffset(6, seatHigh - (if compact then 21 else 36)), Size = UDim2.new(1, -12, 0, if compact then 13 else 22), FontFace = Theme.Fonts.value, TextSize = if compact then 12 else 19,
				TextColor3 = if friend then C.green else C.muted, TextWrapped = false, Text = `+{math.floor(rules.sales * 100 + 0.5)}%`, ZIndex = 3, Parent = panel.root })
			Theme.outline(worth, nil, 0.12)
		end
		local bonus = Rewards.friendBonus(#r.friends)
		local lines = RewardParts.rows(here.body, 0, seatHigh + (if compact then 8 else 16), inner, 1, compact, COLORS.friends)
		lines[1].write({ icon = "coin", name = "Your sales pay", value = `+{math.floor(bonus * 100 + 0.5)}%`, color = if bonus > 0 then C.green else C.muted })
		RewardParts.note(here.body, 0, seatHigh + (if compact then 34 else 64), inner, if compact then 34 else 70, if compact then 12 else 18,
			`Each friend on your server adds {Rich.paint(`+{math.floor(rules.sales * 100 + 0.5)}%`, C.green)} to every sale, for up to {rules.most} friends. Both of you get it.`)
		local press = if compact then 46 else 70
		local ask = Ui.button({ parent = here.body, face = "lime", text = "INVITE FRIENDS", icon = "friends", size = UDim2.fromOffset(inner, press), position = UDim2.fromOffset(0, high - press), textSize = if compact then 20 else 32 }, invite)
		ask.root.Name, ask.root.ZIndex = "InviteFriends", 4
		shine.glint(ask.body, { every = 3.5 })

		local gifts = RewardParts.card(page, "Bring", left + gap, 0, wide - left - gap, tall, { color = COLORS.home, title = "Bring Someone New", kicker = "You both get this", icon = "gift", compact = compact })
		local room = wide - left - gap - (if compact then 20 else 40)
		local prizes = Rewards.rows(rules.invite, state.tier)
		local prizeWide, prizeHigh = (room - space * (#prizes - 1)) / #prizes, if compact then 44 else 78
		for i, row in prizes do
			local prize = RewardParts.prize(gifts.body, (i - 1) * (prizeWide + space), 0, prizeWide, prizeHigh, RewardParts.words(row), compact)
			shine.glint(prize, { every = 4, delay = i * 0.4 })
		end
		local y = prizeHigh + (if compact then 7 else 16)
		for i, text in {
			"Invite a friend who has never played Smash a Toy.",
			`They join through your invite and play {Rich.paint(`{rules.after / 60} minutes`, C.gold)}.`,
			"You both get the gift once you're on the same server.",
		} do
			local tallRow = if compact then 23 else 44
			local size = if compact then 19 else 34
			local spot = y + (i - 1) * tallRow
			local dot = Pixel.box({ Position = UDim2.fromOffset(0, spot), Size = UDim2.fromOffset(size, size), ZIndex = 3, Parent = gifts.body }, COLORS.home:Lerp(C.ink, 0.25), if compact then 2 else 3)
			local number = Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.value, TextSize = if compact then 11 else 20, Text = tostring(i), ZIndex = 4, Parent = dot })
			Theme.outline(number, nil, 0.12)
			local words = RewardParts.note(gifts.body, size + (if compact then 7 else 12), spot, room - size - 12, size, if compact then 11.5 else 18, text)
			words.TextYAlignment = Enum.TextYAlignment.Center
		end
		-- a stamp for each friend brought
		local stamps = if compact then 34 else 62
		local foot = high - stamps
		local label = Ui.text({ Name = "Brought", Position = UDim2.fromOffset(0, foot - (if compact then 18 else 34)), Size = UDim2.fromOffset(room, if compact then 16 else 28), FontFace = Theme.Fonts.button, TextSize = if compact then 14 else 22,
			TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, Text = `FRIENDS BROUGHT {r.brought} OF {rules.invites}`, ZIndex = 3, Parent = gifts.body })
		Theme.outline(label, nil, 0.12)
		local stampWide = (room - space * (rules.invites - 1)) / rules.invites
		for i = 1, rules.invites do
			local got = i <= r.brought
			local stamp = BookParts.panel({ Name = "Stamp_" .. i, Position = UDim2.fromOffset((i - 1) * (stampWide + space), foot), Size = UDim2.fromOffset(stampWide, stamps), ZIndex = 3, Parent = gifts.body },
				if got then COLORS.home else C.edge, if got then C.well:Lerp(COLORS.home, 0.35) else C.well, if compact then 3 else 5, if compact then 2 else 3)
			local size = stamps - (if compact then 12 else 22)
			local mark = Icons.new(if got then "check" else "gift", size, stamp.root)
			mark.AnchorPoint, mark.Position, mark.ZIndex = Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 0.5, -2), 3
			if not got and mark:IsA("ImageLabel") then
				mark.ImageColor3, mark.ImageTransparency = Color3.fromRGB(110, 100, 150), 0.25
			end
		end
		Anim.stagger({ here.root, gifts.root }, { from = 0.9 })
	end

	local BUILD: { [string]: (any) -> () } = { home = home, timed = timed, premium = premium, friends = friends }

	local function beat()
		if last and last.rewards then
			local now, played = clockOf(last)
			for _, step in beats do
				step(now, played)
			end
		end
	end

	local changed = Panels.changes()
	draw = function(state: any)
		if not state or not state.rewards then
			return
		end
		last = state
		Ui.setCoins(coins, state.coins)
		local due = if state.rewards.daily and state.rewards.daily.ready then 1 else 0
		local waits = state.rewards.ready - due
		timedBadge(if waits > 0 then tostring(waits) else nil)
		dailyBadge(if due > 0 then "1" else nil)
		-- not while a chest is being opened over it
		if (scene and scene.root.Parent) or not changed("page", shown, RewardsWindow.shownBy(state)) then
			return
		end
		table.clear(beats)
		page:ClearAllChildren()
		local canvas = Ui.clear({ Name = "Shine", Size = UDim2.fromScale(1, 1), Parent = page })
		shine = Shine.group(canvas)
		for _, info in PAGES do
			tabs[info.id].setFace(if info.id == shown then info.face else "grey")
		end
		BUILD[shown](state)
		beat()
	end
	go = function(id: string)
		if id ~= shown then
			shown = id
			Tooltip.hide()
			if last then
				draw(last)
			end
		end
	end

	local since = 0
	local ticking = RunService.RenderStepped:Connect(function(dt: number)
		since += dt
		if since >= BEAT then
			since = 0
			beat()
		end
	end)
	window.Destroying:Connect(function()
		ticking:Disconnect()
		scene = nil
	end)
	return { name = "rewards", root = window, draw = draw, notices = kit.notices(compact, 0) }
end

return RewardsWindow
