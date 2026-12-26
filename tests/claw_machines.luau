-- lune run tests/claw_machines   (from the game folder)
-- The claw machines: all 21 models and their swappable parts, the upgrade path, the cube
-- animation's math, then upgrades bought at the machine on the mock engine.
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
local ClawMachines, PartAnim, Morph = load("ClawMachines", models), load("PartAnim", models), load("Morph")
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
local machine = plot:FindFirstChild("ClawMachine")
local shopSign = plot:FindFirstChild("Upgrades"):FindFirstChild("UpgradesSign")
check(shopSign and shopSign:GetAttribute("Origin"), "the UPGRADES sign has the origin its arrows move from")
local toServer = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToServer")
local prompt = plot:FindFirstChild("ClawStand"):FindFirstChild("ClawUpgrade", true)
check(prompt and prompt:GetAttribute("UpgradeCard") == "claw", "its stand has the prompt the upgrade card answers to")
rootPart.CFrame = CF.new(prompt.Parent.Position)
local camera = Mock.workspace.CurrentCamera
camera.CFrame = CF.new(prompt.Parent.Position + V.new(0, 5, 0))

-- close the title screen, whose camera tour comes first
for _, d in player:FindFirstChild("PlayerGui"):GetDescendants() do
	if d.Name == "Title_play" then
		d.Activated:Fire()
	end
end
Mock.step(1.5)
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
	-- the room emptied and was built again
	machine = plot:FindFirstChild("ClawMachine")
	prompt = plot:FindFirstChild("ClawStand"):FindFirstChild("ClawUpgrade", true)
end
local function cubes(): any
	return Mock.workspace:FindFirstChild("MachineMorph")
end

-- what the upgrade card sends for its UPGRADE button
local function buyNext()
	local state = claw.last.state
	local path = Rules.clawPath(state, Economy)
	toServer:FireServer("clawUp", path[1].index)
end

check(look() == "claw_common_1", "a new player starts at Common stage 1")
-- with a sale behind them: a brand new player is offered nothing (PopupDeals.early)
local me = Mock.require(server:FindFirstChild("Sessions")).all[player]
me.data.sold, me.dirty = true, true
Mock.step(0.6)
buyNext()
Mock.step(0.5)
check(look() == "claw_common_1" and not cubes() and claw.last.state.coins == 20, "too few coins buy nothing")
local offer = player:FindFirstChild("PlayerGui"):FindFirstChild("NoThanks", true) -- of the coins that would cover it (tests/deals)
check(offer, "but coins are offered")
offer.Activated:Fire()
rejoin(function(save)
	save.coins = 1e6
end)
buyNext()
Mock.step(0.3)
check(claw.last.state.coins == 1e6 - Economy.ToyTiers[1].stageCost[1] and claw.last.state.clawStage == 2, "the coins go and the stage is saved at once")
check(not cubes() and look() == "claw_common_1", "the rebuild waits for the tapping to stop")
check(prompt.Enabled, "and the next step can be bought meanwhile")
buyNext()
toServer:FireServer("play", 1)
Mock.step(0.3)
check(claw.last.state.clawStage == 3 and not claw.last.aim, "a second tap buys; the machine cannot be played yet")
Mock.step(0.9)
check(cubes() and look() == "claw_common_1", "one rebuild, from the old machine")
check(tostring(camera.CameraType):find("Custom") and humanoid.WalkSpeed == 16, "a stage takes no camera")
Mock.step(Morph.times(2).total)
check(look() == "claw_common_3" and hidden() == 0 and not cubes(), "to where the taps ended")

-- the last step is the next rarity
buyNext()
Mock.step(0.3)
check(cubes() and tostring(camera.CameraType):find("Scriptable") and humanoid.WalkSpeed == 0, "a new rarity rebuilds at once, on camera")
-- the claw stands near a corner: the camera must not start behind the wall there (seen in Studio)
do
	local at, room = machine:GetAttribute("Origin"), nil
	for _, item in load("MapLayout").items do
		if item.id == "claw" then
			room = at * (CF.new(item.x, 0, item.z) * CF.Angles(0, math.rad(item.yaw), 0)):Inverse()
		end
	end
	for _ = 1, 12 do
		Mock.step(0.1)
		local spot = room:PointToObjectSpace(camera.CFrame.Position)
		check(math.abs(spot.X) < 48 and math.abs(spot.Z) < 48, `the camera stays inside the room: {spot}`)
	end
end
Mock.game:GetService("UserInputService").InputBegan:Fire({ UserInputType = roblox.Enum.UserInputType.MouseButton1, KeyCode = roblox.Enum.KeyCode.A, Position = V.zero })
Mock.step(0.8)
check(tostring(camera.CameraType):find("Custom") and cubes(), "a click ends the camera move only")
Mock.step(Morph.times(3).total)
local said = false
for _, d in player:FindFirstChild("PlayerGui"):GetDescendants() do
	said = said or (d.ClassName == "TextLabel" and d.Text == "UNCOMMON TOYS!")
end
check(said, "and the result card says what changed")
for _, d in player:FindFirstChild("PlayerGui"):GetDescendants() do
	if d.Name == "Continue" then
		d.Activated:Fire()
	end
end
Mock.step(0.5)
check(look() == "claw_uncommon_1" and claw.pit.tier == 2 and claw.last.state.tier == 2, "the next rarity, filled with its toys")

-- a skip across two rarities: one charge for the sum, one show, the far machine
rejoin(function(save)
	save.tier, save.clawStage, save.coins = 1, 1, 1e6
end)
local far = Rules.clawPath(claw.last.state, Economy)[7]
toServer:FireServer("clawUp", far.index)
Mock.step(0.3)
check(claw.last.state.coins == 1e6 - far.total and claw.last.state.tier == far.tier and claw.last.state.clawStage == far.stage, "a skip charges the sum once")
Mock.step(Morph.times(3).total + 1)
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
local result = claw:play(1)
check(look() == "claw_rare_3", "only the player's own machine is played")
local Pool = Mock.require(shared:FindFirstChild("Pool"))
check(math.abs(result.mult - result.gradeMult * Pool.pay(Economy, 3, 3)) < 1e-9 or result.trait or result.size, "its toys are worth more")
-- the UPGRADE card shows what toys pay before and after, so a later stage never pays less
for tier in Economy.ToyTiers do
	for stage = 2, #Economy.StageValue do
		check(Pool.pay(Economy, tier, stage) >= Pool.pay(Economy, tier, stage - 1), `stage {stage} of machine {tier} pays no less than the one before`)
	end
end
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
	local parts = 0
	for _, part in cubes():GetChildren() do
		parts += if part.Transparency < 1 then 1 else 0
	end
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
