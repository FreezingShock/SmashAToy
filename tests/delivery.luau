-- lune run tests/delivery            (from the game folder)
-- A won toy's trip from the reveal to the ceiling line or the pad, played by the real client.
local process = require("@lune/process")
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local ClawPlayer = require("./claw_player")
local Mock = require("./mock")
local saves = require("./saves")

local root = if fs.isFile("default.project.json") then "." else ".."
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

math.randomseed(5)
local server, client, shared = Mock.loadProject(root)
local function load(name)
	return Mock.require(shared:FindFirstChild(name))
end
local Config, Plan, QueueLine = load("Config"), load("Delivery"), load("QueueLine")

-- the numbers ------------------------------------------------------------------
check(Plan.full(1, 1) and not Plan.full(1, 2), "a first win gets the whole show, a repeat does not")
check(Plan.full(4, 9) and not Plan.full(3, 9), "Epic or rarer always gets it")
check(Plan.wall(0) + Plan.WallHigh <= 1e-9 and Plan.wall(2) >= 1 - 1e-9, "the wall starts above the screen and ends below it")
check(Plan.wall(1) <= 0 and Plan.wall(1) + Plan.WallHigh >= 1, "and covers all of it in between")
local before = -math.huge
for i = 0, 40 do
	local top = Plan.wall(i / 20)
	check(top > before, "it only ever moves down")
	before = top
end
check(Plan.Cover + Plan.watch("pad", false) + Plan.Dim < 1.25 and Plan.Cover + Plan.watch("line", false) + Plan.Dim < 2,
	"the short version takes about a second")
do
	local high, _, open, away = QueueLine.lowered(0, 5)
	check(high > 15 and open == 0 and away == 0, "the claw starts by the ceiling, shut")
	high, _, open = QueueLine.lowered(Config.Conveyor.Lower, 5)
	check(high == 0 and open == 0, "and opens only once the toy is down")
	high, _, open, away = QueueLine.lowered(QueueLine.Lowered, 5)
	check(high == 0 and open == 1 and away == 1, "then leaves without it")
end

-- every size fits on screen on the pad, with the claw over it, from inside the room
do
	local usual = Plan.Views.pad
	check(Plan.view("pad", 10, 2.4) == usual, "an ordinary toy keeps the usual view")
	-- where a point is on the screen: 1 is the top edge
	local function up(view, height: number, toward: number): number
		local away = math.sqrt(view.eye.X ^ 2 + view.eye.Z ^ 2)
		local pitch = math.atan2(view.look.Y - view.eye.Y, away)
		return math.tan(math.atan2(height - view.eye.Y, away - toward) - pitch) / math.tan(math.rad(view.fov / 2))
	end
	for tall = 4, Config.MaxToyHeight, 2 do
		for wide = 4, Config.MaxToyWidth, 2 do
			local claw = math.max(tall, wide) / Config.Conveyor.ToySize
			local view = Plan.view("pad", tall, claw)
			local what = `{tall} high, {wide} wide`
			check(view.eye.Z < 44 and view.fov < 75, `{what}: the camera stays in the room (z {view.eye.Z}, fov {view.fov})`)
			check(up(view, tall, wide / 2) < 0.95, `{what}: the toy has room over it`)
			check(up(view, tall + 1.25 * claw, 2.6 * claw) < 0.97, `{what}: so do the claw's open arms`)
			-- half way through the wall leaving, the toy and the head over it are already in view
			local high = QueueLine.lowered(Plan.Clear * 0.6, tall + 0.9 * claw)
			check(up(view, high + tall + 0.9 * claw, claw) < 1, `{what}: and it is seen coming down ({up(view, high + tall + 0.9 * claw, claw)})`)
			check(up(view, 0, wide / 2) > -1, `{what}: its feet are on screen`)
		end
	end
end

-- whole games ------------------------------------------------------------------
Mock.run(server)
local players = Mock.game:GetService("Players")
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 9
player.Name, player.DisplayName = "Tester", "Tester"
Mock.Instance.new("PlayerGui", player)
Mock.Instance.new("Backpack", player)
Mock.localPlayer = player
rawget(players, "_props").LocalPlayer = player
Mock.mouse = { Hit = roblox.CFrame.new() }
local character = Mock.Instance.new("Model", Mock.workspace)
local rootPart = Mock.Instance.new("Part", character)
rootPart.Name = "HumanoidRootPart"
Mock.Instance.new("Attachment", rootPart).Name = "RootAttachment"
Mock.Instance.new("Humanoid", character)
player.Character = character
saves.put(9, { Data = { version = load("Rules").VERSION, coins = 1000, starter = true, tier = 1, won = {}, upgrades = {} },
	MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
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
local camera = Mock.workspace.CurrentCamera
local floor = plot:FindFirstChild("Conveyor"):GetAttribute("Frame").Position.Y

local ClawGame = Mock.require(client:FindFirstChild("ClawGame"))
local function lowest(model): number
	local low = math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			low = math.min(low, part.Position.Y)
		end
	end
	return low
end
local function winning(spot: number): boolean
	claw:start()
	local prize = claw.pit.toys[spot]
	claw:steer(prize.x, prize.z)
	claw:drop()
	-- a special win ends in its reveal; an everyday one is on its way to the pad or the line without a press
	for _ = 1, 300 do
		if string.find(claw:texts(), "TO CONTINUE", 1, true) then
			Mock.step(0.6)
			return true
		elseif ClawGame.phase() == "deliver" then
			return false
		end
		Mock.step(1 / 30)
	end
	error("the win never came")
end
local function wall()
	return player:FindFirstChild("PlayerGui"):FindFirstChild("ShaftWall", true)
end
-- a phone's notch side is outside the page: a cover hangs over it, and nothing on the way up may cut it
local function reaches(cover): boolean
	local at, size, anchor = cover.Position.X.Scale, cover.Size.X.Scale, cover.AnchorPoint and cover.AnchorPoint.X or 0
	local left = at - size * anchor
	local above = cover.Parent
	while above and not above:IsA("ScreenGui") do
		if above.ClipsDescendants then
			return false
		end
		above = above.Parent
	end
	return left <= -0.15 and left + size >= 1.15 and above ~= nil and above.ClipToDeviceSafeArea == false
end
-- presses on, and steps until the game is over; returns how long that took and whether the view was the room's
local function watch(): (number, boolean, boolean)
	local seconds, room, walled = 0, false, false
	if ClawGame.phase() ~= "deliver" then
		claw:press()
	end
	while claw:playing() and seconds < 8 do
		Mock.step(1 / 30)
		seconds += 1 / 30
		walled = walled or wall() ~= nil
		if wall() then
			check(reaches(wall()), "the wall reaches both edges of a phone")
			check(reaches(player.PlayerGui:FindFirstChild("Flash", true)), "and so do the flash and the fade")
		end
		room = room or claw:playing() and camera.CFrame.Position.Y > floor - 1
	end
	check(not claw:playing() and camera.CameraType == roblox.Enum.CameraType.Custom, "the game ends and gives the camera back")
	return seconds, room, walled
end

-- the first win, with an empty pad: no chute, the claw shows it going onto the pad (Nate), Toy Line built or not
local queue = plot:FindFirstChild("Conveyor"):FindFirstChild("Queue")
check(winning(6), "a first win has its reveal")
local onPad = plot:FindFirstChild("Toy"):GetChildren()[1]
check(onPad and lowest(onPad) < floor - 20, "the won toy is out of sight while its reveal is up")
check(#queue:GetChildren() == 0, "and is not on the line")
local Sessions
for _, d in server:GetDescendants() do
	Sessions = Sessions or (d.Name == "Sessions" and Mock.require(d))
end
local session = Sessions.all[player]
Mock.step(8)
check(claw:playing() and Mock.now < session.risingUntil, "no worker may hit it while its owner reads the reveal")
local seconds, room, walled = watch()
check(room and walled and seconds > 2.5 and seconds < 4, `a first win is carried to the pad in full ({seconds})`)
check(not Mock.workspace:FindFirstChild("LineClaws"):FindFirstChild("ChutePod"), "with no capsule up any chute")
Mock.step(0.5)
check(lowest(onPad) > floor and not onPad:GetAttribute("Arrive"), "and stands on the pad")
Mock.step(0.1)
check(Mock.now >= session.risingUntil and session.pad.grid.count == session.pad.grid.total, "whole, and workers may start now")
local settled = lowest(onPad)

-- the next one waits in line; a press during the trip skips it
local fresh = 8
while claw.pit.toys[fresh].id == claw.last.result.id do
	fresh -= 1 -- a toy won before would only get the short trip
end
local shown = winning(fresh)
local waiting = queue:GetChildren()[1]
check(waiting and lowest(waiting) < floor - 20, "a toy for the line waits out of sight until then")
check(waiting:GetAttribute("From") == "claw", "and comes up the claw's own chute")
if shown then
	claw:press()
	Mock.step(1.6)
else
	Mock.step(0.9)
end
check(claw:playing() and lowest(waiting) < floor - 20, "it is still in its chute")
check(string.find(claw:texts(), "to skip", 1, true), "and the screen says it can be skipped")
claw:press()
Mock.step(0.1)
check(not claw:playing(), "a press ends it")
check(lowest(waiting) > floor + 12, "and the toy is on the rail at once")
Mock.step(3)
check(lowest(waiting) > floor + 12, "where it stays")
check(math.abs(lowest(onPad) - settled) < 0.01, "the one on the pad did not move")

-- a toy won before gets the short version, and the camera goes back to the machine
local home = roblox.CFrame.new(claw.pit.origin.Position + roblox.Vector3.new(14, 7, 0))
camera.CFrame = home
session.data.won[claw.pit.toys[4].id] = 3
winning(4)
check(claw.last.result.won == 4 and claw.last.result.tier < Plan.FullFrom, "a repeat win of a common toy")
seconds, room, walled = watch()
check(room and walled and seconds < 2.5, `is quick, but the toy is still seen arriving ({seconds})`)
check(camera.CFrame.LookVector:Dot(home.LookVector) > 0.99, "after a toy for the line the player looks the way they did before")

-- the tap that ends the game never swings at the toy just won
do
	local ToyPad
	for _, d in server:GetDescendants() do
		ToyPad = ToyPad or (d.Name == "ToyPad" and Mock.require(d))
	end
	ToyPad.clear(session)
	table.clear(session.data.stash)
	claw.cards = { { id = "jackpot" } } -- so that it has a reveal
	check(winning(10), "a jackpot has its reveal")
	claw.cards = nil
	local view = session.pad
	local whole = view.grid.total
	local function near()
		rootPart.CFrame = roblox.CFrame.new(session.plot.padPosition + roblox.Vector3.new(0, 3, 9))
	end
	local function weapon()
		return character:FindFirstChildOfClass("Tool")
	end
	near()
	local hammer
	for _, tool in player:FindFirstChildOfClass("Backpack"):GetChildren() do
		hammer = if tool:GetAttribute("SmashTool") == "hammer" then tool else hammer
	end
	hammer.Parent = character
	claw.toServer:FireServer("swing", { tool = "hammer", aim = session.plot.padPosition })
	Mock.step(1)
	check(view.grid.count == whole, "the server takes no hit during the reveal")
	hammer.Parent = player:FindFirstChildOfClass("Backpack")
	claw:press()
	Mock.step(1)
	local Input = Mock.game:GetService("UserInputService")
	local tap = { UserInputType = roblox.Enum.UserInputType.Touch, KeyCode = { Name = "Unknown" }, Position = roblox.Vector3.zero }
	claw.toServer:FireServer("ready") -- another message just before must not cost the server this one
	claw:press()
	Input.InputBegan:Fire(tap, true)
	check(not claw:playing() and weapon(), "the tap ends the game, and the weapon is back in the hand")
	Mock.step(0.05)
	check(not session.unseen, "and the server knows at once")
	near()
	for _ = 1, 3 do
		weapon().Activated:Fire()
		Mock.step(0.5)
	end
	check(view.grid.count == whole, "the finger still down does not swing")
	Input.InputEnded:Fire(tap, true)
	weapon().Activated:Fire()
	Mock.step(0.1)
	weapon().Deactivated:Fire()
	Mock.step(0.5)
	check(view.grid.count == whole, "nor does lifting it")
	near()
	Input.InputBegan:Fire(tap, false)
	weapon().Activated:Fire()
	Mock.step(0.1)
	weapon().Deactivated:Fire()
	Mock.step(1)
	check(view.grid.count < whole, "the next tap does")
end

print(`OK: {passed} checks passed`)
process.exit(0)
