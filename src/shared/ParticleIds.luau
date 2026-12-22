-- The particle pictures, made by art/particles/build.py. Upload art/particles/png/<name>.png to
-- Roblox and put "rbxassetid://<number>" in `id`. While `id` is empty the built-in picture shows,
-- so every effect already works before the upload.
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local ParticleIds: { [string]: { id: string, fallback: string } } = {
	glow = { id = "", fallback = SPARKLE },
	star = { id = "", fallback = SPARKLE },
	ring = { id = "", fallback = SPARKLE },
	cube = { id = "", fallback = SPARKLE },
	confetti = { id = "", fallback = SPARKLE },
	streak = { id = "", fallback = SPARKLE },
	puff = { id = "", fallback = SMOKE },
	coin = { id = "", fallback = SPARKLE },
}

return ParticleIds
