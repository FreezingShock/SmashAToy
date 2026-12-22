-- Animates the glow around toys with a trait. One color per toy per tick, never one per part.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Traits = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Traits"))

local Auras = {}

local TAG = "ToyAura" -- set by the server's Aura.luau
local INTERVAL = 1 / 20
local nextTick = 0

function Auras.update()
	local now = os.clock()
	if now < nextTick then
		return
	end
	nextTick = now + INTERVAL
	for _, glow in CollectionService:GetTagged(TAG) do
		local trait = Traits.get(glow:GetAttribute("Trait"))
		if trait then
			local spec = trait.look.aura
			local c = Traits.cycle(spec.cycle, now * spec.speed)
			local color = Color3.fromRGB(c[1], c[2], c[3])
			glow.FillColor = color
			glow.OutlineColor = color
		end
	end
end

return Auras
