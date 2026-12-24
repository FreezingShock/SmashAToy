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

-- builds all three and returns their prompts, by PlayStands' `play`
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
		built[room][stand.id] = model
		prompts[stand.play] = Build.prompt(point, string.sub(stand.machine, 1, -8), "Play", stand.title, stand.style, { PromptPriced = true })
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
		local can = if coins then data.coins >= fee else have[stand.id] > 0
		prompt.ActionText = if coins then "Play" elseif can then `Play: 1 {stand.one}` else `No {stand.one}s yet`
		prompt:SetAttribute("PromptPrice", if coins then Build.commas(fee) else nil)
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
