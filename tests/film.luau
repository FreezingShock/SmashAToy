-- lune run tests/film
-- The film kit: every shot is sound, a take runs from "roll" to "stop" with the HUD away and marks for
-- the editor, and none of it exists without a test save or outside Studio.
local Arcade = require("./arcade")
local Mock = require("./mock")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3
local check, load = Arcade.check, Arcade.load

local FilmPath, FilmShots = load("FilmPath"), load("FilmShots")
local ToyList, Tools, Traits = {}, load("Tools"), load("Traits")
for _, module in Arcade.shared:FindFirstChild("Toys"):GetChildren() do
	ToyList[module.Name] = true
end

-- the camera
local path = { fov = 50, keys = { { t = 0, eye = { 0, 0, 10 }, look = { 0, 0, 0 } }, { t = 2, eye = { 0, 0, 20 }, look = { 0, 4, 0 }, fov = 70 } } }
local eye, look, fov = FilmPath.at(path, 1, 5)
check(math.abs(eye.Z - 15) < 1e-6 and math.abs(look.Y - 2) < 1e-6 and math.abs(fov - 60) < 1e-6, "half way between two keys")
eye = FilmPath.at(path, 9, 5)
check(eye.Z == 20, "and still after the last")
eye = FilmPath.at(path, -1, 5)
check(eye.Z == 10, "and before the first")
eye = FilmPath.at({ orbit = { from = 0, to = 90, far = 10, high = 3 } }, 5, 5)
check(math.abs(eye.X - 10) < 1e-6 and eye.Y == 3, "an orbit ends where it should")
check(FilmPath.check({ keys = { path.keys[2], path.keys[1] } }) ~= nil, "keys out of order are found")

-- every shot
local traits, sizes = {}, {}
for _, one in Traits.List do
	traits[one.id] = true
end
for _, one in Traits.Sizes do
	sizes[one.id] = true
end
local SERVER = { play = true, set = true, toy = true, sell = true, smash = true, upgrade = true, build = true }
local count = 0
for id, shot in FilmShots.List do
	count += 1
	check(FilmShots.States[shot.state], `{id} has a player`)
	check(not shot.orNot or shot.untilMark, `{id} waits for something it may miss`)
	check(not shot.path or not FilmPath.check(shot.path), `{id} has a camera path that works`)
	check(not shot.tool or Tools.get(shot.tool), `{id} has a real weapon`)
	local toy = shot.toy
	local from = shot.prize and FilmShots.List[shot.prize]
	check(not shot.prize or (from and from.anchor == "claw"), `{id} takes its toy from a claw shot`)
	check(not toy or ((not toy.id or ToyList[toy.id]) and (not toy.trait or traits[toy.trait]) and (not toy.size or sizes[toy.size])), `{id} has a real toy`)
	for _, step in shot.does or {} do
		check(step[1] < shot.seconds, `{id} does everything before it ends`)
	end
end
check(#FilmShots.pick("all") == count, "all means all")
local order = FilmShots.pick({ "P3", "P1", "P2", "P1" })
check(table.concat(order, " ") == "P1 P2 P3", "shots of one player come together, once each")
check(table.concat(FilmShots.pick({ "R2", "S7", "P1", "$2" }), " ") == "P1 S7 $2 R2", "a rebirth is filmed last")
local Prestige, late = load("Prestige"), FilmShots.States.late.set
check(late.run >= Prestige.goal(late.rebirths), "the player of R2 can rebirth")
check(not pcall(FilmShots.pick, "nope"), "an unknown shot is refused")

-- a take, on a test save
local storage = Mock.game:GetService("ServerStorage")
local replicated = Mock.game:GetService("ReplicatedStorage")
storage:SetAttribute("TestSave", "film")
storage:SetAttribute("Dev", "menu")
local game = Arcade.start()
storage:SetAttribute("TestSave", nil)
storage:SetAttribute("Dev", nil)
Mock.step(1)

local lines = {}
local ClientFilm = Mock.require(Arcade.client:FindFirstChild("Film"))
local ServerFilm = Mock.require(Arcade.server:FindFirstChild("Film"))
for id, shot in FilmShots.List do
	for _, step in shot.does or {} do
		check(SERVER[step[2]] or ClientFilm.does[step[2]], `{id} knows how to {step[2]}`)
	end
end
Mock.onPrint = function(text)
	table.insert(lines, text)
end
local bridge = storage:FindFirstChild("DevBridge")
local function run(name: string, argument: any): any
	local out
	Mock.task.spawn(function()
		out = bridge:Invoke(name, argument)
	end)
	for _ = 1, 200 do
		if out ~= nil then
			break
		end
		Mock.step(0.05)
	end
	return out
end
local function said(what: string): string?
	for _, line in lines do
		if string.find(line, what, 1, true) then
			return line
		end
	end
	return nil
end
-- shorter waits than a real recording needs
ServerFilm.Settle, ServerFilm.Lead, ServerFilm.Tail, ServerFilm.Gap, ServerFilm.After = 0.5, 0.2, 0.2, 0.2, 0.5
local function film(shots: any, longest: number)
	table.clear(lines)
	local answer = run("film", shots)
	check(string.find(tostring(answer), "^filming"), tostring(answer))
	for _ = 1, longest / 0.1 do
		if said("[Film] done") then
			return
		end
		Mock.step(0.1, 1 / 30)
	end
	error("the film never ended:\n" .. table.concat(lines, "\n"))
end

local gui = Mock.localPlayer:FindFirstChildOfClass("PlayerGui")
local layer = gui.FactoryHud.Root.Layer
local TapHand = Mock.require(Arcade.client:FindFirstChild("TapHand"))
local tap = TapHand.new(gui, 4)
local tapSeen, lateSeen = false, false
local hidden = false
local watch = game and Mock.task.spawn(function()
	while true do
		Mock.task.wait(0.05)
		if said("name=start") and not said("name=end") then
			local shown = false
			for _, piece in layer.Hud:GetChildren() do
				shown = shown or (piece:IsA("GuiObject") and piece.Visible)
			end
			hidden = hidden or not shown
			tapSeen = tapSeen or (hidden and tap.Visible)
			local late = TapHand.new(gui, 4)
			lateSeen = lateSeen or (hidden and late.Visible)
			late:Destroy()
		end
	end
end)
local Hud = Mock.require(Arcade.client:FindFirstChild("Hud"))
Hud.openMenu()
film({ "S2" }, 60)
check(Hud.free(), "the title screen is put away before a shot")
check(said("[Film] roll take=S2-1 shot=S2"), "the recorder is told to start")
check(said("[Film] stop take=S2-1"), "and to stop")
check(said("name=hit"), "real hits are marked:\n" .. table.concat(lines, "\n"))
check(said("name=finish"), "and the toy breaking")
check(hidden, "the HUD is away while the shot runs")
check(not tapSeen and not lateSeen, "and so is the hand that shows where to press, also one that comes during the shot")
check(tap.Visible, "which is back afterwards")
tap:Destroy()
check(said("done takes=1"), "one take was made")
check(watch ~= nil, "watched")

-- the calm room: dark while the shot runs, and as it was afterwards
local Calm = Mock.require(Arcade.client:FindFirstChild("FilmCalm"))
local function look(): string
	local out = {}
	for _, thing in Mock.workspace:GetDescendants() do
		if thing:IsA("BillboardGui") or thing:IsA("SurfaceGui") then
			table.insert(out, tostring(thing.Enabled))
		elseif thing:IsA("BasePart") and not thing:FindFirstAncestor("Toy") and thing.Name == "Floor" then
			table.insert(out, `{thing.Color:ToHex()} {thing.LocalTransparencyModifier}`)
		end
	end
	return table.concat(out, " ")
end
local calmAt = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[Mock.localPlayer].plot.padPosition
local before = look()
Calm.on(calmAt)
Calm.hold(20)
check(Calm.active() and look() ~= before, "the room goes dark")
local sign = Mock.Instance.new("BillboardGui")
sign.Parent = Mock.workspace
check(not sign.Enabled, "a number that comes up during the shot stays away")
sign:Destroy()
-- the Arcade builds itself meanwhile (client/Unbuilt), and rooms load late
local rooms = Mock.workspace:FindFirstChild("Factories")
local function glowing(at: any): any
	local part = Mock.Instance.new("Part")
	part.Material, part.Size, part.Position = roblox.Enum.Material.Neon, Vector3.new(4, 1, 1), at
	part.Parent = rooms
	return part
end
local late = glowing(calmAt + Vector3.new(20, 6, 0))
check(late.LocalTransparencyModifier == 1, "a part that loads during the shot is hidden too")
late.LocalTransparencyModifier = 0
Calm.hold(20)
check(late.LocalTransparencyModifier == 1, "and stays hidden when the game shows it")
Calm.off()
check(not Calm.active() and look() == before, "and is as it was afterwards")
check(late.LocalTransparencyModifier == 0, "what the game showed meanwhile is there")
late:Destroy()
check(not Mock.workspace:FindFirstChild("FilmSky"), "with its sky")
film({ "H2" }, 60)
check(said("name=finish") or said("name=hit"), "a calm shot hits from where the player stands")
check(not Calm.active(), "and leaves the room as it found it")
for id, shot in FilmShots.List do
	check(not shot.fits or (shot.path and shot.fits > 0.3 and shot.fits < 0.9), `{id} fills the picture with a camera of its own`)
end
for _, size in { Vector3.new(6, 8, 6), Vector3.new(24, 32, 20), Vector3.new(30, 10, 10) } do
	local at, to = FilmPath.fit(Vector3.new(0, 0, 1), Vector3.new(0, 0.5, 0), size, 50, 9 / 16, 0.62)
	local tan, away = math.tan(math.rad(25)), (at - to).Magnitude - math.max(size.X, size.Z) / 2
	check(size.Y / (2 * tan * away) <= 0.6201 and size.X / (2 * tan * away * 9 / 16) <= 1.0501, "any toy fits the picture")
end

film({ "$2" }, 60)
local sale = said("name=sale")
check(sale and tonumber(string.match(sale, "value=(%d+)")) > 0, "a sale pays for real parts")

run("film", "calibrate")
Mock.step(1)
check(said("[Film] view") and said("[Film] calibrate"), "the recorder can find the picture")

-- never without a test save, never outside Studio
local Join = Mock.require(Arcade.server:FindFirstChild("Join"))
Join.testName = nil
check(string.find(run("film", "S1"), "not on a test save", 1, true), "the Studio save is refused")
Mock.studio = false
check(not pcall(ServerFilm.command, "S1", {}), "and nothing films outside Studio")
Mock.studio = true
replicated:FindFirstChild("Film"):Destroy()
Mock.studio = false
ServerFilm.start()
check(not replicated:FindFirstChild("Film"), "the remote is not made there")
Mock.studio = true

Arcade.done("film kit")
