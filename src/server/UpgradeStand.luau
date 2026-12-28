-- The small stand beside each toy machine that upgrades it (shared/ToyMachines, Models/UpgradeStandModels).
-- It is rebuilt with its machine, says the stage and the price of the next one, and in reach of it the
-- client opens the upgrade card (client/UpgradeCard), which does the buying.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)
local Fonts = require(Shared.Fonts)
local Layout = require(Shared.MapLayout)
local Rarity = require(Shared.Rarity)
local Rules = require(Shared.Rules)
local ToyMachines = require(Shared.ToyMachines)
local UpgradeStandModels = require(Shared.Models.UpgradeStandModels)
local Build = require(script.Parent.Build)
local ModelLoader = require(script.Parent.ModelLoader)

local UpgradeStand = {}

local REACH = 7 -- studs: shorter than PLAY's, so the machine keeps E until the player is at the stand

local built: { [Instance]: { [string]: Model } } = {} -- rooms are never taken down

local function spec(id: string): any
	for _, item: any in Layout.items do
		if item.id == id then
			return item
		end
	end
	error("MapLayout.json has no item " .. id)
end

-- builds all three and returns their prompts, by the machine's id
function UpgradeStand.build(room: Instance, place: (spec: any) -> CFrame): { [string]: ProximityPrompt }
	local prompts = {}
	built[room] = {}
	for _, entry in ToyMachines.List do
		local item = spec(entry.id .. "-stand")
		local frame = place(item)
		local model = Build.model(room, entry.stand)
		local point = Build.part(model, { Name = "PromptPoint", Size = Vector3.one, CFrame = frame * CFrame.new(0, UpgradeStandModels.Prompt, item.d / 2),
			Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false })
		model:SetAttribute("Origin", frame)
		model:SetAttribute("Machine", entry.id)
		-- how far to the side of its machine it stands, as the layout has it
		model:SetAttribute("Aside", math.abs(spec(entry.id).z - item.z))
		built[room][entry.id] = model
		local prompt = Build.prompt(point, string.sub(entry.machine, 1, -8) .. "Upgrade", "Upgrade", entry.title, "machine", { UpgradeCard = entry.id })
		prompt.MaxActivationDistance = REACH
		prompts[entry.id] = prompt
		model:AddTag(ToyMachines.Tag)
	end
	return prompts
end

-- words on one of its plates; a price gets a coin before it
local function write(model: Model, plate: string, said: string, color: Color3, font: Font, coin: boolean?)
	local part = model:FindFirstChild(plate) :: BasePart?
	if not part or part:GetAttribute("Says") == said then
		return
	end
	part:SetAttribute("Says", said)
	part:ClearAllChildren()
	local label = Build.label(part, said, color)
	label.FontFace = font
	local outline = Instance.new("UIStroke")
	outline.Color, outline.Thickness = Color3.fromRGB(10, 6, 24), 2
	outline.Parent = label
	if coin then
		Build.price(part, label, "coin")
	end
end

-- Every word at once: a step is paid for a few seconds before its machine and stand are rebuilt, and the
-- stage must never disagree with what is next.
local function say(model: Model, data: any)
	local id = model:GetAttribute("Machine") :: string
	local tier, stage = data.tier, data.clawStage
	if id == "drop" then
		tier, stage = data.dropTier, data.dropStage
	elseif id == "cannon" then
		tier, stage = data.cannonTier, data.cannonStage
	end
	local rarity = Rarity.Order[tier]
	write(model, "Rarity", string.upper(rarity), Config.Rarity[rarity].color:Lerp(Color3.new(1, 1, 1), 0.25), Fonts.name)
	write(model, "Stage", `STAGE {stage}`, Color3.new(1, 1, 1), Fonts.name)
	local following = ToyMachines.next(data, Economy, id)
	local color = if following.rarity then Config.Rarity[following.rarity].color else Color3.new(1, 1, 1)
	write(model, "Next", following.says, color:Lerp(Color3.new(1, 1, 1), 0.25), Fonts.name)
	if following.price then
		write(model, "Price", Build.commas(following.price), Color3.new(1, 1, 1), Fonts.value, true)
	else
		write(model, "Price", if following.top then "MAX" else "LOCKED", Color3.fromRGB(255, 236, 150), Fonts.name)
	end
end

-- Builds it as the stage its machine is, that far from it. `reach` is how far that machine comes to the side
function UpgradeStand.dress(room: Instance, id: string, rarity: string, stage: number, reach: number)
	local model = built[room][id]
	local look = `{rarity} {stage}`
	if model:GetAttribute("Look") == look then
		return
	end
	local parts = UpgradeStandModels.parts(id, rarity, stage)
	local origin = model:GetAttribute("Origin") :: CFrame
	local aside = reach + ToyMachines.Gap + ToyMachines.reach(parts)
	local moved = CFrame.new(origin.RightVector * (aside - (model:GetAttribute("Aside") :: number))) -- it is to its machine's +X
	model:PivotTo(moved * model:GetPivot())
	model:SetAttribute("Origin", moved * origin)
	model:SetAttribute("Aside", aside)
	ModelLoader.dress(model, parts, moved * origin)
	-- the plain price of the next step; an owner's own follows with their state
	local tier = table.find(Rarity.Order, rarity) :: number
	local data = Rules.newData() :: any
	data.tier, data.clawStage = if id == "claw" then tier else #Rarity.Order, stage
	data.dropTier, data.dropStage, data.cannonTier, data.cannonStage = tier, stage, tier, stage
	say(model, data)
	model:SetAttribute("Rarity", rarity) -- its outline has the machine's colors
	model:SetAttribute("Look", look) -- last: the owner's screen plays the change when it sees this
end

-- what the next step is and costs right now
function UpgradeStand.price(room: Instance, data: any)
	for id, model in built[room] do
		if id ~= "cannon" or data.cannonTier > 0 then
			say(model, data)
		end
	end
end

-- a wall moved: `shiftOf` says how far a layout item went
function UpgradeStand.shift(room: Instance, shiftOf: (spec: any) -> CFrame)
	for id, model in built[room] do
		local shift = shiftOf(spec(id .. "-stand"))
		model:PivotTo(shift * model:GetPivot())
		model:SetAttribute("Origin", shift * (model:GetAttribute("Origin") :: CFrame))
	end
end

return UpgradeStand
