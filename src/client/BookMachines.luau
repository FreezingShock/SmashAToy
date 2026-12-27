-- The BOOK's MACHINES page: the claw machine, Toy Drop and the Toy Cannon in every rarity, and what opens when
-- one is pressed: the machine turning at any of its three stages, the toys inside, and what a play is worth.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Codex = require(Shared:WaitForChild("Codex"))
local Economy = require(Shared:WaitForChild("Economy"))
local Pool = require(Shared:WaitForChild("Pool"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Models = Shared:WaitForChild("Models")
local Cannons = require(Models:WaitForChild("CannonMachines"))
local Claws = require(Models:WaitForChild("ClawMachines"))
local Drops = require(Models:WaitForChild("DropMachines"))

local Anim = require(script.Parent.Anim)
local BookDeck = require(script.Parent.BookDeck)
local BookModels = require(script.Parent.BookModels)
local BookPage = require(script.Parent.BookPage)
local BookParts = require(script.Parent.BookParts)
local BookView = require(script.Parent.BookView)
local Icons = require(script.Parent.Icons)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local ToyPreview = require(script.Parent.ToyPreview)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local BookMachines = {}

-- the three machines: what their stages are called in the state, and what a play of one costs
local KINDS: { any } = {
	{ id = "claw", title = "Claw Machine", hue = "cyan", icon = "claw", made = Claws, order = Rarity.Order, tier = "tier", stage = "clawStage",
		pay = "Coins", payIcon = "coin", line = "Time the arrows and grab the one you want." },
	{ id = "drop", title = "Toy Drop", hue = "pink", icon = "capsule", made = Drops, order = Rarity.Order, tier = "dropTier", stage = "dropStage",
		pay = "1 capsule", payIcon = "capsule", line = "Let a capsule go and nudge it down the pegs." },
	{ id = "cannon", title = "Toy Cannon", hue = "orange", icon = "fuse", made = Cannons, order = Cannons.Order, tier = "cannonTier", stage = "cannonStage",
		pay = "1 fuse", payIcon = "fuse", line = "Three shots at five rows of toys." },
}

local function colorOf(rarity: string): Color3
	local trim = Rarity.Info[rarity].trim
	return Color3.fromRGB(trim[1], trim[2], trim[3])
end

-- what getting to a stage from the one before costs
local function price(kind: any, tier: number, stage: number): number
	local info = Economy.ToyTiers[tier]
	local claw = if stage == 1 then info.unlockCost else info.stageCost[stage - 1]
	if kind.id == "claw" then
		return claw
	elseif kind.id == "cannon" and stage == 1 and tier == table.find(Rarity.Order, Cannons.Order[1]) then
		return Economy.Cannon.build
	end
	return math.floor(claw * (if kind.id == "drop" then Economy.Drop.priceShare else Economy.Cannon.priceShare))
end

-- `toys` is every toy, the most common first; `odds` opens the odds window
function BookMachines.new(parent: Instance, compact: boolean, position: UDim2, size: Vector2, claims: BookDeck.Claims, toys: { any }, odds: () -> ()): BookDeck.Page
	local inside: { [string]: { any } } = {}
	for _, rarity in Rarity.Order do
		inside[rarity] = {}
	end
	for _, toy in toys do
		if inside[toy.rarity] then -- a toy past Divine is no machine's own
			table.insert(inside[toy.rarity], toy)
		end
	end
	local sections: { BookPage.Section } = {}
	local about: { [string]: { kind: any, rarity: string, tier: number } } = {}
	for i, kind in KINDS do
		local items = {}
		for j, rarity in kind.order do
			local id = kind.made.id(rarity, 1)
			items[j] = { id = id, name = kind.made.Names[rarity], color = colorOf(rarity) }
			about[id] = { kind = kind, rarity = rarity, tier = table.find(Rarity.Order, rarity) :: number }
		end
		sections[i] = { id = kind.id, title = kind.title, color = Theme.Faces[kind.hue][1], icon = kind.icon, items = items }
	end
	local M = if compact
		then { stage = 44, toy = 42, space = 4, numeral = 17, label = 12, across = 8 }
		else { stage = 60, toy = 54, space = 6, numeral = 25, label = 15, across = 8 }
	local picked: number? = nil

	-- found once it was built here, or a claw was seen standing in somebody's room (Codex)
	local function has(state: any, id: string): boolean
		return (state[about[id].kind.tier] or 0) >= about[id].tier or Codex.has(state, "machines", id)
	end
	-- the stage it stands at now: 3 once a better rarity has taken its place, 0 before it is built
	local function stageOf(state: any, id: string): number
		local one = about[id]
		local tier = state[one.kind.tier] or 0
		return if tier > one.tier then 3 elseif tier == one.tier then state[one.kind.stage] or 1 else 0
	end
	local function pays(tier: number, stage: number): number
		return math.floor(Economy.ToyTiers[tier].value * Economy.Worth * Pool.pay(Economy, tier, stage))
	end

	local function drawStages(holder: Frame, width: number, state: any, id: string, on: number, again: () -> ())
		local one = about[id]
		local color, now = colorOf(one.rarity), stageOf(state, id)
		local block = if compact then 2 else 3
		local y = BookView.heading(holder, compact, 0, width, "THREE STAGES", color)
		local each = math.floor((width - M.space * 2) / 3)
		for stage = 1, 3 do
			local lit = stage <= now
			local button, body = Anim.tile({ Name = "Stage_" .. stage, Position = UDim2.fromOffset((stage - 1) * (each + M.space), y), Size = UDim2.fromOffset(each, M.stage), Parent = holder }, { hover = 1.04, press = 0.95 })
			body.BackgroundTransparency = 1
			local border, face = BookPage.shades(color, lit)
			local panel = BookParts.panel({ Size = UDim2.fromScale(1, 1), Parent = body }, if stage == on then C.text else border, face, if compact then 4 else 8, block)
			if stage == on then
				Theme.glow(panel.root, color, 14, 0.35)
			end
			local numeral = Ui.text({ Name = "Numeral", Position = UDim2.fromOffset(if compact then 6 else 10, 0), Size = UDim2.new(0.34, 0, 1, -(if compact then 4 else 8)), FontFace = Theme.Fonts.heading, TextSize = M.numeral,
				TextWrapped = false, TextColor3 = if lit then C.text else color:Lerp(C.text, 0.4), Text = string.rep("I", stage), ZIndex = 3, Parent = body })
			Theme.outline(numeral, nil, 0.1)
			local bonus = math.round((Pool.pay(Economy, one.tier, stage) - 1) * 100)
			local words = { if bonus > 0 then `+{bonus}% PAY` else "BASE PAY", if stage == now then "YOURS" elseif lit then "OWNED" else Ui.priceText(price(one.kind, one.tier, stage)) }
			for i, said in words do
				local label = Ui.text({ Name = "Said", Position = UDim2.new(0.44, 0, 0, (if compact then 5 else 8) + (i - 1) * (M.label + (if compact then 3 else 6))), Size = UDim2.new(0.56, -8, 0, M.label + 4), FontFace = Theme.Fonts.button,
					TextSize = M.label, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, Text = said, ZIndex = 3, Parent = body,
					TextColor3 = if i == 1 then color:Lerp(C.text, 0.6) elseif lit then C.green else C.gold })
				Theme.outline(label, nil, 0.1)
			end
			button.Activated:Connect(function()
				Ui.onPress()
				picked = stage
				again()
			end)
		end
		y += M.stage + M.space
		local list = inside[one.rarity]
		local won = 0
		for _, toy in list do
			won += if (state.won[toy.id] or 0) > 0 then 1 else 0
		end
		y += BookView.heading(holder, compact, y, width, `{string.upper(one.rarity)} TOYS`, color, `{won}/{#list}`)
		local step = (width - M.toy) / (M.across - 1)
		for i, toy in list do
			if i > M.across then
				break
			end
			local mine = (state.won[toy.id] or 0) > 0
			local border, face = BookPage.shades(color, mine)
			local socket = BookParts.panel({ Name = "Toy_" .. toy.id, Position = UDim2.fromOffset(math.floor((i - 1) * step), y), Size = UDim2.fromOffset(M.toy, M.toy), Parent = holder }, border, face, 0, 2).root
			local wide = M.toy - 10
			local picture = ToyPreview.new(toy.id, socket)
			picture.Size, picture.Position, picture.ZIndex = UDim2.fromOffset(wide, wide), UDim2.fromOffset(5, 5), 3
			picture.ImageColor3 = if mine then Color3.new(1, 1, 1) else BookPage.shadow(color)
		end
	end
	local tall = (if compact then 18 else 26) * 2 + M.stage + M.space + M.toy

	return BookDeck.new(parent, compact, position, size, "MachinePage", {
		kind = "machines",
		noun = "MACHINES",
		sections = sections,
		columns = { 4, 4 },
		lines = 1,
		art = function(holder, item, wide)
			return BookModels.picture(holder, BookModels.machine(item.id), 1, wide)
		end,
		status = function(state, item)
			local one, stage = about[item.id], stageOf(state, item.id)
			return { found = has(state, item.id), corner = if stage > 0 then string.rep("I", stage) else nil,
				lines = { { icon = "coin_bag", text = Ui.coinText(pays(one.tier, math.max(1, stage))) .. " a toy", color = if has(state, item.id) then C.cream else C.muted } } }
		end,
		tip = function(state, item)
			local one, found = about[item.id], has(state, item.id)
			return { title = item.name, kicker = if found then one.kind.title else "Not found yet", icon = one.kind.icon, rarity = one.rarity, color = colorOf(one.rarity), text = one.kind.line,
				rows = { { icon = "coin_bag", name = "Toys pay about", value = Ui.coinText(pays(one.tier, math.max(1, stageOf(state, item.id)))) } } }
		end,
		-- the set is the claw machines
		waiting = function(state, section)
			return if section.id == "claw" then claims.waiting(state) else nil
		end,
		claim = claims.claim,
		opened = function()
			picked = nil
		end,
		view = function(state, item, _, again)
			local one, found = about[item.id], has(state, item.id)
			local color, kind = colorOf(one.rarity), one.kind
			local now = stageOf(state, item.id)
			local stage = picked or math.max(1, now)
			local list, won = inside[one.rarity], 0
			for _, toy in list do
				won += if (state.won[toy.id] or 0) > 0 then 1 else 0
			end
			local special = if kind.id == "claw" then { label = "Dice a play", value = tostring(state.diceCount), icon = "star", hue = "pink" }
				elseif kind.id == "drop" then { label = "Gold pegs", value = tostring(Economy.Drop.litPegs[stage]), icon = "star", hue = "pink" }
				else { label = "Shots a play", value = tostring(Economy.Cannon.balls), icon = "skill", hue = "pink" }
			return {
				key = `machines:{item.id}:{stage}:{found}`,
				stage = { template = BookModels.machine(kind.made.id(one.rarity, stage)), front = 1, found = found or picked ~= nil, color = color, dark = BookPage.shadow(color) },
				title = `{item.name} {string.rep("I", stage)}`, color = color, found = found,
				tags = { Tag.rarity(one.rarity), { tag = "plain", text = kind.title, color = Theme.Faces[kind.hue][1], icon = kind.icon } },
				line = if found then kind.line elseif kind.id == "cannon" and now == 0 and state.tier < Economy.Cannon.needs then `Needs the {Rarity.Order[Economy.Cannon.needs]} claw machine first.` else "Upgrade your machine to get here.",
				stats = {
					{ label = "Toys pay", value = Ui.coinText(pays(one.tier, stage)), icon = "coin_bag", hue = "yellow" },
					{ label = "A play", value = if kind.id == "claw" then Ui.priceText(Pool.price(Economy, one.tier, stage)) else kind.pay, icon = kind.payIcon, hue = "cyan" },
					{ label = "Stage price", value = if price(kind, one.tier, stage) == 0 then "Free" else Ui.priceText(price(kind, one.tier, stage)), icon = "up", hue = "lime" },
					{ label = "Toys won", value = `{won} of {#list}`, icon = "toys", hue = "violet" },
					{ label = "Ticket drop", value = `{math.round(Economy.Tickets.chance[one.tier] * 100)}%`, icon = "ticket", hue = "orange" },
					special,
				},
				button = { text = "SEE ODDS", face = "cyan", icon = "luck", press = odds },
				extra = { mark = `{item.id}:{stage}:{now}:{won}`, height = tall, draw = function(holder, width)
					drawStages(holder, width, state, item.id, stage, again)
				end },
			}
		end,
	})
end

return BookMachines
