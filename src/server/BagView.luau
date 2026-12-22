-- The bag on a player's back: a few parts welded to the torso. Looks only, no physics.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Flush = require(ReplicatedStorage.Shared.Flush)
local Build = require(script.Parent.Build)

local BagView = {}

local NAME = "BagOnBack"

function BagView.wear(character: Model?, bag: any)
	if not character then
		return
	end
	local old = character:FindFirstChild(NAME)
	if old then
		old:Destroy()
	end
	local torso = (character:FindFirstChild("UpperTorso")
		or character:FindFirstChild("Torso")
		or character:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not torso then
		return
	end
	local model = Build.model(character, NAME)
	-- the pack grows a little with each bag
	local s = 0.8 + bag.index * 0.05
	local color = Color3.fromRGB(bag.color[1], bag.color[2], bag.color[3])
	local trim = Color3.fromRGB(bag.trim[1], bag.trim[2], bag.trim[3])
	local back = torso.Size.Z / 2
	local function piece(size: Vector3, at: Vector3, paint: Color3)
		local part = Build.part(model, {
			Name = "Bag",
			Size = size * s,
			-- +Z is behind the character
			CFrame = torso.CFrame * CFrame.new(at.X * s, at.Y * s, back + at.Z * s),
			Color = paint,
			Anchored = false,
			CanCollide = false,
			CanQuery = false,
			Massless = true,
		})
	end
	piece(Vector3.new(1.4, 1.5, 0.7), Vector3.new(0, 0, 0.35), color) -- body
	piece(Vector3.new(1.5, 0.45, 0.8), Vector3.new(0, 0.65, 0.4), trim) -- flap
	piece(Vector3.new(1, 0.6, 0.25), Vector3.new(0, -0.35, 0.8), trim) -- pocket
	piece(Vector3.new(0.3, 0.3, 0.1), Vector3.new(0, 0.45, 0.83), color) -- button
	-- before the welds, so that only the piece itself moves
	Flush.separate(model:GetDescendants(), nil, true)
	for _, part in model:GetChildren() do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = torso
		weld.Part1 = part :: BasePart
		weld.Parent = part
	end
end

return BagView
