-- lune run tools/ui-preview/rebirth <out folder> [phone] [stay=4] [fps=12] [at=0.5,1.4,...]     (from the game folder)
-- Films a whole rebirth through the real client and server: the pad opens, the dive, the fall into
-- space, one upgrade bought, `stay` seconds in all at the tree, and the way back. Then
--   node tools/ui-preview/trail.mjs <out>                                   # the places, trail.mp4
--   node tools/ui-preview/popups.mjs <out>/hud.json <out> "" <out>/trail.mp4    # with the screen over it
-- Prints when each sound of the trip starts. `at` films only those moments, in seconds since the button was pressed. Particles of the hatch are not drawn.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Arcade = require("../../tests/arcade")
local Mock = require("../../tests/mock")
local saves = require("../../tests/saves")
local write = require("./write")
local V, CF = roblox.Vector3, roblox.CFrame

local out = process.args[1]
local args: { [string]: string } = {}
for i = 2, #process.args do
	local key, value = string.match(process.args[i], "^(%w+)=(.+)$")
	args[key or process.args[i]] = value or "yes"
end
local FPS, STAY = tonumber(args.fps or "12") :: number, tonumber(args.stay or "4") :: number
local wanted: { number }? = nil
if args.at then
	wanted = {}
	for word in string.gmatch(args.at, "[%d%.]+") do
		table.insert(wanted :: any, tonumber(word))
	end
end
local camera = Mock.workspace.CurrentCamera
local view = if args.phone then { 844, 390 } else { 1280, 720 }
camera.ViewportSize = roblox.Vector2.new(view[1], view[2])
rawget(Mock.game:GetService("UserInputService"), "_props").TouchEnabled = args.phone ~= nil

local function load(name: string)
	return Mock.require(Arcade.shared:FindFirstChild(name))
end
local images = write.images(load, true)
for name, entry in load("ParticleIds") do
	entry.id = "rbxassetid://picture_" .. name
	images[entry.id] = `art/particles/png/{name}.png`
end
local stepTweens = require("./tweens")(Mock)
local Prestige = load("Prestige")
saves.put(Arcade.USER, { Data = { version = load("Rules").VERSION, coins = 4200000, starter = true, tier = 7, clawStage = 3, run = Prestige.goal(2) * 1.6, earned = 1e8, won = {}, upgrades = {},
	rebirths = 2, stars = 1, tree = { big_bang = true, lucky_star = true, meteor_arm = true }, tools = { bat = true, hammer = true }, stash = {} },
	MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
local game = Arcade.start()
game.enter()
local Client = Arcade.client
local Settings, Rebirth, Cosmos = Mock.require(Client:FindFirstChild("Settings")), Mock.require(Client:FindFirstChild("Rebirth")), Mock.require(Client:FindFirstChild("Cosmos"))
Settings.set("particles", 1)

-- a body to come apart
local character, root = game.character, game.rootPart
root.Size, root.Transparency = V.new(2, 2, 1), 1
character.PrimaryPart = root
local skin, shirt = roblox.Color3.fromRGB(240, 190, 140), roblox.Color3.fromRGB(40, 120, 230)
for name, spec in {
	Torso = { V.new(2, 2, 1), V.zero, shirt }, Head = { V.new(1.2, 1.2, 1.2), V.new(0, 1.6, 0), skin },
	["Left Arm"] = { V.new(1, 2, 1), V.new(-1.5, 0, 0), skin }, ["Right Arm"] = { V.new(1, 2, 1), V.new(1.5, 0, 0), skin },
	["Left Leg"] = { V.new(1, 2, 1), V.new(-0.5, -2, 0), shirt }, ["Right Leg"] = { V.new(1, 2, 1), V.new(0.5, -2, 0), shirt },
} do
	local part = Mock.Instance.new("Part")
	part.Name, part.Size, part.CFrame, part.Color = name, spec[1], root.CFrame * CF.new(spec[2]), spec[3]
	part.Parent = character
end
local plot = game.plot
local bay = plot.Bay
local prompt = game.find("Rebirth")
local at = prompt.Parent.CFrame * CF.new(0, 0, 3)
character:PivotTo(CF.new(at.Position.X, 3.2, at.Position.Z) * (at - at.Position) * CF.Angles(0, math.pi, 0))
Mock.step(0.5)

-- the room is drawn once, but for what can be hidden or moved during the trip
local own = {}
for _, part in bay:GetDescendants() do
	own[part] = part:IsA("BasePart") or nil
end
for _, part in plot:GetDescendants() do
	if part:IsA("BasePart") and part.Size.Y < 2 and math.min(part.Size.X, part.Size.Z) > 14 then
		own[part] = true -- the floors that are cut
	end
end
for _, part in character:GetDescendants() do
	own[part] = part:IsA("BasePart") or nil
end
local kept = {}
for part in own do
	kept[part], part.Transparency = part.Transparency or 0, 1
end
local world = write.world(plot)
for part, before in kept do
	part.Transparency = before
end

local function rgb(c: any): { number }
	return write.round({ c.R * 255, c.G * 255, c.B * 255 })
end
local sky: any = nil
local frames, screens = {}, {}
local gui = game.gui
local began = 0
local function shoot(now: number)
	local parts = {}
	local cosmos = Mock.workspace:FindFirstChild("RebirthArea")
	local below = (camera.CFrame.Position - Cosmos.Origin.Position).Magnitude < 900
	local function add(part: any)
		local clear = 1 - (1 - (part.Transparency or 0)) * (1 - (part.LocalTransparencyModifier or 0))
		if clear < 0.98 then
			local shape = rawget(part, "_props").Shape
			table.insert(parts, { cf = write.round({ part.CFrame:GetComponents() }), size = write.round({ part.Size.X, part.Size.Y, part.Size.Z }), color = rgb(part.Color),
				m = if part.Material then part.Material.Name else nil, s = shape and shape.Name, t = if clear > 0.05 then clear else nil })
		end
	end
	if below then
		for _, part in cosmos:GetDescendants() do
			if part:IsA("BasePart") then
				add(part)
			end
		end
		for _, star in sky.sprinkled(now) do
			table.insert(parts, star)
		end
	else
		for part in own do
			add(part)
		end
		for _, name in { "Hatch", "WarpVoxels" } do
			local folder = Mock.workspace:FindFirstChild(name)
			for _, part in if folder then folder:GetDescendants() else {} do
				if part:IsA("BasePart") then
					add(part)
				end
			end
		end
	end
	local lighting = Mock.game:GetService("Lighting")
	local lingering = lighting:FindFirstChild("SceneBloomEffect")
	local curtain = gui:FindFirstChild("RebirthCurtain")
	local black = if curtain then 1 - curtain.Frame.BackgroundTransparency else 0
	table.insert(frames, { parts = parts, camera = write.round({ camera.CFrame:GetComponents() }), fov = camera.FieldOfView, black = black,
		space = lighting.Brightness == 0, glow = if lighting.Brightness > 0 and lingering then lingering.Intensity else nil })
	local screen = Mock.require(Client:FindFirstChild("Hud")).stage()
	-- only what the trip itself shows; the play screen is off meanwhile
	for _, child in screen:GetChildren() do
		if child:IsA("GuiObject") and child.Name ~= "RebirthTree" and child.Name ~= "RebirthCard" then
			child.Visible = false
		end
	end
	table.insert(screens, write.gui(screen))
end

-- when each sound starts, for whoever makes them
local Sound = Mock.require(Client:FindFirstChild("RebirthSound"))
local play = Sound.play
function Sound.play(id: string)
	print(`sound {string.format("%.2f", Mock.now - began)} s: {id}`)
	return play(id)
end

game.toServer:FireServer("rebirthAsk")
Mock.step(0.3)
game.toServer:FireServer("rebirth")
began = Mock.now
local presses, left, since = 0, false, nil :: number?
local index = 1
while Mock.now - began < 60 do
	Mock.step(1 / FPS, 1 / FPS)
	stepTweens()
	local now = Mock.now - began
	if not sky and Mock.workspace:FindFirstChild("RebirthArea") and Mock.workspace:FindFirstChild("Cosmos", true) then
		sky = require("./sky")(Mock)
	end
	local tree = nil
	for _, object in gui:GetDescendants() do
		tree = if object.Name == "RebirthTree" and object.Visible then object else tree
	end
	if tree and not since then
		since = now
	end
	-- one press shows what it does, the second one buys it
	if since and presses < 2 and now - since > 1.5 + presses then
		presses += 1
		tree:FindFirstChild("second_orbit", true):FindFirstChild("Button", true).Activated:Fire()
	end
	if since and not left and now - since > STAY then
		left = true
		game.findButton("GO BACK UP").Activated:Fire()
	end
	if not wanted then
		shoot(now)
	elseif wanted[index] and now >= wanted[index] then
		shoot(now)
		print(`frame {#frames - 1}: {string.format("%.2f", now)} s`)
		index += 1
	end
	if now > 1 and not Rebirth.active() then
		since = since or now
		if left and now - (since :: number) > STAY + 9 or (wanted and not wanted[index]) then
			break
		end
	end
	if wanted and not wanted[index] then
		break
	end
end
for _, warning in Mock.warnings do
	print("warning: " .. warning)
end
fs.writeDir(out)
fs.writeFile(out .. "/world.json", serde.encode("json", { parts = world, spots = {}, lamps = sky.lamps, glows = sky.glows }))
fs.writeFile(out .. "/film.json", serde.encode("json", { frames = frames, fps = FPS, view = view }))
fs.writeFile(out .. "/hud.json", serde.encode("json", { images = images, size = view, fps = FPS, frames = screens }))
print(`{#frames} frames`)
process.exit(0)
