-- The gloves on a player's hands (Shared/Models/Gloves), welded on by the server so everyone sees
-- them. They fit the hand they are on, so bigger and smaller bodies wear them to scale. They are put
-- away while a weapon is held, so they never cover its grip.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Gloves = require(ReplicatedStorage.Shared.Models.Gloves)
local Build = require(script.Parent.Build)

local GloveView = {}

local NAME = "Gloves"
local watched: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function refresh(character: Model)
	local model = character:FindFirstChild(NAME)
	if not model then
		return
	end
	local holding = character:FindFirstChildOfClass("Tool") ~= nil
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			part.Transparency = if holding then 1 else part:GetAttribute("Shown")
		end
	end
end

local function watch(character: Model)
	if watched[character] then
		return
	end
	watched[character] = true
	local function changed(child: Instance)
		if child:IsA("Tool") then
			refresh(character)
		end
	end
	character.ChildAdded:Connect(changed)
	character.ChildRemoved:Connect(changed)
end

-- the hand part, its R6 arm standing in for it, and how far below its middle the fist is
local function handOf(character: Model, side: string): (BasePart?, number)
	local hand = character:FindFirstChild(side .. "Hand")
	if hand and hand:IsA("BasePart") then
		return hand, 0
	end
	local arm = character:FindFirstChild(side .. " Arm")
	if arm and arm:IsA("BasePart") then
		return arm, arm.Size.Y / 2 - arm.Size.X * 0.2
	end
	return nil, 0
end

function GloveView.wear(character: Model?, tier: number)
	if not character then
		return
	end
	local old = character:FindFirstChild(NAME)
	if old then
		old:Destroy()
	end
	if tier <= 0 then
		return -- bare hands
	end
	local model = Instance.new("Model")
	model.Name = NAME
	model:SetAttribute("Tier", tier)
	for side, specs in { Right = Gloves.get(tier), Left = Gloves.mirrored(tier) } do
		local hand, down = handOf(character, side)
		if not hand then
			continue
		end
		local scale = math.clamp(hand.Size.X, 0.6, 2.5)
		local at = hand.CFrame * CFrame.new(0, -down, 0)
		for _, spec in specs do
			local part = Build.piece(model, spec, at, scale)
			part.Name = side
			part.Anchored = false
			part.CanCollide = false
			part.CanQuery = false
			part.Massless = true
			part:SetAttribute("Shown", part.Transparency)
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = hand
			weld.Part1 = part
			weld.Parent = part
		end
	end
	model.Parent = character
	watch(character)
	refresh(character)
end

return GloveView
