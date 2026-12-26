-- lune run tests/sounds          (from the game folder)
-- Every sound has its files and a place in the game, and the Studio sound picker chooses and keeps them.
local fs = require("@lune/fs")
local process = require("@lune/process")
local Mock = require("./mock")

local root = if fs.isFile("default.project.json") then "." else ".."
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

local _, client, shared = Mock.loadProject(root)
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 1
Mock.localPlayer = player
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
local playerGui = Mock.Instance.new("PlayerGui", player)
local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local Sounds, Notices, Icons = load("Sounds"), load("Notices"), Mock.require(client:FindFirstChild("Icons"))
local SoundIds = load("SoundIds")

-- the list ---------------------------------------------------------------------------
local files, ids = {}, {}
-- takes off a sound's polished files, P1 and up; true when it has any
local function polished(id: string): boolean
	local take = 1
	while files[`{id}_P{take}.ogg`] do
		files[`{id}_P{take}.ogg`] = nil
		take += 1
	end
	return take > 1
end
for _, file in fs.readDir(`{root}/art/sounds`) do
	files[file] = true
end
for _, group in Sounds.Groups do
	check(Icons.ready(group.icon), `{group.id}: no icon {group.icon}`)
	for _, sound in group.list do
		check(not ids[sound.id], `{sound.id} is listed twice`)
		ids[sound.id] = true
		local new = polished(sound.id) and not Sounds.Picks[sound.id] -- made after the four styles
		for _, version in Sounds.Styles do
			local file = `{sound.id}_{version}.ogg`
			check(files[file] or new, `no file {file}: run tools/sounds/make.py, or polish.py for a new sound`)
			files[file] = nil
		end
		for _, layer in sound.old do
			check(Sounds.Clips[layer[1]], `{sound.id}: no clip {layer[1]}`)
		end
	end
end
for _, sound in Sounds.Trip do
	check(not ids[sound.id], `{sound.id} is listed twice`)
	ids[sound.id] = true
	check(files[sound.id .. "_C.ogg"] and Sounds.Picks[sound.id] == "C", `no file for {sound.id}: run tools/music/rebirth.py`)
	files[sound.id .. "_C.ogg"] = nil
	polished(sound.id)
end
for file in files do
	check(not string.find(file, "%.ogg$"), `{file} belongs to no sound`)
end
for id, version in Sounds.Picks do
	check(Sounds.valid(id, version), `Picks: {id} = {version}`)
end
for name in SoundIds do
	local id, version = string.match(name, "^(.+)_(%u%d*)$")
	check(Sounds.valid(id, version), `SoundIds: {name} is no version of a sound`)
end

-- every name the code plays is in the list, and every sound is played somewhere
local used = {}
local function scan(folder: string)
	for _, file in fs.readDir(folder) do
		local path = `{folder}/{file}`
		if fs.isDir(path) then
			scan(path)
		elseif string.find(file, "%.luau$") and file ~= "Sounds.luau" and file ~= "SoundIds.luau" then
			local source = fs.readFile(path)
			for line in string.gmatch(source, "[^\n]+") do
				local plays = string.match(line, "Fx%.play%((.+)$") or string.match(line, "%f[%w]sound%((\".+)$") or string.match(line, "kind = \"sound\", (.+)$")
				if plays then
					local first = string.match(plays, '^"([%w_]+)"') or string.match(plays, '^name = "([%w_]+)"')
					check(not first or ids[first], `{file} plays an unknown sound: {first}`)
				end
				for word in string.gmatch(line, '"([%w_]+)"') do
					used[word] = true
				end
			end
		end
	end
end
scan(`{root}/src`)
for name, kind in Notices.Kinds do
	check(not kind.sound or ids[kind.sound], `news {name}: no sound {kind.sound}`)
end
for _, tool in load("Tools").List do
	used["hit_" .. tool.id] = true
	if ids[tool.id .. "_loop"] then -- a motor: Fx.hold(tool.id)
		used[tool.id .. "_start"], used[tool.id .. "_loop"], used[tool.id .. "_stop"] = true, true, true
	end
end
for _, material in { "metal", "glass", "rubber" } do -- ToyStyle.breaks
	used["break_" .. material] = true
end
for _, group in Sounds.Groups do
	for _, sound in group.list do
		local stand = sound.stand
		check(not stand or #sound.old == 0 and ids[stand[1]] and not Sounds.get(stand[1]).stand, `{sound.id}: its stand-in is no sound of its own`)
	end
end
for id in ids do
	check(used[id], `{id} is never played`)
end

-- many at once -----------------------------------------------------------------------
local SoundMix = load("SoundMix")
for id, name in SoundMix.Kinds do
	check(ids[id] and SoundMix.Types[name], `SoundMix.Kinds: {id} = {name}`)
end
for id in SoundMix.Gaps do
	check(ids[id], `SoundMix.Gaps: no sound {id}`)
end
local mix = SoundMix.new()
local function row(id: string, every: number, seconds: number, from: number): { number }
	local out = {}
	for i = 0, math.floor(seconds / every) - 1 do
		local loud = mix.ask(id, from + i * every, 0.3)
		if loud then
			table.insert(out, loud)
		end
	end
	return out
end
local parts = row("pickup", 0.05, 2, 0)
check(#parts >= 12 and #parts <= 20, `forty parts in two seconds make a run and not a rattle: {#parts} notes`)
check(parts[1] == 1 and parts[#parts] < 0.7 and parts[#parts] >= 0.6, "and the run gets quieter as it goes")
check(row("pickup", 1, 1, 10)[1] == 1, "after a rest a part is as loud as ever")
check(#row("hit_hammer", 0.3, 6, 20) == 20, "the player's own blows are always heard")
check(#row("swing", 0.55, 5.5, 30) == 5, "every other swing is heard")
for i = 1, 6 do
	check(mix.ask("claw_grab", 40 + i * 0.05, 0.5), "a machine's one-time sounds are never left out")
end
check((mix.ask("claw_open", 40.32, 0.5) or 0) < 1, "but play softer in a crowd")
mix.ask("nuke_boom", 50, 3)
check((mix.ask("pickup", 50.4, 0.3) or 0) <= 0.5 and mix.ask("hit_hammer", 50.4, 0.7) == 1, "a big moment hushes the small ones and not the blows")
check(mix.ask("pickup", 52, 0.3) == 1, "for a second")

table.clear(Sounds.Picks) -- the rest starts from nothing picked
table.clear(SoundIds) -- and nothing uploaded, so the files' names show which one plays

-- playing ----------------------------------------------------------------------------
local Fx = Mock.require(client:FindFirstChild("Fx"))
Fx.init()
Mock.step(0.1)
local function heard(run: () -> ()): { any }
	table.clear(Mock.heard)
	run()
	Mock.step(0.3)
	return table.clone(Mock.heard)
end
local list = heard(function()
	Fx.play("anvil_land")
end)
check(#list == 4 and string.find(list[1].id, "clickfast"), "with nothing picked the old sound plays, every layer of it and the low one under it")
check(list[1].speed < list[2].speed, "the layer under a blow is lower than the blow")
check(#heard(function()
	Fx.play("button")
end) == 0, "a sound that was silent stays silent until one is picked")
Fx.pick("anvil_land", "B")
Mock.step(0.1)
list = heard(function()
	Fx.play("anvil_land", 1.2)
end)
check(#list == 2 and list[2].id == "rbxasset://sounds/smashatoy/anvil_land_B.ogg" and list[2].speed == 1.2, "a picked version plays from Studio's folder")
check(list[1].id == list[2].id and list[1].speed < 1.2, "and a sound with weight plays a lower copy of itself under it")
Fx.pick("nuke_fall", "C")
Mock.step(0.1)
check(#heard(function()
	for step = 1, 8 do
		Fx.play("nuke_fall", 1, step)
	end
end) == 1, "a whole-row version plays once, not once a note")
Mock.noSounds = true
Fx.pick("core", "D")
Mock.step(0.1)
list = heard(function()
	Fx.play("core")
end)
check(not Fx.ready("core") and string.find(list[1].id, "electronicping"), "a file that is missing falls back to the old sound")
Mock.noSounds = false
Mock.game:GetService("SoundService"):FindFirstChild("core_D.ogg").IsLoaded = true -- found after all
check(Sounds.address("core", "A", false) == nil, "live servers never look for a file on the player's computer")

-- a sound that replaced another one's: that one is heard until the new file is there, and counts as the new sound
Fx.pick("claw_touch", "C")
Mock.step(2)
list = heard(function()
	Fx.play("cannon_bonk")
	Fx.play("cannon_bonk")
end)
check(#list == 1 and string.find(list[1].id, "claw_touch_C") and math.abs(list[1].speed - 1.4) < 1e-6, "until a new sound is uploaded its stand-in plays, once")
SoundIds.cannon_bonk_P1 = 990
Fx.init()
Mock.step(2)
list = heard(function()
	Fx.play("cannon_bonk")
end)
check(#list == 1 and string.find(list[1].id, "990") and list[1].speed == 1, "and then the new one, at its own pitch")

-- what a hit broke off
local ToyStyle = load("ToyStyle")
local toy = { palette = { { color = { 1, 2, 3 }, kind = "Plastic" }, { color = { 1, 2, 3 }, kind = "Metal" }, { color = { 1, 2, 3 }, kind = "Glass" } }, grid = { 9, 9, 9 } }
local function off(...: number): string?
	local voxels = {}
	for i, p in { ... } do
		table.insert(voxels, { x = i, y = 1, z = 1, p = p })
	end
	return ToyStyle.breaks(toy, voxels)
end
check(off(1, 1, 1, 1, 1, 2) == nil and off(1, 1, 2, 2) == "metal" and off(3, 3, 2) == "glass" and off() == nil, "a break sounds like metal or glass when a third of what came off is")

-- polished takes: they take turns, louder than they are drawn, with no second copy under them
for take = 1, 3 do
	SoundIds[`fist_slam_P{take}`] = 900 + take
end
Fx.init()
Mock.step(0.1)
local turns = {}
for _ = 1, 4 do
	Mock.step(2)
	for _, one in heard(function()
		Fx.play("fist_slam")
	end) do
		table.insert(turns, one)
	end
end
check(#turns == 4 and turns[1].id ~= turns[2].id and turns[2].id ~= turns[3].id and turns[1].id == turns[4].id, "three takes go round, one sound each")
check(math.abs(turns[1].volume - Sounds.get("fist_slam").volume * Sounds.Lift * 0.5) < 1e-6, "at the default volume, 50%")
table.clear(SoundIds)

-- a held sound
check(Fx.hold("fist_slam") == nil, "nothing to hold while there is no loop")
local testLoop = { id = "test_loop", name = "", about = "", old = {}, volume = 0.5 }
table.insert(Sounds.Groups[1].list, testLoop)
local get = Sounds.get
Sounds.get = function(id: string)
	return if id == "test_loop" then testLoop else get(id)
end
SoundIds.test_loop_P1 = 950
Fx.init()
Mock.step(0.1)
local SoundService = Mock.game:GetService("SoundService")
local held = Fx.hold("test")
local loop = SoundService:FindFirstChild("test_held")
check(held and loop and loop.Looped, "a loop goes round while it is held")
held.set(1.3, 0.5)
Mock.step(0.2)
check(loop.PlaybackSpeed == 1.3 and math.abs(loop.Volume - 0.5 * Sounds.Lift * 0.5 * 0.5) < 1e-6, "its pitch and loudness follow")
held.stop()
held.stop()
Mock.step(0.3)
check(not SoundService:FindFirstChild("test_held"), "and it is gone when it is let go")

-- the background of a place
Fx.loop("test_loop", 0.5)
Mock.step(0.1)
local back1 = SoundService:FindFirstChild("test_loop_around")
check(back1 and back1.Looped and math.abs(back1.Volume - 0.5 * Sounds.Lift * 0.5 * 0.5) < 1e-6, "a background plays at its level")
Fx.loop("test_loop", 0.5)
check(SoundService:FindFirstChild("test_loop_around") == back1, "asking again changes nothing")
Mock.require(client:FindFirstChild("Settings")).set("sound", 0)
Mock.step(0.1)
check(back1.Volume == 0, "it follows the setting")
Mock.require(client:FindFirstChild("Settings")).set("sound", 0.5)
Fx.loop(nil)
Mock.step(3)
check(not SoundService:FindFirstChild("test_loop_around"), "and leaves when asked")
SoundIds.test_loop_P1 = nil
Sounds.get = get
table.remove(Sounds.Groups[1].list)

-- a blow on a toy: the weapon, then the toy breaking under it when a real chunk comes off
local hammer = load("Tools").get("hammer")
Fx.pick("hit_hammer", "C")
Fx.pick("hit_toy", "B")
Mock.step(0.1)
local function ids(run: () -> ()): string
	local all = {}
	for _, one in heard(run) do
		table.insert(all, one.id)
	end
	return table.concat(all, " ")
end
local light, heavy = ids(function()
	Fx.hit(hammer, 0.005)
end), ids(function()
	Fx.hit(hammer, 0.1)
end)
check(string.find(light, "hit_hammer_C") and not string.find(light, "hit_toy"), "a small hit is only the weapon: " .. light)
check(string.find(heavy, "hit_hammer_C") and string.find(heavy, "hit_toy_B"), "a chunk coming off is heard too: " .. heavy)

-- the kick: short, small, to alternate sides, and none with Reduce Motion
local character = Mock.Instance.new("Model", Mock.workspace)
local humanoid = Mock.Instance.new("Humanoid", character)
player.Character = character
local TweenService = Mock.game:GetService("TweenService")
local Create = rawget(TweenService, "_props").Create
local kicks = {}
rawget(TweenService, "_props").Create = function(_, object)
	table.insert(kicks, object.CameraOffset)
	object.CameraOffset = object.CameraOffset * 0
	return { Play = function() end }
end
Fx.hit(hammer, 0, false, true, true)
check(#kicks == 0, "no kick in a combo the fight camera is showing")
Fx.shake(load("Tools").get("hammer").shake)
Fx.shake(load("Tools").get("hammer").shake)
Fx.shake(load("Tools").get("nuke").shake)
check(#kicks == 3 and kicks[1].X * kicks[2].X < 0, "kicks take turns left and right")
check(kicks[1].Y < 0 and kicks[1].Magnitude < 0.3, "a hammer blow is a small kick downward")
check(kicks[3].Magnitude <= 0.501, "nothing kicks further than half a stud")
Mock.require(client:FindFirstChild("Anim")).setReducedMotion(true)
Fx.shake(3)
check(#kicks == 3, "no shake with Reduce Motion")
Mock.require(client:FindFirstChild("Anim")).setReducedMotion(false)
rawget(TweenService, "_props").Create = Create

-- the text form
local text = Sounds.encode({ core = "A", swing = "old" })
check(text == "swing=old core=A", "choices as text, in order: " .. text)
local back = Sounds.decode("my picks: " .. text .. " nonsense=A core2=B hammer=Z")
check(back.core == "A" and back.swing == "old" and not back.nonsense and not back.hammer, "and back again, without what is unknown")

-- the picker ---------------------------------------------------------------------------
local SoundLab = Mock.require(client:FindFirstChild("SoundLab"))
local sent = {}
Mock.studio = false
SoundLab.init(function() end)
check(not playerGui:FindFirstChild("SoundLab"), "players never get the picker")
Mock.studio = true
SoundLab.init(function(kind, payload)
	table.insert(sent, { kind = kind, payload = payload })
end)
SoundLab.load({ sound = 1, snd_swing = 0, snd_core = 3 })
local screen = playerGui:FindFirstChild("SoundLab")
local function named(name: string): any
	for _, d in screen:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	error("the picker has no " .. name)
end
SoundLab.toggle()
Mock.step(0.5)
check(SoundLab.showing() and named("Code").Text == "swing=old core=C", "saved choices come back: " .. named("Code").Text)
-- through every group, pressing every version of every sound
local pressed = 0
for _, group in Sounds.Groups do
	named("Tab_" .. group.id).Activated:Fire()
	Mock.step(0.1)
	for _, sound in group.list do
		for _, version in { "old", "A", "B", "C", "D" } do
			named(`Pick_{sound.id}_{version}`).Activated:Fire()
			pressed += 1
		end
	end
end
Mock.step(0.5)
check(pressed == #string.split(named("Code").Text, " ") * 5, "every sound can be picked")
check(#sent == pressed and sent[#sent].kind == "soundPicks", "each choice goes to the server")
check(string.find(named("Status").Text, "^(%d+) of %1 picked"), "and is counted: " .. named("Status").Text)
named("All_B").Activated:Fire()
for _, sound in Sounds.Groups[#Sounds.Groups].list do
	check(sent[#sent].payload[sound.id] == "B", "a column head sets the whole group")
end
list = heard(function()
	named("PlayAll").Activated:Fire()
	Mock.step(20)
end)
check(#list == #Sounds.Groups[#Sounds.Groups].list, `PLAY ALL goes through the group, heard {#list}`)
named("Code").Text = "core=D"
named("Code").FocusLost:Fire()
check(sent[#sent].payload.core == "D", "pasted choices are taken")
SoundLab.toggle()
check(not SoundLab.showing(), "it shuts again")

-- it has no button on the play screen: it opens from a row under the settings
local Panels = Mock.require(client:FindFirstChild("Panels"))
check(not screen:FindFirstChild("OpenSounds", true), "no floating SOUNDS button")
local closed = 0
local holder = Mock.Instance.new("Frame", playerGui)
Panels.settings(holder, false, { close = function() closed += 1 end, menu = function() end } :: any)
holder:FindFirstChild("Extra_sounds", true).Activated:Fire()
check(closed == 1 and SoundLab.showing(), "OPEN under the settings shuts them and opens the picker")
SoundLab.toggle()

print(`sounds: {passed} checks passed`)
process.exit(0)
