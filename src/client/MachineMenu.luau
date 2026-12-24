-- The menu of Toy Drop and of the Toy Cannon: the toys the machine holds, how a round goes, how many the
-- player has, and the full odds behind a button, before PLAY. What differs is a Kind (DropMenu, CannonMenu).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rarity = require(Shared:WaitForChild("Rarity"))

local Anim = require(script.Parent.Anim)
local ClawMenu = require(script.Parent.ClawMenu)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Theme = require(script.Parent.Theme)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local MachineMenu = {}

export type Kind = {
	name: string, -- of the window
	title: string,
	rim: Color3,
	wide: { number }, -- of the title: on a phone, elsewhere
	icon: string, -- of one play
	words: { string }, -- one of them, several, and what the button says without any
	count: (any) -> number,
	coming: (any) -> string, -- how the next one is made
	short: (any) -> string, -- the pop-up without any
	notice: string,
	tip: () -> any,
	steps: { { string } }, -- an icon and a line each
	tier: (any) -> number,
	play: string, -- the message that starts a round
	-- writes the odds; `line` and `chips` are ClawMenu.oddsList's
	odds: (line: any, chips: any, tier: any, names: { string }, color: Color3, heading: number, note: number, luck: number) -> (),
}

function MachineMenu.panel(kind: Kind, parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	local kit = Panels.kit
	local window, header = kit.frame(parent, compact, kind.rim, kind.title, kind.wide[if compact then 1 else 2])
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
		-- how many plays
		local have = kind.count(state)
		local high = if compact then 58 else 104
		local card = Ui.card({ Name = "Plays", Size = UDim2.new(1, 0, 0, high), BackgroundColor3 = C.card, Parent = side }, kind.rim)
		Icons.new(kind.icon, high - 14, card).Position = UDim2.fromOffset(8, 7)
		Ui.text({ Position = UDim2.fromOffset(high + 6, if compact then 5 else 10), Size = UDim2.new(1, -high - 14, 0.52, 0), FontFace = Theme.Fonts.value,
			TextSize = if compact then 21 else 36, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false,
			Text = `{have} {if have == 1 then kind.words[1] else kind.words[2]}`, Parent = card })
		Ui.text({ Position = UDim2.new(0, high + 6, 0.58, 0), Size = UDim2.new(1, -high - 14, 0.32, 0), FontFace = Theme.Fonts.body,
			TextSize = if compact then 11 else 17, TextColor3 = C.soft, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false,
			Text = kind.coming(state), Parent = card })
		Tooltip.attach(card, kind.tip, { tap = true })
		-- how it goes
		local button = if compact then 50 else 82
		local small = if compact then 0 else 62
		local from = high + (if compact then 6 else 16)
		local each = (tall - from - button - small - (if compact then 8 else 28)) / #kind.steps
		for i, step in kind.steps do
			local size = math.min(each - 4, if compact then 30 else 46)
			Icons.new(step[1], size, side).Position = UDim2.fromOffset(4, from + (i - 1) * each + (each - size) / 2)
			Ui.text({ Position = UDim2.fromOffset(size + 14, from + (i - 1) * each), Size = UDim2.new(1, -size - 16, 0, each), FontFace = Theme.Fonts.body,
				TextSize = if compact then 11 else 17, TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left, Text = step[2], Parent = side })
		end
		local ready = have > 0
		local play: Ui.Button
		play = Ui.button({ parent = side, face = if ready then "lime" else "grey", text = if ready then "PLAY" else kind.words[3], icon = kind.icon,
			size = if compact then UDim2.fromOffset(154, button) else UDim2.fromOffset(right, button), anchor = Vector2.new(1, 1), position = UDim2.fromScale(1, 1),
			textSize = if compact then 20 else 34 }, function()
			if ready then
				actions.close()
				actions.send(kind.play)
			else
				Anim.shake(play.body)
				actions.warn(kind.short(state), { kind = kind.notice })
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
		local tier = state.tiers[kind.tier(state)]
		local trim = Rarity.Info[tier.rarity].trim
		local color = Color3.fromRGB(trim[1], trim[2], trim[3])
		Ui.setCoins(coins, state.coins)
		local luck = if state.luck then state.luck.other else 1
		if changed("stage", odds, kind.tier(state), luck) then
			stage:ClearAllChildren()
			Ui.round(9, stage)
			if odds then
				local line, chips = ClawMenu.oddsList(stage, compact)
				local names = {}
				for i, toy in tier.toys do
					names[i] = toy.name
				end
				kind.odds(line, chips, tier, names, color, if compact then 15 else 22, if compact then 11 else 16, luck)
			else
				Anim.stagger(ClawMenu.drawToys(stage, tier, color, compact), { from = 0.6 })
			end
			Ui.rim(stage, color)
		end
		if changed("side", odds, kind.count(state), kind.coming(state)) then
			drawSide(state, tier, color)
		end
	end

	return { name = kind.name, root = window, draw = draw, notices = kit.notices(compact, 36) }
end

return MachineMenu
