-- The stands beside the toy machines that a play starts from (shared/PlayStands). The server builds the
-- table and its prompt, and says on the prompt what a play costs; the pile on it is drawn by each
-- owner's client (client/PlayStand), which also makes it bob.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Economy)
local Layout = require(Shared.MapLayout)
local PlayStandModels = require(Shared.Models.PlayStandModels)
local PlayStands = require(Shared.PlayStands)
local Rules = require(Shared.Rules)
local Build = require(script.Parent.Build)
local ModelLoader = require(script.Parent.ModelLoader)

local PlayStand = {}

local built: { [Instance]: { [string]: Model } } = {} -- rooms are never taken down

local function spec(id: string): any
	for _, item: any in Layout.items do
		if item.id == id then
			return item
		end
	end
	error("MapLayout.json has no item " .. id)
end

-- builds all three and returns their prompts, by PlayStands' `play`: the one that plays at once, and
-- under it on the same card, as `<play>Odds`, the one that opens the chances
function PlayStand.build(room: Instance, place: (spec: any) -> CFrame): { [string]: ProximityPrompt }
	local prompts = {}
	built[room] = {}
	for _, stand in PlayStands.List do
		local item = spec(stand.id)
		local frame = place(item)
		local model = Build.model(room, stand.name)
		local point = Build.part(model, { Name = "PromptPoint", Size = Vector3.one, CFrame = frame * CFrame.new(0, PlayStandModels.Top, item.d / 2),
			Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false })
		model:SetAttribute("Origin", frame)
		model:SetAttribute("Stand", stand.id)
		-- how far to the side of its machine it stands, as the layout has it (shared/PlayStands `play`)
		model:SetAttribute("Aside", math.abs(spec(stand.play).z - item.z))
		built[room][stand.id] = model
		local name = string.sub(stand.machine, 1, -8)
		local play = Build.prompt(point, name, "Play", stand.title, stand.style,
			{ PromptPriced = true, PromptGroup = stand.name, PromptRow = 1, PromptRowIcon = "play", PromptCard = true })
		local odds = Build.prompt(point, name .. "Odds", "Odds", stand.title, stand.style,
			{ PromptGroup = stand.name, PromptRow = 2, PromptRowIcon = "luck" })
		odds.KeyboardKeyCode, odds.GamepadKeyCode = Enum.KeyCode.F, Enum.KeyCode.DPadDown
		prompts[stand.play], prompts[stand.play .. "Odds"] = play, odds
		model:AddTag(PlayStands.Tag)
	end
	return prompts
end

-- in the colors and with the picture of its machine
function PlayStand.dress(room: Instance, id: string, rarity: string)
	local model = built[room][id]
	if model:GetAttribute("Look") == rarity then
		return
	end
	ModelLoader.dress(model, PlayStandModels.parts(id, rarity), model:GetAttribute("Origin"))
	model:SetAttribute("Look", rarity)
end

-- moves a stand along the wall so the gap to its machine is the same whatever the machine is built as.
-- `reach` is how far that machine comes to the side
function PlayStand.beside(room: Instance, id: string, reach: number)
	local model = built[room][id]
	local own = PlayStands.reach(PlayStandModels.parts(id, model:GetAttribute("Look")))
	local aside = reach + PlayStands.Gap + own
	local by = aside - (model:GetAttribute("Aside") :: number)
	if math.abs(by) < 0.01 then
		return
	end
	local origin = model:GetAttribute("Origin") :: CFrame
	local moved = CFrame.new(origin.RightVector * by) -- every stand is to its machine's +X
	model:PivotTo(moved * model:GetPivot())
	model:SetAttribute("Origin", moved * origin)
	model:SetAttribute("Aside", aside)
end

-- a stand is only there with its machine: the Toy Cannon is under a cover at first
function PlayStand.open(room: Instance, id: string, on: boolean)
	built[room][id].Parent = if on then room else nil
end

-- what a play costs right now, on the button of each stand
function PlayStand.price(prompts: { [string]: ProximityPrompt }, data: any)
	local fee, ticket = Rules.playFee(data, Economy, data.tier)
	local have = { tickets = if ticket then 1 else 0, capsules = data.capsules, fuses = data.fuses }
	for _, stand in PlayStands.List do
		local prompt = prompts[stand.play]
		local coins = stand.id == "tickets" and not ticket
		-- too broke for this machine: a press is the free Common play
		local free = coins and (fee == 0 or (data.coins < fee and Rules.playFee(data, Economy, 1) == 0))
		local can = if coins then free or data.coins >= fee else have[stand.id] > 0
		-- what a press will spend is on the button before it: nobody pays by surprise
		prompt.ActionText = if coins then (if not free then "Play" elseif data.tier > 1 and fee > 0 then "Free Common play" else "Play free") elseif can then `Play: 1 {stand.one}` else `No {stand.one}s yet`
		prompt:SetAttribute("PromptPrice", if coins and not free then Build.commas(fee) else nil)
		prompt:SetAttribute("PromptAfford", can)
		prompt:SetAttribute("PromptFace", if can then nil else "grey")
	end
end

-- a wall moved: `shiftOf` says how far a layout item went
function PlayStand.shift(room: Instance, shiftOf: (spec: any) -> CFrame)
	for id, model in built[room] do
		local shift = shiftOf(spec(id))
		model:PivotTo(shift * model:GetPivot())
		model:SetAttribute("Origin", shift * (model:GetAttribute("Origin") :: CFrame))
	end
end

return PlayStand
