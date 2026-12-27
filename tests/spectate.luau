-- lune run tests/spectate
-- What a player sees of the others: plays at all four machines, the prize, the toys on show, a sale. The whole server
-- and this player's whole client run; Mia, the other player, plays through the messages her screen would send.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local saves = require("./saves")

local V, CF = roblox.Vector3, roblox.CFrame
local check, load = Arcade.check, Arcade.load
local Config, Rules, Economy = load("Config"), load("Rules"), load("Economy")
local K = Config.Spectate

saves.put(7, { Data = { version = Rules.VERSION, coins = 1e9, starter = true, tier = 7, dropTier = 3, cannonTier = 5, grabs = 9, wins = 9, won = { burger_frog = 1 }, upgrades = {}, tools = {} },
	MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
local game = Arcade.start()
game.enter()
local function client(name: string): any
	local at = Arcade.client
	for part in string.gmatch(name, "%a+") do
		at = at:FindFirstChild(part)
	end
	return Mock.require(at)
end
local Spectate = client("Spectate")
local Pace = client("Pace")
local slow = false -- the stand-in clock takes big steps, which would count as a slow device
Pace.light = function()
	return slow
end

local mia = Mock.Instance.new("Player")
rawget(mia, "_props").UserId = 7
mia.Name, mia.DisplayName = "Mia", "Mia"
Mock.Instance.new("PlayerGui", mia)
Mock.Instance.new("Backpack", mia)
local body = Mock.Instance.new("Model", Mock.workspace)
local root = Mock.Instance.new("Part", body)
root.Name = "HumanoidRootPart"
Mock.Instance.new("Part", body).Name = "Head"
Mock.Instance.new("Humanoid", body)
mia.Character = body
local heard: { [string]: any } = {} -- what the server told Mia's own screen
Mock.onSent = function(player, kind, payload)
	if player == mia then
		heard[kind] = payload or true
	end
end
mia.Parent = game.players
game.players.PlayerAdded:Fire(mia)
Mock.step(1)
local Sessions = Mock.require(Arcade.server:FindFirstChild("Sessions"))
local her = Sessions.all[mia]
check(her, "both are playing")
local plot = her.plot
local room = plot.model.Name
local function says(kind: string, payload: any?)
	game.toServer.OnServerEvent:Fire(mia, kind, payload)
end
local function clock(): number
	return Mock.workspace:GetServerTimeNow()
end
local function untilTrue(what: string, seconds: number, test: () -> any)
	local finish = Mock.now + seconds
	while not test() do
		assert(Mock.now < finish, "FAILED: waited too long for " .. what)
		Mock.step(1 / 30)
	end
end
local function shown(): any
	return Spectate.drawn()[1]
end
local function signs(): string
	local out = {}
	for _, d in Mock.workspace:GetDescendants() do
		if d.Name == "ShowSign" then
			for _, label in d:GetDescendants() do
				if label.ClassName == "TextLabel" then
					table.insert(out, label.Text)
				end
			end
		end
	end
	return table.concat(out, " ")
end
local function calm(when: string)
	check(#Mock.errors == 0, `no errors {when}: {table.concat(Mock.errors, " | ")}`)
end
local function origin(model: any): any
	return model:GetAttribute("Origin")
end
-- both beside that machine
local function visit(model: any)
	local at = origin(model)
	root.CFrame = at * CF.new(0, 3, 10)
	game.rootPart.CFrame = at * CF.new(6, 3, 16)
	Mock.workspace.CurrentCamera.CFrame = CF.lookAt(at * V.new(8, 9, 26), at * V.new(0, 6, 0))
	Mock.step(0.6)
end
local function toysIn(name: string): number
	local count = 0
	for _, d in Mock.workspace:FindFirstChild("Spectate"):GetDescendants() do
		count += if d.Name == name then 1 else 0
	end
	return count
end
local function freePad()
	her.data.stash = {}
	her.game = nil
	Mock.step(0.3)
end

-- toys on show -------------------------------------------------------------------------------------
visit(plot.machine)
Mock.step(2)
check(toysIn("Body") >= #her.pit, "the toys in her machines are there to see")
check(toysIn("Label") == 0, "without their labels")
local rest = {}
for _, part in plot.machine:GetDescendants() do
	if part:IsA("BasePart") then
		rest[part] = part.CFrame
	end
end

-- the claw -----------------------------------------------------------------------------------------
says("play", her.data.tier)
Mock.step(0.3)
check(her.game and heard.aim, "Mia plays the claw")
check(shown() and shown().record.machine == "claw", "her play is on this screen")
check(heard.watched and heard.watched.on, "and hers knows that somebody watches")
check(shown().record.toys[1].new == nil and shown().record.toys[1].chance == nil, "without what only her save knows")
Mock.step(1)
local g = shown().g
for _, index in { 5, 6 } do
	says("peek", { toy = index })
	Mock.step(1.5)
	check(math.abs(g.x - her.pit[index].x) < 0.3 and math.abs(g.z - her.pit[index].z) < 0.3, `the claw hangs over the toy she looks at, {index}`)
end
for _, bad in { "x", { toy = "5" }, { toy = 99 }, { toy = 0 / 0 }, { toy = 1.5 }, { yaw = 1 } } :: { any } do
	says("peek", bad)
	Mock.step(0.2)
end
check(shown().record.aim == 6, "nothing else moves it")
local hadPad = her.pad
says("drop", { toy = 6, time = clock() })
Mock.step(0.2)
check(shown().record.drift, "the dice are known here too")
check(shown().lit == 6, "the light starts on the toy she picked")
Mock.step(1)
says("settle")
Mock.step(0.1)
check(her.game == nil and heard.result, "she has won")
check(shown().record.prize.id == heard.result.id, "and this screen knows what")
check(shown().prize == nil, "but does not show it before the claw has it")
untilTrue("the claw to lift the toy", 4, function()
	return g.held ~= nil
end)
local before = g.held.toy.cframe.Position.Y
Mock.step(1)
check(g.held.toy.cframe.Position.Y > before + 0.5, "the toy goes up with the claw")
untilTrue("the prize", 8, function()
	return shown().prize
end)
Mock.step(K.Hold + 0.3)
local prize = shown().prize.model
check((prize.cframe.Position - root.Position).Magnitude < 5 and prize.cframe.Position.Y > root.Position.Y + 2, "she holds it over her head")
check(string.find(signs(), "Mia WON", 1, true) ~= nil, `a sign says what she won, got "{signs()}"`)
-- the real toy waits under the floor until she is done
local function padToy(): any
	return plot.model:FindFirstChild("Toy"):GetChildren()[1]
end
if not hadPad then
	local part
	for _, d in padToy():GetDescendants() do
		part = part or (d:IsA("BasePart") and d)
	end
	check(part.Position.Y < plot.padPosition.Y - 20, "and it is not on her pad yet")
	says("seen")
	Mock.step(3)
	check(part.Position.Y > plot.padPosition.Y - 2, "then it is")
else
	says("seen")
	Mock.step(3)
end
check(not shown(), "and the show is over")
for part, at in rest do
	if part.Parent and part.Parent.Name == "Claw" then
		check((part.CFrame.Position - at.Position).Magnitude < 0.01, "the claw hangs where it was: " .. part.Name)
	end
end
check(signs() == "", "with its sign gone")
check(heard.watched.on == false, "nobody watches any more")
calm("at the claw")

-- called off: nothing is won, nothing stays
freePad()
says("play", her.data.tier)
Mock.step(1)
check(shown(), "another go")
says("back")
Mock.step(0.5)
check(not shown() and her.game == nil, "that she leaves is over here as well")

-- far away: nothing arrives, and coming closer half way shows it from there
game.rootPart.CFrame = CF.new(origin(plot.machine).Position + V.new(0, 3, K.Far + 40))
Mock.step(0.5)
heard.watched = nil
says("play", her.data.tier)
Mock.step(1)
check(not shown() and heard.watched == nil, "from far away there is no show")
says("drop", { toy = 2, time = clock() })
Mock.step(1.2)
visit(plot.machine)
check(shown() and shown().record.drift and shown().lit, "who walks up later sees it from there")
says("settle")
Mock.step(0.5)
-- she skips her own reveal: the prize shows at once
says("seen")
Mock.step(0.2)
check(shown().prize, "a skipped one goes to the prize")
Mock.step(3)
check(not shown(), "and ends")
calm("after a late arrival")

-- Toy Drop -----------------------------------------------------------------------------------------
freePad()
her.data.capsules = 3
visit(plot.drop)
says("dropPlay")
Mock.step(1)
check(shown() and shown().record.machine == "drop", "her Toy Drop is on this screen")
local x = shown().g.chuteX
Mock.step(0.5)
check(shown().g.chuteX ~= x, "the chute sweeps")
says("dropStop", { time = clock() })
Mock.step(0.2)
check(shown().g.chuteX == client("DropRig").columnX(her.game.column), "and stops where she stopped it")
Mock.step(4)
local drop = shown()
check(math.abs(drop.g.ballAt.Y - Config.Drop.Mouth) < 0.01, "the capsule waits for her fall")
for _, bad in { { nudges = 5 }, { nudges = { "x", 0 / 0 }, fell = 0 / 0 }, { fell = 1 } } :: { any } do
	says("peek", bad)
	Mock.step(0.15)
end
check(drop.g.ballAt.Y > Config.Drop.Mouth - 1, "nonsense breaks nothing")
drop.record.falling, drop.fell, drop.pushed = nil, nil, nil
-- as her own screen goes: the start, a push, the landing
says("peek", { nudges = { 0, 0, 0, 0, 0, 0, 0, 0 }, fell = 0 })
Mock.step(1)
check(drop.g.ballAt.Y < Config.Drop.Mouth - 1 and not drop.record.land, "it falls while hers does")
check(her.game, "which wins nothing yet")
says("peek", { nudges = { 0, 0, 0, 0, 0.05, 0, 0, 0 }, fell = 1 })
Mock.step(0.2)
check(drop.record.falling.nudges[5] == 0.05, "her push is known")
Mock.step(client("DropRig").Lands - 1.2)
says("dropLand", { nudges = { 0, 0, 0, 0, 0.05, 0, 0, 0 } })
Mock.step(0.2)
local cup = drop.record.toys and drop.record.land.path[9] // 2 + 1
check(drop.record.fall.toys[cup].id == heard.result.id, "the path ends in the cup she won")
check(drop.path[9] == drop.record.land.path[9], "and in the cup it fell to here")
untilTrue("the prize of the drop", 6, function()
	return drop.prize
end)
check(drop.prize.won.id == heard.result.id, "the same toy comes out")
says("seen")
Mock.step(4)
check(not shown() and next(drop.painted) == nil, "over, and the gold pegs are plain again")
calm("at Toy Drop")

-- she hurries everything: the fall is still seen, and the toy is not on her pad or line before
freePad()
her.data.capsules = 3
visit(plot.drop)
says("dropPlay")
Mock.step(1)
says("dropStop", { time = clock() })
Mock.step(3)
says("dropLand", { nudges = {} })
says("seen")
drop = shown()
local lowest, waited = math.huge, 0
while not drop.prize and waited < 6 do
	Mock.step(1 / 30)
	waited += 1 / 30
	lowest = math.min(lowest, drop.g.ballAt.Y)
end
check(drop.prize and drop.fell >= client("DropRig").Lands and lowest < client("DropRig").restY(8), `the capsule falls all the way before the prize, got {lowest} {drop.fell} {waited}`)
check(waited > 1 and waited < 5, `without much of a wait, got {waited}`)
Mock.step(4)
check(not shown(), "and that is over too")
-- the next go at once ends the last one here
freePad()
says("dropPlay")
Mock.step(1)
says("dropStop", { time = clock() })
Mock.step(3)
says("dropLand", { nudges = {} })
says("seen")
Mock.step(0.3)
her.data.stash, her.game = {}, nil
says("dropPlay")
Mock.step(0.5)
check(#Spectate.drawn() == 1 and not shown().record.fall, "a new go takes the place of the old one")
says("dropNoshow")
Mock.step(0.5)
check(not shown(), "left again")
calm("after hurried drops")

-- Toy Cannon -----------------------------------------------------------------------------------------
freePad()
her.data.fuses = 3
check(plot.cannon:GetAttribute("Parts"), "she has a cannon")
visit(plot.cannon)
says("cannonPlay")
Mock.step(1)
check(shown() and shown().record.machine == "cannon", "her cannon is on this screen")
says("cannonRoll")
Mock.step(0.5)
says("peek", { yaw = 0.3 })
Mock.step(1)
check(math.abs(shown().g.yaw - 0.3) < 0.1, "the barrel turns with hers")
local cannon = shown()
local shots = 0
while her.game do
	untilTrue("the next ball", 8, function()
		return not her.game or clock() > her.game.ready + 4
	end)
	says("cannonFire", { time = clock(), yaw = 0, held = 0.4 })
	Mock.step(0.2)
	shots += 1
	check(cannon.fired and cannon.fired.ball == shots, "the ball flies here too")
	Mock.step(3)
end
untilTrue("the prize of the cannon", 8, function()
	return cannon.prize
end)
check(cannon.prize.won.id == heard.result.id, "with the toy she hit")
says("seen")
Mock.step(4)
check(not shown(), "and it is over")
calm("at the cannon")

-- a shot she skips: the ball still flies to the end
freePad()
her.data.fuses = 3
says("cannonPlay")
Mock.step(1)
says("cannonRoll")
Mock.step(0.5)
cannon = shown()
while her.game do
	untilTrue("the next ball", 8, function()
		return not her.game or clock() > her.game.ready + 4
	end)
	says("cannonFire", { time = clock(), yaw = 0, held = 0.4 })
	Mock.step(0.05)
end
says("seen")
Mock.step(0.1)
check(cannon.flight and not cannon.prize, "the last ball is still in the air here")
untilTrue("the prize after the skipped shot", 6, function()
	return cannon.prize
end)
check(cannon.taking, "the toy came off its shelf first")
Mock.step(4)
check(not shown(), "and it is over")
calm("after a skipped shot")

-- Worker Chute ----------------------------------------------------------------------------------------
her.data.workerTickets = 2
visit(plot.chute)
says("ride")
Mock.step(0.5)
check(her.game and shown() and shown().record.machine == "worker", "her ride is on this screen")
local ride = shown()
local top = ride.at.Y
for _ = 1, 20 do
	if not her.game then
		break
	end
	says("rideOn", { number = her.game.ride.floor + 1 })
	Mock.step(0.9)
end
check(her.game == nil and heard.rideDone, "she has a new worker")
check(ride.at.Y < top - 5, "the worker came down the tower")
untilTrue("the worker", 12, function()
	return ride.prize
end)
Mock.step(K.Hold + 0.2)
check(string.find(signs(), "HIRED", 1, true) ~= nil, `a sign says who, got "{signs()}"`)
Mock.step(K.Worker + 4)
check(not shown(), "and it is over by itself")
calm("at the Worker Chute")

-- short moments --------------------------------------------------------------------------------------
her.data.bagVoxels, her.data.bagValue = 10, 500
Mock.require(Arcade.server:FindFirstChild("Sales")).sell(her, plot.padPosition)
Mock.step(0.3)
check(string.find(signs(), "+", 1, true) ~= nil, `her sale shows its coins, got "{signs()}"`)
Mock.step(3)
check(signs() == "", "for a moment")

-- a slow device: one play, no toys that only stand there
slow = true
Mock.step(1)
check(toysIn("Body") == 0, "a slow device leaves the idle toys out")
slow = false
visit(plot.machine)
Mock.step(2)
check(toysIn("Body") > 0, "a quick one has them")

-- she leaves in the middle of a go
freePad()
says("play", her.data.tier)
Mock.step(1)
check(shown(), "one more go")
mia.Parent = nil
game.players.PlayerRemoving:Fire(mia)
Mock.step(1)
check(not shown() and toysIn("Body") == 0, "whoever leaves takes their play and toys along")
calm("at the end")

Arcade.done("spectate")
