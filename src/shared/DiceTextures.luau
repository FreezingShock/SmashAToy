-- The surfaces of the kinds of dice, rendered by art/dice/textures.py. Upload art/dice/png/<kind>.png to
-- Roblox and put "rbxassetid://<number>" here. While one is empty that die shows its plain parts.
-- `flow` is how far the surface drifts, in die sides a second.
local DiceTextures: { [string]: { id: string, flow: { number }? } } = {
	oak = { id = "" },
	frost = { id = "" },
	inferno = { id = "", flow = { 0.05, -0.12 } },
	thunder = { id = "", flow = { 0, -0.3 } },
	midas = { id = "" },
	brilliant = { id = "" },
	prism = { id = "", flow = { 0.4, 0 } },
	galaxy = { id = "", flow = { 0.08, 0.05 } },
	celestial = { id = "" },
}

return DiceTextures
