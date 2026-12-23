-- lune run tests/rebirth_show
-- The way down to the rebirth area and back, through the real client and server: the console, the
-- window that asks twice, the pad opening, the room and its tree, and that everything (camera,
-- lighting, pad, body, screen) is as it was afterwards, however the trip ends.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local saves = require("./saves")

local check, load = Arcade.check, Arcade.load
local Prestige, Rules = load("Prestige"), load("Rules")
local GOAL = Prestige.goal(0)

saves.put(Arcade.USER, { Data = { version = Rules.VERSION, coins = 900, starter = true, tier = 7, clawStage = 3, run = GOAL, earned = GOAL, won = {}, upgrades = {},
	tools = { bat = true }, stash = { { id = "sir_quackers", mult = 1, removed = 0 } } },
	MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
local game = Arcade.start()
game.enter()
local Client = Arcade.client
local Rebirth, Cosmos = Mock.require(Client:FindFirstChild("Rebirth")), Mock.require(Client:FindFirstChild("Cosmos"))
local Anim = Mock.require(Client:FindFirstChild("Anim"))
local camera, Lighting = Mock.workspace.CurrentCamera, Mock.game:GetService("Lighting")
local Type = roblox.Enum.CameraType
local pad = game.find("PadTop")
local last = game.last

-- the player dies and stands up again in a new body
local function respawn()
	local player = game.player
	local old = player.Character
	old.Humanoid.Died:Fire()
	Mock.step(1.5)
	local new = Mock.Instance.new("Model", Mock.workspace)
	Mock.Instance.new("Humanoid", new)
	local body = Mock.Instance.new("Part", new)
	body.Name = "HumanoidRootPart"
	Mock.Instance.new("Attachment", body).Name = "RootAttachment"
	player.Character = new
	old.Parent = nil
	player.CharacterAdded:Fire(new)
end

-- what has to be the same again after a trip
local LIGHT = { "Ambient", "OutdoorAmbient", "Brightness", "ExposureCompensation", "EnvironmentDiffuseScale", "EnvironmentSpecularScale", "GlobalShadows" }
local function look(): string
	local out = {}
	for _, key in LIGHT do
		table.insert(out, tostring((Lighting :: any)[key]))
	end
	for _, effect in Lighting:GetChildren() do
		table.insert(out, `{effect.ClassName} {effect.Name} {if effect:IsA("PostEffect") or string.find(effect.ClassName, "Effect") then effect.Enabled else ""}`)
	end
	for _, part in game.plot:GetDescendants() do
		if part:IsA("BasePart") and (part.LocalTransparencyModifier or 0) > 0 then
			table.insert(out, "hidden " .. part:GetFullName())
		end
	end
	return table.concat(out, "\n")
end
local function clean(what: string, before: string)
	check(not Rebirth.active(), what .. ": the trip is over")
	check(camera.CameraType ~= Type.Scriptable, what .. ": the player has the camera")
	local now = look()
	for line in string.gmatch(now, "[^\n]+") do
		check(string.find(before, line, 1, true), `{what}: {line} is as it was`)
	end
	check(now == before, what .. ": the light and the pad are as they were")
	for _, name in { "Hatch", "RebirthArea" } do
		check(not Mock.workspace:FindFirstChild(name), `{what}: no {name} is left`)
	end
	for _, object in game.gui:GetDescendants() do
		check(object.Name ~= "RebirthTree" and object.Name ~= "RebirthCard", what .. ": no screen is left")
	end
	check(not game.player.Character.HumanoidRootPart.Anchored, what .. ": the body can walk")
	check(camera.CameraSubject == game.player.Character.Humanoid, what .. ": the camera follows the body that stands there")
	check(#Mock.warnings == 0, what .. ": " .. tostring(Mock.warnings[1]))
end
local function until_(when: () -> boolean, most: number): number
	local waited = 0
	while not when() and waited < most do
		Mock.step(0.1)
		waited += 0.1
	end
	return waited
end
local function goTo(position: any)
	game.player.Character.HumanoidRootPart.CFrame = roblox.CFrame.new(position + roblox.Vector3.new(0, 2, 0))
end
local function press(pattern: string)
	local button = game.findButton(pattern)
	check(button, `there is a {pattern} button`)
	button.Activated:Fire()
end
local function atTree(): boolean
	for _, object in game.gui:GetDescendants() do
		if object.Name == "RebirthTree" then
			return object.Visible
		end
	end
	return false
end
local function down(): boolean
	return (camera.CFrame.Position - Cosmos.Origin.Position).Magnitude < 900
end

Lighting.GlobalShadows = true -- the mock starts without a value
camera.CameraSubject = game.player.Character.Humanoid -- as Roblox does for the first body

-- the console
local prompt = game.find("Rebirth")
local stand = game.find("RebirthStand")
Mock.step(1)
check(string.find(prompt.ActionText, "Rebirth"), "the console says it can be done")
goTo(prompt.Parent.Position)
Mock.step(0.5)
local before = look()
prompt.Triggered:Fire(game.player)
Mock.step(0.5)
local words = game.texts()
for _, said in { "STARTS OVER", "YOU KEEP", "Everything bought with Robux", "%+3 STARS" } do
	check(string.find(words, said), `the window says {said}`)
end
check(not (game.findButton("SPEND STARS") :: any).Visible, "nothing to spend before the first one")
press("^ ?REBIRTH")
Mock.step(0.3)
check(last.state.rebirths == 0, "one press does nothing yet")
press("PRESS AGAIN")
Mock.step(0.3)
check(last.rebirthed and last.rebirthed.rebirths == 1, "the second one does it")

-- down
check(Rebirth.active() and camera.CameraType == Type.Scriptable, "the trip has the camera")
Mock.step(1)
local root = game.player.Character.HumanoidRootPart
check(root.Anchored and root.Position.Y < pad.Position.Y - 8, "the body waits under the floor")
check(pad.LocalTransparencyModifier == 1 and Mock.workspace:FindFirstChild("Hatch"), "the pad is a hatch now")
for _, part in game.plot:GetDescendants() do
	if part:IsA("BasePart") and part.Transparency < 1 and (part.LocalTransparencyModifier or 0) < 1 and math.min(part.Size.X, part.Size.Z) > 4 then
		local off = part.Position - pad.Position
		local over = math.abs(off.X) < part.Size.X / 2 + 10 and math.abs(off.Z) < part.Size.Z / 2 + 10
		check(not over or math.abs(off.Y) > 4, part.Name .. " does not cover the hole")
	end
end
check(Lighting.Brightness ~= 0, "the room still has its own light")
check(not Mock.workspace:FindFirstChild("GoalTrail"), "the goal trail does not stand in front of the camera")
local seen = false
until_(function()
	for _, object in game.gui:GetDescendants() do
		if object:IsA("TextLabel") and object.Visible then
			check(object.TextSize <= 100, `Roblox draws no text above 100, and "{object.Text}" asks for {object.TextSize}`)
		end
	end
	seen = seen or string.find(game.texts(), "%+3 STARS") ~= nil
	return down()
end, 8)
check(seen, "the card says what it paid")
check(down() and Lighting.Brightness == 0, "in space, with the lights of space")
check(not Mock.workspace:FindFirstChild("Hatch"), "the hatch upstairs is gone meanwhile")
check(until_(atTree, 8) < 8, "the tree opens")
Mock.step(1)
check(#Mock.warnings == 0, tostring(Mock.warnings[1]))

-- only its own screen works there
game.toServer:FireServer("play", 1)
Mock.step(0.3)
check(not last.state.playing, "no claw game from down there")
check(not last.state.toy, "and no toy is put on the open pad")

-- the tree
press("STAR$")
Mock.step(2.5)
check(last.star and last.star.id == "big_bang" and last.state.tree.big_bang, "the first upgrade is bought from its card")
check(last.state.stars == 2, "and paid")

-- and back
press("GO BACK UP")
Mock.step(0.6)
Rebirth.setState(last.state) -- news from the server while the buttons are gone
Mock.step(0.2)
check(Rebirth.active() and not atTree(), "no button stays behind in the dark")
check(until_(function()
	return not Rebirth.active()
end, 14) < 14, "the way back ends")
Mock.step(1)
clean("back up", before)
root = game.player.Character.HumanoidRootPart
check((root.Position - pad.Position).Magnitude < 40 and root.Position.Y > pad.Position.Y, "the body stands by the pad")
until_(function()
	return last.state.toy ~= nil
end, 6)
check(last.state.toy, "the stored toy comes to the pad afterwards")
Mock.step(3)

local click = Mock.game:GetService("UserInputService").InputBegan

-- down again without starting over, with a toy on the pad, and clicking through everything
local function skip()
	click:Fire({ UserInputType = roblox.Enum.UserInputType.MouseButton1, KeyCode = roblox.Enum.KeyCode.F1, Position = roblox.Vector3.zero }, false)
end
before = look()
goTo(prompt.Parent.Position)
Mock.step(0.5)
prompt.Triggered:Fire(game.player)
Mock.step(0.5)
press("SPEND STARS")
local took = 0
while not atTree() and took < 12 do
	Mock.step(0.25)
	skip()
	took += 0.25
end
check(took < 6, "clicking makes the way down short")
check(last.state.rebirths == 1, "a visit is no rebirth")
Mock.step(0.5)
press("GO BACK UP")
took = 0
while Rebirth.active() and took < 12 do
	Mock.step(0.25)
	skip()
	took += 0.25
end
check(took < 6, "and the way up")
Mock.step(1)
clean("clicked through", before)

-- a new body at any moment ends it
for _, wait_ in { 0.6, 2, 3.6, 6, 12 } do
	before = look()
	goTo(prompt.Parent.Position)
	Mock.step(0.5)
	game.toServer:FireServer("dive")
	Mock.step(wait_)
	check(Rebirth.active(), `down there after {wait_}`)
	respawn()
	Mock.step(4)
	clean(`respawned after {wait_}`, before)
end

-- and while the hatch or the room is only half built, as on a slow phone: here every frame does the
-- least it can
local share = Rebirth.Share
Rebirth.Share = -1
for _, wait_ in { 0.2, 0.6, 5 } do
	before = look()
	goTo(prompt.Parent.Position)
	Mock.step(0.5)
	game.toServer:FireServer("dive")
	Mock.step(wait_)
	check(Rebirth.active() and not atTree(), `still building after {wait_}`)
	respawn()
	Mock.step(4)
	clean(`half built after {wait_}`, before)
end
Rebirth.Share = share

-- without motion it is a black curtain and the same tree
Anim.setReducedMotion(true)
before = look()
goTo(prompt.Parent.Position)
Mock.step(0.5)
game.toServer:FireServer("dive")
check(until_(atTree, 5) < 3, "the plain way is short")
Mock.step(0.5)
check(down(), "and the camera is there")
check(not Mock.workspace:FindFirstChild("Hatch"), "and nothing moves")
Mock.step(0.5)
press("GO BACK UP")
until_(function()
	return not Rebirth.active()
end, 6)
Mock.step(1)
clean("plainly", before)
check(stand.Parent, "the console is still there")
Arcade.done("rebirth trip")
