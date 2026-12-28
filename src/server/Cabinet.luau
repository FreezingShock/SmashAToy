-- The toy collection cabinet against a room's right wall. The server only builds the case and says on it
-- what has been won; every client puts up the shelves, a page at a time, and stands the toys on them
-- itself (client/Collection), only near it, so six full rooms cost a phone nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Collection = require(Shared.Collection)
local Traits = require(Shared.Traits)
local Build = require(script.Parent.Build)
local PixelSign = require(script.Parent.PixelSign)
local ToyList = require(script.Parent.ToyList)

local Cabinet = {}

local CASE = Color3.fromRGB(40, 32, 70)
local BACK = Color3.fromRGB(24, 20, 46)
local METAL = Color3.fromRGB(154, 167, 184)
local GOLD = Color3.fromRGB(255, 196, 61)

-- `frame` is the cabinet's middle on the floor, its front towards +Z
function Cabinet.build(parent: Instance, frame: CFrame, width: number)
	local function part(name: string, size: Vector3, at: Vector3, color: Color3, extra: { [string]: any }?): Part
		local props: { [string]: any } = { Name = name, Size = size, CFrame = frame * CFrame.new(at), Color = color }
		for key, value in extra or {} do
			props[key] = value
		end
		return Build.part(parent, props)
	end
	local function neon(name: string, size: Vector3, at: Vector3, color: Color3)
		part(name, size, at, color, { Material = Enum.Material.Neon, CanCollide = false, CanQuery = false, CastShadow = false })
	end

	local top = Collection.BASE + Collection.HEIGHT
	local back = -2.35

	part("Plinth", Vector3.new(width, Collection.BASE - 0.4, 4.6), Vector3.new(0, (Collection.BASE - 0.4) / 2, 0.15), CASE)
	neon("PlinthGlow", Vector3.new(width - 1, 0.14, 0.1), Vector3.new(0, 0.16, 2.5), GOLD)
	part("Back", Vector3.new(width, top, 0.3), Vector3.new(0, top / 2, back), BACK, { Material = Enum.Material.Fabric })
	for _, side in { -1, 1 } do
		local x = side * (width / 2 + 0.3)
		part("Pillar", Vector3.new(0.6, top + 0.6, 1.6), Vector3.new(x, (top + 0.6) / 2, back + 0.6), METAL, { Material = Enum.Material.Metal })
		neon("PillarGlow", Vector3.new(0.14, top - 0.6, 0.1), Vector3.new(x, top / 2, back + 1.46), GOLD)
	end
	part("Cornice", Vector3.new(width + 1.2, 0.6, 2), Vector3.new(0, top + 0.3, back + 0.8), METAL, { Material = Enum.Material.Metal })
	neon("CorniceGlow", Vector3.new(width, 0.16, 0.1), Vector3.new(0, top + 0.1, back + 1.82), GOLD)
	PixelSign.new(parent, { name = "ShelfSign", at = frame * CFrame.new(0, top + 1.8, back + 0.3), size = Vector3.new(24, 2.3, 0.3), title = "TOY COLLECTION",
		icon = "trophy", rim = GOLD })
	-- where the client's shelves measure from: the cabinet's middle, on the floor
	local anchor = part("Middle", Vector3.new(0.2, 0.2, 0.2), Vector3.zero, CASE,
		{ Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false })
	anchor:SetAttribute("Width", width)
end

-- says what has been won, one "Find_<toy>" = "trait:size" attribute each; `won` and `finds` are the saved tables
function Cabinet.show(cabinet: Instance, won: { [string]: number }, finds: { [string]: { [string]: number } })
	for _, toy in ToyList.all do
		local found = (won[toy.id] or 0) > 0
		cabinet:SetAttribute("Find_" .. toy.id, if found then Traits.key(Traits.best(finds[toy.id])) else nil)
	end
end

function Cabinet.clear(cabinet: Instance)
	Cabinet.show(cabinet, {}, {})
end

return Cabinet
