-- How each interactable's proximity prompt looks and moves. To restyle one kind of object, edit
-- its entry here. To restyle a single object, set an attribute on its ProximityPrompt:
--   PromptStyle  a preset name from PromptStyles.Presets
--   PromptFace   button color (a Theme.Faces name: lime, cyan, yellow, pink, orange, violet, red, grey)
--   PromptRim    Color3 for the neon rim (defaults to the face color)
--   PromptIcon   an Icons name
--   PromptEnter  pop, drop, toss, rise, spin, slide or bounce (walking away plays the matching exit)
--   PromptIdle   bob, swing, pulse, wiggle or none
--   PromptNotice studs at which the small beacon appears
--   PromptLift   studs the card floats above its part
--   PromptBeaconLift  the same for the small beacon (left out: PromptLift)
local PromptStyles = {}

PromptStyles.Tag = "SmashPrompt"

export type Style = {
	face: string,
	rim: Color3?,
	icon: string,
	enter: string,
	idle: string,
	notice: number,
	lift: number,
	beaconLift: number,
}

PromptStyles.Default = { face = "violet", icon = "gear", enter = "pop", idle = "bob", notice = 22, lift = 2.2 }

PromptStyles.Presets = {
	-- playing a machine, upgrading it and the gear: all lowered like the claw, all swinging (Nate wants them alike)
	-- a play's card floats over what a play costs at the machine's opening, its beacon at the desk
	claw = { face = "cyan", icon = "claw", enter = "drop", idle = "swing", notice = 26, lift = 7.4, beaconLift = 0 },
	capsule = { face = "pink", icon = "capsule", enter = "drop", idle = "swing", notice = 26, lift = 7.6, beaconLift = 0 },
	fuse = { face = "orange", icon = "fuse", enter = "drop", idle = "swing", notice = 26, lift = 6.6, beaconLift = 0 },
	chute = { face = "lime", icon = "worker_ticket", enter = "drop", idle = "swing", notice = 26, beaconLift = 0 },
	-- no beacon: the stand has its own arrow, and a beacon would cover the stage
	machine = { face = "lime", icon = "up", enter = "drop", idle = "swing", notice = 0 },
	sell = { face = "yellow", icon = "bag", enter = "toss", idle = "wiggle" },
	-- a toy on the collection cabinet: fifty of them, so no beacons
	collection = { face = "violet", icon = "book", enter = "pop", idle = "bob", notice = 0, lift = 1.6 },
	blueprint = { face = "cyan", icon = "blueprint", enter = "rise", idle = "bob", notice = 22, lift = 3 },
	-- the card floats before the middle shelf
	keepers = { face = "yellow", icon = "toys", enter = "rise", idle = "bob", notice = 22, lift = 3 },
	upgrades = { face = "lime", icon = "up", enter = "rise", idle = "pulse" },
	-- the card floats over the gear, the beacon over the table in front of it
	gear = { face = "lime", icon = "up", enter = "drop", idle = "swing", notice = 15, lift = 7, beaconLift = 5.6 },
	toolShop = { face = "orange", icon = "hammer", enter = "spin", idle = "bob", notice = 26 },
	vending = { face = "cyan", icon = "machine", enter = "bounce", idle = "bob", notice = 15 },
	talk = { face = "pink", icon = "chat", enter = "pop", idle = "bob" },
	-- a spot under each waiting toy; no far-off beacon, or fighting on the pad would light them up
	nextToy = { face = "yellow", icon = "claw", enter = "drop", idle = "swing", notice = 6 },
	quickSell = { face = "yellow", icon = "coin", enter = "toss", idle = "wiggle" },
	shopItem = { face = "orange", icon = "deal", enter = "pop", idle = "bob", notice = 14 },
	-- the console at the smash pad
	rebirth = { face = "violet", icon = "star", enter = "rise", idle = "pulse", notice = 18, lift = 5.6 },
	-- not open yet: grey means unavailable; give each one its own rim color
	soon = { face = "grey", icon = "lock", enter = "slide", idle = "none", notice = 18 },
}

local ATTRIBUTES = {
	face = "PromptFace",
	rim = "PromptRim",
	icon = "PromptIcon",
	enter = "PromptEnter",
	idle = "PromptIdle",
	notice = "PromptNotice",
	lift = "PromptLift",
	beaconLift = "PromptBeaconLift",
}

-- the default, then the preset, then the object's own attributes
function PromptStyles.resolve(prompt: Instance): Style
	local style: any = table.clone(PromptStyles.Default)
	local preset = (PromptStyles.Presets :: any)[prompt:GetAttribute("PromptStyle") or ""]
	for key, value in preset or {} do
		style[key] = value
	end
	for key, attribute in ATTRIBUTES do
		local value = prompt:GetAttribute(attribute)
		if value ~= nil then
			style[key] = value
		end
	end
	style.beaconLift = style.beaconLift or style.lift
	return style
end

return PromptStyles
