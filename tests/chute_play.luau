-- lune run tests/chute_play   (from the game folder)
-- The Worker Chute played through the real client: the prompt, the menu, floor after floor, the fan, the dive
-- into the claw's reveal, skipping, and leaving halfway. Its rules are in tests/roster.luau.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local check, shared = Arcade.check, Arcade.shared
local V, CF, Enum = roblox.Vector3, roblox.CFrame, roblox.Enum

local Config, Workers = Mock.require(shared:FindFirstChild("Config")), Mock.require(shared:FindFirstChild("Workers"))
local WorkerRoll = Mock.require(shared:FindFirstChild("WorkerRoll"))
local K = Config.Chute

local game = Arcade.start()
game.enter()
local last, player, plot = game.last, game.player, game.plot
local machine = plot:FindFirstChild("WorkerChute")
check(machine, "every Arcade has a Worker Chute")
local origin = machine:GetAttribute("Origin")
local camera = Mock.workspace.CurrentCamera
local session = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[player]
local ChuteGame = Mock.require(Arcade.client:FindFirstChild("ChuteGame"))

local function press(key: string?)
	Mock.bound.WorkerChute("WorkerChute", Enum.UserInputState.Begin, { KeyCode = Enum.KeyCode[key or "Space"] })
end
local function untilTrue(what: string, seconds: number, test: () -> any)
	local finish = Mock.now + seconds
	while not test() do
		assert(Mock.now < finish, "FAILED: waited too long for " .. what)
		Mock.step(1 / 60)
	end
end
local function says(text: string): boolean
	return string.find(game.texts(), text, 1, true) ~= nil
end
local function tickets(count: number)
	session.data.workerTickets, session.dirty = count, true
	Mock.step(0.3)
end
local function ride()
	table.clear(last)
	game.goTo(machine:FindFirstChild("PromptPoint", true).Position)
	camera.CFrame = CF.new(origin * V.new(0, 8, 20))
	machine:FindFirstChild("PromptPoint", true):FindFirstChild("Chute").Triggered:Fire(player)
	Mock.step(0.3)
	check(last.openChute, "the prompt opens the menu")
	game.click("Play")
	Mock.step(0.1)
end
local function folder(): any
	return Mock.workspace:FindFirstChild("ChuteRide")
end
local function workerY(): number
	local model = folder():FindFirstChildOfClass("Model")
	return origin:PointToObjectSpace(model:FindFirstChild("HumanoidRootPart").Position).Y
end
local function restored(): boolean
	for _, name in { "Slats", "Front" } do
		for _, part in machine:FindFirstChild(name):GetDescendants() do
			if part:IsA("BasePart") and part.LocalTransparencyModifier == 1 then
				return false
			end
		end
	end
	return not folder() and not ChuteGame.playing() and camera.CameraType == Enum.CameraType.Custom and player.Character:FindFirstChildOfClass("Humanoid").WalkSpeed == 16
end

-- clothes that arrive after the body was made small fit it, and leave it whole
do
	local Rig = Mock.require(Arcade.client:FindFirstChild("WorkerRig"))
	local small = Rig.build("mechanic", 77)
	small:ScaleTo(0.3)
	Mock.step(1)
	check(small:GetAttribute("Dressed") and small:FindFirstChildOfClass("Accessory"), "a small worker is dressed")
	check(math.abs(small:FindFirstChild("Head").Size.Y - 0.3) < 1e-3 and math.abs(small:GetScale() - 0.3) < 1e-3, "and keeps its size")
	small:Destroy()
end

-- a whole ride, watched, with the fan used once ------------------------------------------------------------
tickets(3)
local before = Workers.count(session.data)
ride()
check(last.rideFloor and last.rideFloor.number == 1 and session.data.workerTickets == 2, "a ride takes one ticket")
check(ChuteGame.playing() and player.Character:FindFirstChildOfClass("Humanoid").WalkSpeed == 0, "the ride is on")
local began = Mock.now
local seen, fanned, lowest = {}, 0, math.huge
while not last.rideDone do
	check(Mock.now - began < 30, "a ride ends")
	local floor = last.rideFloor
	-- the answer is here while the last door still opens, so the card comes a moment later
	if not seen[floor.number] and folder() and folder():FindFirstChild("Door") then
		seen[floor.number] = true
		local doors = 0
		for _, part in folder():GetChildren() do
			doors += if part.Name == "Door" then 1 else 0
		end
		check(doors == #floor.floor.doors, "every door is there")
	end
	if fanned == 0 and floor.fan and Mock.now - began > 0.3 then
		press("E") -- any time before the door opens
	end
	fanned = if floor.again then 1 else fanned
	if folder() then
		lowest = math.min(lowest, workerY())
	end
	Mock.step(1 / 60)
end
check(fanned == 1, "the fan blew them up again")
check(#seen == WorkerRoll.Floors, "every floor was shown")
check(Mock.now - began < 9.5, `all floors take a moment ({Mock.now - began})`)
check(Workers.count(session.data) == before + 1, "the worker is on the team")
-- everything the doors gave has floated up to its label before they dive
Mock.step(0.56)
do
	local tally = player:FindFirstChild("PlayerGui"):FindFirstChild("RideTally", true)
	local worker = last.rideDone.worker
	local rarity = Workers.rarityName(Workers.kind(worker.kind))
	check(tally:FindFirstChild("up"):FindFirstChild("Value", true).Text == string.upper(rarity), "the rarity label is up to date")
	check(tally:FindFirstChild("star"):FindFirstChild("Value", true).Text == `{worker.stars} OF {Workers.MaxStars}`, "so are the stars")
	check(tally:FindFirstChild("coffee"):FindFirstChild("Value", true).Text == tostring(worker.level), "and the level")
	check((tally:FindFirstChild("spark"):FindFirstChild("Value", true).Text == "NONE") == (worker.trait == nil), "and the trait")
end
untilTrue("the dive", 4, function()
	return Mock.workspace:FindFirstChild("PrizeChamber")
end)
local chamber = Mock.now
local Reveal = Mock.require(Arcade.client:FindFirstChild("Reveal"))
untilTrue("the last card", 6, Reveal.finished)
local worker = last.rideDone.worker
do
	local rarity = Workers.kind(worker.kind).rarity
	check(Mock.now - chamber < (if rarity <= 3 then 2.8 else 6), `the reveal is quick for a common face ({Mock.now - chamber}, rarity {rarity})`)
end
check(says(`{worker.name} the {Workers.kind(worker.kind).name}`) and says(`{worker.stars} OF {Workers.MaxStars}`), "the reveal says who it is")
untilTrue("the end", 12, function()
	press()
	return not ChuteGame.playing()
end)
check(restored(), "everything is put back")

-- skipping -----------------------------------------------------------------------------------------------
ride()
began = Mock.now
Mock.step(0.4)
press() -- a left click, a tap and A do the same
untilTrue("the skipped reveal", 2, function()
	return last.rideDone and says(`the {Workers.kind(last.rideDone.worker.kind).name}`)
end)
Mock.step(0.5)
untilTrue("the end", 6, function()
	press()
	return not ChuteGame.playing()
end)
check(restored() and session.data.workerTickets == 1 and not session.game, "a skipped ride gives its worker too")

-- dying halfway --------------------------------------------------------------------------------------------
before = Workers.count(session.data)
ride()
Mock.step(1)
player.Character:FindFirstChildOfClass("Humanoid").Died:Fire()
Mock.step(0.5)
check(restored() and Workers.count(session.data) == before + 1 and not session.game, "dying ends it, with the worker")

-- without a ticket
table.clear(last)
game.toServer:FireServer("ride")
Mock.step(0.3)
check(not last.rideFloor and last.toast, "no ticket, no ride")

Arcade.done("Worker Chute play")
