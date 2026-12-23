-- The KEEPERS shelf on a room's left wall: four bays, one for each Keeper (Shared/Keepers), and under
-- each a plate saying whose it is or what it costs. The server builds the case and writes the plates;
-- every client stands the toys in it itself, only nearby (client/KeeperShelf).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Economy)
local Fonts = require(Shared.Fonts)
local Keepers = require(Shared.Keepers)
local Build = require(script.Parent.Build)
local PixelSign = require(script.Parent.PixelSign)

local KeeperShelf = {}

KeeperShelf.Tag = "KeeperShelf"

local METAL, PANEL, DARK = Color3.fromRGB(34, 36, 52), Color3.fromRGB(52, 48, 82), Color3.fromRGB(30, 26, 56)
local GOLD = Color3.fromRGB(255, 214, 74)
local GREEN, CYAN = Color3.fromRGB(96, 230, 120), Color3.fromRGB(110, 235, 255)
local WIDE, FLOORS = 10.4, { 6.6, 0.5 } -- studs across, and where the two shelves' tops are

local signs: { [Instance]: { [string]: any } } = {} -- rooms are never taken down

local function commas(n: number): string
	local text = tostring(math.floor(n))
	local count
	repeat
		text, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
	until count == 0
	return text
end

-- `frame` is the middle of its floor, the front towards +Z
function KeeperShelf.build(room: Instance, frame: CFrame): ProximityPrompt
	local model = Build.model(room, "KeeperShelf")
	local function block(name: string, size: Vector3, at: Vector3, color: Color3, neon: boolean?)
		return Build.part(model, { Name = name, Size = size, CFrame = frame * CFrame.new(at), Color = color,
			Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic, CanCollide = not neon, CastShadow = not neon })
	end
	block("Foot", Vector3.new(WIDE, 0.5, 4.6), Vector3.new(0, 0.25, 0), METAL)
	block("Back", Vector3.new(WIDE - 0.7, 12, 0.5), Vector3.new(0, 6.5, -1.9), PANEL)
	block("Top", Vector3.new(WIDE, 0.5, 4.6), Vector3.new(0, 12.75, 0), METAL)
	block("Wall", Vector3.new(0.35, 12, 3.8), Vector3.new(0, 6.5, 0.25), METAL)
	for _, s in { -1, 1 } do
		block("Side", Vector3.new(0.35, 12, 4.4), Vector3.new(s * (WIDE / 2 - 0.175), 6.5, 0), METAL)
		block("Shelf", Vector3.new(WIDE / 2 - 0.525, 0.4, 3.8), Vector3.new(s * (WIDE / 4 - 0.0875), 6.4, 0.25), METAL)
		block("Edge", Vector3.new(0.14, 11.8, 0.1), Vector3.new(s * (WIDE / 2 - 0.175), 6.5, 2.27), GOLD, true)
		block("Lip", Vector3.new(WIDE / 2 - 0.7, 0.16, 0.1), Vector3.new(s * (WIDE / 4 - 0.0875), 6.4, 2.22), GOLD, true)
	end
	block("Glow", Vector3.new(WIDE - 0.3, 0.16, 0.1), Vector3.new(0, 0.3, 2.37), GOLD, true)
	PixelSign.new(model, { name = "Title", at = frame * CFrame.new(0, 14.2, 0.4), size = Vector3.new(WIDE, 2.4, 1), title = "KEEPERS", rim = GOLD, color = GOLD, step = 0.2 })

	local plates = {}
	for i, keeper in Keepers.List do
		local at = frame * CFrame.new(if i % 2 == 1 then -WIDE / 4 else WIDE / 4, FLOORS[math.ceil(i / 2)], 0)
		plates[keeper.id] = PixelSign.new(model, { name = "Plate" .. i, at = at * CFrame.new(0, 0.42, 2.12), size = Vector3.new(3.4, 0.8, 0.12),
			title = "ON THE PAD", rim = PANEL, font = Fonts.value, step = 0.08, small = true })
		model:SetAttribute("At" .. i, at * CFrame.new(0, 0, 0.1))
	end
	signs[model] = plates
	local point = block("PromptPoint", Vector3.one, Vector3.new(0, 4, 2.6), DARK)
	point.Transparency, point.CanCollide, point.CanQuery, point.CastShadow = 1, false, false, false
	model:AddTag(KeeperShelf.Tag)
	KeeperShelf.show(room, nil)
	return Build.prompt(point, "Keepers", "Look", "Keepers", "keepers")
end

-- what the room's owner has; nil for a room nobody lives in
function KeeperShelf.show(room: Instance, data: any?)
	local model = room:FindFirstChild("KeeperShelf")
	if not model then
		return
	end
	local look = {}
	for i, keeper in Keepers.List do
		local owned = data ~= nil and data.keepers[keeper.id] == true
		look[i] = if owned and data.keeperOut == keeper.id then "out" elseif owned then "mine" else "shop"
	end
	local text = table.concat(look, ",")
	if model:GetAttribute("Look") == text then
		return
	end
	model:SetAttribute("Look", text)
	for i, keeper in Keepers.List do
		local plate = signs[model][keeper.id]
		if look[i] == "shop" then
			plate.write(commas(Economy.Keepers.cost[keeper.id]), GOLD)
		else
			plate.write(if look[i] == "out" then "ON THE PAD" else "YOURS", if look[i] == "out" then CYAN else GREEN)
		end
		plate.tint(if look[i] == "shop" then PANEL elseif look[i] == "out" then CYAN else GREEN)
	end
end

function KeeperShelf.shift(room: Instance, shift: CFrame)
	local model = room:FindFirstChild("KeeperShelf") :: Model?
	if model then
		model:PivotTo(shift * model:GetPivot())
		for i in Keepers.List do
			model:SetAttribute("At" .. i, shift * (model:GetAttribute("At" .. i) :: CFrame))
		end
	end
end

return KeeperShelf
