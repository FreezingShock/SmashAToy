-- The toy collection cabinet against a room's right wall: stepped shelves, one rarity to a shelf,
-- with a marked place for every toy there is. The server only builds the furniture and says on each
-- place what has been won ("Find" = "trait:size"); every client stands the toys on it itself
-- (client/Collection), only near it, so six full rooms cost a phone nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Collection = require(Shared.Collection)
local Rarity = require(Shared.Rarity)
local Traits = require(Shared.Traits)
local Build = require(script.Parent.Build)
local PixelSign = require(script.Parent.PixelSign)
local ToyList = require(script.Parent.ToyList)

local Cabinet = {}

local CASE = Color3.fromRGB(40, 32, 70)
local BACK = Color3.fromRGB(24, 20, 46)
local METAL = Color3.fromRGB(154, 167, 184)
local GOLD = Color3.fromRGB(255, 196, 61)

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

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

	local counts = {}
	for tier, list in ToyList.byTier do
		counts[tier] = #list
	end
	local shelves = Collection.shelves(counts)
	local rows = #shelves
	local top = Collection.BASE + rows * Collection.RISE
	local back = -2.35

	part("Plinth", Vector3.new(width, Collection.BASE - 0.4, 4.6), Vector3.new(0, (Collection.BASE - 0.4) / 2, 0.15), CASE)
	neon("PlinthGlow", Vector3.new(width - 1, 0.14, 0.1), Vector3.new(0, 0.55, 2.5), GOLD)
	part("Back", Vector3.new(width, top, 0.3), Vector3.new(0, top / 2, back), BACK, { Material = Enum.Material.Fabric })
	for _, side in { -1, 1 } do
		local x = side * (width / 2 + 0.3)
		part("Pillar", Vector3.new(0.6, top + 0.6, 1.6), Vector3.new(x, (top + 0.6) / 2, back + 0.6), METAL, { Material = Enum.Material.Metal })
		neon("PillarGlow", Vector3.new(0.14, top - 0.6, 0.1), Vector3.new(x, top / 2, back + 1.46), GOLD)
	end

	for row, shelf in shelves do
		local _, y, z = Collection.slot(row, 1, shelf.count)
		part("Shelf", Vector3.new(width, 0.4, Collection.DEPTH), Vector3.new(0, y - 0.2, z), CASE, { Material = Enum.Material.Metal })
		-- the front lip in each rarity's colour, as long as its toys reach (the ends run to the pillars)
		for n, group in shelf.groups do
			local from = if n == 1 then -width / 2 else (Collection.slot(row, group.first, shelf.count)) - Collection.PITCH / 2
			local to = if n == #shelf.groups
				then width / 2
				else (Collection.slot(row, group.first + group.count - 1, shelf.count)) + Collection.PITCH / 2
			local info = Rarity.Info[Rarity.Order[group.tier]]
			neon("Lip", Vector3.new(to - from - 0.2, 0.12, 0.1),
				Vector3.new((from + to) / 2, y - 0.06, z + Collection.DEPTH / 2 + 0.05), rgb(info.trim))
		end
		for _, group in shelf.groups do
			for i = 1, group.count do
				local toy = ToyList.byTier[group.tier][i]
				local x = Collection.slot(row, group.first + i - 1, shelf.count)
				local place = part(toy.id, Vector3.new(0.4, 0.4, 0.4), Vector3.new(x, y + 0.2, z), BACK,
					{ Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false })
				place:SetAttribute("Toy", toy.id)
				place:SetAttribute("Tier", group.tier)
			end
		end
	end

	part("Cornice", Vector3.new(width + 1.2, 0.6, 2), Vector3.new(0, top + 0.3, back + 0.8), METAL, { Material = Enum.Material.Metal })
	neon("CorniceGlow", Vector3.new(width, 0.16, 0.1), Vector3.new(0, top + 0.1, back + 1.82), GOLD)
	PixelSign.new(parent, { name = "ShelfSign", at = frame * CFrame.new(0, top + 1.8, back + 0.3), size = Vector3.new(24, 2.3, 0.3), title = "TOY COLLECTION",
		icon = "trophy", rim = GOLD })
end

-- marks every place with what has been won there; `won` and `finds` are the saved tables
function Cabinet.show(cabinet: Instance, won: { [string]: number }, finds: { [string]: { [string]: number } })
	for _, place in cabinet:GetChildren() do
		local id = place:GetAttribute("Toy")
		if id then
			local found = (won[id] or 0) > 0
			place:SetAttribute("Find", if found then Traits.key(Traits.best(finds[id])) else nil)
		end
	end
end

function Cabinet.clear(cabinet: Instance)
	Cabinet.show(cabinet, {}, {})
end

return Cabinet
