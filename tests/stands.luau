-- lune run tests/stands            (from the game folder)
-- The stands beside the toy machines: a play starts there, says what it costs, and the pile bobs with it.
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
local PlayStand = Mock.require(Arcade.client:FindFirstChild("PlayStand"))

-- every machine has its stand: the play starts there, and the price is on its button
local function prompt(name: string): any
	for _, d in game.plot:GetDescendants() do
		if d.ClassName == "ProximityPrompt" and d.Name == name then
			return d
		end
	end
	return nil
end
check(prompt("Claw").Parent:IsDescendantOf(game.plot:FindFirstChild("TicketStand")), "the claw is played from its stand")
check(prompt("Drop").Parent:IsDescendantOf(game.plot:FindFirstChild("CapsuleStand")), "and so is Toy Drop")
-- every room, ours and the free ones, holds the real first machines with their stands: this is also all that
-- Studio's map preview draws (World.build alone)
for _, room in game.plot.Parent:GetChildren() do
	if room:FindFirstChild("CannonMachine") then
		for machine, look in { ClawMachine = "claw_common_1", DropMachine = "drop_common_1", CannonMachine = "cannon_legendary_1" } do
			check(room[machine]:GetAttribute("Look") == look, `{room.Name}: {machine} is {room[machine]:GetAttribute("Look")}`)
		end
		check(room.CannonMachine:FindFirstChild("Barrel", true) and not room.CannonMachine:FindFirstChild("Cover", true) and not room.CannonMachine:FindFirstChild("Notice", true), "a real cannon, no cover")
		check(room.FuseStand:GetAttribute("Look") == "Legendary" and room.CapsuleStand:GetAttribute("Look") == "Common", "with its stand")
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
d.coins = 10
again()
check(prompt("Claw").ActionText == "Free Common play" and prompt("Claw"):GetAttribute("PromptPrice") == nil and prompt("Claw"):GetAttribute("PromptAfford"), "short of coins, the button says what a press gives instead")
d.capsules = 0
again()
check(prompt("Drop").ActionText == "No capsules yet" and PlayStand.shown("capsules") == 0, "no capsules")
d.capsules, d.fuses = 20, 2
again()
check(prompt("Drop").ActionText == "Play: 1 capsule" and PlayStand.shown("capsules") == 20, "a pile of twenty")
d.cannonTier = 5
Mock.require(Arcade.server:FindFirstChild("CannonGame")).stock(session)
again()
check(prompt("Cannon") and prompt("Cannon").ActionText == "Play: 1 fuse" and PlayStand.shown("fuses") == 2, "the fuse stand comes with the cannon")
-- the stands wear their machine's rarity, and float
local deck = game.plot:FindFirstChild("FuseStand"):FindFirstChild("Deck")
check(game.plot:FindFirstChild("FuseStand"):GetAttribute("Look") == "Legendary" and deck, "a Legendary cannon has a Legendary stand")
Mock.workspace.CurrentCamera.CFrame = deck.Tray.CFrame * roblox.CFrame.new(0, 3, 14)
Mock.step(0.7)
local tray, pile = deck.Tray, game.plot:FindFirstChild("FuseStand"):FindFirstChild("Stub")
local low, high, gap = math.huge, -math.huge, pile:GetPivot().Position.Y - tray.Position.Y
for _ = 1, 40 do
	Mock.step(0.1, 1 / 20)
	low, high = math.min(low, tray.Position.Y), math.max(high, tray.Position.Y)
	check(math.abs(pile:GetPivot().Position.Y - tray.Position.Y - gap) < 0.1, "the pile rides on the deck")
end
check(high - low > 0.15 and high - low < 0.5, "it bobs")
local taken, from = PlayStand.take("fuses")
check(taken and from and game.plot:FindFirstChild("FuseStand"):FindFirstChild("Ticket") == nil, "the big one can be taken")
taken:Destroy()
PlayStand.back("fuses")
check(game.plot:FindFirstChild("FuseStand"):FindFirstChild("Ticket"), "and a new one comes")
check(PlayStand.at("capsules") and PlayStand.at("tickets"), "each stand knows where its big one floats")

-- the stand's first button plays at once, and its second only opens the chances
local stand = game.plot:FindFirstChild("TicketStand")
game.goTo(stand:FindFirstChild("PromptPoint").Position)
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
local PlayStands = Mock.require(Arcade.shared:FindFirstChild("PlayStands"))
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
	{ skin = World.skinClaw, first = 1, machine = "ClawMachine", stand = "TicketStand" },
	{ skin = World.skinDrop, first = 1, machine = "DropMachine", stand = "CapsuleStand" },
	{ skin = World.skinCannon, first = 5, machine = "CannonMachine", stand = "FuseStand" },
}
for stage = 1, 3 do
	for i = 1, #ORDER do
		for _, m in machines do
			local rarity = ORDER[math.max(i, m.first)]
			m.skin(session.plot, rarity, stage)
			local _, side = span(game.plot:FindFirstChild(m.machine))
			local near = span(game.plot:FindFirstChild(m.stand))
			check(math.abs(near - side - PlayStands.Gap) < 0.15, `{m.stand} is {near - side} from a {rarity} stage {stage} machine`)
		end
		for k = 1, 2 do
			local _, past = span(game.plot:FindFirstChild(machines[k].stand))
			local next = span(game.plot:FindFirstChild(machines[k + 1].machine))
			check(next - past > 0.5, `{machines[k].stand} is {next - past} from the next machine at {ORDER[i]} stage {stage}`)
		end
	end
end

Arcade.done("stand")
