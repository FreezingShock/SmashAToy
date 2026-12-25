-- The sparkles round a VIP's Golden Arch and Golden Stand (server/Gold puts a tagged, unseen part where
-- each set comes from). One loops while its Arcade has the thing, this screen has built it, and the
-- camera is near enough to see it.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Particles = require(script.Parent.Particles)
local Unbuilt = require(script.Parent.Unbuilt)

local GoldGlow = {}

local NEAR = 130 -- studs
local CHECK = 0.4 -- seconds between two looks

local loops: { [BasePart]: Particles.Handle } = {}
local nextCheck = 0

function GoldGlow.update(now: number)
	if now < nextCheck then
		return
	end
	nextCheck = now + CHECK
	local eye = Workspace.CurrentCamera.CFrame.Position
	for _, found in CollectionService:GetTagged("GoldGlow") do
		local part = found :: BasePart
		local thing = part:GetAttribute("Thing") :: string
		local on = part:IsDescendantOf(Workspace) and (part.Position - eye).Magnitude < NEAR
			and Unbuilt.stands(Unbuilt.plotOf(part), thing)
		local loop = loops[part]
		if on and not loop then
			loops[part] = Particles.attach(part:GetAttribute("Effect") :: string, part, { on = part })
		elseif not on and loop then
			loop.stop()
			loops[part] = nil
		end
	end
	for part, loop in loops do
		if not part.Parent then
			loop.stop()
			loops[part] = nil
		end
	end
end

return GoldGlow
