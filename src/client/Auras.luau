-- Animates the glow around toys with a trait. One color per toy per tick, never one per part.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Traits = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Traits"))
local Tag = require(script.Parent.Tag)

-- player settings; everything runs at full strength in a build that does not have them
local settingsModule = script.Parent:FindFirstChild("Settings")
local Settings: any = settingsModule and require(settingsModule)

local Auras = {}

local TAG = "ToyAura" -- set by Shared/Aura.luau
local SIGN = "ToySign"
local INTERVAL = 1 / 20
local CALM_SPEED = 0.15 -- most color cycles per second when the player turns flashing down
local nextTick = 0
local baseRate: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any

function Auras.update()
	local now = os.clock()
	if now < nextTick then
		return
	end
	nextTick = now + INTERVAL
	for _, sign in CollectionService:GetTagged(SIGN) do
		Tag.sign(sign :: BillboardGui)
	end
	local amount = if Settings then Settings.get("particles") else 1
	local calm = Settings and Settings.on("calm")
	for _, glow in CollectionService:GetTagged(TAG) do
		local trait = Traits.get(glow:GetAttribute("Trait"))
		if trait then
			local spec = trait.look.aura
			local c = Traits.cycle(spec.cycle, now * (if calm then math.min(spec.speed, CALM_SPEED) else spec.speed))
			local color = Color3.fromRGB(c[1], c[2], c[3])
			glow.FillColor = color
			glow.OutlineColor = color
			local emitter = glow.Parent and glow.Parent:FindFirstChildOfClass("ParticleEmitter")
			if emitter then
				baseRate[emitter] = baseRate[emitter] or emitter.Rate
				local rate = baseRate[emitter] * amount
				if emitter.Rate ~= rate then
					emitter.Rate = rate
				end
			end
		end
	end
end

return Auras
