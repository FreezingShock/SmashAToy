-- How each interactable's proximity prompt looks. They all move alike (client/PromptBody). To restyle one kind of object, edit
-- its entry here. To restyle a single object, set an attribute on its ProximityPrompt:
--   PromptStyle  a preset name from PromptStyles.Presets
--   PromptFace   button color (a Theme.Faces name: lime, cyan, yellow, pink, orange, violet, red, grey)
--   PromptRim    Color3 for the neon rim (defaults to the face color)
--   PromptIcon   an Icons name
--   PromptNotice studs at which the small beacon appears
--   PromptLift   studs the card floats above its part
--   PromptSign   words: a sign with them stands there instead of the beacon, and unfolds into the card
--   PromptSignTag     what its plate says closer by, such as "7 LEFT"; PromptSignStays: they stay on the open card
--   PromptBeaconLift  the same for the small beacon (left out: PromptLift)
local PromptStyles = {}

PromptStyles.Tag = "SmashPrompt"

export type Style = {
	face: string,
	rim: Color3?,
	icon: string,
	notice: number,
	lift: number,
	beaconLift: number,
}

PromptStyles.Default = { face = "violet", icon = "gear", notice = 22, lift = 2.2 }

PromptStyles.Presets = {
	-- a play's card floats over what a play costs at the machine's opening, its beacon at the desk
	claw = { face = "cyan", icon = "claw", notice = 26, lift = 6.8, beaconLift = 0 },
	capsule = { face = "pink", icon = "capsule", notice = 26, lift = 7, beaconLift = 0 },
	fuse = { face = "orange", icon = "fuse", notice = 26, lift = 6.6, beaconLift = 0 },
	chute = { face = "lime", icon = "worker_ticket", notice = 26, beaconLift = 0 },
	-- no beacon: the stand has its own arrow, and a beacon would cover the stage
	machine = { face = "lime", icon = "up", notice = 0 },
	-- its beacon is a sign that unfolds into the card (PromptSign), seen from across the room
	sell = { face = "yellow", icon = "bag", notice = 48, lift = 2.2, beaconLift = 4 },
	-- a toy on the collection cabinet: fifty of them, so no beacons
	collection = { face = "violet", icon = "book", notice = 0, lift = 1.6 },
	blueprint = { face = "cyan", icon = "blueprint", notice = 22, lift = 3 },
	-- the card floats before the middle shelf
	keepers = { face = "yellow", icon = "toys", notice = 22, lift = 3 },
	upgrades = { face = "lime", icon = "up" },
	-- the card floats over the gear, the beacon over the table in front of it
	gear = { face = "lime", icon = "up", notice = 15, lift = 7, beaconLift = 5.6 },
	toolShop = { face = "orange", icon = "hammer", notice = 26 },
	vending = { face = "cyan", icon = "machine", notice = 15 },
	talk = { face = "pink", icon = "chat" },
	-- a spot under each waiting toy; no far-off beacon, or fighting on the pad would light them up
	nextToy = { face = "yellow", icon = "claw", notice = 6 },
	quickSell = { face = "yellow", icon = "coin" },
	shopItem = { face = "orange", icon = "deal", notice = 14 },
	-- the console at the smash pad
	rebirth = { face = "violet", icon = "star", notice = 18, lift = 5.6 },
	-- not open yet: grey means unavailable; give each one its own rim color
	soon = { face = "grey", icon = "lock", notice = 18 },
}

local ATTRIBUTES = {
	face = "PromptFace",
	rim = "PromptRim",
	icon = "PromptIcon",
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
