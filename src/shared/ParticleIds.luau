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
	-- 16 frames of each one turning, 4 to a row, for screens (shared/ScreenLook)
	cube_spin = { id = "rbxassetid://102551850519393", fallback = SPARKLE },
	coin_spin = { id = "rbxassetid://90630051824253", fallback = SPARKLE },
	confetti_spin = { id = "rbxassetid://103151831679895", fallback = SPARKLE },
	-- 16 frames that play once in a particle's life, in blocks like the toys (flame also goes round). For screens
	boom = { id = "rbxassetid://78683607588028", fallback = "rbxassetid://119279700293107" },
	shock = { id = "rbxassetid://113903272110668", fallback = "rbxassetid://121256216634685" },
	poof = { id = "rbxassetid://98056168775516", fallback = "rbxassetid://110146572516539" },
	zap = { id = "rbxassetid://122672344932631", fallback = "rbxassetid://89761588264511" },
	bloom = { id = "rbxassetid://79535016870663", fallback = "rbxassetid://89761588264511" },
	swirl = { id = "rbxassetid://94779363929198", fallback = "rbxassetid://89761588264511" },
	flame = { id = "rbxassetid://130234446146352", fallback = "rbxassetid://119279700293107" },
	twinkle = { id = "rbxassetid://105571680536105", fallback = "rbxassetid://89761588264511" },
	-- more that turn (_spin), go round and round (rune, beam) or play once
	gem_spin = { id = "rbxassetid://91166114756523", fallback = "rbxassetid://84171011835161" },
	star_spin = { id = "rbxassetid://129815945157896", fallback = "rbxassetid://89761588264511" },
	ticket_spin = { id = "rbxassetid://88397497870062", fallback = "rbxassetid://92552598676725" },
	petal_spin = { id = "rbxassetid://105708167180642", fallback = "rbxassetid://92552598676725" },
	bubble = { id = "rbxassetid://87998872630336", fallback = "rbxassetid://121256216634685" },
	splash = { id = "rbxassetid://131849112443672", fallback = "rbxassetid://89761588264511" },
	rune = { id = "rbxassetid://88098696310926", fallback = "rbxassetid://121256216634685" },
	crack = { id = "rbxassetid://89149663179559", fallback = "rbxassetid://89761588264511" },
	beam = { id = "rbxassetid://119298592273090", fallback = "rbxassetid://119279700293107" },
}

return ParticleIds
