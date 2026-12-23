-- Toy Drop's menu: the toys its cups are filled from, how a drop goes, the capsules, and the full odds
-- behind a button, before PLAY.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Economy"))
local Odds = require(Shared:WaitForChild("Odds"))
local Rarity = require(Shared:WaitForChild("Rarity"))

local Anim = require(script.Parent.Anim)
local ClawMenu = require(script.Parent.ClawMenu)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local DropMenu = {}

local STEPS = {
	{ "drop_cups_right", "Seven toys wait in the cups. You win the one you land on." },
	{ "drop_wind_right", `{Economy.Drop.cards} cards change the board: wind, toys moving, gold pegs.` },
	{ "drop_gold", `Every gold peg you hit adds {math.round(Economy.Drop.pegValue * 100)}% value.` },
	{ "play", `Nudge {Economy.Drop.nudges} times as the ring closes to steer the bounce.` },
}

local function drawOdds(stage: Frame, tier: any, color: Color3, compact: boolean)
	local line, chips = ClawMenu.oddsList(stage, compact)
	local heading, note = if compact then 15 else 22, if compact then 11 else 16
	local names = {}
	for i, toy in tier.toys do
		names[i] = toy.name
	end
	line("Every drop wins the toy it lands on", C.cream, heading)
	line(`All seven toys are on show, with their trait and size, before you let go. The chance of each cup stands under it and follows the capsule all the way down, before your nudges. {Odds.Note}`,
		C.soft, note)
	line(`{tier.rarity} toys, for each cup`, color:Lerp(C.text, 0.3), heading)
	chips(Odds.toys(names), nil, color)
	line("No toy is in two cups while there are enough different ones.", C.soft, note)
	line(`Each of the {Economy.Drop.cards} cards`, C.cream, heading)
	chips(Odds.dropCards(), nil, C.edge)
	line(`Without wind a bounce goes left or right as often. Each wind card moves that by {math.round(Economy.Drop.gust * 100)} points. A perfect nudge always works, a good one {math.round(Economy.Drop.goodChance * 100)}% of the time.`,
		C.soft, note)
	line("Trait in the two star cups, at the ends", C.gold, heading)
	chips(Odds.starTraits(), "trait_", C.edge)
	line("Trait in the other cups", C.cream, heading)
	chips(Odds.traits(), "trait_", C.edge)
	line("Size, in every cup", C.cream, heading)
	chips(Odds.sizes(), "size_", C.edge)
	line(`A capsule comes from every {Economy.Drop.every} toys you smash. Capsules are never sold.`, C.cream, note)
end

function DropMenu.panel(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	local kit = Panels.kit
	local window, header = kit.frame(parent, compact, C.pink, "TOY DROP", if compact then 210 else 360)
	local coins = kit.closeAndCoins(header, compact, actions.close)
	local pad, top = if compact then 16 else 28, if compact then 64 else 100
	local inner = (if compact then 804 else 1120) - pad * 2
	local tall = (if compact then 350 else 620) - top - pad
	local gap = if compact then 14 else 22
	local right = if compact then 266 else 372
	local stage = Ui.box({ Name = "Stage", Position = UDim2.fromOffset(pad, top), Size = UDim2.fromOffset(inner - right - gap, tall),
		BackgroundColor3 = C.well, Parent = window }, 9)
	local side = Ui.clear({ Name = "Side", Position = UDim2.fromOffset(pad + inner - right, top), Size = UDim2.fromOffset(right, tall), Parent = window })

	local last: any = nil
	local odds = false
	local changed = Panels.changes()
	local draw: (any) -> ()

	local function drawSide(state: any, tier: any, color: Color3)
		kit.clear(side)
		-- the capsules
		local high = if compact then 58 else 104
		local card = Ui.card({ Name = "Capsules", Size = UDim2.new(1, 0, 0, high), BackgroundColor3 = C.card, Parent = side }, C.pink)
		Icons.new("capsule", high - 14, card).Position = UDim2.fromOffset(8, 7)
		Ui.text({ Position = UDim2.fromOffset(high + 6, if compact then 5 else 10), Size = UDim2.new(1, -high - 14, 0.52, 0), FontFace = Theme.Fonts.value,
			TextSize = if compact then 21 else 36, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false,
			Text = `{state.capsules} {if state.capsules == 1 then "CAPSULE" else "CAPSULES"}`, Parent = card })
		Ui.text({ Position = UDim2.new(0, high + 6, 0.58, 0), Size = UDim2.new(1, -high - 14, 0.32, 0), FontFace = Theme.Fonts.body,
			TextSize = if compact then 11 else 17, TextColor3 = C.soft, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false,
			Text = `Next one: {state.capsuleToys} of {Economy.Drop.every} toys smashed`, Parent = card })
		Tooltip.attach(card, Tips.capsule, { tap = true })
		-- how it goes
		local button = if compact then 50 else 82
		local small = if compact then 0 else 62
		local from = high + (if compact then 6 else 16)
		local each = (tall - from - button - small - (if compact then 8 else 28)) / #STEPS
		for i, step in STEPS do
			local size = math.min(each - 4, if compact then 30 else 46)
			Icons.new(step[1], size, side).Position = UDim2.fromOffset(4, from + (i - 1) * each + (each - size) / 2)
			Ui.text({ Position = UDim2.fromOffset(size + 14, from + (i - 1) * each), Size = UDim2.new(1, -size - 16, 0, each), FontFace = Theme.Fonts.body,
				TextSize = if compact then 11 else 17, TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left, Text = step[2], Parent = side })
		end
		local ready = state.capsules > 0
		local play: Ui.Button
		play = Ui.button({ parent = side, face = if ready then "lime" else "grey", text = if ready then "PLAY" else "NO CAPSULE", icon = "capsule",
			size = if compact then UDim2.fromOffset(154, button) else UDim2.fromOffset(right, button), anchor = Vector2.new(1, 1), position = UDim2.fromScale(1, 1),
			textSize = if compact then 20 else 34 }, function()
			if ready then
				actions.close()
				actions.send("dropPlay")
			else
				Anim.shake(play.body)
				actions.warn(`Smash {Economy.Drop.every - state.capsuleToys} more for a capsule.`, { kind = "capsule" })
			end
		end)
		play.root.Name = "Play"
		Ui.button({ parent = side, face = "violet", text = if odds then "TOYS" else "ODDS", glow = false,
			icon = if odds then "toys" elseif Icons.ready("odds") then "odds" else nil,
			size = if compact then UDim2.fromOffset(102, 44) else UDim2.fromOffset(right, small), anchor = Vector2.new(0, 1),
			position = if compact then UDim2.new(0, 0, 1, -3) else UDim2.new(0, 0, 1, -button - 12), textSize = if compact then 18 else 26 }, function()
			odds = not odds
			draw(last)
		end)
	end

	draw = function(state: any)
		if not state then
			return
		end
		last = state
		local tier = state.tiers[state.dropTier]
		local trim = Rarity.Info[tier.rarity].trim
		local color = Color3.fromRGB(trim[1], trim[2], trim[3])
		Ui.setCoins(coins, state.coins)
		if changed("stage", odds, state.dropTier) then
			stage:ClearAllChildren()
			Ui.round(9, stage)
			if odds then
				drawOdds(stage, tier, color, compact)
			else
				Anim.stagger(ClawMenu.drawToys(stage, tier, color, compact), { from = 0.6 })
			end
			Ui.rim(stage, color)
		end
		if changed("side", odds, state.capsules, state.capsuleToys) then
			drawSide(state, tier, color)
		end
	end

	return { name = "drop", root = window, draw = draw }
end

return DropMenu
