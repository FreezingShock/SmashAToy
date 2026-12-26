-- What the suites of the rebirth trip share: a player at the goal, and that everything (camera, lighting,
-- pad, body, screen) is as it was after a trip.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local saves = require("./saves")

local check, load = Arcade.check, Arcade.load
local Prestige, Rules = load("Prestige"), load("Rules")
local GOAL = Prestige.goal(0)

local Trip = {}

-- `rebirths`: how many the player has behind them. `preset`: one of DevPresets instead of the plain save,
-- for a room with workers, gear and machines in it
function Trip.start(rebirths: number, preset: string?): any
	local rich = if preset then load("DevPresets").build(preset) else nil
	if rich then
		rich.rebirths = rebirths
	end
	saves.put(Arcade.USER, { Data = rich or { version = Rules.VERSION, coins = 900, starter = true, tier = 7, clawStage = 3, run = GOAL, rebirths = rebirths, earned = GOAL, won = {}, upgrades = {},
		tools = { bat = true }, stash = { { id = "sir_quackers", mult = 1, removed = 0 } } },
		MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
	local game = Arcade.start()
	Mock.studio = true -- where the songs play before they are uploaded
	game.enter()
	local Client = Arcade.client
	local Rebirth, Cosmos = Mock.require(Client:FindFirstChild("Rebirth")), Mock.require(Client:FindFirstChild("Cosmos"))
	local Anim, Music = Mock.require(Client:FindFirstChild("Anim")), Mock.require(Client:FindFirstChild("Music"))
	local camera, Lighting = Mock.workspace.CurrentCamera, Mock.game:GetService("Lighting")
	local Type = roblox.Enum.CameraType
	local pad = game.find("PadTop")
	local last = game.last

	-- the player dies and stands up again in a new body; `dead` runs in between
	local function respawn(dead: (() -> ())?)
		local player = game.player
		local old = player.Character
		old.Humanoid.Died:Fire()
		Mock.step(0.1)
		if dead then
			dead()
		end
		Mock.step(1.4, 1 / 30)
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
		local hush, below = Rebirth.music()
		check(not hush and not below, what .. ": the Arcade's own music may play again")
		check(#Mock.warnings == 0, what .. ": " .. tostring(Mock.warnings[1]))
	end
	local function until_(when: () -> boolean, most: number): number
		local waited = 0
		while not when() and waited < most do
			Mock.step(0.1, 1 / 30)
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

	return {
		game = game, last = last, pad = pad, camera = camera, Lighting = Lighting, Type = Type, Rebirth = Rebirth, Cosmos = Cosmos, Anim = Anim, Music = Music,
		prompt = game.find("Rebirth"), stand = game.find("RebirthStand"),
		respawn = respawn, look = look, clean = clean, until_ = until_, goTo = goTo, press = press, atTree = atTree, down = down,
	}
end

return Trip
