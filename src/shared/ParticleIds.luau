-- The particle pictures, art/particles/png/<name>.png, made by art/particles/build.py. Give a new one a line
-- with an empty `id`; docs/guides/uploading.md uploads it and fills the `id` in. While an `id` is empty the
-- built-in picture shows, so a new effect works before its upload.
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local ParticleIds: { [string]: { id: string, fallback: string } } = {
	glow = { id = "rbxassetid://119279700293107", fallback = SPARKLE },
	star = { id = "rbxassetid://89761588264511", fallback = SPARKLE },
	ring = { id = "rbxassetid://121256216634685", fallback = SPARKLE },
	cube = { id = "rbxassetid://84171011835161", fallback = SPARKLE },
	confetti = { id = "rbxassetid://92552598676725", fallback = SPARKLE },
	streak = { id = "rbxassetid://104345549995995", fallback = SPARKLE },
	puff = { id = "rbxassetid://110146572516539", fallback = SMOKE },
	-- winter
	snowflake = { id = "rbxassetid://119503637986376", fallback = "rbxassetid://89761588264511" },
	snowcrystal = { id = "rbxassetid://109811784024233", fallback = "rbxassetid://89761588264511" },
	-- not a particle: sun through leaves, laid on the floor by GodRays, which draws round spots until it has an id
	coin = { id = "rbxassetid://101751446546768", fallback = SPARKLE },
}

return ParticleIds
