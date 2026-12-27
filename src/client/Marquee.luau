-- The running bulbs round each Arcade's sign (built by server/Entrance). Every third bulb is lit
-- and the lit ones move along. "Reduce flashing" leaves them as they are.
local CollectionService = game:GetService("CollectionService")

local Settings = require(script.Parent.Settings)

local Marquee = {}

local BEAT = 0.22 -- seconds a step
local LIT = Color3.fromRGB(250, 250, 255)
local shown = -1

function Marquee.update(now: number)
	if Settings.on("calm") then
		return
	end
	local beat = math.floor(now / BEAT) % 3
	if beat == shown then
		return
	end
	shown = beat
	for _, bulb in CollectionService:GetTagged("MarqueeBulb") do
		local part = bulb :: BasePart
		part.Color = if part:GetAttribute("Step") == beat then LIT else part:GetAttribute("Accent")
	end
end

return Marquee
