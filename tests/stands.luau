-- lune run tests/stands            (from the game folder)
-- The toy machines and the stands beside them: a play starts at the machine and says what it costs, which floats
-- at its opening; the stand says the stage and upgrades it.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local check = Arcade.check
local Build = Mock.require(Arcade.server:FindFirstChild("Build"))
local Rules = Mock.require(Arcade.shared:FindFirstChild("Rules"))
local Economy = Mock.require(Arcade.shared:FindFirstChild("Economy"))
Arcade.tickets = true
local game = Arcade.start()
game.buttonNamed("^ PLAY$").Activated:Fire()
Mock.step(0.7)
local Plays = Mock.require(Arcade.client:FindFirstChild("Plays"))
local function floats(id: string, kind: string, count: number): boolean
	local is, n = Plays.shown(id)
	return is == kind and n == count
end

-- a play starts at the machine, with the price on its button, and the stand upgrades it
local function prompt(name: string): any
	for _, d in game.plot:GetDescendants() do
		if d.ClassName == "ProximityPrompt" and d.Name == name then
			return d
		end
	end
	return nil
end
check(prompt("Claw").Parent:IsDescendantOf(game.plot:FindFirstChild("ClawMachine")), "the claw is played at the claw machine")
check(prompt("Drop").Parent:IsDescendantOf(game.plot:FindFirstChild("DropMachine")), "and so is Toy Drop")
for _, name in { "Claw", "Drop", "Cannon" } do
	local up = prompt(name .. "Upgrade")
	check(up.Parent.Parent == game.plot:FindFirstChild(name .. "Stand") and up:GetAttribute("UpgradeCard") == string.lower(name), "upgraded at its stand")
end
-- every room, ours and the free ones, holds the real first machines with their stands: this is also all that
-- Studio's map preview draws (World.build alone)
for _, room in game.plot.Parent:GetChildren() do
	if room:FindFirstChild("CannonMachine") then
		for machine, look in { ClawMachine = "claw_common_1", DropMachine = "drop_common_1", CannonMachine = "cannon_legendary_1" } do
			check(room[machine]:GetAttribute("Look") == look, `{room.Name}: {machine} is {room[machine]:GetAttribute("Look")}`)
		end
		check(room.CannonMachine:FindFirstChild("Barrel", true) and not room.CannonMachine:FindFirstChild("Cover", true) and not room.CannonMachine:FindFirstChild("Notice", true), "a real cannon, no cover")
		check(room.CannonStand:GetAttribute("Look") == "Legendary 1" and room.DropStand:GetAttribute("Look") == "Common 1", "with its stand")
	end
end
local Unbuilt = Mock.require(Arcade.client:FindFirstChild("Unbuilt"))
Mock.step(0.3)
check(not Unbuilt.stands(game.plot, "cannon") and prompt("Cannon").MaxActivationDistance == 0, "ours is hidden until it is built")
local session = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[game.player]
local d = session.data
local function again()
	session.dirty = true
	Mock.step(1)
end
again()
check(prompt("Claw").ActionText == "Play: 1 ticket" and prompt("Claw"):GetAttribute("PromptPrice") == nil, "a ticket is named on the button")
d.tickets, d.coins, d.tier = 0, 5000, 7
again()
check(prompt("Claw").ActionText == "Play" and prompt("Claw"):GetAttribute("PromptPrice") == Build.commas(Rules.playPrice(d, Economy)) and prompt("Claw"):GetAttribute("PromptAfford"), "without one it says the coins")
check(prompt("Claw"):GetAttribute("PromptHave") == d.tickets, "and how many tickets are left")
d.coins = 10
again()
check(prompt("Claw").ActionText == "Free Common play" and prompt("Claw"):GetAttribute("PromptPrice") == nil and prompt("Claw"):GetAttribute("PromptAfford"), "short of coins, the button says what a press gives instead")
d.capsules = 0
again()
check(prompt("Drop").ActionText == "No capsules yet" and Plays.shown("drop") == "ghost", "no capsules: a see-through one")
d.capsules, d.fuses = 20, 2
again()
check(prompt("Drop").ActionText == "Play: 1 capsule" and floats("drop", "capsule", 20), "twenty")
check(Plays.shown("cannon") == nil, "nothing floats at a cannon that is not built")
d.cannonTier = 5
Mock.require(Arcade.server:FindFirstChild("CannonGame")).stock(session)
again()
Mock.step(8)
check(prompt("Cannon").ActionText == "Play: 1 fuse" and floats("cannon", "fuse", 2), "fuses come with the cannon")

-- what floats at a machine bobs, and goes and comes back with a play
do
	local _, _, model = Plays.shown("drop")
	local part = model:FindFirstChildWhichIsA("BasePart")
	Mock.workspace.CurrentCamera.CFrame = roblox.CFrame.lookAt(part.Position + roblox.Vector3.new(14, 3, 0), part.Position)
	local low, high = math.huge, -math.huge
	for _ = 1, 40 do
		Mock.step(0.1, 1 / 20)
		low, high = math.min(low, part.Position.Y), math.max(high, part.Position.Y)
	end
	check(high - low > 0.15 and high - low < 0.5, "it bobs")
	local taken, from = Plays.take("drop", "capsule")
	check(taken and from and Plays.shown("drop") == nil, "it can be taken")
	taken:Destroy()
	Plays.back("drop")
	check(Plays.shown("drop") == "capsule", "and a new one comes")
end

-- the upgrade stands: the stage in words, the next one and its price, and an arrow that says when -----------
local UpgradeStand = Mock.require(Arcade.client:FindFirstChild("UpgradeStand"))
local ToyMachines = Mock.require(Arcade.shared:FindFirstChild("ToyMachines"))
local function says(stand: any, plate: string): string
	return stand[plate]:FindFirstChildWhichIsA("SurfaceGui"):FindFirstChildWhichIsA("TextLabel").Text
end
do
	local World, stand = Mock.require(Arcade.server:FindFirstChild("World")), game.plot:FindFirstChild("ClawStand")
	d.tier, d.clawStage, d.dropTier, d.dropStage, d.cannonTier, d.cannonStage, d.coins = 3, 2, 1, 1, 0, 0, 0
	World.skinClaw(session.plot, "Rare", 2)
	again()
	local step = Rules.clawPath(d, Economy)[1]
	check(says(stand, "Header") == "UPGRADE" and says(stand, "Rarity") == "RARE" and says(stand, "Stage") == "STAGE 2", "it says what the machine is")
	check(says(stand, "Next") == "NEXT: STAGE 3" and says(stand, "Price") == Build.commas(step.cost), "what is next, and its price")
	check(UpgradeStand.lit(stand) == "short", "its arrow is grey while the coins are short")
	d.coins = step.cost
	again()
	check(UpgradeStand.lit(stand) == "ready", "and lights up when they reach")
	local voxel = stand.Arrow:FindFirstChildWhichIsA("BasePart")
	Mock.workspace.CurrentCamera.CFrame = roblox.CFrame.lookAt(voxel.Position + roblox.Vector3.new(14, 0, 0), voxel.Position)
	local low, high = math.huge, -math.huge
	for _ = 1, 40 do
		Mock.step(0.05, 1 / 30)
		low, high = math.min(low, voxel.Position.Y), math.max(high, voxel.Position.Y)
	end
	check(high - low > 0.3 and high - low < 0.5, "and hops")
	d.clawStage = 3
	World.skinClaw(session.plot, "Rare", 3)
	again()
	check(says(stand, "Stage") == "STAGE 3" and says(stand, "Next") == "NEXT: EPIC", "it is rebuilt with its machine")
	d.tier = #Mock.require(Arcade.shared:FindFirstChild("Rarity")).Order -- paid for, the machine not rebuilt yet
	again()
	check(says(stand, "Rarity") == "DIVINE" and says(stand, "Stage") == "STAGE 3" and says(stand, "Next") == "TOP STAGE" and says(stand, "Price") == "MAX", "its words never disagree")
	d.tier = 3
	again()
	local origin = stand:GetAttribute("Origin")
	Mock.step(1)
	for _, part in stand:GetDescendants() do
		if part:IsA("BasePart") and part.Name == "Foot" then
			check(origin:ToObjectSpace(part.CFrame).Position.Y < 0.6, "its parts come to rest where they belong")
		end
	end
	d.dropTier, d.dropStage = 3, 3
	World.skinDrop(session.plot, "Rare", 3)
	again()
	local drop = game.plot:FindFirstChild("DropStand")
	check(says(drop, "Next") == "NEEDS EPIC CLAW" and says(drop, "Price") == "LOCKED" and UpgradeStand.lit(drop) == "short", "Toy Drop waits for the claw machine")
	d.tier, d.clawStage = 7, 3
	World.skinClaw(session.plot, "Divine", 3)
	again()
	check(says(stand, "Next") == "TOP STAGE" and says(stand, "Price") == "MAX" and UpgradeStand.lit(stand) == "top", "and the top says so")
end

-- a machine's first button plays at once, and its second only opens the chances
game.goTo(prompt("Claw").Parent.Position)
local function use(name: string)
	table.clear(game.last)
	prompt(name).Triggered:Fire(game.player)
	Mock.step(0.5)
end
d.tickets, d.tier = 1, 7
again()
use("ClawOdds")
check(game.last.openMachine and not game.last.aim and d.tickets == 1, "the second button only opens the odds")
Mock.require(Arcade.client:FindFirstChild("Hud")).closePanel()
Mock.step(0.5)
use("Claw")
Mock.step(2)
check(game.last.aim and not game.last.openMachine and d.tickets == 1, "the first button plays at once; the ticket is only spent at GRAB")

-- each stand is the same small gap from its machine, whatever that is built as, and clear of the next (Nate)
local World = Mock.require(Arcade.server:FindFirstChild("World"))
local along = game.plot:FindFirstChild("ClawMachine"):GetAttribute("Origin").RightVector -- toward the stands
local floor = game.plot:FindFirstChild("ClawMachine"):GetAttribute("Origin").Position.Y
local function span(model: any): (number, number)
	local lo, hi = math.huge, -math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local cf, size = part.CFrame, part.Size
			local function half(axis): number
				return (math.abs(cf.RightVector:Dot(axis)) * size.X + math.abs(cf.UpVector:Dot(axis)) * size.Y
					+ math.abs(cf.LookVector:Dot(axis)) * size.Z) / 2
			end
			if part.Position.Y - half(roblox.Vector3.yAxis) - floor < 8.4 then
				local at = part.Position:Dot(along)
				lo, hi = math.min(lo, at - half(along)), math.max(hi, at + half(along))
			end
		end
	end
	return lo, hi
end
local ORDER = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Divine" }
local machines = {
	{ skin = World.skinClaw, first = 1, machine = "ClawMachine", stand = "ClawStand" },
	{ skin = World.skinDrop, first = 1, machine = "DropMachine", stand = "DropStand" },
	{ skin = World.skinCannon, first = 5, machine = "CannonMachine", stand = "CannonStand" },
}
for stage = 1, 3 do
	for i = 1, #ORDER do
		for _, m in machines do
			local rarity = ORDER[math.max(i, m.first)]
			m.skin(session.plot, rarity, stage)
			local _, side = span(game.plot:FindFirstChild(m.machine))
			local near = span(game.plot:FindFirstChild(m.stand))
			check(math.abs(near - side - ToyMachines.Gap) < 0.15, `{m.stand} is {near - side} from a {rarity} stage {stage} machine`)
		end
		for k = 1, 2 do
			local _, past = span(game.plot:FindFirstChild(machines[k].stand))
			local next = span(game.plot:FindFirstChild(machines[k + 1].machine))
			check(next - past > 0.5, `{machines[k].stand} is {next - past} from the next machine at {ORDER[i]} stage {stage}`)
		end
	end
end

Arcade.done("stand")
