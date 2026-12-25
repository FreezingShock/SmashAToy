-- WELCOME BACK, for a returning player: how long they were away, the coins the crew made (held until
-- COLLECT, server/Away) or the toy that waits, what else is ready, the next thing to save for and what is
-- new since their last visit. Pictures and numbers, few words. client/Messages/Away says when.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Workers = require(Shared:WaitForChild("Workers"))

local Goals = require(Shared:WaitForChild("Goals"))
local Welcome = require(Shared:WaitForChild("Welcome"))

local Controls = require(script.Parent.Controls)
local Anim = require(script.Parent.Anim)
local Book = require(script.Parent.Book)
local DealCard = require(script.Parent.DealCard)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Theme = require(script.Parent.Theme)
local Tooltip = require(script.Parent.Tooltip)
local ToyPreview = require(script.Parent.ToyPreview)
local Ui = require(script.Parent.Ui)
local WorkerCard = require(script.Parent.WorkerCard)
local C = Theme.Colors

local AwayWindow = {}

export type Report = { seconds: number, coins: number, workers: { { id: string, coins: number } }, since: string? }

local report: Report? = nil
AwayWindow.onCollect = function(_report: Report) end

function AwayWindow.set(new: Report)
	report = new
end

-- "3 days 4 hours", the two biggest units
function AwayWindow.span(seconds: number): string
	local minutes = math.max(1, seconds // 60)
	local days, hours = minutes // 1440, minutes % 1440 // 60
	local function part(n: number, word: string): string
		return if n > 0 then `{n} {word}{if n == 1 then "" else "s"} ` else ""
	end
	local text = if days > 0 then part(days, "day") .. part(hours, "hour") else part(hours, "hour") .. part(minutes % 60, "minute")
	return string.sub(text, 1, -2)
end

local function chip(parent: Instance, icon: string, text: string, height: number, color: Color3, order: number): Frame
	local pill, row = Ui.pill({ Name = "Chip_" .. icon, LayoutOrder = order, Parent = parent }, height, color, C.card)
	Icons.new(icon, math.floor(height * 0.8), row).LayoutOrder = 1
	Ui.text({ Size = UDim2.fromOffset(0, height), AutomaticSize = Enum.AutomaticSize.X, FontFace = Theme.Fonts.value,
		TextSize = math.floor(height * 0.62), Text = text, LayoutOrder = 2, Parent = row })
	return pill
end

-- How long they were gone: a clock and the time. With a crew it is a bar as long as that time, gold for
-- as much of it as they smashed, with their faces at its start and the hours they worked in the gold.
local function away(parent: Instance, compact: boolean, now: Report)
	local height = if compact then 24 else 32
	local holder = Ui.clear({ Name = "Away", Size = UDim2.new(1, 0, 0, height), Parent = parent })
	local most = Config.Workers.Away.Most
	if now.coins <= 0 or now.seconds <= most then
		local pill = chip(holder, "timer", AwayWindow.short(now.seconds), height, C.blue, 1)
		pill.AnchorPoint, pill.Position = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0)
		return
	end
	local share = math.max(0.24, most / now.seconds) -- wide enough for its own words
	local crew = Icons.new("friends", height + 4, holder)
	crew.Position = UDim2.fromOffset(0, -2)
	local clockWide = if compact then 78 else 104
	local track = Ui.box({ Name = "Track", Position = UDim2.fromOffset(height + 8, 2), Size = UDim2.new(1, -height - 14 - clockWide, 1, -4),
		BackgroundColor3 = C.well, Parent = holder }, 4)
	Ui.border(track, 2, C.edge)
	local worked = Ui.box({ Name = "Worked", Size = UDim2.fromScale(share, 1), BackgroundColor3 = C.text, ZIndex = 2, Parent = track }, 4)
	Theme.gradient(worked, { Theme.Faces.yellow[1], Theme.Faces.yellow[3] })
	local hours = Ui.text({ Size = UDim2.fromScale(share, 1), FontFace = Theme.Fonts.value, TextSize = if compact then 15 else 20,
		Text = `{most // 3600}h`, ZIndex = 3, Parent = track })
	Theme.outline(hours)
	local clock = Icons.new("timer", height, holder)
	clock.AnchorPoint, clock.Position = Vector2.new(1, 0), UDim2.new(1, -clockWide + height, 0, 0)
	Ui.text({ Name = "Span", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(clockWide - height - 4, height),
		FontFace = Theme.Fonts.value, TextSize = if compact then 15 else 20, Text = AwayWindow.short(now.seconds),
		TextXAlignment = Enum.TextXAlignment.Left, Parent = holder })
	Tooltip.attach(holder, function()
		return { title = "Your crew", icon = "friends", text = `Your crew smashes for the first {most // 3600} hours you are away.` }
	end, { tap = true })
end

local function row(parent: Instance, props: { [string]: any }, gap: number, align: Enum.HorizontalAlignment): Frame
	local holder = Ui.clear(props)
	holder.Parent = parent
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = align,
		VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, gap), Parent = holder })
	return holder
end

local function heading(parent: Instance, text: string, y: number, size: number, color: Color3)
	local label = Ui.text({ Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, size + 4), FontFace = Theme.Fonts.button,
		TextSize = size, Text = text, TextColor3 = color, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, Parent = parent })
	Theme.outline(label)
end

-- what waits for the player, each as a picture and a number
local function waitingFor(state: any): { { icon: string, count: number, tip: string } }
	local toys = #(state.stash or {}) + (if state.toy and not state.toy.keeper then 1 else 0)
	local all = {
		{ icon = "gift", count = if state.rewards then state.rewards.ready else 0, tip = "Chests to open in REWARDS" },
		{ icon = "ticket", count = state.tickets or 0, tip = "Free claw plays" },
		{ icon = "toys", count = toys, tip = "Toys waiting to be smashed" },
		{ icon = "book", count = Book.waiting(state), tip = "Rewards to claim in your BOOK" },
	}
	local some = {}
	for _, one in all do
		if one.count > 0 then
			table.insert(some, one)
		end
	end
	return some
end

-- the toy that waits for them, or the claw they will win one with
local function hero(parent: Instance, state: any, size: number)
	local toy = if state.toy and not state.toy.keeper then state.toy else (state.stash or {})[1]
	if toy and ToyPreview.template(toy.id, toy.trait) then
		local picture = ToyPreview.new(toy.id, parent, toy.trait)
		picture.Size, picture.ZIndex = UDim2.fromScale(1, 1), 2
	else
		local icon = Icons.new("claw", size, parent)
		icon.AnchorPoint, icon.Position, icon.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 2
	end
end

-- the same in a few letters, for the card: "1d 1h", "8h 45m"
function AwayWindow.short(seconds: number): string
	local minutes = math.max(1, seconds // 60)
	local days, hours = minutes // 1440, minutes % 1440 // 60
	if days > 0 then
		return `{days}d {hours}h`
	end
	return if hours > 0 then `{hours}h {minutes % 60}m` else `{minutes}m`
end

function AwayWindow.panel(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	local now = report or { seconds = 0, coins = 0, workers = {}, since = nil }
	local wide, high = if compact then 580 else 720, if compact then 340 else 484
	local window = Ui.window({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(wide, high), Active = true, ZIndex = 10, Parent = parent }, C.gold, if compact then 20 else 30)
	local pad = if compact then 14 else 22
	local function collect()
		actions.close()
		AwayWindow.onCollect(now)
	end

	-- the cabinet's corner pieces lie over the band, so its title and the X keep clear of them
	for _, child in window:GetChildren() do
		if child.Name == "Art_cap" then
			(child :: GuiObject).ZIndex = 6
		end
	end
	local corner = if compact then 34 else 50 -- how far a corner piece reaches in

	-- the colored band the title stands on, as on the SHOP's cards
	local band = if compact then 56 else 76
	DealCard.band({ hue = "yellow" }, false, window, 8, 8, wide - 16, band - 8, 3, false)
	local size = if compact then 44 else 54
	local title = DealCard.title({ hue = "yellow", name = "Welcome back!" }, { AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromOffset(corner + 8, (band + 8) // 2), Size = UDim2.fromOffset(wide - corner * 2 - size - 24, band - 18),
		Parent = window }, if compact then 32 else 48, true)
	title.Name = "Title"
	local close = Ui.button({ parent = window, face = "red", text = "X", size = UDim2.fromOffset(size, size), anchor = Vector2.new(1, 0.5),
		position = UDim2.new(1, -corner - 4, 0, (band + 8) // 2), textSize = if compact then 24 else 32 }, collect)
	Controls.badge(close, "back", { press = collect, corner = "bottomLeft", scale = 0.85 })
	close.root.Name, close.root.ZIndex = "Close", 8

	local foot = if compact then 82 else 114
	local half = (wide - pad * 3) // 2
	local left = Ui.clear({ Name = "Left", Position = UDim2.fromOffset(pad, band + 8), Size = UDim2.fromOffset(half, high - band - foot - 8), Parent = window })
	local right = Ui.clear({ Name = "Right", Position = UDim2.fromOffset(pad * 2 + half, band + 8), Size = left.Size, Parent = window })

	away(left, compact, now)

	local button = Ui.button({ parent = window, face = "lime", text = if now.coins > 0 then "COLLECT" else "PLAY", icon = if now.coins > 0 then "coins" else "play",
		together = true, size = UDim2.fromOffset(if compact then 260 else 340, if compact then 48 else 68),
		anchor = Vector2.new(0.5, 1), position = UDim2.new(0.5, 0, 1, if compact then -12 else -18), textSize = if compact then 28 else 40 }, collect)
	button.root.Name = "Collect"
	Controls.badge(button, "action", { press = collect })
	Anim.breathe(button.root)

	local drawn = false
	return { name = "away", root = window, draw = function(state)
		if drawn or not state then
			return
		end
		drawn = true
		local top = if compact then 30 else 42
		local room = left.Size.Y.Offset - top
		-- the big picture: the coins the crew made, or the toy that waits
		if now.coins > 0 then
			local faces = if #now.workers > 0 then (if compact then 54 else 78) else 0
			local art = room - faces - (if compact then 48 else 74)
			local coin = Icons.new("coins", art, left)
			coin.AnchorPoint, coin.Position, coin.ZIndex = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, top), 2
			Anim.breathe(coin)
			local total = Ui.text({ Name = "Coins", Position = UDim2.fromOffset(0, top + art), Size = UDim2.new(1, 0, 0, if compact then 46 else 72),
				FontFace = Theme.Fonts.value, TextSize = if compact then 40 else 64, TextWrapped = false, TextColor3 = C.gold, ZIndex = 3, Parent = left })
			Theme.outline(total)
			Anim.count(total, 0, Ui.number)
			Anim.count(total, now.coins, function(n)
				return "+" .. Ui.number(n)
			end, 1.4)
			local crew = row(left, { Name = "Workers", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1),
				Size = UDim2.new(1, 0, 0, faces) }, 6, Enum.HorizontalAlignment.Center)
			local cards = {}
			for i, share in now.workers do
				local worker = state.workers[share.id]
				if not worker then
					continue
				end
				local color = WorkerCard.color(worker.kind)
				local card = Ui.card({ Name = "Card", LayoutOrder = i, Size = UDim2.fromOffset(faces - 4, faces - 4), BackgroundColor3 = color:Lerp(C.card, 0.6), Parent = crew }, color)
				local portrait = WorkerCard.portrait(card, worker, false)
				portrait.Size, portrait.ZIndex = UDim2.fromScale(1, 1), 2
				Tooltip.attach(card, function()
					return { title = worker.name, icon = "friends", text = `Made {Ui.number(share.coins)} coins.` }
				end, { tap = true })
				table.insert(cards, card)
			end
			Anim.stagger(cards)
		else
			local holder = Ui.clear({ Name = "Hero", Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, 0, 0, room), Parent = left })
			hero(holder, state, math.floor(room * 0.8))
		end

		-- what waits, what is next, what is new
		local y = 0
		local rows = {}
		local waiting = waitingFor(state)
		if #waiting > 0 then
			local tall = if compact then 56 else 74
			local tiles = row(right, { Name = "Waiting", Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, tall) }, 8, Enum.HorizontalAlignment.Left)
			for i, one in waiting do
				local tile = Ui.card({ Name = "Waiting_" .. one.icon, LayoutOrder = i, Size = UDim2.fromOffset(tall, tall), Parent = tiles }, C.blue)
				local icon = Icons.new(one.icon, math.floor(tall * 0.66), tile)
				icon.AnchorPoint, icon.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 2)
				local count = Ui.text({ Name = "Count", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0.45, 0),
					FontFace = Theme.Fonts.value, TextSize = if compact then 18 else 26, Text = tostring(one.count), ZIndex = 4, Parent = tile })
				Theme.outline(count)
				Tooltip.attach(tile, function()
					return { title = tostring(one.count), icon = one.icon, text = one.tip }
				end, { tap = true })
				table.insert(rows, tile)
			end
			y += tall + (if compact then 8 else 14)
		end
		local unlock = Goals.unlock(state)
		if unlock then
			heading(right, "NEXT", y, if compact then 15 else 22, C.green)
			y += if compact then 20 else 30
			local tall = if compact then 40 else 54
			local next = Ui.card({ Name = "Next", Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, tall) }, C.green)
			next.Parent = right
			local icon = Icons.new(unlock.icon, tall - 8, next)
			icon.Position = UDim2.fromOffset(4, 4)
			Ui.text({ Name = "What", Position = UDim2.fromOffset(tall + 4, 2), Size = UDim2.new(1, -tall - 10, 0, tall // 2), FontFace = Theme.Fonts.name,
				TextSize = if compact then 14 else 19, Text = unlock.name, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd,
				TextXAlignment = Enum.TextXAlignment.Left, Parent = next })
			local _, fill = Ui.bar(next, UDim2.new(0, tall + 4, 1, -tall // 2 + 5), UDim2.new(1, -tall - 12, 0, tall // 2 - 12), "lime")
			fill(unlock.progress)
			table.insert(rows, next)
			y += tall + (if compact then 8 else 14)
		end
		local news = if now.since then Welcome.news(now.since) else {}
		if #news > 0 then
			heading(right, "NEW!", y, if compact then 15 else 22, C.pink)
			y += if compact then 20 else 30
			local tall = if compact then 30 else 40
			-- as many lines as there is room for
			for i = 1, math.min(#news, (right.Size.Y.Offset - y) // tall) do
				local line = Ui.clear({ Name = "News_" .. i, Position = UDim2.fromOffset(0, y + (i - 1) * tall), Size = UDim2.new(1, 0, 0, tall), Parent = right })
				Icons.new(news[i].icon, tall - 6, line)
				Ui.text({ Name = "What", Position = UDim2.fromOffset(tall + 4, 0), Size = UDim2.new(1, -tall - 4, 1, 0), FontFace = Theme.Fonts.name,
					TextSize = if compact then 13 else 16, Text = news[i].text, TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd,
					TextXAlignment = Enum.TextXAlignment.Left, Parent = line })
				table.insert(rows, line)
			end
		end
		Anim.stagger(rows)
	end }
end

return AwayWindow
