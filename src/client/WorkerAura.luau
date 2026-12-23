-- What a worker's trait looks like: its own particles round them, and a soft light in its color.
--   local aura = WorkerAura.add(model, "fiery")     nil for no trait
--   aura.stop()                                     before the model goes
-- The particles are the effects "worker_<trait>" in Shared/Effects; Particles keeps to its budget and settings.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Workers = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Workers"))

local Particles = require(script.Parent.Particles)

local WorkerAura = {}

export type Handle = { stop: () -> () }

function WorkerAura.add(model: Model, traitId: string?): Handle?
	local trait = Workers.trait(traitId)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not trait or not root then
		return nil
	end
	local color = Color3.fromRGB(trait.color[1], trait.color[2], trait.color[3])
	local loop = Particles.attach("worker_" .. trait.id, root, { color = color })
	local light = Instance.new("PointLight")
	light.Name, light.Color, light.Range, light.Brightness, light.Shadows = "TraitLight", color, 7, 0.9, false
	light.Parent = root
	return {
		stop = function()
			loop:stop()
			light:Destroy()
		end,
	}
end

return WorkerAura
