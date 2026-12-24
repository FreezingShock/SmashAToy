-- After a machine reaches a new rarity: the machine before and after, and for the claw what a toy is
-- worth and what a coin play costs now. One card, one button.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Economy"))
local Pool = require(Shared:WaitForChild("Pool"))
local Rarity = require(Shared:WaitForChild("Rarity"))

local ClawPath = require(script.Parent.ClawPath)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local UpgradeResult = {}

local function colorOf(rarity: string): Color3
	local trim = Rarity.Info[rarity].trim
	return Color3.fromRGB(trim[1], trim[2], trim[3])
end

-- `machine` is "claw", "drop" or "cannon"; `change` is "fromTier fromStage toTier"
function UpgradeResult.panel(parent: Instance, compact: boolean, actions: Panels.Actions, machine: string?, change: string?): Panels.Panel
	local id = machine or "claw"
	local fromTier, fromStage, tier = string.match(change or "", "(%d+) (%d+) (%d+)")
	local a, s, b = tonumber(fromTier) or 1, tonumber(fromStage) or 1, tonumber(tier) or 2
	local kind = ClawPath.Machines[id]
	local rarity = Rarity.Order[b]
	local kit = Panels.kit
	local window, header = kit.frame(parent, compact, kind.rim, `{kind.title} UPGRADED`, if compact then 380 else 620)
	local coins = kit.closeAndCoins(header, compact, actions.close)

	local wide, top = if compact then 804 else 1120, if compact then 62 else 108
	local picture = if compact then 112 else 196
	local function centred(name: string, said: string, y: number, height: number, size: number, color: Color3, x: number?, w: number?): TextLabel
		local label = Ui.text({ Name = name, Position = UDim2.fromOffset(x or 0, y), Size = UDim2.fromOffset(w or wide, height), TextSize = size,
			TextColor3 = color, Text = said, Parent = window })
		Theme.outline(label, nil, 0.08)
		return label
	end
	local y = top
	centred("Rarity", `{string.upper(rarity)} TOYS!`, y, if compact then 36 else 66, if compact then 34 else 62, colorOf(rarity))
	y += if compact then 38 else 76
	for i, side in { { tier = a, stage = s }, { tier = b, stage = 1 } } do
		local x = wide / 2 + (if i == 1 then -picture - 60 else 60)
		local spot = Ui.clear({ Name = if i == 1 then "Before" else "After", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(picture, picture), Parent = window })
		if side.tier >= 1 then
			local name = `{id}_{string.lower(Rarity.Order[side.tier])}`
			-- the claw has a picture of each rarity; the others have one of the machine
			Icons.new(if Icons.ready(name) then name elseif id == "claw" then "machine" else id, picture, spot)
			centred("Name" .. i, ClawPath.nameOf(side.tier, side.stage), y + picture, 28,
				if compact then 18 else 28, colorOf(Rarity.Order[side.tier]), x, picture)
		else
			centred("Name" .. i, "NOT BUILT", y + picture, 28, if compact then 18 else 28, C.muted, x, picture)
		end
	end
	centred("Arrow", ">", y, picture, if compact then 40 else 70, C.text, wide / 2 - 40, 80)
	y += picture + (if compact then 32 else 48)
	if id == "claw" then
		local now, was = Economy.ToyTiers[b], Economy.ToyTiers[a]
		local function worth(info: any, tier: number, stage: number): string
			return Ui.number(math.floor(info.value * Pool.pay(Economy, tier, stage) + 0.5))
		end
		centred("Worth", `A toy is worth about {worth(was, a, s)} > {worth(now, b, 1)}`, y, 26, if compact then 17 else 28, C.green)
		y += if compact then 24 else 38
		centred("Play", `A coin play costs {Ui.number(Pool.price(Economy, a, s))} > {Ui.number(Pool.price(Economy, b, 1))}`, y, 26, if compact then 15 else 24, C.soft)
	end

	local go = Ui.button({ parent = window, face = "lime", text = "CONTINUE", anchor = Vector2.new(0.5, 1),
		size = UDim2.fromOffset(if compact then 260 else 420, if compact then 46 else 84), position = UDim2.new(0.5, 0, 1, if compact then -10 else -22) }, actions.close)
	go.root.Name = "Continue"

	return { name = "upgraded", root = window, draw = function(state: any)
		Ui.setCoins(coins, state.coins)
	end }
end

return UpgradeResult
