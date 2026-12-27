-- lune run tools/ui-preview/stands <out folder>     (from the game folder)
-- The three toy machines with the stand that upgrades each, for signs and trail.mjs like keepers.luau:
-- frames 0 to 2 show each whole machine with a player (and `old` after the folder adds the outline of the
-- upgrade board of PR 225 for scale), 3 to 5 the claw's stand at three stages, 6 to 8 Toy Drop's, 9 to 11
-- the Toy Cannon's. `film <id>` after the folder films one while the coins reach the next step.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Arcade = require("../../tests/arcade")
local Mock = require("../../tests/mock")
local write = require("./write")
local V, CF = roblox.Vector3, roblox.CFrame

-- `prompts`, `prompts phone` or `prompts film` draws the cards that open at the machines and their stands instead, where a player sees
-- them: `trail.mjs <out>`, then `bash tools/ui-preview/over.sh <out>` lays the cards over the pictures.
local out, filmed = process.args[1], if process.args[2] == "film" then process.args[3] or "claw" else nil
local old = process.args[2] == "old"
local cards, phone = process.args[2] == "prompts", process.args[3] == "phone"
local view = if phone then { 844, 390 } else { 1280, 720 }
rawget(Mock.workspace.CurrentCamera, "_props").ViewportSize = roblox.Vector2.new(view[1], view[2])
Mock.lastInput = if phone then roblox.Enum.UserInputType.Touch else nil
Arcade.tickets = true
-- before the client loads, or its cards are drawn without their frame art
local images = write.images(function(name)
	return Mock.require(Arcade.shared:FindFirstChild(name))
end, true)
local game = Arcade.start()
game.enter()
local session = Mock.require(Arcade.server.Sessions).all[game.player]
local World = Mock.require(Arcade.server.World)
local data = session.data
data.tickets, data.capsules, data.fuses, data.cannonTier, data.cannonStage = 23, 26, 17, 5, 1
data.tier, data.clawStage, data.coins = 7, 1, 10 ^ 15
session.dirty = true
Mock.step(1)
local plot = session.plot

local STANDS = Mock.require(Arcade.shared:FindFirstChild("ToyMachines")).List
local LOOKS = {
	{ { "Common", 1 }, { "Rare", 2 }, { "Epic", 3 } },
	{ { "Uncommon", 1 }, { "Epic", 2 }, { "Mythic", 3 } },
	{ { "Legendary", 1 }, { "Mythic", 2 }, { "Divine", 3 } },
}
-- the machine and the save both, since the stand says what is next
local function skin(i: number, rarity: string, stage: number)
	local tier = table.find(Mock.require(Arcade.shared:FindFirstChild("Rarity")).Order, rarity)
	if i == 1 then
		data.tier, data.clawStage, data.dropTier, data.dropStage, data.cannonTier, data.cannonStage = tier, stage, 1, 1, 0, 0
	else
		data.tier, data.clawStage = 7, 3
		if i == 2 then
			data.dropTier, data.dropStage = tier, stage
		else
			data.cannonTier, data.cannonStage = tier, stage
		end
	end
	(if i == 1 then World.skinClaw elseif i == 2 then World.skinDrop else World.skinCannon)(plot, rarity, stage)
	if i ~= 1 then
		World.skinClaw(plot, "Divine", 3)
	end
	session.dirty = true
	Mock.step(0.6)
end
skin(3, "Legendary", 1)
session.dirty = true
Mock.step(1)

local function parts(root: any): { any }
	local list = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and (d.Transparency or 0) < 0.98 then
			local c = d.Color
			table.insert(list, { cf = write.round({ d.CFrame:GetComponents() }), size = write.round({ d.Size.X, d.Size.Y, d.Size.Z }), color = { c.R * 255, c.G * 255, c.B * 255 },
				m = if d.Material and d.Material.Name == "Neon" then "Neon" else nil, s = if d.Shape and d.Shape.Name ~= "Block" then d.Shape.Name else nil,
				t = if d.Transparency > 0 then d.Transparency else nil })
		end
	end
	return list
end

local world = {}
for _, p in write.world(Mock.workspace) do
	table.insert(world, p)
end
local still = {}
for i, s in STANDS do
	if not filmed or filmed == s.id then
		for _, name in { s.stand, s.machine } do
			still[name] = plot.model:FindFirstChild(name)
		end
	end
end
-- what changes from frame to frame is left out of the world
local gone = {}
for _, model in still do
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			gone[d] = d.Transparency
			d.Transparency = 1
		end
	end
end
world = {}
local pad, front = session.plot.padPosition, plot.model:FindFirstChild("DropStand"):GetAttribute("Origin")
for _, p in write.world(Mock.workspace) do
	if (V.new(p.cf[1], 0, p.cf[3]) - V.new(pad.X, 0, pad.Z)).Magnitude < 75 and p.cf[2] < 30
		and not ((front:PointToObjectSpace(V.new(p.cf[1], p.cf[2], p.cf[3]))).Z > 8 and p.cf[2] > 3 and p.cf[2] < 19) then -- signs before the camera
		table.insert(world, p)
	end
end
for d, was in gone do
	d.Transparency = was
end

-- a plain figure as tall as a player, and the outline of the old board
local function scale(at: any): { any }
	at = if cards then at * CF.new(-5, 0, -5) else at
	local list = {}
	local function block(x: number, y: number, z: number, w: number, h: number, d: number, color: { number }, neon: boolean?)
		table.insert(list, { cf = write.round({ (at * CF.new(x, y, z)):GetComponents() }), size = { w, h, d }, color = color, m = if neon then "Neon" else nil })
	end
	for _, side in { -0.5, 0.5 } do
		block(5 + side, 1, 5, 0.95, 2, 1, { 40, 70, 160 })
		block(5 + side * 3, 3, 5, 0.95, 2, 1, { 245, 205, 60 })
	end
	block(5, 3, 5, 2, 2, 1, { 30, 150, 90 })
	block(5, 4.6, 5, 1.2, 1.2, 1.2, { 245, 205, 60 })
	if old then
		for _, side in { -1, 1 } do
			block(side * 4.3, 7, -1, 0.16, 14, 0.16, { 255, 90, 110 }, true)
			block(0, 7 + side * 7, -1, 8.7, 0.16, 0.16, { 255, 90, 110 }, true)
		end
	end
	return list
end

local film: any = nil -- the camera of the frame being filmed
local frames, signs, worded = {}, {}, {}
local function shoot(i: number, whole: boolean?, from: any?)
	local s = STANDS[i]
	local at = from or plot.model:FindFirstChild(s.stand):GetAttribute("Origin")
	local camera = if film then film elseif from then CF.lookAt((at * CF.new(1.5, 8.5, 12)).Position, (at * CF.new(1, 4.5, 0)).Position) elseif whole then CF.lookAt((at * CF.new(-2, 8, 19)).Position, (at * CF.new(-3.6, 7.6, 0)).Position)
		else CF.lookAt((at * CF.new(1.6, 6.6, 13)).Position, (at * CF.new(-0.8, 4.7, 0)).Position)
	Mock.workspace.CurrentCamera.CFrame = camera
	Mock.step(if filmed or film then 1 / 24 else 1, if film then 1 / 48 else nil)
	local list = if whole then scale(at) else {}
	for _, one in STANDS do
		for _, name in { one.stand, one.machine } do
			for _, p in parts(plot.model:FindFirstChild(name)) do
				table.insert(list, p)
			end
		end
	end
	for _, d in Mock.workspace:GetChildren() do
		if d.Name == "Play" then
			for _, p in parts(d) do
				table.insert(list, p)
			end
		end
	end
	-- the words change with the stand, so each frame has its own
	if (not filmed or #frames == 0 or #frames == 45) and (not film or #frames == 0) then
		local seen = {}
		for f = #frames, if film then 131 elseif filmed then (if #frames == 0 then 44 else 95) else #frames do
			table.insert(seen, f)
		end
		local own = {}
		for name, screen in write.signs({ plot.model:FindFirstChild("ClawStand"), plot.model:FindFirstChild("DropStand"), plot.model:FindFirstChild("CannonStand") }, own) do
			signs[`f{#frames}_{name}`] = screen
		end
		for _, p in own do
			p.sign.picture, p.sign.frames = `f{#frames}_{p.sign.picture}`, seen
			table.insert(worded, p)
		end
	end
	table.insert(frames, { camera = write.round({ camera:GetComponents() }), parts = list })
end
local laid: { [string]: any }, order = {}, {}
local function root(): any
	for _, d in game.gui:GetDescendants() do
		if d.Name == "Root" and d.Parent.Name == "FactoryHud" then
			return d
		end
	end
	error("no HUD")
end

-- the cards on the screen right now, for the picture just taken
local function lay(name: string)
	-- every billboard as a frame where its point is on the screen
	local list = {}
	local function px(size: any, deep: number): (number, number)
		local stud = view[2] / (2 * math.tan(math.rad(35)) * deep)
		return size.X.Offset + size.X.Scale * stud, size.Y.Offset + size.Y.Scale * stud
	end
	for _, gui in game.gui:GetChildren() do
		if gui.ClassName == "BillboardGui" and gui.Enabled ~= false and gui.Adornee then
			local seen, inside = Mock.workspace.CurrentCamera:WorldToViewportPoint(gui.Adornee.Position + (gui.StudsOffsetWorldSpace or V.zero)
				+ Mock.workspace.CurrentCamera.CFrame.RightVector * (if gui.StudsOffset then gui.StudsOffset.X else 0))
			if seen.Z > 0 and inside then
				local w, h = px(gui.Size, seen.Z)
				local node = write.gui(gui)
				node.class, node.BackgroundTransparency, node.AnchorPoint = "Frame", 1, { 0.5, 0.5 }
				node.Size, node.Position = { 0, w, 0, h }, { 0, seen.X, 0, seen.Y }
				-- a prompt draws over the world, and the counts in the world stay behind it
				table.insert(list, if gui.AlwaysOnTop then #list + 1 else 1, node)
			end
		end
	end
	table.insert(order, name .. if phone then "-phone" else "")
	laid[name] = { under = { class = "Frame", BackgroundTransparency = 1, Size = { 1, 0, 1, 0 }, children = list }, over = if film then nil else write.gui(root()) }
end

-- what a player standing before `thing` sees with its prompts in reach
local function meet(name: string, i: number, thing: string, before: number, tell: () -> ())
	local model = plot.model:FindFirstChild(thing)
	local point = model:FindFirstChild("PromptPoint", true)
	local at = model:GetAttribute("Origin") * CF.new(0, 0, before)
	game.goTo((at * CF.new(0, 3, 0)).Position)
	tell()
	session.dirty = true
	Mock.step(0.5)
	local camera = CF.lookAt((at * CF.new(1.5, 8.5, 12)).Position, (at * CF.new(1, 4.5, 0)).Position)
	Mock.workspace.CurrentCamera.CFrame = camera
	local service = Mock.game:GetService("ProximityPromptService")
	for _, prompt in point:GetChildren() do
		if prompt:IsA("ProximityPrompt") then
			service.PromptShown:Fire(prompt)
		end
	end
	Mock.step(1.5)
	shoot(i, true, at)
	lay(name)
	for _, prompt in point:GetChildren() do
		if prompt:IsA("ProximityPrompt") then
			service.PromptHidden:Fire(prompt)
		end
	end
	Mock.step(1)
end
local moving = cards and process.args[3] == "film" -- walking up to a stand, looking round it, and off again
if moving then
	Mock.require(Arcade.client:FindFirstChild("Settings")).set("guide", 0)
	skin(1, "Rare", 1)
	data.coins = 10 ^ 5
	session.dirty = true
	local stand = plot.model:FindFirstChild("ClawStand")
	local at = stand:GetAttribute("Origin")
	local prompt = stand:FindFirstChild("ClawUpgrade", true)
	local service = Mock.game:GetService("ProximityPromptService")
	for f = 0, 131 do
		local t = f / 24
		local walk = math.clamp(t / 0.8, 0, 1) - math.clamp((t - 4.6) / 0.8, 0, 1)
		local feet = at * CF.new(0, 0, 13 - 8 * walk)
		local turn = math.sin(math.clamp((t - 1.2) / 3.2, 0, 1) * math.pi * 2) * 38
		game.goTo((feet * CF.new(0, 1, 0)).Position)
		local eye = feet * CF.new(0, 4, 0) * CF.Angles(0, math.rad(turn), 0) * CF.new(1.5, 4.5, 12)
		film = CF.lookAt(eye.Position, (feet * CF.new(1, 4.5, 0)).Position)
		Mock.workspace.CurrentCamera.CFrame = film
		if f == 16 then
			service.PromptShown:Fire(prompt)
		elseif f == 116 then
			service.PromptHidden:Fire(prompt)
		end
		shoot(1, true, feet)
		lay(string.format("f%03d", f))
	end
elseif cards then
	Mock.require(Arcade.client:FindFirstChild("Settings")).set("guide", 0)
	skin(1, "Common", 1)
	meet("1-claw-ticket", 1, "ClawMachine", 10.5, function() data.tickets, data.coins = 23, 500 end)
	meet("2-claw-coins", 1, "ClawMachine", 10.5, function() data.tickets = 0 end)
	meet("5-upgrade-ready", 1, "ClawStand", 5, function() data.tickets = 23 end)
	meet("6-upgrade-short", 1, "ClawStand", 5, function() data.coins = 12 end)
	skin(1, "Legendary", 3) -- the longest names and numbers
	meet("8-upgrade-long", 1, "ClawStand", 5, function() data.coins = 123456 end)
	data.coins = 500
	skin(2, "Uncommon", 1)
	meet("3-drop", 2, "DropMachine", 10.5, function() end)
	meet("7-upgrade-top", 1, "ClawStand", 5, function() end)
	skin(3, "Legendary", 1)
	meet("4-cannon", 3, "CannonMachine", 10.5, function() end)
elseif filmed then
	for i, s in STANDS do
		if s.id == filmed then
			for f = 1, 96 do
				if f == 1 or f == 40 then
					data.coins = if f == 1 then 0 else 10 ^ 15
					session.dirty = true
				end
				shoot(i)
			end
		end
	end
else
	for i in STANDS do
		skin(i, LOOKS[i][1][1], 1)
		shoot(i, true)
	end
	for i in STANDS do
		for _, look in LOOKS[i] do
			skin(i, look[1], look[2])
			shoot(i)
		end
	end
end
table.move(worded, 1, #worded, #world + 1, world)
fs.writeDir(out)
fs.writeFile(out .. "/sign.json", serde.encode("json", { images = images, screens = signs }))
fs.writeFile(out .. "/world.json", serde.encode("json", { parts = world, spots = {} }))
fs.writeFile(out .. "/film.json", serde.encode("json", { frames = frames, fps = 24, view = if cards and not film then { view[1] * 2, view[2] * 2 } else view }))
if cards then
	fs.writeFile(out .. "/order.txt", table.concat(order, "\n") .. "\n")
	for _, layer in { "under", "over" } do
		local screens = {}
		for name, two in laid do
			screens[name .. if phone then "-phone" else ""] = two[layer]
		end
		fs.writeFile(`{out}/{layer}.json`, serde.encode("json", { images = images, screens = screens }))
	end
end
print(#frames, "frames", #world, "parts", #frames[1].parts, "moving", #Mock.errors, Mock.errors[1])
process.exit(0)
