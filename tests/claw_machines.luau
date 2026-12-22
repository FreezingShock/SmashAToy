-- lune run tests/claw_machines   (from the game folder)
-- The claw machines: all 21 models and their swappable parts, the upgrade path, the cube
-- animation's math, then upgrades bought at the sign on the mock engine.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local ClawPlayer = require("./claw_player")
local Mock = require("./mock")
local saves = require("./saves")

local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

math.randomseed(5)
local server, client, shared = Mock.loadProject(if fs.isFile("default.project.json") then "." else "..")
local function load(name, from: any?)
	return Mock.require((from or shared):FindFirstChild(name))
end
local models = shared:FindFirstChild("Models")
local Economy, Rarity, Rules, Config = load("Economy"), load("Rarity"), load("Rules"), load("Config")
local ClawMachines, PartAnim, ClawMorph = load("ClawMachines", models), load("PartAnim", models), load("ClawMorph")
local Sign = load("Sign", models:FindFirstChild("Claws"))
local CF, V = roblox.CFrame, roblox.Vector3

local function frameOf(part): any
	local rot = part.rot or { 0, 0, 0 }
	return CF.new(part.pos[1], part.pos[2], part.pos[3]) * CF.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
end
-- parts of that name, or in the group of that name
local function count(parts, name: string): number
	local n = 0
	for _, part in parts do
		n += if part.name == name or part.group == name then 1 else 0
	end
	return n
end

-- models -----------------------------------------------------------------------------
local K = Config.Claw
local function sound(parts, id: string)
	for _, name in ClawMachines.Required do
		check(count(parts, name) >= 1, `{id} has its {name}`)
	end
	for _, name in { "Bridge", "Trolley", "Cable", "Hub", "PromptPoint" } do
		check(count(parts, name) == 1, `{id} has one {name}`)
	end
	for _, part in parts do
		local at = part.pos
		check(at[2] + part.size[2] / 2 > -0.1 and at[2] <= 23, `{id}: {part.name} stands on the floor and under the roof`)
		check(at[3] - math.min(part.size[1], part.size[2], part.size[3]) / 2 >= -5.6, `{id}: {part.name} is not in the wall behind`)
		-- nothing but the claw may hang where the toys stand, and nothing solid between them and the camera
		if not part.group and (part.transparency or 0) < 0.5 and not part.role then
			local inside = math.abs(at[1]) + part.size[1] / 2 < K.Hole.x + 9 and at[3] > -2 and at[3] < 3 and at[2] > K.Floor + 1 and at[2] < 12
			check(not inside or math.abs(at[1]) > 5, `{id}: {part.name} does not block the pit`)
		end
		if part.anim then
			local a = PartAnim.fromSpec(part.anim)
			for step = 0, 12 do
				local cf = PartAnim.frame(a, step * 0.7, frameOf(part))
				check(cf.Position.Z > -5.6 and cf.Position.Y > -0.5 and cf.Position.Y < 25, `{id}: {part.name} keeps clear while it moves`)
				local glow = PartAnim.glow(a, step * 0.7)
				check(glow >= 0 and glow <= 1, "lights blink between off and on")
			end
		end
	end
end
for _, rarity in Rarity.Order do
	local last = 0
	for stage = 1, ClawMachines.MaxStage do
		local parts = ClawMachines.parts(rarity, stage)
		sound(parts, ClawMachines.id(rarity, stage))
		check(#parts > last, `{rarity} gets more detail at stage {stage}`)
		last = #parts
	end
end
-- every swappable part fits every machine
for slot in ClawMachines.Slots do
	for _, donor in Rarity.Order do
		for _, rarity in Rarity.Order do
			sound(ClawMachines.parts(rarity, 1, { [slot] = string.lower(donor) .. "3" }), `{rarity} with the {donor} {slot}`)
		end
	end
end
check(#ClawMachines.parts("Common", 1, { stick = "nothing" }) == #ClawMachines.parts("Common", 1), "an unknown part falls back to the machine's own")

-- the path -----------------------------------------------------------------------------------
do
	local data = Rules.newData()
	check(data.clawStage == 1 and not Rules.upgradeClaw(data, Economy), "no coins, no upgrade")
	local steps, spent = 0, 0
	while true do
		local step = Rules.nextClawStep(data, Economy)
		if not step then
			break
		end
		data.coins = step.cost - 1
		check(not Rules.upgradeClaw(data, Economy), "one coin short is refused")
		data.coins += 1
		check(Rules.upgradeClaw(data, Economy) and data.coins == 0, "the exact price is taken")
		check(data.tier == step.tier and data.clawStage == step.stage, "and the step is made")
		steps += 1
		spent += step.cost
		for tier = 1, data.tier do
			check(Rules.clawStage(data, Economy, tier) == (if tier < data.tier then 3 else step.stage), "rarities already passed stay at stage 3")
		end
	end
	check(steps == 20 and data.tier == 7 and data.clawStage == 3, "20 upgrades from Common 1 to Divine 3")
	data.coins = 1e9
	check(not Rules.upgradeClaw(data, Economy) and data.coins == 1e9, "nothing is taken at the top")
	for _, bad in { 0, 9, -1, 1.5, 0 / 0, "x", {} } do
		local clean = Rules.sanitize({ version = Rules.VERSION, tier = 2, clawStage = bad }, Economy)
		check(clean.clawStage >= 1 and clean.clawStage <= 3 and clean.clawStage % 1 == 0, "a broken stage in a save is repaired")
	end
	check(Rules.sanitize({ version = Rules.VERSION, tier = 4 }, Economy).tier == 4, "older saves keep their rarity")
	-- the sign says how many upgrades are left
	local _, left, goal, price = Sign.words({ tier = 2, stage = 1, cost = 3600 })
	check(left == "3 MORE" and goal == "TO RARE" and price == "3,600", "the sign counts down")
	_, left = Sign.words({ tier = 2, stage = 3, cost = 900 })
	check(left == "1 MORE", "one left")
	_, left, goal = Sign.words({ tier = 7, stage = 2, cost = 5 })
	check(left == "1 MORE" and goal == "TO THE TOP", "the last machine counts to its own top")
	_, _, _, price = Sign.words({ tier = 7, stage = 3 })
	check(price == "MAX!", "and stops at the top")
end

-- skipping and buying all at once --------------------------------------------------------------
do
	local data = Rules.newData()
	local path = Rules.clawPath(data, Economy)
	check(#path == 20 and path[1].index == 2 and path[20].index == 21, "the whole path ahead")
	local sum = path[1].cost + path[2].cost + path[3].cost
	check(path[3].total == sum, "a skip costs the steps in between, no discount")
	data.coins = sum - 1
	check(not Rules.upgradeClawTo(data, Economy, path[3].index) and data.coins == sum - 1 and data.tier == 1, "one coin short buys nothing")
	check(Rules.clawReach(data, Economy).index == path[2].index, "all stops where the coins do")
	for _, bad in { 1, 0, 22, 2.5 } do
		check(not Rules.upgradeClawTo(data, Economy, bad), "only a step ahead can be bought")
	end
	data.coins = sum + 5
	check(Rules.upgradeClawTo(data, Economy, path[3].index) and data.coins == 5 and data.tier == 2 and data.clawStage == 1, "the skip is made")
	data.coins = 0
	check(not Rules.clawReach(data, Economy), "no coins reach nothing")
end

-- the cubes --------------------------------------------------------------------------------------
do
	local glow = roblox.Color3.new(1, 1, 0)
	for grand = 1, 3 do
		local from = ClawMachines.parts("Rare", grand)
		local to = if grand == 3 then ClawMachines.parts("Epic", 1) else ClawMachines.parts("Rare", grand + 1)
		local plan = ClawMorph.plan(from, to, grand, if grand == 3 then "Epic" else "Stage " .. grand + 1, glow, 420, math.random)
		local times = plan.times
		check(#plan.cubes <= 420 and #plan.cubes > 150, "a full but bounded number of cubes")
		check(grand == 1 or times.total > ClawMorph.times(grand - 1).total, "each kind of step lasts longer")
		local letters = 0
		local word = times.crumble + times.swirl + times.hold * 0.5
		for _, cube in plan.cubes do
			check(ClawMorph.pose(plan, cube, 0) == nil, "the old machine stands at first")
			check(ClawMorph.pose(plan, cube, times.total) == nil, "no cube is left at the end")
			check(cube.appears < times.crumble, "every cube is loose before the machine is swapped")
			for step = 0, 40 do
				local cf, size = ClawMorph.pose(plan, cube, times.total * step / 40)
				if cf then
					check(cf.Position.Y > -1.5 and cf.Position.Y < 30 and math.abs(cf.Position.X) < 20, "cubes stay around the machine")
					check(size.X > 0 and size.Y > 0 and size.Z > 0, "and never turn inside out")
				end
			end
			if cube.to then
				local cf = ClawMorph.pose(plan, cube, cube.lands)
				check((cf.Position - cube.to.cf.Position).Magnitude < 0.01, "a cube lands where its piece of the new machine is")
			end
			if cube.letter then
				letters += 1
				check(ClawMorph.pose(plan, cube, word).Position.Z > 7, "letters stand in front of the machine")
			end
		end
		check(letters > 30, "the word is spelled out")
		check(#ClawMorph.extras(plan, grand, 0) == #ClawMorph.extras(plan, grand, times.total), "rings and beams keep their number")
		for _, extra in ClawMorph.extras(plan, grand, times.total + 1) do
			check(extra.transparency == 1, "and are gone at the end")
		end
	end
	for _, rarity in Rarity.Order do
		check(#ClawMorph.word(rarity) >= 25, rarity .. " can be spelled")
	end
end

-- at the sign ----------------------------------------------------------------------------------------
Mock.run(server)
local players = Mock.game:GetService("Players")
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 9
player.Name, player.DisplayName = "Tester", "Tester"
Mock.Instance.new("PlayerGui", player)
Mock.Instance.new("Backpack", player)
Mock.localPlayer = player
rawget(players, "_props").LocalPlayer = player
Mock.mouse = { Hit = CF.new() }
local character = Mock.Instance.new("Model", Mock.workspace)
local rootPart = Mock.Instance.new("Part", character)
rootPart.Name = "HumanoidRootPart"
Mock.Instance.new("Attachment", rootPart).Name = "RootAttachment"
local humanoid = Mock.Instance.new("Humanoid", character)
player.Character = character
saves.put(9, { Data = { version = Rules.VERSION, coins = 20, starter = true, tier = 1, won = {}, upgrades = {} }, MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
player.Parent = players
players.PlayerAdded:Fire(player)
Mock.run(client)
Mock.step(1)
local plot
for _, model in Mock.workspace.Factories:GetChildren() do
	if model:GetAttribute("Owner") == 9 then
		plot = model
	end
end
local claw = ClawPlayer.new(player, plot)
local machine, sign = plot:FindFirstChild("ClawMachine"), plot:FindFirstChild("ClawSign")
local toServer = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToServer")
local prompt
for _, d in sign:GetDescendants() do
	prompt = if d:IsA("ProximityPrompt") then d else prompt
end
check(prompt and prompt.HoldDuration > 0, "the sign has a prompt that must be held")
rootPart.CFrame = CF.new(prompt.Parent.Position)
local camera = Mock.workspace.CurrentCamera
camera.CFrame = CF.new(prompt.Parent.Position + V.new(0, 5, 0))

-- close the title screen, whose camera tour comes first
for _, d in player:FindFirstChild("PlayerGui"):GetDescendants() do
	if d.ClassName == "TextLabel" and d.Text == "PLAY" then
		d.Parent.Parent.Activated:Fire()
	end
end
Mock.step(0.5)
check(humanoid.WalkSpeed == 16, "the title is closed")

local function look(): string
	return machine:GetAttribute("Look")
end
local function hidden(): number
	local n = 0
	for _, d in machine:GetDescendants() do
		n += if d:IsA("BasePart") and d.LocalTransparencyModifier == 1 then 1 else 0
	end
	return n
end
local function rejoin(change)
	players.PlayerRemoving:Fire(player)
	Mock.step(0.5)
	saves.edit(9, change)
	players.PlayerAdded:Fire(player)
	Mock.step(1)
	toServer:FireServer("ready")
	Mock.step(0.3)
end
local function cubes(): any
	return Mock.workspace:FindFirstChild("ClawMorph")
end

-- what the sign's window sends for its BUY button
local function buyNext()
	local state = claw.last.state
	local path = Rules.clawPath(state, Economy)
	toServer:FireServer("clawUp", path[1].index)
end

check(look() == "claw_common_1", "a new player starts at Common stage 1")
buyNext()
Mock.step(0.5)
check(look() == "claw_common_1" and not cubes() and claw.last.state.coins == 20, "too few coins buy nothing")
local stranger = Mock.Instance.new("Player")
prompt.Triggered:Fire(stranger)
check(claw.last.state.tier == 1, "someone else's hand on the sign does nothing")

rejoin(function(save)
	save.coins = 1e6
end)
local signBefore = sign:GetAttribute("Look")
buyNext()
Mock.step(0.3)
check(claw.last.state.coins == 1e6 - 30 and claw.last.state.clawStage == 2, "the coins go and the stage is saved at once")
check(cubes() and look() == "claw_common_1", "the old machine crumbles first")
check(tostring(camera.CameraType):find("Scriptable") and humanoid.WalkSpeed == 0, "the camera shows it")
check(not prompt.Enabled, "nothing can be bought meanwhile")
buyNext()
toServer:FireServer("play", 1)
Mock.step(1)
check(claw.last.state.clawStage == 2 and not claw.last.aim, "nor played")
check(look() == "claw_common_2" and hidden() > 100, "the new machine stands but is unseen until its cubes land")
Mock.step(ClawMorph.times(1).total)
check(not cubes() and hidden() == 0, "then the cubes are gone and the machine shows")
check(tostring(camera.CameraType):find("Custom") and humanoid.WalkSpeed == 16 and prompt.Enabled, "everything is handed back")
check(sign:GetAttribute("Look") ~= signBefore, "the sign shows the next step")

-- a click gives the camera back early, and the machine still finishes
buyNext()
Mock.step(1.5)
Mock.game:GetService("UserInputService").InputBegan:Fire({ UserInputType = roblox.Enum.UserInputType.MouseButton1, KeyCode = roblox.Enum.KeyCode.A })
Mock.step(0.8)
check(tostring(camera.CameraType):find("Custom") and cubes(), "a click ends the camera move only")
Mock.step(6)
check(look() == "claw_common_3" and hidden() == 0, "stage 3 stands")

-- the last step is the next rarity
buyNext()
Mock.step(ClawMorph.times(3).total + 1)
check(look() == "claw_uncommon_1" and claw.pit.tier == 2 and claw.last.state.tier == 2, "the next rarity, filled with its toys")

-- a skip across two rarities: one charge for the sum, one show, the far machine
rejoin(function(save)
	save.tier, save.clawStage, save.coins = 1, 1, 1e6
end)
prompt.Triggered:Fire(player)
Mock.step(0.3)
check(claw.last.openClawPath and claw.last.state.tier == 1, "the sign opens its window and buys nothing")
local far = Rules.clawPath(claw.last.state, Economy)[7]
toServer:FireServer("clawUp", far.index)
Mock.step(0.3)
check(claw.last.state.coins == 1e6 - far.total and claw.last.state.tier == far.tier and claw.last.state.clawStage == far.stage, "a skip charges the sum once")
Mock.step(ClawMorph.times(3).total + 1)
check(look() == `claw_rare_{far.stage}` and not cubes() and hidden() == 0, "and ends on the far machine")

-- idle: something moves, and a rarity already passed is shown at stage 3
local mover
for _, d in machine:GetDescendants() do
	if d:GetAttribute("Anim") and d:GetAttribute("Anim") ~= "blink" then
		mover = d
	end
end
if mover then
	local was = mover.CFrame
	Mock.step(0.7)
	check(mover.CFrame ~= was, "the machine moves by itself")
end
rejoin(function(save)
	save.tier, save.clawStage, save.coins, save.pad = 3, 3, 5000, nil
end)
check(look() == "claw_rare_3", "a returning player finds their machine as they left it")
local result = claw:play(1, true)
check(look() == "claw_common_3", "a rarity already passed is at stage 3")
check(math.abs(result.mult - result.gradeMult * Economy.StageValue[3]) < 1e-9 or result.trait or result.size, "its toys are worth more")
Mock.step(1)

-- a slow device gets fewer cubes and the same ending
do
	local Settings, Pace = load("Settings", client), load("Pace", client)
	check(not Pace.light(), "60 frames a second is not slow")
	for _ = 1, 120 do
		Pace.update(1 / 25)
	end
	check(Pace.light(), "25 frames a second is")
	for _ = 1, 200 do
		Pace.update(1 / 60)
	end
	check(not Pace.light(), "and it recovers")
	Settings.set("particles", 0.4)
	rejoin(function(save)
		save.tier, save.clawStage, save.coins, save.pad = 3, 2, 1e6, nil
	end)
	buyNext()
	Mock.step(2.5)
	local parts = #cubes():GetChildren()
	check(parts > 60 and parts <= 260, `a light show stays small: {parts} parts`)
	Mock.step(6)
	check(look() == "claw_rare_3" and hidden() == 0 and not cubes(), "and ends with the whole machine standing")
	Settings.set("particles", 1)
end

-- leaving in the middle
Mock.step(0.2) -- past the server's flood guard after the setting
buyNext()
Mock.step(0.4)
players.PlayerRemoving:Fire(player)
Mock.step(10)
check(saves.record(9).Data.tier == 4 and saves.record(9).Data.clawStage == 1, "an upgrade paid for is kept")
check(look() == "claw_common_1" and prompt.Enabled, "and the room is ready for the next player")

print(`OK: {passed} claw machine checks passed`)
