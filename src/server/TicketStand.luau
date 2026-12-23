-- The stand beside the claw machine that the player's claw tickets are stacked on. The server only
-- builds the table; the stack on it is drawn by each owner's client (client/TicketStand) from At.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Fonts = require(Shared.Fonts)
local Layout = require(Shared.MapLayout)
local Build = require(script.Parent.Build)
local PixelSign = require(script.Parent.PixelSign)

local TicketStand = {}

TicketStand.Tag = "TicketStand"

local DARK = Color3.fromRGB(34, 36, 52)
local PANEL = Color3.fromRGB(52, 48, 82)
local GOLD = Color3.fromRGB(255, 196, 50)
local TOP = 3

local function spec(): any
	for _, item: any in Layout.items do
		if item.kind == "tickets" then
			return item
		end
	end
	error("MapLayout.json has no tickets item")
end

function TicketStand.build(room: Instance, place: (spec: any) -> CFrame): Model
	local item = spec()
	local frame = place(item)
	local model = Build.model(room, "TicketStand")
	local function block(name: string, size: Vector3, at: Vector3, color: Color3, material: Enum.Material?, extra: { [string]: any }?)
		local props: { [string]: any } = { Name = name, Size = size, Color = color, Material = material or Enum.Material.SmoothPlastic, CFrame = frame * CFrame.new(at) }
		for key, value in extra or {} do
			props[key] = value
		end
		return Build.part(model, props)
	end
	block("Foot", Vector3.new(item.w, 0.35, item.d), Vector3.new(0, 0.175, 0), DARK, Enum.Material.Metal)
	block("Body", Vector3.new(item.w - 0.8, TOP - 0.75, item.d - 0.8), Vector3.new(0, 0.35 + (TOP - 0.75) / 2, 0), PANEL)
	block("Top", Vector3.new(item.w, 0.4, item.d), Vector3.new(0, TOP - 0.2, 0), DARK, Enum.Material.Metal)
	block("Glow", Vector3.new(item.w - 0.3, 0.12, 0.1), Vector3.new(0, TOP - 0.52, item.d / 2 + 0.02), GOLD, Enum.Material.Neon, { CanCollide = false })
	PixelSign.new(model, { name = "Plate", at = frame * CFrame.new(0, 1.6, item.d / 2 - 0.2), size = Vector3.new(item.w - 0.2, 0.9, 0.16),
		title = "TICKETS", rim = DARK, font = Fonts.name, step = 0.1, small = true }).tint(GOLD)
	model:SetAttribute("At", frame * CFrame.new(0, TOP, 0))
	model:AddTag(TicketStand.Tag)
	return model
end

-- a wall moved: `shiftOf` says how far a layout item went
function TicketStand.shift(room: Instance, shiftOf: (spec: any) -> CFrame)
	local model = room:FindFirstChild("TicketStand") :: Model?
	if model then
		local shift = shiftOf(spec())
		model:PivotTo(shift * model:GetPivot())
		model:SetAttribute("At", shift * (model:GetAttribute("At") :: CFrame))
	end
end

return TicketStand
