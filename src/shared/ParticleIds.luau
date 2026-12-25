-- The particle pictures, made by art/particles/build.py. Upload art/particles/png/<name>.png to
-- Roblox and put "rbxassetid://<number>" in `id`. While an `id` is empty the built-in picture shows,
-- so a new effect works before its upload.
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
	-- winter: not uploaded yet, so the four point star falls instead
	snowflake = { id = "", fallback = "rbxassetid://89761588264511" },
	snowcrystal = { id = "", fallback = "rbxassetid://89761588264511" },
	-- not a particle: sun through leaves, laid on the floor by GodRays, which draws round spots until it has an id
	coin = { id = "rbxassetid://101751446546768", fallback = SPARKLE },
	-- 16 frames of each one turning, 4 to a row, for screens (shared/ScreenLook)
	cube_spin = { id = "rbxassetid://102551850519393", fallback = SPARKLE },
	coin_spin = { id = "rbxassetid://90630051824253", fallback = SPARKLE },
	confetti_spin = { id = "rbxassetid://103151831679895", fallback = SPARKLE },
	-- 16 frames that play once in a particle's life, in blocks like the toys (flame also goes round). For screens
	boom = { id = "", fallback = "rbxassetid://119279700293107" },
	shock = { id = "", fallback = "rbxassetid://121256216634685" },
	poof = { id = "", fallback = "rbxassetid://110146572516539" },
	zap = { id = "", fallback = "rbxassetid://89761588264511" },
	bloom = { id = "", fallback = "rbxassetid://89761588264511" },
	swirl = { id = "", fallback = "rbxassetid://89761588264511" },
	flame = { id = "", fallback = "rbxassetid://119279700293107" },
	twinkle = { id = "", fallback = "rbxassetid://89761588264511" },
	-- more that turn (_spin), go round and round (rune, beam) or play once
	gem_spin = { id = "", fallback = "rbxassetid://84171011835161" },
	star_spin = { id = "", fallback = "rbxassetid://89761588264511" },
	ticket_spin = { id = "", fallback = "rbxassetid://92552598676725" },
	petal_spin = { id = "", fallback = "rbxassetid://92552598676725" },
	bubble = { id = "", fallback = "rbxassetid://121256216634685" },
	splash = { id = "", fallback = "rbxassetid://89761588264511" },
	rune = { id = "", fallback = "rbxassetid://121256216634685" },
	crack = { id = "", fallback = "rbxassetid://89761588264511" },
	beam = { id = "", fallback = "rbxassetid://119279700293107" },
}

return ParticleIds
