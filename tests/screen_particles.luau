-- lune run tests/screen_particles
-- Particles on a screen (shared/ScreenLook, client/ScreenParticles): every effect goes off whole and in the
-- right places, several at once do too, within the limits of a phone, and nothing is left behind or made
-- twice. Roblox moves the particles, so this checks what its emitters are asked for.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local check, UDim2 = Arcade.check, roblox.UDim2
local function get(where: any, name: string): any
	return Mock.require(where:FindFirstChild(name))
end
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = Arcade.USER
Mock.localPlayer = player
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
local Effects, Rarity, ScreenLook, ParticleIds = get(Arcade.shared, "Effects"), get(Arcade.shared, "Rarity"), get(Arcade.shared, "ScreenLook"), get(Arcade.shared, "ParticleIds")
local Particles, Settings = get(Arcade.client, "Particles"), get(Arcade.client, "Settings")
local phone = false
Particles.phone = function()
	return phone
end
local gui = Mock.Instance.new("ScreenGui", player)
local function near(a: number, b: number, by: number?): boolean
	return math.abs(a - b) <= (by or 1e-6)
end

-- how a layer looks ---------------------------------------------------------------------------
local short = ScreenLook.of({ sprite = "star", life = 0.5, speed = { 100, 200 }, size = { 20, 0 }, tint = "main" })
check(short.life[1] < 0.5 and short.life[2] > 0.5, "no two of a short layer last as long")
local k = short.drag * math.log(2)
local way = short.speed[2] * (1 - math.exp(-k * 0.5)) / k
check(near(way, 200 * 0.5 * 0.5, 3), `it flies half of speed times life, here {way}`)
check(short.size[1][2] < short.size[2][2] and short.size[#short.size][2] == 0, "a star pops open and shuts")
check(near(ScreenLook.of({ sprite = "ring", life = 1, speed = { 0, 0 }, size = { 40, 180 } }).size[1][2], 20), "sizes are halved for Roblox")
for name, list in Effects.Screen do
	for _, layer in list do
		local look = ScreenLook.of(layer)
		check(ParticleIds[layer.sprite], `{name}: there is a picture {layer.sprite}`)
		check(not look.sheet or ParticleIds[look.sheet], `{name}: and a sheet for {layer.sprite}`)
		check(look.blend >= 0 and look.blend <= 1 and look.drag >= 0 and look.life[1] > 0, `{name}: {layer.sprite} can be drawn`)
		for _, points in { look.size, look.fade, look.squash or look.size } do
			check(points[1][1] == 0 and points[#points][1] == 1 and #points <= 20, `{name}: {layer.sprite} has a start and an end`)
			for i = 2, #points do
				check(points[i][1] > points[i - 1][1], `{name}: {layer.sprite} goes forward in time`)
			end
		end
	end
end

-- what emitters are asked for: one emitter only sends out one thing a moment -------------------
for name, list in Effects.Screen do
	local busy, used = {}, {}
	for _, layer in list do
		local spots = Effects.spots(layer)
		local count = layer.n * #spots
		local all = 0
		for _, shot in ScreenLook.shots(layer, ScreenLook.of(layer), spots, count, 12, busy) do
			all += shot.n
			used[shot.jet] = used[shot.jet] or {}
			for _, before in used[shot.jet] do
				check(math.abs(before - shot.t) >= 0.069, `{name}: an emitter is not moved on in the frame it went off`)
			end
			table.insert(used[shot.jet], shot.t)
		end
		check(all == count, `{name}: all {count} of {layer.sprite} go off, not {all}`)
	end
end
local rays = ScreenLook.shots({ sprite = "streak", along = true, n = 20 }, ScreenLook.of({ sprite = "streak", along = true, life = 0.4, speed = { 9, 9 }, size = { 9, 9 } }), Effects.spots({}), 20, 8, {})
check(#rays == 8 and near(rays[2].way - rays[1].way, 45), "streaks go all ways, each pointing where it flies")

-- playing them --------------------------------------------------------------------------------
local shots: { any } = {}
Mock.onEmit2D = function(emitter, count, shot)
	for _, key in shot.props.Size.Keypoints do
		check(key.Value >= 0 and key.Envelope <= key.Value, "a size never goes below nothing")
	end
	for _, key in shot.props.Transparency.Keypoints do
		check(key.Value >= 0 and key.Value <= 1, "fades between seen and not seen")
	end
	shot.n, shot.life, shot.holder = count, shot.props.Lifetime.Max, emitter.Parent
	table.insert(shots, shot)
end
local function alive(): number
	local all = 0
	for _, shot in shots do
		if Mock.now - shot.t < shot.life then
			all += shot.n
		end
	end
	return all
end
local screen = Mock.Instance.new("Frame", gui)
local function run(seconds: number): number
	local most = alive()
	for _ = 1, math.ceil(seconds / 0.05) do
		Mock.step(0.05, 0.05)
		most = math.max(most, alive())
	end
	return most
end
for _, small in { false, true } do
	phone = small
	local limit = if small then 240 else 520
	for name in Effects.Screen do
		if Effects.Screen[name][1].rate then
			continue
		end
		shots = {}
		Particles.screen(name, screen, UDim2.fromOffset(400, 200), { z = 3 })
		for _, holder in screen:GetChildren() do
			check(holder.ZIndex == 3, "behind the thing it reveals")
		end
		local most = run(4)
		check(#Mock.errors == 0, `{name} plays without an error: {Mock.errors[1]}`)
		local sent, wanted = {}, {}
		for _, shot in shots do
			sent[shot.props.TextureContent.Uri] = true
		end
		for _, layer in Effects.Screen[name] do
			local look = ScreenLook.of(layer)
			wanted[ParticleIds[look.sheet or layer.sprite].id] = layer.sprite
		end
		for id, sprite in wanted do
			check(sent[id], `{name} shows its {sprite}`)
		end
		check(#shots > 0 and most > 0 and most <= limit, `{name} shows {most} at a time at most`)
		check(#screen:GetChildren() == 0, `{name} leaves nothing behind`)
	end
	shots = {}
	for i = 1, 6 do
		Particles.screen(Effects.reveal("Singularity"), screen, UDim2.fromOffset(100 * i, 200))
	end
	check(run(5) <= limit, "several at once stay within the limit")
	check(#screen:GetChildren() == 0, "and all go")
end
phone = false
shots = {}
Particles.screen("tap", screen, UDim2.fromOffset(10, 20))
Particles.screen("tap", screen, UDim2.fromOffset(300, 20))
local places = {}
for _, shot in shots do
	places[shot.at.X.Offset] = true
end
check(places[10] and places[300], "two in one frame go off in two places")
run(2)

-- the same emitters are used again
local made, new = 0, Mock.Instance.new
Mock.Instance.new = function(class, ...)
	made += if class == "ParticleEmitter2D" then 1 else 0
	return new(class, ...)
end
for _ = 1, 10 do
	Particles.screen("perfect", screen, UDim2.fromOffset(5, 5))
	run(3)
end
check(made <= 40, `ten bursts make {made} emitters, not ten times one burst's`)
Mock.Instance.new = new
shots = {}
for i = 1, 40 do
	Particles.screen("trail", screen, UDim2.fromOffset(i * 8, 0))
	Mock.step(1 / 60, 1 / 60)
end
check(#screen:GetChildren() <= 6, `a trail goes on with the same few, not {#screen:GetChildren()}`)
run(2)

-- a screen that is closed in the middle of it
local closing = Mock.Instance.new("Frame", gui)
Particles.screen("tierup", closing, UDim2.fromOffset(5, 5))
Mock.step(0.1, 0.05)
closing:Destroy()
run(2)
Particles.screen("tierup", screen, UDim2.fromOffset(5, 5))
run(3)
check(#Mock.errors == 0, "a closed screen takes its particles along: " .. tostring(Mock.errors[1]))

-- the player's settings, and colors -------------------------------------------------------------
shots = {}
Settings.set("particles", 0)
Particles.screen("tierup", screen, UDim2.fromOffset(5, 5))
check(#shots == 0, "none with particles off")
Settings.set("particles", 1)
Settings.set("calm", 1)
Particles.screen("perfect", screen, UDim2.fromOffset(5, 5))
for _, shot in shots do
	check(shot.props.TextureContent.Uri ~= ParticleIds.glow.id, "no flash with Reduce flashing")
end
Settings.set("calm", 0)
run(3)
shots = {}
Particles.screen("good", screen, UDim2.fromOffset(5, 5), { color = roblox.Color3.new(0, 1, 0) })
local last = shots[1].props.Color.Keypoints
check(last[#last].Value.G > 0.9 and last[#last].Value.R < 0.01, "in the color it was given")
run(2)

-- lights that go on ---------------------------------------------------------------------------
local function emitters(): { any }
	local list = {}
	for _, d in screen:GetDescendants() do
		if d.ClassName == "ParticleEmitter2D" then
			table.insert(list, d)
		end
	end
	return list
end
for name, layers in Effects.Screen do
	if layers[1].rate then
		for _, scale in { 0.35, 0.6, 1, 1.7 } do
			local light = Particles.glitter(name, screen, { scale = scale })
			check(#emitters() == #layers, `{name} goes on with all it has at {scale}`)
			light.stop()
			Mock.step(12, 0.1) -- the slowest petals finish
		end
	end
end
check(#emitters() == 0 and #Mock.errors == 0, "every looping light starts and stops: " .. tostring(Mock.errors[1]))
local loop = Particles.glitter("glints", screen)
local full = emitters()[1].Rate
check(#emitters() == 2 and full > 0 and emitters()[1].Enabled, "glints go on by themselves")
loop.rate(0.5)
check(near(emitters()[1].Rate, full / 2), "fewer when asked")
Settings.set("particles", 0)
check(not emitters()[1].Enabled, "and stop with particles off")
Settings.set("particles", 1)
check(near(emitters()[1].Rate, full / 2), "and come back")
loop.stop()
check(not emitters()[1].Enabled, "stopped: those in the air finish")
Mock.step(3, 0.1)
check(#emitters() == 0, "and then it is gone")
-- the first use of a sheet is as sharp as the last: each was large once
local playerGui = Mock.Instance.new("Folder", player)
playerGui.Name = "PlayerGui"
shots = {}
local there = false
Particles.sharpen(function()
	return there
end)
Mock.step(2, 0.1)
check(#shots == 0, "waits for a sheet that is still loading")
there = true
Mock.step(30, 0.1)
local large = {}
for _, shot in shots do
	large[shot.props.TextureContent.Uri] = shot.props.Size.Keypoints[1].Value >= 256 and shot.props.Transparency.Keypoints[1].Value > 0.95
end
for name, entry in ParticleIds do
	if string.find(name, "_spin", 1, true) or ScreenLook.of({ sprite = name, life = 1, speed = { 0, 0 }, size = { 9, 9 } }).sheet == name then
		check(large[entry.id], name .. " is drawn large once, unseen")
	end
end
check(#playerGui:GetChildren() == 0, "and leaves nothing behind")
loop.stop()
check(#Mock.errors == 0, "nothing went wrong: " .. tostring(Mock.errors[1]))
Arcade.done("screen particles")
