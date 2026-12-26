-- The WORKERS window: the four at work along the top, everyone else on the bench under them, and on the
-- right the one that is picked: what they can do, their job and weapon, and the buttons that level them
-- up, put them to work or let them go. The ROLL button leads to the Worker Chute's menu.
-- It only draws the server's state; buttons send requests. A worker's tile is made once and then updated,
-- because the state changes many times a second while they earn.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Builds = require(Shared:WaitForChild("Builds"))
local Economy = require(Shared:WaitForChild("Economy"))
local Tools = require(Shared:WaitForChild("Tools"))
local WorkerJobs = require(Shared:WaitForChild("WorkerJobs"))
local Workers = require(Shared:WaitForChild("Workers"))

local Anim = require(script.Parent.Anim)
local BuyButton = require(script.Parent.BuyButton)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)
local WorkerCard = require(script.Parent.WorkerCard)
local C = Theme.Colors

local WorkersWindow = {}

local picked: string? = nil -- stays while the window is closed

local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right

-- One worker's tile: portrait, level, stars and the icon of their job. Returns what updates it.
local function newTile(parent: Instance, uid: string, worker: Workers.Record, art: number, pick: () -> ()): (Workers.Record, boolean, boolean) -> ()
	local button, body = Anim.tile({ Name = "Worker_" .. uid, Size = UDim2.fromScale(1, 1), Parent = parent }, { hover = 1.05 })
	local color = WorkerCard.color(worker.kind)
	Ui.round(9, body)
	body.BackgroundColor3 = C.text
	local shade = Ui.make("UIGradient", { Rotation = 90, Parent = body })
	local rim = Ui.rim(body, color)
	local small = art < 80
	local portrait = WorkerCard.portrait(body, worker, false)
	portrait.Position, portrait.Size = UDim2.fromOffset(2, 2), UDim2.new(1, -4, 1, if small then -16 else -24)
	local level = Ui.text({ Name = "Level", Position = UDim2.fromOffset(if small then 5 else 8, if small then 2 else 4), Size = UDim2.new(1, -10, 0, if small then 13 else 20),
		FontFace = Theme.Fonts.value, TextSize = if small then 11 else 16, TextWrapped = false, TextXAlignment = LEFT, TextColor3 = C.cream, ZIndex = 3, Parent = body })
	Theme.outline(level, nil, 0.16)
	WorkerCard.stars(body, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, if small then -3 else -5), Size = UDim2.new(1, 0, 0, if small then 11 else 18), ZIndex = 3 },
		if small then 10 else 16, worker.stars, true)
	if worker.trait then
		-- a corner in the trait's color
		local trait = Workers.trait(worker.trait)
		if trait then
			local gem = Icons.new("shiny", if small then 16 else 26, body)
			gem.AnchorPoint, gem.Position, gem.ZIndex = Vector2.new(1, 0), UDim2.new(1, -3, 0, 3), 3
			;(gem :: any).ImageColor3 = WorkerCard.rgb(trait.color)
		end
	end
	local badge = Ui.clear({ Name = "Badge", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -3, 1, if small then -15 else -24),
		Size = UDim2.fromOffset(if small then 18 else 30, if small then 18 else 30), ZIndex = 3, Parent = body })
	local latest, busy = worker, false
	Tooltip.attach(button, function()
		return WorkerCard.tip(latest, busy)
	end)
	button.Activated:Connect(function()
		Ui.onPress()
		pick()
	end)
	local changed = Panels.changes()
	return function(now, on, working)
		latest, busy = now, working
		level.Text = `LV{now.level}`
		if changed("face", on) then
			rim(if on then C.text else color)
			shade.Color = ColorSequence.new(color:Lerp(C.window, if on then 0.2 else 0.5), C.card)
		end
		local job = if working then WorkerJobs.of(now) else nil
		local icon = if job then job.icon elseif now.locked then "lock" else ""
		if changed("badge", icon) then
			badge:ClearAllChildren()
			if icon ~= "" then
				Icons.new(icon, badge.Size.X.Offset, badge)
			end
		end
	end
end

function WorkersWindow.panel(parent: Instance, compact: boolean, actions: Panels.Actions, start: string?): Panels.Panel
	picked = start or picked
	local kit = Panels.kit
	local function pickSize<T>(phone: T, wide: T): T
		return if compact then phone else wide
	end
	local window, header = kit.frame(parent, compact, C.blue, "WORKERS", pickSize(180, 300))
	local coins = kit.closeAndCoins(header, compact, actions.close)
	local pad, top = pickSize(16, 28), pickSize(64, 100)
	local inner, tall = pickSize(804, 1120) - pad * 2, pickSize(350, 620) - top - pad
	local right, gap = pickSize(300, 404), pickSize(12, 20)
	local left = inner - right - gap

	local last: any = nil
	local draw: (any) -> ()
	local changed = Panels.changes()

	-- the way to more of them: small beside the title, and with nobody hired yet, filling the empty card's place
	local function rollTip(button: Ui.Button)
		button.root.Name = "Roll"
		Tooltip.attach(button.root, function()
			return { title = "Worker tickets", icon = "worker_ticket", face = "lime", count = tostring(last and last.workerTickets or 0),
				text = "Every ticket is one ride down the Worker Chute, and a new worker at the bottom. Toys and Cores you smash drop them at random." }
		end)
	end
	local function toChute()
		actions.open("chute")
	end
	local roll = Ui.button({ parent = header, face = "lime", text = "ROLL", icon = "worker_ticket", size = UDim2.fromOffset(pickSize(150, 236), pickSize(44, 58)),
		position = UDim2.fromOffset(pickSize(190, 316), 0), textSize = pickSize(19, 28) }, toChute)
	rollTip(roll)
	local supplies = Ui.button({ parent = header, face = "cyan", text = "SUPPLIES", icon = "ticket", size = UDim2.fromOffset(pickSize(150, 236), pickSize(44, 58)),
		position = UDim2.fromOffset(pickSize(348, 566), 0), textSize = pickSize(17, 26), glow = false }, function()
		actions.open("items", { tab = "supplies", item = "worker", back = "workers" })
	end)
	supplies.root.Name = "Supplies"
	Tooltip.attach(supplies.root, function()
		return { title = "Supplies", icon = "ticket", face = "cyan", text = "Buy tickets, capsules and fuses for coins, so your workers never run out." }
	end)
	local bigRoll = Ui.button({ parent = window, face = "lime", text = "ROLL", size = UDim2.fromOffset(right, tall),
		position = UDim2.fromOffset(pad + left + gap, top), textSize = pickSize(46, 76) }, toChute)
	rollTip(bigRoll)
	-- the ticket over the words
	local words0 = bigRoll.label
	words0.AnchorPoint, words0.Position, words0.Size = Vector2.new(0, 0.5), UDim2.fromScale(0, 0.7), UDim2.new(1, 0, 0, pickSize(60, 100))
	local ticket = Icons.new("worker_ticket", pickSize(130, 230), words0.Parent :: Instance)
	ticket.AnchorPoint, ticket.Position, ticket.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.38), 2

	-- at work -------------------------------------------------------------------------------
	local slotHigh = pickSize(82, 150)
	local slotGap = pickSize(7, 12)
	local slotWide = (left - slotGap * (Workers.Slots - 1)) / Workers.Slots
	local slots: { any } = {}
	for i = 1, Workers.Slots do
		local holder = Ui.clear({ Name = "Slot" .. i, Position = UDim2.fromOffset((i - 1) * (slotWide + slotGap) + pad, top), Size = UDim2.fromOffset(slotWide, slotHigh), Parent = window })
		local empty = Ui.box({ Name = "Empty", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.well, Parent = holder }, 9)
		Ui.rim(empty, C.edge)
		local plus = Icons.new("friends", pickSize(30, 54), empty)
		plus.AnchorPoint, plus.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.4)
		;(plus :: any).ImageColor3 = Color3.fromRGB(92, 82, 142)
		local word = Ui.text({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 0.95), Size = UDim2.fromScale(1, 0.24), FontFace = Theme.Fonts.button,
			TextSize = pickSize(11, 16), TextColor3 = C.muted, TextWrapped = false, Text = "FREE SPOT", Parent = empty })
		slots[i] = { holder = holder, empty = empty, word = word, plus = plus }
	end

	-- the bench -----------------------------------------------------------------------------
	local barAt, barHigh = top + slotHigh + pickSize(6, 14), pickSize(34, 50)
	local bench = Ui.text({ Name = "Count", Position = UDim2.fromOffset(pad + 2, barAt), Size = UDim2.fromOffset(pickSize(150, 230), barHigh), FontFace = Theme.Fonts.heading,
		TextSize = pickSize(16, 26), TextXAlignment = LEFT, TextWrapped = false, Parent = window })
	local best = Ui.button({ parent = window, face = "yellow", text = "BEST TEAM", icon = "trophy", size = UDim2.fromOffset(pickSize(112, 164), barHigh),
		anchor = Vector2.new(1, 0), position = UDim2.fromOffset(pad + left, barAt), textSize = pickSize(15, 22), glow = false }, function()
		actions.send("workersBest")
	end)
	best.root.Name = "Best"
	Tooltip.attach(best.root, function()
		return { title = "Best four", icon = "trophy", face = "yellow", text = "Puts your four strongest workers to work." }
	end)
	local room = Ui.button({ parent = window, face = "cyan", text = "+5 ROOM", icon = "expand", size = UDim2.fromOffset(pickSize(122, 186), barHigh),
		anchor = Vector2.new(1, 0), position = UDim2.fromOffset(pad + left - pickSize(118, 176), barAt), textSize = pickSize(15, 22), glow = false }, function()
		local cost = Workers.roomCost(last)
		if not cost then
			return
		elseif last.coins >= cost then
			actions.send("workerRoom")
		else
			actions.warn("You still need", { kind = "broke", amount = math.ceil(cost - last.coins) })
		end
	end)
	room.root.Name = "Room"
	Tooltip.attach(room.root, function()
		local cost = Workers.roomCost(last)
		return { title = "More room", icon = "expand", face = "cyan", text = "Keep more workers at once.",
			rows = { { icon = "friends", name = "Room now", value = tostring(Workers.room(last)) },
				if cost then { icon = "coin", name = "Price", value = Ui.number(cost), color = if last.coins >= cost then C.green else C.red } else { icon = "trophy", name = "Price", value = "MAXED" } } }
	end)
	local listAt = barAt + barHigh + pickSize(5, 10)
	local well = Ui.box({ Name = "Bench", Position = UDim2.fromOffset(pad, listAt), Size = UDim2.fromOffset(left, top + tall - listAt), BackgroundColor3 = C.well, Parent = window }, 9)
	Ui.rim(well, C.edge)
	local list = kit.scroller({ Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6), ZIndex = 2, Parent = well })
	local each = pickSize(68, 95)
	Ui.make("UIGridLayout", { CellSize = UDim2.fromOffset(each, pickSize(76, 108)), CellPadding = UDim2.fromOffset(pickSize(6, 9), pickSize(7, 10)),
		SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	local nobody = Ui.text({ Name = "Nobody", Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.body, TextSize = pickSize(14, 22), TextColor3 = C.soft,
		Text = "Nobody on the bench. Roll for more workers!", ZIndex = 3, Parent = well })

	-- the picked one --------------------------------------------------------------------------
	local card = Ui.box({ Name = "Detail", Position = UDim2.fromOffset(pad + left + gap, top), Size = UDim2.fromOffset(right, tall), BackgroundColor3 = C.text, Parent = window }, 11)
	local wash = Ui.make("UIGradient", { Rotation = 90, Parent = card })
	local edge = Ui.rim(card, C.blue)
	local page = Ui.clear({ Name = "Page", Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = card })
	local side = pickSize(9, 14)
	local wide = right - side * 2
	local artWide, headHigh = pickSize(66, 128), pickSize(70, 150)
	local art = Ui.box({ Name = "Art", Position = UDim2.fromOffset(side, side), Size = UDim2.fromOffset(artWide, headHigh), BackgroundColor3 = C.well, Parent = page }, 9)
	local words = side + artWide + pickSize(8, 14)
	local function label(name: string, y: number, high: number, size: number, font: Font, color: Color3): TextLabel
		return Ui.text({ Name = name, Position = UDim2.fromOffset(words, side + y), Size = UDim2.new(1, -words - side, 0, high), FontFace = font, TextSize = size,
			TextColor3 = color, TextXAlignment = LEFT, TextWrapped = false, Parent = page })
	end
	local name = label("WorkerName", 0, pickSize(22, 38), pickSize(20, 34), Theme.Fonts.heading, C.text)
	local kindName = label("Kind", pickSize(19, 37), pickSize(13, 24), pickSize(12, 18), Theme.Fonts.body, C.soft)
	local starLine = Ui.clear({ Name = "StarLine", Position = UDim2.fromOffset(words, side + pickSize(32, 64)), Size = UDim2.fromOffset(150, pickSize(16, 30)), Parent = page })
	local tags = Ui.clear({ Name = "Tags", Position = UDim2.fromOffset(words, side + pickSize(49, 104)), Size = UDim2.new(1, -words - side, 0, pickSize(24, 34)), Parent = page })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 5), Parent = tags })

	-- lock and let go, small in the corner: neither is pressed often
	local mini = pickSize(28, 40)
	local lock = Ui.button({ parent = page, face = "grey", icon = "lock", size = UDim2.fromOffset(mini, mini), anchor = Vector2.new(1, 0), position = UDim2.new(1, -side, 0, side), glow = false }, function()
		actions.send("workerLock", picked)
	end)
	lock.root.Name = "Lock"
	Tooltip.attach(lock.root, function()
		return { title = "Lock", icon = "lock", face = "yellow", text = "A locked worker can't be let go by accident." }
	end)

	-- what they can do: seven short bars in two columns
	local statsAt, rowHigh = side + headHigh + pickSize(5, 12), pickSize(17, 28)
	local bars: { [string]: any } = {}
	for i, stat in Workers.StatOrder do
		local info = Workers.StatInfo[stat]
		local column, row = (i - 1) % 2, (i - 1) // 2
		local half = (wide - pickSize(8, 14)) / 2
		local line = Ui.clear({ Name = "Stat_" .. stat, Position = UDim2.fromOffset(side + column * (half + pickSize(8, 14)), statsAt + row * rowHigh), Size = UDim2.fromOffset(half, rowHigh - 2),
			Active = true, Parent = page })
		local size = rowHigh - 3
		Icons.new(info.icon, size, line)
		local number = pickSize(34, 52)
		local _, set = Ui.bar(line, UDim2.new(0, size + 5, 0.5, -pickSize(4, 6)), UDim2.new(1, -size - number - 9, 0, pickSize(8, 12)), "cyan")
		local value = Ui.text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, number, 1, 0), FontFace = Theme.Fonts.value,
			TextSize = pickSize(11, 16), TextWrapped = false, TextXAlignment = RIGHT, Parent = line })
		bars[stat] = { set = set, value = value }
		Tooltip.attach(line, function()
			return { title = info.name, icon = info.icon, face = "cyan", text = info.about, count = value.Text }
		end, { tap = true })
	end

	-- the job and the weapon
	local workAt = statsAt + rowHigh * 4 + pickSize(3, 10)
	local workHigh = pickSize(48, 88)
	local work = Ui.clear({ Name = "Work", Position = UDim2.fromOffset(side, workAt), Size = UDim2.fromOffset(wide, workHigh), Parent = page })
	local arming = false -- choosing a weapon instead of a job

	-- the buttons
	local buttonHigh = pickSize(46, 66)
	local half = (wide - pickSize(6, 10)) / 2
	local train = BuyButton.new({ parent = page, face = "lime", text = "LEVEL UP", size = UDim2.fromOffset(half, buttonHigh), anchor = Vector2.new(0, 1),
		position = UDim2.new(0, side, 1, -side), textSize = pickSize(16, 24) }, function()
		local worker = Workers.get(last, picked)
		local cost = worker and Workers.cost(worker.kind, worker.level)
		if not cost then
			return
		elseif last.coins >= cost then
			actions.send("trainWorker", picked)
		else
			actions.warn("You still need", { kind = "broke", amount = math.ceil(cost - last.coins) })
		end
	end)
	train.root.Name = "Train"
	local put = Ui.button({ parent = page, face = "cyan", text = "PUT TO WORK", size = UDim2.fromOffset(half, buttonHigh), anchor = Vector2.new(1, 1),
		position = UDim2.new(1, -side, 1, -side), textSize = pickSize(15, 23) }, function()
		if picked and last then
			arming = false
			actions.send(if Workers.working(last, picked) then "workerOff" else "workerOn", picked)
		end
	end)
	put.root.Name = "Put"

	local function drawWork(worker: Workers.Record, uid: string, working: boolean)
		work:ClearAllChildren()
		local lineHigh = pickSize(16, 28)
		local function say(text: string, color: Color3)
			Ui.text({ Size = UDim2.fromOffset(wide, lineHigh), FontFace = Theme.Fonts.body, TextSize = pickSize(12, 18), TextColor3 = color, TextXAlignment = LEFT,
				TextWrapped = false, Text = text, Parent = work })
		end
		local kind = Workers.kind(worker.kind) :: any
		local size = pickSize(31, 50)
		if not working then
			-- on the bench the same place holds goodbye
			local favorite = WorkerJobs.get(kind.favorite)
			say(`Best at: {favorite.name}, {math.round((Workers.Favorite - 1) * 100)}% better at it`, C.cream)
			local sure = false
			local button: Ui.Button
			button = Ui.button({ parent = work, face = "grey", text = if worker.locked then "LOCKED" else "LET GO", icon = if worker.locked then "lock" else nil,
				size = UDim2.fromOffset(wide, size - 4), position = UDim2.fromOffset(0, lineHigh + 2), textSize = pickSize(14, 21), glow = false }, function()
				if worker.locked then
					actions.warn("Unlock this worker first.", { kind = "locked" })
				elseif not sure then
					sure = true
					button.setFace("red")
					button.label.Text = `SURE? +{Ui.number(Workers.farewell(worker))} COINS`
				else
					picked = nil
					actions.send("releaseWorker", uid)
				end
			end)
			button.root.Name = "LetGo"
			return
		end
		local options = {}
		if arming then
			say("Pick a weapon. You can't use it meanwhile", C.cream)
			table.insert(options, { id = "", icon = "fists", name = "Fists", about = "Their own two hands.", on = worker.weapon == nil })
			for _, tool in Tools.List do
				if not tool.bare and Panels.owns(last, tool) then
					local other = nil
					for id, one in last.workers do
						other = if id ~= uid and one.weapon == tool.id then one.name else other
					end
					table.insert(options, { id = tool.id, icon = tool.id, name = tool.name, about = if other then `{other} has it now.` else tool.about, on = worker.weapon == tool.id, taken = other ~= nil })
				end
			end
		else
			local job = WorkerJobs.of(worker)
			say(if job then `{job.name}: {job.about}` else "Pick a job", C.cream)
			for _, one in WorkerJobs.List do
				table.insert(options, { id = one.id, icon = one.icon, name = one.name, about = one.about, on = one.id == job.id, best = one.id == kind.favorite })
			end
		end
		local rowOf = kit.scroller({ Position = UDim2.fromOffset(-8, lineHigh - 6), Size = UDim2.fromOffset(wide - size - pickSize(0, 2), size + 16), ScrollingDirection = Enum.ScrollingDirection.X,
			AutomaticCanvasSize = Enum.AutomaticSize.X, ScrollBarThickness = if #options > 6 then 4 else 0, Parent = work })
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, pickSize(4, 4)), Parent = rowOf })
		for i, option in options do
			local button, body = Anim.tile({ Name = "Pick_" .. option.id, Size = UDim2.fromOffset(size, size), LayoutOrder = i, Parent = rowOf })
			Ui.round(8, body)
			body.BackgroundColor3 = if option.on then C.blue:Lerp(C.window, 0.3) else C.well
			Ui.rim(body, if option.on then C.text else C.edge)
			local icon = Icons.new(option.icon, size - 10, body)
			icon.AnchorPoint, icon.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
			if option.taken then
				(icon :: any).ImageColor3 = Color3.fromRGB(110, 100, 150)
			end
			if option.best then
				local star = Icons.new("star", pickSize(14, 20), body)
				star.AnchorPoint, star.Position, star.ZIndex = Vector2.new(1, 0), UDim2.new(1, 4, 0, -4), 3
			end
			Tooltip.attach(button, function()
				return { title = option.name, icon = option.icon, face = if option.best then "yellow" else "cyan", text = option.about,
					rows = if option.best then { { icon = "star", name = "Favorite job", value = `+{math.round((Workers.Favorite - 1) * 100)}%`, color = C.gold } } else nil }
			end)
			button.Activated:Connect(function()
				Ui.onPress()
				if arming then
					arming = false
					actions.send("workerWeapon", { id = uid, weapon = if option.id ~= "" then option.id else nil })
					draw(last)
				else
					actions.send("workerJob", { id = uid, job = option.id })
				end
			end)
		end
		-- the weapon in hand; it swaps the row for the weapons and back
		local hand, face = Anim.tile({ Name = "Weapon", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, lineHigh + 2), Size = UDim2.fromOffset(size, size), Parent = work })
		Ui.round(8, face)
		face.BackgroundColor3 = C.gold:Lerp(C.window, 0.55)
		Ui.rim(face, C.gold)
		local shown = Icons.new(if arming then "back" else worker.weapon or "fists", size - 10, face)
		shown.AnchorPoint, shown.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
		Tooltip.attach(hand, function()
			local tool = if worker.weapon then Tools.get(worker.weapon) else nil
			return { title = if tool then tool.name else "Fists", kicker = "Their weapon", icon = worker.weapon or "fists", face = "yellow",
				text = "Press to lend them one of your weapons. You can't use it while they have it." }
		end)
		hand.Activated:Connect(function()
			Ui.onPress()
			arming = not arming
			draw(last)
		end)
	end

	local function drawDetail(state: any)
		local uid = picked
		local worker = Workers.get(state, uid)
		-- nobody hired: the roll button stands where the card would
		local none = Workers.count(state) == 0
		bigRoll.root.Visible, roll.root.Visible = none, not none
		card.Visible = worker ~= nil
		if not worker or not uid then
			return
		end
		local kind = Workers.kind(worker.kind) :: any
		local color = WorkerCard.color(worker.kind)
		local working = Workers.working(state, uid)
		if changed("who", uid) then
			arming = false
			edge(color)
			wash.Color = ColorSequence.new(color:Lerp(C.window, 0.62), C.window)
			art:ClearAllChildren()
			Ui.round(9, art)
			Ui.rim(art, color)
			art.BackgroundColor3 = color:Lerp(C.well, 0.78)
			WorkerCard.portrait(art, worker, true).ZIndex = 2
			starLine:ClearAllChildren()
			WorkerCard.stars(starLine, { Size = UDim2.fromScale(1, 1) }, pickSize(15, 28), worker.stars)
			for _, child in tags:GetChildren() do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
			Tag.new(tags, Tag.rarity(Workers.rarityName(kind)), pickSize(10, 15)).LayoutOrder = 1
			local trait = WorkerCard.traitSpec(worker.trait)
			if trait then
				local tag = Tag.new(tags, trait, pickSize(10, 15))
				tag.LayoutOrder = 2
				local info = Workers.trait(worker.trait) :: any
				Tooltip.attach(tag, function()
					return { title = info.name, kicker = "Trait", icon = "shiny", color = trait.color, text = info.about }
				end, { tap = true })
			end
			name.Text = worker.name
		end
		kindName.Text = `{kind.name}, level {worker.level}{if worker.level >= Workers.MaxLevel then ", maxed" else ""}`
		if changed("lock", worker.locked) then
			lock.setFace(if worker.locked then "yellow" else "grey")
		end
		if changed("stats", uid, worker.level) then
			local now: any = Workers.stats(worker)
			for _, stat in Workers.StatOrder do
				local good = (kind.good[stat] or 1) > 1
				-- the root keeps a beginner's bar visible beside the best there is
				bars[stat].set(math.clamp(math.sqrt(now[stat] / Workers.best(stat)), 0.06, 1), if good then "yellow" else "cyan")
				bars[stat].value.Text = WorkerCard.times(now[stat])
				bars[stat].value.TextColor3 = if good then C.gold else C.cream
			end
		end
		local lent = {}
		if arming then
			for id, one in state.workers do
				if one.weapon then
					table.insert(lent, id .. one.weapon)
				end
			end
			table.sort(lent)
		end
		if changed("work", uid, working, worker.job, worker.weapon, worker.locked, arming, table.concat(lent, " ")) then
			drawWork(worker, uid, working)
		end
		if changed("put", working) then
			put.setFace(if working then "orange" else "cyan")
			put.label.Text = if working then "SEND HOME" else "PUT TO WORK"
		end
		local cost = Workers.cost(worker.kind, worker.level)
		if changed("train", cost, cost and state.coins >= cost) then
			train.setFace(if cost and state.coins >= cost then "lime" else "grey")
			train.label.Text = if cost then "LEVEL UP" else "MAX LEVEL"
			train.price(cost, cost ~= nil and state.coins >= cost)
		end
	end

	local tiles: { [string]: { holder: Frame, set: (Workers.Record, boolean, boolean) -> () } } = {}
	draw = function(state: any)
		if not state then
			return
		end
		last = state
		Ui.setCoins(coins, state.coins)
		local all = Workers.sorted(state)
		if not Workers.get(state, picked) then
			picked = if all[1] then all[1].id else nil
		end
		if changed("roll", state.workerTickets) then
			for _, button in { roll, bigRoll } do
				button.setFace(if state.workerTickets > 0 then "lime" else "violet")
				button.label.Text = `ROLL x{state.workerTickets}`
			end
		end
		local cost = Workers.roomCost(state)
		if changed("room", cost, cost and state.coins >= cost) then
			room.setFace(if not cost then "grey" elseif state.coins >= cost then "lime" else "cyan")
			local sizes = Economy.Workers.room
			room.label.Text = if cost then `+{sizes[state.workerRoom + 2] - sizes[state.workerRoom + 1]} ROOM` else "MAX ROOM"
		end
		if changed("tiles", Workers.sign(state), picked, Builds.stations(state)) then
			bench.Text = `{Workers.count(state)} of {Workers.room(state)} workers`
			bench.TextColor3 = if Workers.full(state) then C.red else C.text
			local seen, benched = {}, 0
			for i, entry in all do
				local uid, worker = entry.id, entry.worker
				local place = table.find(state.crew, uid)
				seen[uid] = true
				-- a tile that moves between the bench and a spot keeps its portrait
				local tile = tiles[uid]
				if not tile then
					local holder = Ui.clear({ Name = "Tile", Parent = nil })
					tile = { holder = holder, set = newTile(holder, uid, worker, each, function()
						picked = uid
						draw(last)
					end) }
					tiles[uid] = tile
				end
				local home: Instance = if place then slots[place].holder else list
				if tile.holder.Parent ~= home then
					tile.holder.Size = UDim2.fromScale(1, 1)
					tile.holder.Parent = home
				end
				tile.holder.LayoutOrder = i
				tile.set(worker, uid == picked, place ~= nil)
				benched += if place then 0 else 1
			end
			for uid, tile in tiles do
				if not seen[uid] then
					tile.holder:Destroy()
					tiles[uid] = nil
				end
			end
			for i, slot in slots do
				slot.empty.Visible = state.crew[i] == nil
				-- a spot whose station is not built yet
				local free = i <= Builds.stations(state)
				slot.word.Text = if free then "FREE SPOT" else "NOT BUILT"
				slot.plus.ImageTransparency = if free then 0 else 0.65
			end
			nobody.Visible = benched == 0
		end
		drawDetail(state)
	end

	return { name = "workers", root = window, draw = draw }
end

return WorkersWindow
