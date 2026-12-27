-- PROGRESS: the whole road through the game on one screen (shared/Road). The same bar as over the
-- guide card, a card for each claw rarity with where you stand, rebirth, the rarities past Divine, and
-- everything else that fills up. It opens from the title screen and from that bar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Prestige = require(Shared:WaitForChild("Prestige"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Road = require(Shared:WaitForChild("Road"))

local Controls = require(script.Parent.Controls)
local Amount = require(script.Parent.Amount)
local Anim = require(script.Parent.Anim)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local RoadBar = require(script.Parent.RoadBar)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local Numbers = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Numbers"))
local C = Theme.Colors

local RoadWindow = {}

-- where each count's card leads
local LEADS: { [string]: { any } } = {
	toys = { "book" },
	weapons = { "upgrades", { tab = "tools" } },
	bags = { "upgrades", { tab = "gear", item = "bag" } },
	arcade = { "upgrades", { tab = "arcade" } },
}

local function colorOf(rarity: string): Color3
	local trim = Rarity.Info[rarity].trim
	return Color3.fromRGB(trim[1], trim[2], trim[3])
end

local function word(parent: Instance, name: string, y: number, height: number, size: number, color: Color3?): TextLabel
	local label = Ui.text({ Name = name, Position = UDim2.fromOffset(2, y), Size = UDim2.new(1, -4, 0, height),
		FontFace = Theme.Fonts.button, TextSize = size, TextColor3 = color or C.cream, TextScaled = true, ZIndex = 4, Parent = parent })
	Ui.make("UITextSizeConstraint", { MaxTextSize = size, Parent = label })
	Theme.outline(label, nil, 0.14)
	return label
end

local function picture(parent: Instance, name: string, size: number, x: UDim, y: number): GuiObject
	local icon = Icons.new(name, size, parent)
	icon.AnchorPoint, icon.Position, icon.ZIndex = Vector2.new(0.5, 0.5), UDim2.new(x.Scale, x.Offset, 0, y), 3
	return icon
end

function RoadWindow.panel(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	local function pick(phone: number, else_: number): number
		return if compact then phone else else_
	end
	local rim = Theme.Faces.lime[1]
	local window, header = Panels.kit.frame(parent, compact, rim, "PROGRESS", pick(220, 380))
	local close = pick(50, 58)
	local shut = Ui.button({ parent = header, face = "red", text = "X", size = UDim2.fromOffset(close, close), anchor = Vector2.new(1, 0),
		position = UDim2.fromScale(1, 0), textSize = pick(24, 32) }, actions.close)
	Controls.badge(shut, "back", { press = actions.close, corner = "bottomLeft", scale = 0.85 })
	shut.root.Name = "Close"

	local pad, top = pick(16, 28), pick(64, 100)
	local width, height = pick(804, 1120) - pad * 2, pick(350, 620) - top - pad
	local page = Ui.clear({ Name = "Page", Position = UDim2.fromOffset(pad, top), Size = UDim2.fromOffset(width, height), Parent = window })

	local barHeight = pick(46, 62)
	local bar = RoadBar.new(page, UDim2.fromOffset(0, pick(2, 4)), width, barHeight)

	local countHeight = pick(58, 100)
	local stationTop = barHeight + pick(12, 24)
	local stationHeight = height - stationTop - countHeight - pick(8, 18)
	local gap = pick(5, 8)
	local artSize = pick(46, 84)
	local nameSize = pick(14, 22)

	local stations = {}
	for i, rarity in Rarity.Order do
		local card, setRim = Ui.card({ Name = "Station_" .. rarity, ZIndex = 2, Parent = page }, C.edge)
		local you = word(card, "You", 6, pick(16, 24), pick(15, 22), Theme.Faces.yellow[1])
		you.Text = "YOU"
		local icon = picture(card, "shard_" .. string.lower(rarity), artSize, UDim.new(0.5, 0), stationHeight * 0.34)
		local name = word(card, "Rarity", math.floor(stationHeight * 0.55), pick(16, 28), nameSize, colorOf(rarity):Lerp(C.text, 0.45))
		name.Text = string.upper(rarity)
		local note = word(card, "Note", math.floor(stationHeight * 0.66), pick(14, 24), pick(13, 19), C.soft)
		local pips = {}
		for stage = 1, Road.Stages do
			pips[stage] = Ui.box({ Name = "Stage" .. stage, AnchorPoint = Vector2.new(0.5, 0), ZIndex = 4,
				Position = UDim2.new(0.5, (stage - 2) * pick(18, 30), 0, math.floor(stationHeight * 0.8)),
				Size = UDim2.fromOffset(pick(15, 24), pick(9, 15)), BackgroundColor3 = C.well, Parent = card }, 2)
		end
		local check = picture(card, "check", pick(22, 36), UDim.new(1, -pick(12, 18)), pick(12, 18))
		check.ZIndex = 6
		stations[i] = { card = card, rim = setRim, icon = icon, you = you, note = note, pips = pips, check = check, rarity = rarity }
	end

	local gold = Theme.Faces.yellow[1]
	local goal = Ui.card({ Name = "Station_Rebirth", ZIndex = 2, Parent = page }, gold)
	local star = picture(goal, "star", artSize + pick(8, 14), UDim.new(0.5, 0), stationHeight * 0.3)
	local goalName = word(goal, "Rarity", math.floor(stationHeight * 0.55), pick(16, 28), nameSize, gold)
	-- the card is the way to the rebirth window, which says what is missing or does it
	local go = Ui.make("TextButton", { Name = "GoRebirth", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 10, Parent = goal })
	go.Activated:Connect(function()
		Ui.onPress()
		actions.open("rebirth")
	end)
	local goalNote = word(goal, "Note", math.floor(stationHeight * 0.67), pick(14, 24), pick(13, 19))
	goalNote.Text = "+25% SALES"
	local goalHolder = Ui.clear({ Position = UDim2.new(0, pick(8, 12), 0, math.floor(stationHeight * 0.79)),
		Size = UDim2.new(1, -pick(16, 24), 0, pick(16, 26)), ZIndex = 3, Parent = goal })
	local _, setGoal = Ui.bar(goalHolder, UDim2.new(), UDim2.fromScale(1, 1), "yellow")
	local goalCount = word(goalHolder, "Earned", 0, pick(16, 26), pick(13, 18))
	goalCount.ZIndex = 8

	-- the rarities past Divine: dim until one of theirs has been won
	local violet = Theme.Faces.violet[1]
	local more = Ui.card({ Name = "Beyond", ZIndex = 2, Parent = page }, violet)
	local gems = {}
	local gem = pick(22, 36)
	for i, rarity in Rarity.Beyond do
		local column, row = (i - 1) % 2, (i - 1) // 2
		local holder = Ui.clear({ Name = "Gem_" .. rarity, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(gem, gem),
			Position = UDim2.new(0.5, (column * 2 - 1) * gem * 0.6, 0, pick(20, 34) + row * (gem + pick(3, 8))), ZIndex = 3, Parent = more })
		Icons.new(("shard_" .. string.lower(rarity)), gem, holder)
		local shade = Ui.box({ Name = "Shade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.well, BackgroundTransparency = 0.45,
			ZIndex = 5, Parent = holder }, 4)
		gems[i] = shade
	end
	local moreName = word(more, "Rarity", math.floor(stationHeight * 0.82), pick(16, 28), pick(14, 22), violet)
	moreName.Text = "8 MORE"

	local counts = {}
	local countWidth = math.floor((width - gap * 3) / 4)
	for i = 1, 4 do
		local tile, body = Anim.tile({ Name = "Count" .. i, Position = UDim2.fromOffset((i - 1) * (countWidth + gap), height - countHeight),
			Size = UDim2.fromOffset(countWidth, countHeight), ZIndex = 2, Parent = page }, { hover = 1.03, press = 0.97 })
		body.BackgroundTransparency = 1
		Ui.card({ Size = UDim2.fromScale(1, 1), Parent = body }, C.edge)
		local art = pick(36, 62)
		local holder = Ui.clear({ Position = UDim2.new(0, pick(8, 14), 0.5, -art / 2), Size = UDim2.fromOffset(art, art), ZIndex = 3, Parent = body })
		local label = Ui.text({ Name = "Label", Position = UDim2.fromOffset(art + pick(14, 24), pick(7, 14)),
			Size = UDim2.new(1, -art - pick(22, 38), 0, pick(20, 34)), FontFace = Theme.Fonts.button, TextSize = pick(15, 26),
			TextColor3 = C.cream, TextWrapped = false, ZIndex = 4, Parent = body })
		local track = Ui.clear({ Position = UDim2.new(0, art + pick(14, 24), 1, -pick(22, 38)),
			Size = UDim2.new(1, -art - pick(24, 40), 0, pick(14, 22)), ZIndex = 3, Parent = body })
		local _, set = Ui.bar(track, UDim2.new(), UDim2.fromScale(1, 1), "lime")
		local counter = { holder = holder, label = label, set = set, id = "" }
		tile.Activated:Connect(function()
			local lead = LEADS[counter.id]
			if lead then
				actions.open(lead[1], lead[2])
			end
		end)
		counts[i] = counter
	end

	local function draw(s: any)
		if not s then
			return
		end
		local road = Road.of(s)
		bar.draw(road)

		-- where you are is wider; the rest share what is left
		local units = 1.55 + 1.3 + 0.95 -- you, rebirth, and the ones past Divine
		units += #Rarity.Order - 1
		local unit = (width - gap * (#Rarity.Order + 1)) / units
		local x = 0
		local function place(card: Frame, wide: number, rise: number)
			card.Position = UDim2.fromOffset(x, stationTop - rise)
			card.Size = UDim2.fromOffset(wide, stationHeight + rise * 2)
			x += wide + gap
		end
		for i, station in stations do
			local step = road.steps[i]
			local here = step.at == "here"
			place(station.card, math.floor(unit * (if here then 1.55 else 1)), if here then pick(4, 8) else 0)
			station.rim(if step.at == "later" then C.edge else colorOf(station.rarity))
			station.you.Visible = here
			station.check.Visible = step.at == "done"
			local found, all = 0, 0
			local tier = s.tiers and s.tiers[i]
			for _, toy in if tier then tier.toys else {} do
				all += 1
				found += if toy.won > 0 then 1 else 0
			end
			station.note.Text = `{found}/{all} TOYS`
			for stage, pip in station.pips do
				pip.BackgroundColor3 = if stage <= step.fill * Road.Stages + 0.001 then Theme.Faces.lime[1] else C.well
			end
		end
		place(goal, math.floor(unit * 1.3), 0)
		place(more, width - x, 0)
		-- the bar is only the coins: a full one must not promise a rebirth the machine is not yet up to
		goalNote.Text = if s.tier < Prestige.Tier then `NEEDS {string.upper(Rarity.Order[Prestige.Tier])}` else "+25% SALES"
		goalNote.TextColor3 = if s.tier < Prestige.Tier then Theme.Faces.yellow[1] else C.text
		goalName.Text = if road.rebirth.number > 1 then `REBIRTH {road.rebirth.number}` else "REBIRTH"
		setGoal(road.rebirth.fill)
		goalCount.Text = `{Numbers.short(road.rebirth.earned)} / {Numbers.short(road.rebirth.want, true)}`
		if road.rebirth.ready then
			Anim.breathe(star, 1.12, 0.9)
		else
			Anim.stop(star)
		end

		for i, shade in gems do
			local won = false
			local tier = s.beyond and s.beyond[i]
			for _, toy in if tier then tier.toys else {} do
				won = won or (toy.won or 0) > 0
			end
			shade.Visible = not won
		end

		for i, count in Road.counts(s) do
			local card = counts[i]
			if card.id ~= count.id then
				card.id = count.id
				card.holder:ClearAllChildren()
				Icons.new(count.icon, card.holder.Size.X.Offset, card.holder)
			end
			card.label.Text = `{count.name}  {count.have}/{count.of}`
			card.set(count.have / math.max(1, count.of))
		end
	end

	return { name = "progress", root = window, draw = draw }
end

return RoadWindow
