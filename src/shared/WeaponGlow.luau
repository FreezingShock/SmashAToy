--!strict
-- Pure: the two colors a weapon glows in, for its streaks, sparks, ghosts and hits. A new weapon has its
-- own, greyed; from the first stage up it takes those of the stage (Models/ToolKit), like the model in the hand.
--   local main, accent = WeaponGlow.of("hammer", 3)
local Impacts = require(script.Parent.Impacts)
local Tiers = require(script.Parent.Tiers)
local ToolKit = require(script.Parent.Models.ToolKit)

local WeaponGlow = {}

-- the second color of a new weapon; the first is the color of its hits (Shared/Impacts)
local ACCENT: { [string]: { number } } = {
	fists = { 255, 176, 72 },
	hammer = { 255, 96, 60 },
	bat = { 255, 206, 70 },
	nunchucks = { 80, 214, 255 },
	drill = { 255, 92, 48 },
	saw = { 255, 222, 84 },
}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local GREY, GREYED = rgb(Tiers.get(0).main), 0.5 -- how far a new weapon leans to grey

function WeaponGlow.of(id: string, tier: number): (Color3, Color3)
	local look = (ToolKit :: any).Looks[tier]
	if look then
		return rgb(look.glow), rgb(look.glow2)
	end
	local main = Impacts.look(id).color
	return rgb(main):Lerp(GREY, GREYED), rgb(ACCENT[id] or main):Lerp(GREY, GREYED)
end

-- What white sparks turn into at this stage: CRYSTAL has gold ones between its pink and blue, as white
-- ones hid the colors. nil: they stay white.
function WeaponGlow.glint(tier: number): Color3?
	return if tier == 4 then rgb((ToolKit :: any).Prism[4]) else nil
end

return WeaponGlow
