-- The prompts on the front of the toy machines (shared/ToyMachines): PLAY, which starts a play at once and says
-- what a press will spend, and under it on the same card ODDS, which opens the chances. What a play costs
-- floats at the machine's opening on its owner's screen (client/Plays).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)
local ToyMachines = require(Shared.ToyMachines)
local Build = require(script.Parent.Build)

local PlayPrompts = {}

-- both prompts of one machine, on its PromptPoint
function PlayPrompts.build(id: string, point: BasePart): (ProximityPrompt, ProximityPrompt)
	local entry = ToyMachines.get(id)
	local name = string.sub(entry.machine, 1, -8)
	local play = Build.prompt(point, name, "Play", entry.title, entry.style,
		{ PromptPriced = true, PromptGroup = entry.machine, PromptRow = 1, PromptRowIcon = "play", PromptCard = true })
	local odds = Build.prompt(point, name .. "Odds", "Odds", entry.title, entry.style,
		{ PromptGroup = entry.machine, PromptRow = 2, PromptRowIcon = "luck" })
	odds.KeyboardKeyCode, odds.GamepadKeyCode = Enum.KeyCode.F, Enum.KeyCode.DPadDown
	return play, odds
end

-- what a play costs right now, on the button of each machine
function PlayPrompts.price(prompts: { [string]: ProximityPrompt }, data: any)
	local fee, ticket = Rules.playFee(data, Economy, data.tier)
	local have = { claw = if ticket then 1 else 0, drop = data.capsules, cannon = data.fuses }
	for _, entry in ToyMachines.List do
		local prompt = prompts[entry.id]
		local coins = entry.id == "claw" and not ticket
		-- too broke for this machine: a press is the free Common play
		local free = coins and (fee == 0 or (data.coins < fee and Rules.playFee(data, Economy, 1) == 0))
		local can = if coins then free or data.coins >= fee else have[entry.id] > 0
		-- what a press will spend is on the button before it: nobody pays by surprise
		prompt.ActionText = if coins then (if not free then "Play" elseif data.tier > 1 and fee > 0 then "Free Common play" else "Play free") elseif can then `Play: 1 {entry.one}` else `No {entry.one}s yet`
		prompt:SetAttribute("PromptPrice", if coins and not free then Build.commas(fee) else nil)
		prompt:SetAttribute("PromptAfford", can)
		prompt:SetAttribute("PromptHave", data[entry.pays]) -- how many are left, for the card
		prompt:SetAttribute("PromptFace", if can then nil else "grey")
	end
end

return PlayPrompts
