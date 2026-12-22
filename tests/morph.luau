-- The upgrade animation everything shares (Shared/Morph): claw machines, all gear, weapons. Levels of
-- detail and colors from the model, words that can be spelled, cubes that land and leave nothing.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local V, Color3 = roblox.Vector3, roblox.Color3
local check, load = Arcade.check, Arcade.load
local Morph, MorphLod, MorphStyles = load("Morph"), load("MorphLod"), load("MorphStyles")
local Economy, GearInfo, Rarity, Tiers, UpgradeShow = load("Economy"), load("GearInfo"), load("Rarity"), load("Tiers"), load("UpgradeShow")
local ClawMachines = Mock.require(Arcade.shared:FindFirstChild("Models"):FindFirstChild("ClawMachines"))
local glow = Color3.new(1, 1, 0)

-- every change there is, by name: old parts, new parts, how big, style, voxels
local changes = {
	{ "stage 2", ClawMachines.parts("Rare", 1), ClawMachines.parts("Rare", 2), 1, nil, 420 },
	{ "new rarity", ClawMachines.parts("Rare", 3), ClawMachines.parts("Epic", 1), 3, nil, 420 },
	{ "new rarity on a slow device", ClawMachines.parts("Mythic", 3), ClawMachines.parts("Divine", 1), 3, nil, 150 },
}
for i, id in Economy.GearOrder do
	local max = GearInfo.max(id)
	local tier = (i - 1) % Tiers.Top + 1
	table.insert(changes, { `{id} to tier {tier}`, GearInfo.parts(id, Tiers.start(tier, max) - 1), GearInfo.parts(id, Tiers.start(tier, max)),
		Tiers.get(tier).grand, id, if i % 2 == 0 then 220 else 80 })
end

for _, change in changes do
	local name, from, to, grand, style, limit = table.unpack(change, 1, 6)
	-- the levels of detail
	for _, parts in { from, to } do
		local lod = MorphLod.of(parts, limit)
		check(#lod.voxels <= limit and #lod.voxels > limit * 0.25, `{name}: {#lod.voxels} voxels of at most {limit}`)
		check(#lod.blocks > 3 and #lod.blocks < #lod.voxels and lod.big > lod.cell, `{name}: {#lod.blocks} big blocks`)
	end
	local plan = Morph.plan(from, to, grand, "GOLD", glow, limit, math.random, style)
	local times = plan.times
	local letters, landed = 0, 0
	local reading = times.crumble + times.swirl + times.hold * 0.5
	for _, cube in plan.cubes do
		check(cube.slot >= 1 and cube.slot <= plan.slots, name .. ": every cube has a part")
		check(Morph.pose(plan, cube, times.total) == nil, name .. ": nothing is left at the end")
		for step = 0, 24 do
			local cf, size = Morph.pose(plan, cube, times.total * step / 24)
			if cf then
				local at = cf.Position
				check(at.Y > -2 and at.Y < 32 and math.abs(at.X) < 24 and math.abs(at.Z) < 26, `{name}: a cube stays near ({at})`)
				check(size.X > 0 and size.Y > 0 and size.Z > 0, name .. ": and never turns inside out")
			end
		end
		if cube.kind == "block" then
			if cube.to then
				local cf = Morph.pose(plan, cube, cube.lands - 0.001) -- one with no place of its own is gone from then on
				check(cf and (cf.Position - cube.to).Magnitude < 0.2, name .. ": a block lands in its place")
				landed += 1
			end
			if cube.letter then
				letters += 1
				check(Morph.pose(plan, cube, reading).Position.Z > 7, name .. ": the word is in front")
			end
		end
	end
	check(letters == #Morph.word("GOLD"), name .. ": the word is whole")
	check(landed > 3, name .. ": the new thing is stacked up")
	-- one part is never two cubes at once
	for step = 0, 24 do
		local used = {}
		for _, cube in plan.cubes do
			if Morph.pose(plan, cube, times.total * step / 24) then
				check(not used[cube.slot], name .. ": no part is needed twice at once")
				used[cube.slot] = true
			end
		end
	end
	local extras = Morph.extras(plan, grand, 0)
	check(#extras == #Morph.extras(plan, grand, times.total), name .. ": rings and beams keep their number")
	for _, extra in Morph.extras(plan, grand, times.total + 1) do
		check(extra.transparency == 1, name .. ": and are gone at the end")
	end
end

-- a level: voxels leap off and go back
for _, id in Economy.GearOrder do
	local wave = Morph.wave(GearInfo.parts(id, 1), "LV 10", glow, 220, math.random, id)
	for _, cube in wave.cubes do
		check(Morph.wavePose(wave, cube, wave.seconds) == nil, id .. ": a level leaves nothing behind")
		for step = 0, 12 do
			local cf = Morph.wavePose(wave, cube, wave.seconds * step / 12)
			check(not cf or (cf.Position - UpgradeShow.Middle).Magnitude < 24, id .. ": and stays near")
		end
	end
	check(MorphStyles.List[id], id .. " has a style of its own")
end

-- every word the game spells
local words = { "Stage 2", "Stage 3", "Yours", "LV 0", "LV 15" }
for _, rarity in Rarity.Order do
	table.insert(words, rarity)
end
for tier = 1, Tiers.Top do
	table.insert(words, Tiers.get(tier).name)
end
for n = 0, 9 do
	check(#Morph.word(tostring(n)) >= 5, n .. " can be spelled")
end
for _, word in words do
	local solid = string.gsub(word, " ", "")
	check(#Morph.word(word) >= 5 * #solid, word .. " can be spelled")
end

-- the quick pace and its way back
for grand = 1, 3 do
	local times = Morph.times(grand)
	for step = 0, 20 do
		local t = times.total * step / 20
		check(math.abs(Morph.warp(times, grand, true, Morph.when(times, grand, true, t)) - t) < 1e-6, "pace and its inverse agree")
	end
	check(Morph.when(times, grand, true, times.total) < times.total * 0.8, "small things change faster")
end

-- What stands on a podium stands in the voxels of the animation, so nothing may jump at either end:
-- at the start every old voxel is in its place, and at the end every new one.
for i, id in Economy.GearOrder do
	for _, limit in { 760, 320, 160 } do
		local from, to = GearInfo.parts(id, 0), GearInfo.parts(id, GearInfo.max(id))
		local plan = Morph.plan(from, to, 1 + i % 3, "GOLD", glow, limit, math.random, id, { was = limit, stays = true })
		for _, moment in { { "old", from, 0 }, { "new", to, plan.times.total - 0.001 } } do
			local kind, parts, t = table.unpack(moment)
			local lod = MorphLod.of(parts, limit)
			local seen = 0
			for _, cube in plan.cubes do
				local cf, size, color = Morph.pose(plan, cube, t)
				if cf then
					seen += 1
					local voxel = lod.voxels[cube.slot]
					check(cube.kind == kind and (cf.Position - voxel.at).Magnitude < 1e-3 and color == voxel.color
						and math.abs(size.X - lod.cell * Morph.Tight) < 1e-3 and (cf.XVector - lod.turn.XVector).Magnitude < 1e-3, `{id}: the {kind} one is made of its own voxels`)
				end
			end
			check(seen == #lod.voxels, `{id}: all of them ({seen} of {#lod.voxels})`)
		end
	end
	-- the cubes hang together: thin arms and handles are not lost, however few there are
	for tier = 0, Tiers.Top do
		for _, limit in { 760, 480, 320, 200 } do
			local parts = GearInfo.parts(id, Tiers.start(tier, GearInfo.max(id)))
			local lod = MorphLod.of(parts, limit)
			local low, high = math.huge, -math.huge
			for _, part in parts do
				low, high = math.min(low, part.cf.Position.Y), math.max(high, part.cf.Position.Y)
			end
			for y = low, high, lod.cell do
				local level = false
				for _, voxel in lod.voxels do
					level = level or math.abs(voxel.at.Y - y) < lod.cell * 1.6
				end
				check(level, `{id} tier {tier} with {limit} cubes has no gap at {y}`)
			end
		end
	end
end

-- a worker's face is too fine for cubes, so it is drawn on them, in front of every one
local Outfit, Workers = load("Outfit"), load("Workers")
for _, worker in Workers.List do
	local parts = UpgradeShow.fit(UpgradeShow.fromModel(Outfit.build(worker.cast, 2, roblox.CFrame.identity)))
	for _, limit in { 760, 320 } do
		local lod = MorphLod.of(parts, limit)
		local eyes = 0
		for _, part in MorphLod.drawn(parts, lod) do
			if part.face and part.size[1] < part.size[2] then
				eyes += 1
				local hidden = 0
				for _, voxel in lod.voxels do
					local to = part.cf:PointToObjectSpace(voxel.at)
					hidden += if math.abs(to.X) < 0.1 and math.abs(to.Y) < 0.1 and (voxel.at - part.cf.Position):Dot(part.face) > lod.cell * 0.5 then 1 else 0
				end
				check(hidden == 0, `{worker.id}'s eyes are not behind a cube ({limit})`)
			end
		end
		check(eyes >= 2, `{worker.id} looks at you with {limit} cubes`)
	end
end

-- colors come from the model: a red box gives red voxels
local red = MorphLod.of({ { cf = roblox.CFrame.new(0, 5, 0), size = { 8, 8, 8 }, color = { 255, 0, 0 }, material = "SmoothPlastic" } }, 200)
for _, voxel in red.voxels do
	check(voxel.color.R > 0.7 and voxel.color.G < 0.3, "voxels wear the model's colors")
end

-- cheap enough to start in one frame
local parts, best = ClawMachines.parts("Divine", 3), math.huge
for _ = 1, 3 do
	local from, to = table.clone(parts), table.clone(parts) -- the levels of detail are kept for each table
	local began = os.clock()
	Morph.plan(from, to, 3, "Divine", glow, 420, math.random)
	best = math.min(best, os.clock() - began)
end
print(`a Divine machine is planned in {math.round(best * 1000)} ms on the test engine`)

Arcade.done("upgrade animation")
