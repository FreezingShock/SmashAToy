-- lune run tests/road            (from the game folder)
-- The road: its increments, what it says is next, the bar over the guide card and the PROGRESS window.
local Arcade = require("./arcade")
local Mock = require("./mock")
local check, load = Arcade.check, Arcade.load

local Road, Economy, Prestige = load("Road"), load("Economy"), load("Prestige")
local Numbers = load("Numbers")

local function state(over: { [string]: any }?): any
	local s: any = { coins = 0, tier = 1, clawStage = 1, rebirths = 0, run = 0, tools = {}, upgrades = {} }
	for key, value in over or {} do
		s[key] = value
	end
	return s
end

local road = Road.of(state())
check(#road.steps == 7, "one increment for each claw rarity")
check(road.steps[1].at == "here" and math.abs(road.steps[1].fill - 1 / 3) < 1e-6, "a new machine is a third of Common")
check(road.steps[2].at == "later" and road.steps[2].fill == 0, "Uncommon is ahead")
local first = Economy.ToyTiers[1].stageCost[1]
check(road.next == "NEXT: COMMON II MACHINE" and road.coins == first and not road.ready, "next is stage 2: " .. road.next)

road = Road.of(state({ coins = first / 2 }))
check(math.abs(road.steps[1].ghost - 1 / 6) < 1e-6, "half the price shows as half a stage more")
check(Road.of(state({ coins = first })).ready, "ready once it can be paid")

road = Road.of(state({ tier = 3, clawStage = 3, coins = 0 }))
check(road.steps[2].at == "done" and road.steps[2].fill == 1 and road.steps[3].fill == 1, "owned increments are full")
check(road.next == "NEXT: EPIC I MACHINE", "a new rarity comes after stage 3: " .. road.next)
check(road.steps[4].ghost == 0, "nothing shows ahead without coins")

local goal = Prestige.goal(0)
road = Road.of(state({ tier = 7, clawStage = 3, run = goal / 4 }))
check(road.coins == nil and road.next == `EARN {Numbers.short(goal / 4)} / {Numbers.short(goal)}`, "at the top it asks for the rebirth: " .. road.next)
check(math.abs(road.rebirth.fill - 0.25) < 1e-6 and not road.rebirth.ready, "the last increment fills with the run")
road = Road.of(state({ tier = 7, clawStage = 3, run = goal * 2 }))
check(road.rebirth.ready and road.ready and road.next == "REBIRTH IS READY!" and road.rebirth.fill == 1, "ready to rebirth")
check(not Road.of(state({ tier = 6, run = goal })).rebirth.ready, "it takes the Divine machine too")
check(Road.of(state({ rebirths = 1 })).rebirth.number == 2, "the second time round says so")

check(Numbers.short(2600) == "2.6K" and Numbers.short(20e6) == "20M" and Numbers.short(8240000) == "8.2M" and Numbers.short(950) == "950", "short numbers")

-- on screen: from the first claw win, and it opens PROGRESS
local game = Arcade.start()
game.enter()
local function find(name: string): any
	for _, d in game.gui:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	return nil
end
check(find("Road") ~= nil and not find("Road").Visible, "no road before the first claw win")

-- the REBIRTH card of PROGRESS leads to the rebirth window
local Hud = Mock.require(Arcade.client:FindFirstChild("Hud"))
Hud.open("progress")
Mock.step(1)
check(find("GoRebirth"), "the REBIRTH card can be pressed")
local note = find("Station_Rebirth"):FindFirstChild("Note")
check(string.find(note.Text, "^NEEDS "), "below the last claw the card says what rebirth still needs: " .. note.Text)
find("GoRebirth").Activated:Fire()
Mock.step(1)
check(find("Rebirth") and find("GoRebirth") == nil, "it opens the rebirth window")

-- SHOW ME turns the camera, and a roof or wall behind the player stops it short (it went into the bank's roof)
Hud.closePanel()
local roblox = require("@lune/roblox")
local V = roblox.Vector3
local Guide = Mock.require(Arcade.client:FindFirstChild("Guide"))
local camera = Mock.workspace.CurrentCamera
game.goTo(V.new(0, 200, 0))
local at = game.rootPart.Position
local function look(): number
	camera.CameraType = roblox.Enum.CameraType.Custom
	camera.CFrame = roblox.CFrame.lookAt(at + V.new(0, 4, 14), at + V.new(0, 2, 0))
	camera.Focus = roblox.CFrame.new(at + V.new(0, 2, 0))
	Guide.show(at + V.new(0, 0, 40))
	for _ = 1, 20 do
		Mock.step(0.05)
	end
	return camera.CFrame.Position.Z - at.Z
end
local open = look()
check(open < -10, `with nothing behind, the camera goes right round: {open}`)
local wall = Mock.Instance.new("Part", Mock.workspace)
wall.Size, wall.CFrame, wall.Anchored, wall.CanCollide = V.new(30, 30, 1), roblox.CFrame.new(at + V.new(0, 3, -6)), true, true
check(math.abs(look() - 14) < 0.5, `with a wall across every angle it leaves the view alone: {look()}`)
wall.Transparency = 1 -- the sell booth's own solid part is unseen
check(math.abs(look() - 14) < 0.5, "an unseen part that stops a body counts too")
wall.Size = V.new(6, 30, 1)
local swerved = look()
check(swerved < -6 and math.abs(camera.CFrame.Position.X - at.X) > 5, `past a narrow one it turns to the side of it: {swerved}`)
wall:Destroy()

Arcade.done("road")
