-- lune run tests/shots   (from the game folder)
-- What the weapons shoot, throw and drop: every frame is drawable, small enough for a phone, gentle
-- with Reduce flashing on, lands when the server breaks the toy, and cleans up after itself.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Mock = require("./mock")

local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

math.randomseed(5)
local _, client, shared = Mock.loadProject(if fs.isFile("default.project.json") then "." else "..")
local function load(name, from: any?)
	return Mock.require((from or shared):FindFirstChild(name))
end
local folder = shared:FindFirstChild("Shots")
local Kit, List = load("Kit", folder), load("List", folder)
local Tools, Effects, Config = load("Tools"), load("Effects"), load("Config")
local V, C3 = roblox.Vector3, roblox.Color3

local function shotOf(tool, changes: { [string]: any }?)
	local bits = {}
	for i = 1, Config.Shots.Bits do
		bits[i] = { at = V.new(i % 5 - 2, i % 7, -3), color = C3.new(1, 0.5, 0) }
	end
	local shot = {
		from = V.new(1, 4, -20), to = V.new(0, 5, -3), delay = tool.delay, center = V.new(0, 5, 0), half = V.new(3, 5, 3),
		floor = 0, bits = bits, seed = 4, detail = 1, calm = false,
	}
	for key, value in changes or {} do
		shot[key] = value
	end
	return shot
end

-- what flies is what was held: the same pieces, sizes, colors and materials at every stage
local ToolModels = load("ToolModels", shared:FindFirstChild("Models"))
local Attacks = shared:FindFirstChild("Attacks")
for id, groups in { disc = { "disc" }, dynamite = { "stick" }, anvil = { "anvil" }, nuke = { "bomb" }, blackhole = { "orb", "ring" }, rocket = { "nose" } } do
	local hidden = load(id, Attacks).hide
	for tier = 0, 5 do
		local drawn = {}
		List[id].frame(shotOf(Tools.get(id), { tier = tier }), 0, function(_, look, _, size, color, clear)
			if Kit.Looks[look] then
				local material, shape = table.unpack(Kit.Looks[look])
				table.insert(drawn, { size = size, color = color, material = material, shape = shape, clear = clear or 0 })
			end
		end)
		for _, group in groups do
			check(hidden[group], `{id} takes its {group} out of the hand`)
			local held = 0
			for _, spec in ToolModels.dressed(id, tier) do
				if spec.group == group then
					held += 1
					local size, color = V.new(table.unpack(spec[1])), C3.fromRGB(table.unpack(spec[3]))
					local found
					for i, one in drawn do
						local off = V.new(one.color.R - color.R, one.color.G - color.G, one.color.B - color.B)
						if (one.size - size).Magnitude < 1e-3 and off.Magnitude < 1e-3 and one.material == spec[4]
							and one.shape == (spec[5] or "Block") and one.clear == (spec.clear or 0) then
							found = i
							break
						end
					end
					assert(found, `FAILED: {id} at stage {tier} flies without a piece of its {group} as held: {spec[4]} {size}`)
					table.remove(drawn, found)
				end
			end
			check(held > 0, `{id} has a {group} at stage {tier}`)
		end
	end
end

local MOST = 110 -- pieces in one frame
local kinds = { effect = true, follow = true, light = true, sound = true, shake = true }
for _, tool in Tools.List do
	local module = List[tool.id]
	if not module then
		continue
	end
	for name, changes in {
		plain = {}, phone = { detail = Config.Shots.PhoneDetail }, calm = { calm = true }, empty = { bits = {} },
		close = { from = V.new(0, 5, -3) }, above = { from = V.new(0, 30, -3) }, crystal = { tier = 4 }, cosmic = { tier = 5 },
	} do
		local shot = shotOf(tool, changes)
		local id = `{tool.id} ({name})`
		local length = module.length(shot)
		check(length >= tool.delay and length < tool.delay + 3, `{id} lasts as long as its hit and not much longer`)
		local most, pictures, drawn = 0, 0, {}
		for step = 0, 200 do
			local t = step / 200 * length * 0.999
			local seen, n, sheets = {}, 0, 0
			module.frame(shot, t, function(piece, look, cf, size, color, clear)
				assert(not seen[piece], `{id} draws {piece} twice at {t}`)
				assert(Kit.Looks[look] or Kit.Sheets[look], `{id}: unknown look {look}`)
				for _, value in { cf.X, cf.Y, cf.Z, size.X, size.Y, size.Z, color.R, clear or 0 } do
					assert(value == value and math.abs(value) < 500, `{id}: {piece} is nowhere at {t}`)
				end
				assert(math.min(size.X, size.Y, size.Z) > 0, `{id}: {piece} has no size at {t}`)
				assert((clear or 0) >= 0 and (clear or 0) <= 1, `{id}: {piece} has a wrong transparency at {t}`)
				sheets += if Kit.Sheets[look] then 1 else 0
				if changes.calm and (look == "NeonBall" or look == "Glow" or look == "Pool" or look == "Spark") and size.X > 9 then
					assert(clear >= 0.7, `{id}: {piece} is a big bright flash`)
				end
				seen[piece], drawn[piece] = true, true
				n += 1
			end)
			most, pictures = math.max(most, n), math.max(pictures, sheets)
		end
		check(most > 0 and most <= MOST * (if name == "phone" then 0.75 else 1), `{id} draws {most} pieces at most`)
		check(pictures <= Kit.MostSheets * (if name == "phone" then 0.75 else 1), `{id} draws {pictures} pictures at most`)
		local hits = 0
		for _, cue in module.cues(shot) do
			assert(kinds[cue.kind], `{id}: unknown cue {cue.kind}`)
			assert(cue.at >= 0 and cue.at <= length + 0.001, `{id}: a cue comes after the end`)
			if cue.kind == "effect" or cue.kind == "follow" then
				assert(Effects.List[cue.name], `{id}: no effect called {cue.name}`)
			end
			if cue.kind == "follow" then
				assert(drawn[cue.id], `{id}: {cue.name} follows {cue.id}, which is never drawn`)
			end
			hits += if cue.kind == "effect" and math.abs(cue.at - tool.delay) < 0.17 then 1 else 0
		end
		check(hits > 0, `{id} goes off when the toy breaks`)
	end
end
for id in List do
	check(Tools.get(id), `{id} is a tool`)
end

-- played with real parts on the mock engine -----------------------------------------------
load("Fx", client).shake = function() end -- no player here to shake
local Shots = load("Shots", client)
local workspace = Mock.workspace
local function pieces(): number
	local n = 0
	for _, part in workspace:GetChildren() do
		n += if part.Name == "Shot" then 1 else 0
	end
	return n
end
for id in List do
	local tool = Tools.get(id)
	local stop = Shots.launch(id, V.new(1, 4, -20), V.new(0, 5, -3), tool.delay, nil)
	local most = 0
	for _ = 1, 20 do
		Mock.step(tool.delay / 18)
		most = math.max(most, pieces())
	end
	check(most > 0, `{id} is seen`)
	Mock.step(4)
	check(pieces() == 0, `{id} leaves nothing behind`)
	Shots.launch(id, V.new(1, 4, -20), V.new(0, 5, -3), tool.delay, nil, false)
	stop() -- stopping one that is over must not touch the next
	Mock.step(0.05)
	check(pieces() > 0, `{id} plays for someone else's attack`)
	Mock.step(4)
end
local stop = Shots.launch("rocket", V.new(1, 4, -20), V.new(0, 5, -3), 1, nil)
Mock.step(0.3)
stop()
check(pieces() == 0, "a shot can be ended early")
for _ = 1, Config.Shots.Most + 3 do
	Shots.launch("nuke", V.new(1, 4, -20), V.new(0, 5, -3), 1, nil)
end
Mock.step(1.2)
check(pieces() <= Config.Shots.Most * MOST, "a crowd's shots are limited")
Mock.step(5)
check(pieces() == 0, "and all of them end")
print(passed .. " checks passed")
