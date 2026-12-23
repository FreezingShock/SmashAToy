-- WELCOME BACK: what the crew made in its smash zones while the player was away. The coins are already in
-- the save when this opens (server/Away); COLLECT shuts it and sends them flying into the counter.
-- client/Messages/Away says what to show and when.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Workers = require(Shared:WaitForChild("Workers"))

local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local WorkerCard = require(script.Parent.WorkerCard)
local C = Theme.Colors

local AwayWindow = {}

export type Report = { seconds: number, coins: number, workers: { { id: string, coins: number } } }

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

-- what the crew did, and that it stopped when the player was away for longer than it is paid for
function AwayWindow.line(seconds: number): string
	local most = Config.Workers.Away.Most
	return if seconds > most then `You were away for {AwayWindow.span(seconds)}. Your crew smashed for the first {AwayWindow.span(most)}!`
		else `Your crew kept smashing for {AwayWindow.span(seconds)}`
end

function AwayWindow.panel(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	local now = report or { seconds = 0, coins = 0, workers = {} }
	local window, header = Panels.kit.frame(parent, compact, C.gold, "WELCOME BACK", if compact then 340 else 620)
	local size = if compact then 50 else 58
	local function collect()
		actions.close()
		AwayWindow.onCollect(now)
	end
	Ui.button({ parent = header, face = "red", text = "X", size = UDim2.fromOffset(size, size), anchor = Vector2.new(1, 0),
		position = UDim2.fromScale(1, 0), textSize = if compact then 24 else 32 }, collect).root.Name = "Close"

	-- how long, and how much
	local top = if compact then 64 else 100
	Ui.text({ Name = "Span", Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, 0, 0, if compact then 20 else 30), FontFace = Theme.Fonts.body,
		TextSize = if compact then 15 else 24, TextColor3 = C.cream, Text = AwayWindow.line(now.seconds), ZIndex = 2, Parent = window })
	local line = Ui.clear({ Name = "Total", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, top + (if compact then 20 else 32)),
		Size = UDim2.new(1, 0, 0, if compact then 50 else 92), ZIndex = 2, Parent = window })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, if compact then 8 else 14), Parent = line })
	local coin = Icons.new("coins", if compact then 44 else 80, line)
	coin.LayoutOrder = 1
	local total = Ui.text({ Name = "Coins", Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, FontFace = Theme.Fonts.value,
		TextSize = if compact then 44 else 84, TextWrapped = false, TextColor3 = C.gold, LayoutOrder = 2, Parent = line })
	Theme.outline(total)
	Anim.count(total, 0, Ui.number)
	Anim.count(total, now.coins, function(n)
		return "+" .. Ui.number(n)
	end, 1.4)

	-- one card for each worker
	local cardsTop = top + (if compact then 74 else 134)
	local bottom = if compact then 74 else 124
	local row = Ui.clear({ Name = "Workers", Position = UDim2.fromOffset(if compact then 16 else 28, cardsTop),
		Size = UDim2.new(1, if compact then -32 else -56, 1, -cardsTop - bottom), Parent = window })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, if compact then 10 else 18), Parent = row })

	local button = Ui.button({ parent = window, face = "lime", text = "COLLECT", icon = "coins", size = UDim2.fromOffset(if compact then 220 else 340, if compact then 46 else 70),
		anchor = Vector2.new(0.5, 1), position = UDim2.new(0.5, 0, 1, if compact then -14 else -24), textSize = if compact then 24 else 38 }, collect)
	button.root.Name = "Collect"
	Anim.breathe(button.root)
	Ui.text({ Name = "Note", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, if compact then 18 else 32, 1, if compact then -18 else -30),
		Size = UDim2.fromOffset(if compact then 230 else 330, if compact then 36 else 56), FontFace = Theme.Fonts.body, TextSize = if compact then 11 else 16,
		TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left, Text = "Spend them on anything. Only coins you earn while playing count toward a rebirth.", ZIndex = 2, Parent = window })

	local drawn = false
	return { name = "away", root = window, draw = function(state)
		if drawn or not state then
			return
		end
		drawn = true
		local cards = {}
		for i, share in now.workers do
			local worker = state.workers[share.id]
			if not worker then
				continue
			end
			local color = WorkerCard.color(worker.kind)
			local slot = Ui.clear({ Name = "Worker_" .. share.id, Size = UDim2.new(0, if compact then 176 else 240, 1, 0), LayoutOrder = i, Parent = row })
			local card = Ui.card({ Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = C.text, Parent = slot }, color)
			Ui.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(color:Lerp(C.window, 0.4), C.card), Parent = card })
			if Art.ready("rays") then
				Art.new("rays", { Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), ScaleType = Enum.ScaleType.Crop, ImageColor3 = color,
					ImageTransparency = 0.6, ZIndex = 1, Parent = card })
			end
			local foot = if compact then 54 else 76
			local portrait = WorkerCard.portrait(card, worker, false)
			portrait.Size, portrait.ZIndex = UDim2.new(1, 0, 1, -foot), 2
			local kind = Workers.kind(worker.kind)
			local name = Ui.text({ Name = "Who", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 6, 1, if compact then -30 else -44),
				Size = UDim2.new(1, -12, 0, if compact then 20 else 28), FontFace = Theme.Fonts.name, TextSize = if compact then 14 else 21, TextWrapped = false,
				TextTruncate = Enum.TextTruncate.AtEnd, Text = if kind then worker.name else "", ZIndex = 3, Parent = card })
			Theme.outline(name)
			local made = Ui.text({ Name = "Made", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 6, 1, if compact then -7 else -9),
				Size = UDim2.new(1, -12, 0, if compact then 24 else 34), FontFace = Theme.Fonts.value, TextSize = if compact then 20 else 30, TextWrapped = false,
				TextColor3 = C.gold, Text = "+" .. Ui.number(share.coins), ZIndex = 3, Parent = card })
			Theme.outline(made)
			table.insert(cards, card)
		end
		Anim.stagger(cards)
	end }
end

return AwayWindow
