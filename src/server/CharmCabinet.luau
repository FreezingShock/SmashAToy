-- The charm cabinet in the back corner of a room's right wall. The server builds the case and marks on it
-- which charms its owner has found; each client close by stands them on the shelves (client/CharmShelf).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CharmShelves = require(Shared.CharmShelves)
local Charms = require(Shared.Charms)
local Rarity = require(Shared.Rarity)
local Build = require(script.Parent.Build)
local PixelSign = require(script.Parent.PixelSign)

local CharmCabinet = {}

local CASE = Color3.fromRGB(30, 26, 56)
local BACK = Color3.fromRGB(38, 32, 70)
local GLOW = Color3.fromRGB(53, 242, 208)
local METAL = Enum.Material.Metal

-- `frame` is the cabinet's middle on the floor, its front towards +Z
function CharmCabinet.build(parent: Instance, frame: CFrame): Model
	local model = Build.model(parent, "Charms")
	local W, TOP = CharmShelves.WIDTH, CharmShelves.TOP
	local function part(name: string, size: Vector3, at: Vector3, color: Color3, material: Enum.Material)
		return Build.part(model, { Name = name, Size = size, CFrame = frame * CFrame.new(at), Color = color, Material = material })
	end
	local function neon(name: string, size: Vector3, at: Vector3, color: Color3)
		local made = part(name, size, at, color, Enum.Material.Neon)
		made.CanCollide, made.CanQuery, made.CastShadow = false, false, false
	end
	local base = CharmShelves.BASE
	part("Plinth", Vector3.new(W, base, 2.6), Vector3.new(0, base / 2, 0), CASE, METAL)
	neon("PlinthGlow", Vector3.new(W - 0.4, 0.14, 0.1), Vector3.new(0, base - 0.24, 1.35), GLOW)
	part("Back", Vector3.new(W, TOP - base, 0.4), Vector3.new(0, (TOP + base) / 2, -0.9), BACK, Enum.Material.SmoothPlastic)
	for _, side in { -1, 1 } do
		part("Side", Vector3.new(0.3, TOP, 2.7), Vector3.new(side * (W / 2 + 0.15), TOP / 2, 0), CASE, METAL)
		neon("SideGlow", Vector3.new(0.14, TOP - 0.3, 0.08), Vector3.new(side * (W / 2 + 0.15), TOP / 2, 1.39), GLOW)
	end
	part("Cornice", Vector3.new(W + 0.6, 0.4, 2.8), Vector3.new(0, TOP + 0.2, 0), CASE, METAL)
	for i, row in Charms.Rows do
		local y = CharmShelves.y(i)
		local trim = Rarity.Info[row.rarity].trim
		if i < #Charms.Rows then -- the last row stands on the plinth
			part("Shelf", Vector3.new(W, 0.16, 1.9), Vector3.new(0, y - 0.08, 0.25), CASE, METAL)
		end
		neon("ShelfGlow", Vector3.new(W - 0.1, 0.12, 0.08), Vector3.new(0, y - 0.08, if i < #Charms.Rows then 1.24 else 1.34), Color3.fromRGB(trim[1], trim[2], trim[3]))
	end
	local sign = PixelSign.new(model, { name = "CharmSign", at = frame * CFrame.new(0, TOP + 1.8, 0.4), size = Vector3.new(W, 2.8, 0.4), title = "CHARMS",
		rim = GLOW, color = Color3.fromRGB(255, 221, 51), plate = Color3.fromRGB(255, 221, 51) })
	;(sign.says :: TextLabel):SetAttribute("Count", true)
	-- where the clients' charms measure from: the cabinet's middle, on the floor
	local middle = part("Middle", Vector3.new(0.2, 0.2, 0.2), Vector3.zero, CASE, METAL)
	middle.Transparency, middle.CanCollide, middle.CanQuery, middle.CastShadow = 1, false, false, false
	CharmCabinet.show(parent, {})
	return model
end

-- marks the charms found, one "Charm_<id>" attribute each, and the count on the sign; `room` is the plot's model
function CharmCabinet.show(room: Instance, have: { [string]: boolean })
	local model = room:FindFirstChild("Charms") :: Model
	for _, row in Charms.Rows do
		for _, charm in row.charms do
			model:SetAttribute("Charm_" .. charm.id, if have[charm.id] == true then true else nil)
		end
	end
	for _, label in model:GetDescendants() do
		if label:GetAttribute("Count") then
			(label :: TextLabel).Text = `{Charms.count(have)} OF {Charms.Total}`
		end
	end
end

return CharmCabinet
