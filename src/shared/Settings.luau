-- What the settings menu offers. Every value is a number, so a save stays tiny:
-- levels run from 0 (off) to 1 (full), and on/off settings are 1 or 0.
local Settings = {}

export type Choice = { label: string, value: number }
export type Setting = { id: string, name: string, about: string, default: number, choices: { Choice } }

local ON_OFF = { { label = "OFF", value = 0 }, { label = "ON", value = 1 } }

Settings.List = {
	{
		id = "sound",
		name = "Sound effects",
		about = "Smashes, pickups and claw beeps",
		default = 0.5,
		choices = {
			{ label = "OFF", value = 0 },
			{ label = "25%", value = 0.25 },
			{ label = "50%", value = 0.5 },
			{ label = "75%", value = 0.75 },
			{ label = "100%", value = 1 },
		},
	},
	{
		id = "music",
		name = "Music",
		about = "The arcade's jazz band",
		default = 0.5,
		choices = {
			{ label = "OFF", value = 0 },
			{ label = "25%", value = 0.25 },
			{ label = "50%", value = 0.5 },
			{ label = "75%", value = 0.75 },
			{ label = "100%", value = 1 },
		},
	},
	{
		id = "coop",
		name = "Who can help you smash",
		about = "Visitors in your Arcade. You keep all your parts",
		default = 1,
		choices = { { label = "OFF", value = 0 }, { label = "FRIENDS", value = 0.5 }, { label = "ALL", value = 1 } },
	},
	{
		id = "shake",
		name = "Camera shake",
		about = "The jolt when a tool lands",
		default = 1,
		choices = {
			{ label = "OFF", value = 0 },
			{ label = "LOW", value = 0.4 },
			{ label = "FULL", value = 1 },
		},
	},
	{
		id = "cinema",
		name = "Action camera",
		about = "Snaps round the toy and follows big shots",
		default = 1,
		choices = {
			{ label = "OFF", value = 0 },
			{ label = "LOW", value = 0.45 },
			{ label = "FULL", value = 1 },
		},
	},
	{
		id = "particles",
		name = "Particles",
		about = "Bits that burst off toys. Lower is smoother.",
		default = 1,
		choices = { { label = "OFF", value = 0 }, { label = "LOW", value = 0.4 }, { label = "FULL", value = 1 } },
	},
	{
		id = "calm",
		name = "Reduce flashing",
		about = "No explosion fireballs or lightning flashes",
		default = 0,
		choices = ON_OFF,
	},
	{
		id = "shadows",
		name = "World shadows",
		about = "Turn off if your phone stutters",
		default = 1,
		choices = ON_OFF,
	},
	{
		id = "mood",
		name = "Arcade atmosphere",
		about = "Haze, glow and dust. Off is faster on phones",
		default = 1,
		choices = ON_OFF,
	},
	{ id = "glow", name = "Neon glow", about = "Glow around menus and text", default = 1, choices = ON_OFF },
	{
		id = "chatsize",
		name = "Chat text size",
		about = "How big the words in the chat are",
		default = 1,
		choices = { { label = "SMALL", value = 0.85 }, { label = "NORMAL", value = 1 }, { label = "BIG", value = 1.25 } },
	},
	{
		id = "chatback",
		name = "Chat background",
		about = "How much of the game shows through the chat",
		default = 0.85,
		choices = { { label = "CLEAR", value = 0.25 }, { label = "SHADED", value = 0.5 }, { label = "DARK", value = 0.85 } },
	},
	{ id = "guide", name = "Goal trail and card", about = "Shows what to do next", default = 1, choices = ON_OFF },
	-- also the button beside the guide card
	{ id = "road", name = "Road to rebirth", about = "The progress bar over the guide card", default = 1, choices = ON_OFF },
} :: { Setting }

local byId: { [string]: Setting } = {}
for _, setting in Settings.List do
	byId[setting.id] = setting
end

function Settings.default(id: string): number
	return byId[id].default
end

-- whether the menu could have produced this value
function Settings.valid(id: any, value: any): boolean
	local setting = type(id) == "string" and byId[id]
	if not setting then
		return false
	end
	for _, choice in setting.choices do
		if choice.value == value then
			return true
		end
	end
	return false
end

-- Cleans a saved table. Ids this build does not know are kept, like the rest of the save.
function Settings.sanitize(saved: any): { [string]: number }
	local out = {}
	if type(saved) == "table" then
		for id, value in saved do
			local number = type(value) == "number" and value == value and math.abs(value) < 1e9
			if type(id) == "string" and number and (not byId[id] or Settings.valid(id, value)) then
				out[id] = value
			end
		end
	end
	return out
end

return Settings
