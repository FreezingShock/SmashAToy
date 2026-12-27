-- SEE EVERY STEP's window: the whole path as seven columns of three stages. Tap any step ahead to
-- skip to it, or buy as far as the coins reach. The price of a skip is the sum of its steps.
-- Toy Drop's and the Toy Cannon's boards open the same window on their own paths (DROP and CANNON below).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BuyWords = require(Shared:WaitForChild("BuyWords"))
local Economy = require(Shared:WaitForChild("Economy"))
local Pool = require(Shared:WaitForChild("Pool"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Rules = require(Shared:WaitForChild("Rules"))
local Cannon = require(Shared:WaitForChild("Cannon"))
local Drop = require(Shared:WaitForChild("Drop"))

local Amount = require(script.Parent.Amount)
local Anim = require(script.Parent.Anim)
local BuyButton = require(script.Parent.BuyButton)
local Panels = require(script.Parent.Panels)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local ClawPath = {}

local ROMAN = { "I", "II", "III" }

local function colorOf(rarity: string): Color3
	local trim = Rarity.Info[rarity].trim
	return Color3.fromRGB(trim[1], trim[2], trim[3])
end

local function nameOf(tier: number, stage: number): string
	return `{string.upper(Rarity.Order[tier])} {ROMAN[stage]}`
end

-- the chance of `rarity` or better from a machine of a level, 0 to 1, with the player's luck (`state.luck`)
function ClawPath.atLeast(state: any, tier: number, stage: number, rarity: number): number
	local sum = 0
	for i, percent in Pool.odds(Economy, tier, stage, { luck = state ~= nil and state.luck ~= nil and state.luck.other > 1 }) do
		sum += if i >= rarity then percent else 0
	end
	return sum / 100
end

-- what a toy of a machine's own rarity is worth, in coins
function ClawPath.worth(tier: number, stage: number): number
	return math.floor(Economy.ToyTiers[tier].value * Pool.pay(Economy, tier, stage) + 0.5)
end

ClawPath.roman = ROMAN

-- what differs between the machines
type Machine = {
	name: string, -- of the window
	title: string,
	rim: Color3,
	wide: { number }, -- of the title: on a phone, elsewhere
	buys: string, -- the message that buys a step
	first: number, -- its first rarity
	needs: (string) -> string, -- the claw machine a locked rarity waits for
	path: (any) -> { Rules.ClawStop },
	reach: (any) -> Rules.ClawStop?,
	here: (any) -> (number, number), -- tier and stage
	tip: (number, number, number?, boolean, boolean) -> any,
	ended: (any) -> string, -- what the foot says when there is no step to buy
	extra: (Rules.ClawStop) -> string, -- what a single step brings
}

local function same(rarity: string): string
	return rarity
end

local CLAW: Machine = {
	name = "clawpath", title = "CLAW", rim = C.blue, wide = { 130, 230 }, buys = "clawUp", first = 1, needs = same,
	path = function(state)
		return Rules.clawPath(state, Economy)
	end,
	reach = function(state)
		return Rules.clawReach(state, Economy)
	end,
	here = function(state)
		return state.tier, state.clawStage
	end,
	tip = Tips.clawStep,
	ended = function()
		return "Every claw is yours. This is the top!"
	end,
	extra = function(stop)
		return if stop.stage > 1 then "Rarer toys drop more often" else `A {Rarity.Order[stop.tier]} machine`
	end,
}

local DROP: Machine = {
	name = "droppath", title = "TOY DROP", rim = C.pink, wide = { 210, 360 }, buys = "dropUp", first = 1, needs = same,
	path = function(state)
		return Drop.upgradePath(state, Economy)
	end,
	reach = function(state)
		return Drop.upgradeReach(state, Economy)
	end,
	here = function(state)
		return state.dropTier, state.dropStage
	end,
	tip = Tips.dropStep,
	ended = function(state)
		local following = Rarity.Order[state.dropTier + 1]
		return if following then `Upgrade your claw machine to {following} to go on.` else "Every drop is yours. This is the top!"
	end,
	extra = function(stop)
		return if stop.stage > 1 then `Rarer toys, {Drop.litPegs(Economy, stop.stage)} gold pegs` else `A {Rarity.Order[stop.tier]} machine`
	end,
}

local CANNON: Machine = {
	name = "cannonpath", title = "TOY CANNON", rim = C.orange, wide = { 260, 440 }, buys = "cannonUp", first = Cannon.First,
	needs = function(rarity)
		return if rarity == Rarity.Order[Cannon.First] then Rarity.Order[Economy.Cannon.needs] else rarity
	end,
	path = function(state)
		return Cannon.upgradePath(state, Economy)
	end,
	reach = function(state)
		return Cannon.upgradeReach(state, Economy)
	end,
	here = function(state)
		local view = Cannon.view(state)
		return view.tier, view.clawStage
	end,
	tip = Tips.cannonStep,
	ended = function(state)
		local following = Rarity.Order[math.max(state.cannonTier + 1, Economy.Cannon.needs)]
		return if state.cannonTier == #Rarity.Order then "Every cannon is yours. This is the top!"
			elseif Cannon.built(state) then `Upgrade your claw machine to {following} to go on.`
			else `Upgrade your claw machine to {following} to build the Toy Cannon.`
	end,
	extra = function(stop)
		return if stop.stage > 1 then "Rarer toys on the shelves" elseif stop.tier == Cannon.First then "Three balls for one toy, every round" else `A {Rarity.Order[stop.tier]} cannon`
	end,
}

local function build(machine: Machine, parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	local kit = Panels.kit
	local window, header = kit.frame(parent, compact, machine.rim, machine.title, machine.wide[if compact then 1 else 2])
	local coins = kit.closeAndCoins(header, compact, actions.close)

	local wide, pad, top = if compact then 804 else 1120, if compact then 16 else 28, if compact then 64 else 108
	local gap = if compact then 6 else 10
	local columns = #Rarity.Order - machine.first + 1
	local column = (wide - pad * 2 - gap * (columns - 1)) / columns
	local block = if compact then 48 else 92
	local grid = Ui.clear({ Name = "Path", Position = UDim2.fromOffset(pad, top),
		Size = UDim2.fromOffset(wide - pad * 2, block * 3 + gap * 2 + (if compact then 24 else 40)), Parent = window })
	local foot = Ui.clear({ Name = "Foot", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, pad, 1, -pad),
		Size = UDim2.fromOffset(wide - pad * 2, if compact then 62 else 106), Parent = window })

	local chosen: number? = nil -- a step's index on the path
	local changed = Panels.changes()
	local last: any = nil
	local draw: (any) -> ()

	local function drawGrid(state: any, path: { any })
		kit.clear(grid)
		local here = Rules.clawIndex(Economy, machine.here(state))
		local stops = {}
		for _, stop in path do
			stops[stop.index] = stop
		end
		local head = if compact then 20 else 34
		for tier = machine.first, #Rarity.Order do
			local rarity = Rarity.Order[tier]
			local color = colorOf(rarity)
			local x = (tier - machine.first) * (column + gap)
			-- the rarity tag every other screen uses: its solid plate keeps the dark colors readable
			local tag = Tag.new(grid, Tag.rarity(rarity), if compact then 11 else 17, head)
			tag.AnchorPoint, tag.Position = Vector2.new(0.5, 0), UDim2.fromOffset(x + column / 2, 0)
			for stage = 1, #Economy.StageValue do
				local index = Rules.clawIndex(Economy, tier, stage)
				local stop = stops[index]
				local owned = index <= here
				local needs = not owned and not stop -- waits for a better claw machine
				local inSkip = stop and chosen and index <= chosen
				local y = head + 4 + (#Economy.StageValue - stage) * (block + gap) -- stage III on top, like the sign
				local button, body = Anim.tile({ Name = "Step" .. index, Position = UDim2.fromOffset(x, y),
					Size = UDim2.fromOffset(column, block), Parent = grid }, { hover = if stop then 1.05 else 1 })
				body.BackgroundColor3 = if owned then color:Lerp(C.window, 0.35) elseif inSkip then C.green:Lerp(C.window, 0.55) else C.card
				Ui.round(9, body)
				Ui.rim(body, if index == chosen then C.text elseif inSkip then C.green elseif owned then color else color:Lerp(C.window, 0.6))
				Ui.text({ Size = UDim2.new(1, 0, 0.5, 0), Position = UDim2.fromScale(0, 0.06), TextSize = if compact then 18 else 32,
					TextColor3 = if owned or stop == path[1] or inSkip then C.text else C.muted, Text = ROMAN[stage], Parent = body })
				-- what it costs on the price plate of every button, or a label for one that has no price
				local low = { Name = "Cost", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if compact then -4 else -7),
					Size = UDim2.new(1, if compact then -8 else -14, 0, if compact then 18 else 26), ZIndex = 2, Parent = body }
				local word = if index == here then "YOU" elseif owned then "OWNED" elseif needs then "LOCKED" else nil
				if word or not stop then
					Tag.chip(low, if index == here then C.gold elseif owned then color else C.card:Lerp(C.muted, 0.4),
						{ text = word or "", textSize = if compact then 11 else 16, thin = true })
				else
					local plate, rim = Tag.price(low)
					local ready = stop.total <= state.coins
					rim(if ready then nil else C.muted)
					Amount.new(plate, { unit = "coins", size = if compact then 11 else 16, text = Ui.short(stop.total),
						color = if ready then C.cream else C.soft, align = Enum.HorizontalAlignment.Center,
						props = { Name = "Said", Size = UDim2.new(1, -6, 1, 0), Position = UDim2.fromOffset(3, 0), ZIndex = 2 } })
				end
				Tooltip.attach(button, function()
					return machine.tip(tier, stage, if stop then stop.total else nil, index == here, needs)
				end)
				button.Activated:Connect(function()
					if stop then
						chosen = index
						draw(last)
					elseif needs then
						Anim.shake(body)
						actions.warn(`Upgrade your claw machine to {machine.needs(rarity)} first.`, { kind = "locked" })
					end
				end)
			end
		end
	end

	local function drawFoot(state: any, path: { any }, reach: any)
		kit.clear(foot)
		local pick, steps = nil, 0
		for i, stop in path do
			if stop.index == chosen then
				pick, steps = stop, i
			end
		end
		local text = if compact then 13 else 19
		local function line(y: number, said: string, tint: Color3)
			Ui.text({ Position = UDim2.fromScale(0, y), Size = UDim2.new(0.44, 0, 0.45, 0), FontFace = Theme.Fonts.body,
				TextSize = text, TextColor3 = tint, TextXAlignment = Enum.TextXAlignment.Left, Text = said, Parent = foot })
		end
		if not pick then
			line(0.25, machine.ended(state), C.green)
			return
		end
		line(0.05, if steps == 1 then `Next: {nameOf(pick.tier, pick.stage)}` else `Skip to {nameOf(pick.tier, pick.stage)}: {steps} upgrades`, C.text)
		line(0.5, if reach and reach.index ~= pick.index then `Buy all ends at {nameOf(reach.tier, reach.stage)}` else machine.extra(pick), C.soft)
		local function buy(index: number)
			actions.close() -- the camera shows the machine
			actions.send(machine.buys, index)
		end
		local function button(name: string, x: number, face: string, label: string, price: number, ready: boolean, index: number, short: number)
			local made: BuyButton.Button
			made = BuyButton.new({ parent = foot, face = if ready then face else "grey", text = label,
				size = if compact then UDim2.fromOffset(204, 52) else UDim2.fromOffset(282, 84), anchor = Vector2.new(0, 0.5), position = UDim2.fromScale(x, 0.5),
				textSize = if compact then 18 else 27 }, function()
				if ready then
					buy(index)
				else
					Anim.shake(made.body)
					actions.warn("This upgrade still needs", { kind = "broke", amount = math.ceil(short) })
				end
			end)
			made.root.Name = name
			made.price(price, ready)
		end
		local here = Rules.clawIndex(Economy, machine.here(state))
		local function words(to: number): string
			return BuyWords.upTo(BuyWords.stages(here, to, #Economy.StageValue), to == path[#path].index)
		end
		button("Buy", 0.455, "lime", words(pick.index), pick.total,
			state.coins >= pick.total, pick.index, pick.total - state.coins)
		-- everything the coins reach, unless the button beside it already says so
		if reach and reach.index ~= pick.index then
			button("All", 0.735, "violet", words(reach.index), reach.total, true, reach.index, 0)
		end
	end

	draw = function(state: any)
		if not state then
			return
		end
		last = state
		local path, reach = machine.path(state), machine.reach(state)
		if not chosen or not path[1] or chosen < path[1].index then
			chosen = if path[1] then path[1].index else nil
		end
		Ui.setCoins(coins, state.coins)
		-- redrawn only when a price label or a button would read differently
		local paid = 0
		for _, stop in path do
			paid += if stop.total <= state.coins then 1 else 0
		end
		if changed("path", state.tier, chosen, paid, machine.here(state)) then
			drawGrid(state, path)
			drawFoot(state, path, reach)
		end
	end

	return { name = machine.name, root = window, draw = draw, notices = kit.notices(compact, 36) }
end

-- what differs between the machines, and how a step is named, for the upgrade card too
ClawPath.Machines = { claw = CLAW, drop = DROP, cannon = CANNON }
ClawPath.nameOf = nameOf

function ClawPath.panel(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	return build(CLAW, parent, compact, actions)
end

function ClawPath.drop(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	return build(DROP, parent, compact, actions)
end

function ClawPath.cannon(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	return build(CANNON, parent, compact, actions)
end

return ClawPath
