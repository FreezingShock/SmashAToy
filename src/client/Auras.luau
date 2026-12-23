-- The glow around toys with a trait: asks for the voxel outline in the trait's colors, and keeps the
-- particles to the player's settings.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Traits = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Traits"))
local GlowLooks = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GlowLooks"))
local Highlighter = require(script.Parent.Highlighter)
local Settings = require(script.Parent.Settings)
local Tag = require(script.Parent.Tag)

local Auras = {}

local TAG = "ToyAura" -- set by Shared/Aura.luau
local SIGN = "ToySign"
local INTERVAL = 1 / 20
local nextTick = 0
-- not weak-keyed (Roblox can drop those early, and a scaled rate would be read as the base)
local baseRate: { [ParticleEmitter]: number } = {}

local colorsOf: { [string]: { Color3 } } = {}
local function colors(trait: Traits.Trait): { Color3 }
	local known = colorsOf[trait.id]
	if not known then
		known = GlowLooks.cycle(trait.look.aura.cycle)
		colorsOf[trait.id] = known
	end
	return known
end

function Auras.update()
	local now = os.clock()
	if now < nextTick then
		return
	end
	nextTick = now + INTERVAL
	for _, sign in CollectionService:GetTagged(SIGN) do
		Tag.sign(sign :: BillboardGui)
	end
	for emitter, rate in baseRate do
		if not emitter:IsDescendantOf(game) then
			emitter.Rate = rate
			baseRate[emitter] = nil
		end
	end
	local amount = Settings.get("particles")
	for _, anchor in CollectionService:GetTagged(TAG) do
		local trait = Traits.get(anchor:GetAttribute("Trait"))
		if trait then
			-- keyed by the aura, so it goes out by itself with its toy
			local body = anchor.Parent and anchor.Parent:FindFirstChild("Body")
			Highlighter.set(anchor, if body and not anchor:GetAttribute("Restless") then {
				model = body, colors = colors(trait), speed = trait.look.aura.speed, strength = 0.6,
				priority = Highlighter.Priority.trait, range = 70,
			} else nil)
			local emitter = anchor:FindFirstChildOfClass("ParticleEmitter")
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
