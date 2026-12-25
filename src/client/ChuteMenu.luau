-- The Worker Chute's menu: what a ride is, how many tickets there are, the sure ride, every chance, and
-- RIDE. The chances come from the rules themselves (Shared/WorkerRoll), so they cannot drift apart.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Economy"))
local Odds = require(Shared:WaitForChild("Odds"))
local WorkerRoll = require(Shared:WaitForChild("WorkerRoll"))
local Workers = require(Shared:WaitForChild("Workers"))

local Anim = require(script.Parent.Anim)
local OddsList = require(script.Parent.OddsList)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local WorkerCard = require(script.Parent.WorkerCard)
local C = Theme.Colors

local ChuteMenu = {}

local LEFT = Enum.TextXAlignment.Left
local rgb = WorkerCard.rgb

-- what each door gives, in the order of how much a player wants it
local DOORS = {
	{ "up", "One rarity better" },
	{ "star", "One star better" },
	{ "spark", "A trait with its own look and power" },
	{ "coffee", "Starts one level higher" },
}

-- `start` "odds" opens it on the chances, as the Supply Counter does
function ChuteMenu.panel(parent: Instance, compact: boolean, actions: Panels.Actions, start: string?): Panels.Panel
	local kit = Panels.kit
	local function pick<T>(phone: T, wide: T): T
		return if compact then phone else wide
	end
	local window, header = kit.frame(parent, compact, C.green, "WORKER CHUTE", pick(300, 520))
	local coins = kit.closeAndCoins(header, compact, actions.close)
	local pad, top = pick(16, 28), pick(64, 100)
	local inner, tall = pick(804, 1120) - pad * 2, pick(350, 620) - top - pad
	local right, gap = pick(266, 372), pick(14, 22)
	local stage = Ui.box({ Name = "Stage", Position = UDim2.fromOffset(pad, top), Size = UDim2.fromOffset(inner - right - gap, tall), BackgroundColor3 = C.well, Parent = window }, 9)
	local side = Ui.clear({ Name = "Side", Position = UDim2.fromOffset(pad + inner - right, top), Size = UDim2.fromOffset(right, tall), Parent = window })
	local wide = inner - right - gap

	local last: any = nil
	local showOdds = start == "odds"
	local changed = Panels.changes()
	local draw: (any) -> ()

	-- who can come out: one of each rarity, with the chance under them
	local function drawCast()
		local chances = WorkerRoll.odds()
		local count = #Economy.ToyTiers
		local cell = (wide - pick(16, 28)) / count
		local high = pick(112, 236)
		for i, tier in Economy.ToyTiers do
			local kind = Workers.ByRarity[i][1 + i % #Workers.ByRarity[i]]
			local color = WorkerCard.color(kind.id)
			local box = Ui.box({ Name = "Cast" .. i, Position = UDim2.fromOffset(pick(8, 14) + (i - 1) * cell, pick(8, 14)), Size = UDim2.fromOffset(cell - pick(5, 9), high),
				BackgroundColor3 = C.text, Parent = stage }, 9)
			Ui.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(color:Lerp(C.window, 0.35), C.card), Parent = box })
			Ui.rim(box, color)
			local portrait = WorkerCard.portrait(box, { kind = kind.id, name = "", level = 1, stars = 1, look = i * 7 }, true)
			portrait.Size = UDim2.new(1, 0, 1, -pick(32, 58))
			Ui.text({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -pick(17, 30)), Size = UDim2.new(1, 0, 0, pick(13, 24)), FontFace = Theme.Fonts.button,
				TextSize = pick(10, 16), TextColor3 = color:Lerp(C.text, 0.35), TextWrapped = false, Text = tier.rarity, Parent = box })
			Ui.text({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -pick(3, 6)), Size = UDim2.new(1, 0, 0, pick(14, 24)), FontFace = Theme.Fonts.value,
				TextSize = pick(11, 17), TextColor3 = C.cream, TextWrapped = false, Text = string.format("%.2g%%", chances[i] * 100), Parent = box })
		end
		-- the four doors
		local from = pick(8, 14) + high + pick(8, 16)
		local each = (tall - from - pick(6, 12)) / 2
		for i, door in DOORS do
			local info = WorkerRoll.DoorInfo[door[1]]
			local color = rgb(info.color)
			local column, row = (i - 1) % 2, (i - 1) // 2
			local size = Vector2.new((wide - pick(16, 28)) / 2, each)
			local box = Ui.box({ Name = "Door_" .. door[1], Position = UDim2.fromOffset(pick(8, 14) + column * size.X, from + row * size.Y), Size = UDim2.fromOffset(size.X - pick(5, 9), size.Y - pick(5, 10)),
				BackgroundColor3 = color:Lerp(C.window, 0.72), Parent = stage }, 9)
			Ui.rim(box, color)
			local art = math.min(size.Y - pick(16, 30), pick(40, 70))
			local icon = Icons.new(info.icon, art, box)
			icon.AnchorPoint, icon.Position = Vector2.new(0, 0.5), UDim2.new(0, pick(6, 12), 0.5, 0)
			local x = art + pick(13, 24)
			Ui.text({ Position = UDim2.new(0, x, 0.12, 0), Size = UDim2.new(1, -x - 6, 0.4, 0), FontFace = Theme.Fonts.button, TextSize = pick(16, 26), TextColor3 = color:Lerp(C.text, 0.3),
				TextXAlignment = LEFT, TextWrapped = false, Text = info.name, Parent = box })
			Ui.text({ Position = UDim2.new(0, x, 0.52, 0), Size = UDim2.new(1, -x - 6, 0.38, 0), FontFace = Theme.Fonts.body, TextSize = pick(11, 17), TextColor3 = C.cream,
				TextXAlignment = LEFT, TextWrapped = false, Text = door[2], Parent = box })
		end
	end

	local function drawOdds()
		local line, chips = OddsList.new(stage, compact)
		local heading, note = pick(15, 22), pick(11, 16)
		local roll = Economy.Workers.roll
		line("Every ride ends with a worker", C.cream, heading)
		line(`These are the chances of a whole ride without the fan. On each floor a door is exactly as wide as it is likely, so what you see is the chance. {Odds.Note}`, C.soft, note)
		local list = {}
		for i, chance in WorkerRoll.odds() do
			table.insert(list, { name = Economy.ToyTiers[i].rarity, percent = chance * 100, color = nil })
		end
		chips(list, nil, C.green)
		line(`Ride {roll.sure} without a {Economy.ToyTiers[roll.sureRarity].rarity} or better is sure to be one.`, C.cream, note)
		line("What a floor can bring", C.blue, heading)
		list = {}
		for _, event in roll.events do
			table.insert(list, { name = event.name, percent = event.chance * 100 })
		end
		chips(list, nil, C.blue)
		line("The rarer door, by how rare the worker already is", C.gold, heading)
		list = {}
		for i = 1, #Economy.ToyTiers - 1 do
			table.insert(list, { name = `From {Economy.ToyTiers[i].rarity}`, percent = (roll.up[i] or 0) * 100 })
		end
		chips(list, nil, C.gold)
		line(`A trait at all: {Odds.text(WorkerRoll.traitOdds() * 100)}. Then which one`, C.pink, heading)
		local total = 0
		for _, trait in Workers.Traits do
			total += trait.weight
		end
		list = {}
		for _, trait in Workers.Traits do
			table.insert(list, { name = trait.name, percent = trait.weight / total * 100, color = trait.color })
		end
		chips(list, nil, C.pink)
		line("Two trait doors in one ride keep the rarer of two. Worker tickets are found by playing, or bought for coins at the Supply Counter.", C.soft, note)
	end

	local function drawSide(state: any)
		kit.clear(side)
		local have = state.workerTickets
		local high = pick(58, 104)
		local card = Ui.card({ Name = "Plays", Size = UDim2.new(1, 0, 0, high), BackgroundColor3 = C.card, Parent = side }, C.green)
		Icons.new("worker_ticket", high - 14, card).Position = UDim2.fromOffset(8, 7)
		Ui.text({ Position = UDim2.fromOffset(high + 6, pick(5, 10)), Size = UDim2.new(1, -high - 14, 0.52, 0), FontFace = Theme.Fonts.value, TextSize = pick(21, 36),
			TextColor3 = C.gold, TextXAlignment = LEFT, TextWrapped = false, Text = `{have} {if have == 1 then "TICKET" else "TICKETS"}`, Parent = card })
		Ui.text({ Position = UDim2.new(0, high + 6, 0.58, 0), Size = UDim2.new(1, -high - 14, 0.32, 0), FontFace = Theme.Fonts.body, TextSize = pick(11, 17), TextColor3 = C.soft,
			TextXAlignment = LEFT, TextWrapped = false, Text = "Toys and Cores you smash drop them", Parent = card })
		-- how far to the sure one
		local roll = Economy.Workers.roll
		local y = high + pick(8, 18)
		local sure = Economy.ToyTiers[roll.sureRarity].rarity
		local to = math.max(1, roll.sure - state.workerSince)
		Ui.text({ Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, pick(16, 26)), FontFace = Theme.Fonts.body, TextSize = pick(12, 18), TextColor3 = C.cream, TextXAlignment = LEFT,
			TextWrapped = false, Text = if to == 1 then `This ride is {sure} or better, for sure!` else `{sure} or better for sure in {to} rides`, Parent = side })
		local _, set = Ui.bar(side, UDim2.fromOffset(0, y + pick(18, 30)), UDim2.new(1, 0, 0, pick(12, 20)), "cyan")
		set(math.clamp((state.workerSince + 1) / roll.sure, 0, 1))
		-- how it goes
		local steps = {
			{ "chute", "Fall through six floors. The door you land on opens." },
			{ "drop_wind_right", "Wind blows you over, shifts slide the doors, gold floors double the good one." },
			{ "fan", "Don't like a landing? The fan blows you back up, once a ride." },
		}
		local button, small = pick(50, 82), pick(0, 62)
		local from = y + pick(36, 62)
		local each = (tall - from - button - small - pick(6, 26)) / #steps
		for i, step in steps do
			local size = math.min(each - 4, pick(28, 44))
			Icons.new(step[1], size, side).Position = UDim2.fromOffset(2, from + (i - 1) * each + (each - size) / 2)
			Ui.text({ Position = UDim2.fromOffset(size + 12, from + (i - 1) * each), Size = UDim2.new(1, -size - 14, 0, each), FontFace = Theme.Fonts.body, TextSize = pick(11, 17), TextColor3 = C.cream,
				TextXAlignment = LEFT, Text = step[2], Parent = side })
		end
		local full = Workers.full(state)
		local ready = have > 0 and not full
		local ride: Ui.Button
		ride = Ui.button({ parent = side, face = if ready then "lime" else "grey", text = if full then "NO ROOM" elseif have > 0 then "RIDE" else "NO TICKET", icon = "worker_ticket",
			size = if compact then UDim2.fromOffset(154, button) else UDim2.fromOffset(right, button), anchor = Vector2.new(1, 1), position = UDim2.fromScale(1, 1), textSize = pick(20, 34) }, function()
			if ready then
				actions.roll("chute", function()
					actions.send("ride")
				end)
				return
			end
			Anim.shake(ride.body)
			if full then
				actions.warn("No room for more workers. Let one go or make more room.", { kind = "crewFull" })
			else
				actions.warn("Smash toys to find a worker ticket.", { kind = "workerTicket" })
			end
		end)
		ride.root.Name = "Play"
		local half = (right - 10) / 2
		Ui.button({ parent = side, face = "violet", text = if showOdds then "BACK" else "ODDS", glow = false, size = if compact then UDim2.fromOffset(102, 44) else UDim2.fromOffset(half, small),
			anchor = Vector2.new(0, 1), position = if compact then UDim2.new(0, 0, 1, -3) else UDim2.new(0, 0, 1, -button - 12), textSize = pick(18, 24), icon = if Icons.ready("odds") then "odds" else nil }, function()
			showOdds = not showOdds
			draw(last)
		end)
		if not compact then
			Ui.button({ parent = side, face = "cyan", text = "MY CREW", glow = false, size = UDim2.fromOffset(half, small), anchor = Vector2.new(1, 1), position = UDim2.new(1, 0, 1, -button - 12), textSize = 24,
				icon = "friends" }, function()
				actions.open("workers")
			end)
		end
	end

	draw = function(state: any)
		if not state then
			return
		end
		last = state
		Ui.setCoins(coins, state.coins)
		if changed("stage", showOdds) then
			stage:ClearAllChildren()
			Ui.round(9, stage)
			if showOdds then
				drawOdds()
			else
				drawCast()
			end
			Ui.rim(stage, C.green)
		end
		if changed("side", showOdds, state.workerTickets, state.workerSince, Workers.full(state)) then
			drawSide(state)
		end
	end

	-- on a phone pop-ups fit in the header between the name and the coins, clear of the buttons
	return { name = "chute", root = window, draw = draw, notices = Panels.kit.notices(compact, 36) }
end

return ChuteMenu
