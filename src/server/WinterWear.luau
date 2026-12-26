-- Dresses a character model for winter: a scarf, and a Santa hat where nothing else is on the head.
-- The pieces are loose parts welded to the head, so idles and the player's size carry them along.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Santa = require(Shared.Models.Props.Santa)
local Winter = require(Shared.Winter)

local WinterWear = {}

-- the hall's cast (shared/Cast): most of them have a hat of their own already
local CAST: { [string]: { scarf: { number }, hat: boolean? } } = {
	rusty = { scarf = Winter.RED },
	pip = { scarf = Winter.CYAN },
	nova = { scarf = Winter.GOLD },
	gus = { scarf = Winter.RED, hat = true },
	keeper_tools = { scarf = Winter.GOLD },
	keeper_bags = { scarf = Winter.RED },
}
local STATUES = { Winter.RED, Winter.CYAN, Winter.GOLD }

local function wear(model: Model, pieces: { Santa.Piece })
	local head = model:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	local group = model:FindFirstChild("WinterWear") or Instance.new("Model")
	group.Name = "WinterWear"
	group.Parent = model
	-- the classic head is drawn a quarter larger than its part
	local mesh = head:FindFirstChildOfClass("SpecialMesh")
	local k = head.Size.Y * (if mesh then mesh.Scale.Y else 1)
	for _, piece in pieces do
		local rot = piece.rot or { 0, 0, 0 }
		local part = Instance.new("Part")
		part.Name = piece.name
		part.Size = Vector3.new(piece.size[1], piece.size[2], piece.size[3]) * k
		part.CFrame = head.CFrame * CFrame.new(Vector3.new(piece.pos[1], piece.pos[2], piece.pos[3]) * k)
			* CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
		part.Color = Color3.fromRGB(piece.color[1], piece.color[2], piece.color[3])
		part.Material = Enum.Material.Fabric
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = false, false, false, false
		part.Massless, part.CastShadow = true, false
		part.Parent = group
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = head, part
		weld.Parent = part
	end
end

function WinterWear.cast(model: Model, id: string)
	local look = Winter.enabled and CAST[id]
	if not look then
		return
	end
	wear(model, Santa.scarf(look.scarf))
	if look.hat then
		wear(model, Santa.Hat)
	end
end

-- An owner's statue keeps whatever they wear on their head; a bare one gets the hat.
function WinterWear.statue(model: Model, room: number)
	if not Winter.enabled then
		return
	end
	wear(model, Santa.scarf(STATUES[(room - 1) % #STATUES + 1]))
	for _, d in model:GetDescendants() do
		if d:IsA("Accessory") and d.AccessoryType == Enum.AccessoryType.Hat then
			return
		end
	end
	wear(model, Santa.Hat)
end

return WinterWear
