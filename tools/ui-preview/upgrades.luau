-- lune run tools/ui-preview/upgrades <out.json> [phone | tiers | bags]     (from the game folder)
-- Films buying in UPGRADES, from the game's own code, for popups.mjs. A preview, not Roblox.
-- "tiers" writes one picture instead: every weapon, gear and worker at every tier. "bags" is every bag as it is in the game.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("./write")

local out, phone, sheet = process.args[1], process.args[2] == "phone", process.args[2] == "tiers" or process.args[2] == "bags"
local FPS = 30
local _, client, shared = Mock.loadProject(".")
local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local function screen(name: string)
	return Mock.require(client:FindFirstChild(name))
end
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 1
Mock.localPlayer = player
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
local images = write.images(load, true)
for name, entry in load("ParticleIds") do
	entry.id = "rbxassetid://picture_" .. name
	images[entry.id] = `art/particles/png/{name}.png`
end
rawget(Mock.game:GetService("UserInputService"), "_props").TouchEnabled = phone
screen("Fx").play = function() end

local Economy, Rules, Tools, Workers, Tiers = load("Economy"), load("Rules"), load("Tools"), load("Workers"), load("Tiers")
local UpgradeShow = load("UpgradeShow")

if sheet then
	local Models = shared:FindFirstChild("Models")
	local TierLook, GearModels, ToolModels = Mock.require(Models:FindFirstChild("TierLook")), Mock.require(Models:FindFirstChild("GearModels")),
		Mock.require(Models:FindFirstChild("ToolModels"))
	local Bags = load("Bags")
	local rows: { (number) -> any } = {}
	for _, tool in Tools.List do
		table.insert(rows, function(tier)
			return UpgradeShow.fromSpecs(ToolModels.dressed(tool.id, tier))
		end)
	end
	for _, id in Economy.GearOrder do
		table.insert(rows, function(tier)
			return UpgradeShow.fromSpecs(TierLook.dress(GearModels.get(id, Bags.List[tier * 2 + 1]), tier))
		end)
	end
	if process.args[2] == "bags" then
		rows = { function(i)
			return UpgradeShow.fromSpecs(GearModels.get("bag", Bags.List[i + 1]))
		end, function(i)
			return UpgradeShow.fromSpecs(GearModels.get("bag", Bags.List[math.min(i + Tiers.Top + 2, #Bags.List)]))
		end }
	end
	local cell, across = 160, 2
	local root: any = { class = "Frame", Size = { 1, 0, 1, 0 }, BackgroundColor3 = { 28, 22, 58 }, children = {} }
	for i, parts in rows do
		for tier = 0, Tiers.Top do
			local eye, look = UpgradeShow.view(0, 1, true)
			local camera = roblox.CFrame.lookAt(eye, look)
			local list = {}
			for _, part in UpgradeShow.fit(parts(tier)) do
				table.insert(list, { cf = { part.cf:GetComponents() }, size = part.size, color = part.color, t = part.transparency or 0, s = part.shape,
					lit = part.material == "Neon" or nil })
			end
			local column, line = tier + (Tiers.Top + 1) * ((i - 1) % across), math.floor((i - 1) / across)
			table.insert(root.children, { class = "ViewportFrame", Position = { 0, column * cell, 0, line * cell }, Size = { 0, cell, 0, cell }, BackgroundTransparency = 1,
				camera = { camera:GetComponents() }, fov = UpgradeShow.Fov, parts = list, children = {} })
		end
	end
	fs.writeFile(out, serde.encode("json", { images = images, still = { class = "Frame", BackgroundTransparency = 1, Size = { 1, 0, 1, 0 }, children = {} }, frames = { root },
		marks = {}, size = { cell * (Tiers.Top + 1) * across, cell * math.ceil(#rows / across) }, fps = FPS }))
	print(`{#rows} things`)
	return
end

local size = if phone then { 844, 390 } else { 1280, 720 }
Mock.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(size[1], size[2])
local data = Rules.newData()
data.coins, data.tier = 152000, 5
data.upgrades = { bag = 5, buyer = 6, magnet = 2, core = 4, frenzy = 1 }
data.toolLevels = { hammer = 10, nunchucks = 8, bat = 4 }
data.tools = { nunchucks = true, bat = true }
for i, kind in { "sweeper", "basher", "boxer", "ninja", "wizard", "cashier", "king" } do
	Mock.require(shared:FindFirstChild("Workers")).add(data, { kind = kind, name = ({ "Dot", "Bo", "Jinx", "Echo", "Juno", "Sol", "Rex" })[i], level = i, stars = (i - 1) % 5 + 1, look = i,
		trait = ({ [2] = "fiery", [4] = "ghostly", [7] = "cosmic" })[i] })
end

local root = Mock.Instance.new("Frame")
root.BackgroundTransparency, root.Size = 1, roblox.UDim2.fromScale(1, 1)
local panel: any
local function state(): any
	local costs, stats = {}, {}
	for key, level in data.upgrades do
		stats[key] = Rules.stat(data, Economy, key)
		costs[key] = { level = level, max = #Economy.Upgrades[key].cost, cost = Rules.nextCost(data, Economy, key) }
	end
	return { coins = data.coins, tier = data.tier, upgrades = costs, stats = stats, tools = data.tools, diceKind = 1, diceWorn = 1, diceCount = 3, toolLevels = data.toolLevels, workers = data.workers, crew = data.crew, workerRoom = 0, workerTickets = 2, workerSince = 3, workerRolls = 4 }
end
local function wanted(payload: any): (string, boolean)
	return if type(payload) == "table" then payload.id else payload, type(payload) == "table"
end
local nothing = function() end
local actions = { equip = nothing, play = nothing, close = nothing, menu = nothing, open = nothing, warn = nothing, held = function()
	return "hammer"
end, send = function(kind: string, payload: any)
	local id, all = wanted(payload)
	if kind == "buyTool" then
		Rules.buyTool(data, Tools.get(id))
	else
		local step = if kind == "buy" then Rules.gearStep(data, Economy, id) elseif kind == "hire" then Workers.step(data, id) else Rules.weaponStep(data, Economy, id)
		Rules.climb(data, step, if all then "tier" else "one")
	end
	panel.draw(state())
end }

local frames, marks = {}, {}
local function film(seconds: number)
	for _ = 1, math.floor(seconds * FPS + 0.5) do
		table.insert(frames, write.gui(root))
		Mock.step(1 / FPS, 1 / FPS)
	end
end
local function press(name: string)
	for _, d in root:GetDescendants() do
		if d.Name == name then
			d.Activated:Fire()
			return
		end
	end
	error("no " .. name)
end
panel = screen("Upgrades").panel(root, phone, actions, "tools", "hammer")
panel.draw(state())
-- the stage has to know its shape, which only Roblox works out
for _, d in root:GetDescendants() do
	if d.Name == "View" then
		rawget(d, "_props").AbsoluteSize = if phone then roblox.Vector2.new(262, 274) else roblox.Vector2.new(320, 492)
	end
end
Mock.step(0.8)
marks.level = #frames
film(0.5)
press("Act")
film(1.3)
marks.tier = #frames
press("Act")
film(4.4)
marks.buy = #frames
press("Card_dynamite")
film(0.7)
press("Act")
film(3.8)
fs.writeFile(out, serde.encode("json", { images = images, still = { class = "Frame", BackgroundTransparency = 1, Size = { 1, 0, 1, 0 }, children = {} }, frames = { root },
		marks = {}, size = { cell * (Tiers.Top + 1) * across, cell * math.ceil(#rows / across) }, fps = FPS }))
	print(`{#rows} things`)
	return
end

local size = if phone then { 844, 390 } else { 1280, 720 }
Mock.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(size[1], size[2])
local data = Rules.newData()
data.coins, data.tier = 152000, 5
data.upgrades = { bag = 5, buyer = 6, magnet = 2, core = 4, frenzy = 1 }
data.toolLevels = { hammer = 10, nunchucks = 8, bat = 4 }
data.tools = { nunchucks = true, bat = true }
for i, kind in { "sweeper", "basher", "boxer", "ninja", "wizard", "cashier", "king" } do
	Mock.require(shared:FindFirstChild("Workers")).add(data, { kind = kind, name = ({ "Dot", "Bo", "Jinx", "Echo", "Juno", "Sol", "Rex" })[i], level = i, stars = (i - 1) % 5 + 1, look = i,
		trait = ({ [2] = "fiery", [4] = "ghostly", [7] = "cosmic" })[i] })
end

local root = Mock.Instance.new("Frame")
root.BackgroundTransparency, root.Size = 1, roblox.UDim2.fromScale(1, 1)
local panel: any
local function state(): any
	local costs, stats = {}, {}
	for key, level in data.upgrades do
		stats[key] = Rules.stat(data, Economy, key)
		costs[key] = { level = level, max = #Economy.Upgrades[key].cost, cost = Rules.nextCost(data, Economy, key) }
	end
	return { coins = data.coins, tier = data.tier, upgrades = costs, stats = stats, tools = data.tools, diceKind = 1, diceWorn = 1, diceCount = 3, toolLevels = data.toolLevels, workers = data.workers, crew = data.crew, workerRoom = 0, workerTickets = 2, workerSince = 3, workerRolls = 4 }
end
local function wanted(payload: any): (string, boolean)
	return if type(payload) == "table" then payload.id else payload, type(payload) == "table"
end
local nothing = function() end
local actions = { equip = nothing, play = nothing, close = nothing, menu = nothing, open = nothing, warn = nothing, held = function()
	return "hammer"
end, send = function(kind: string, payload: any)
	local id, all = wanted(payload)
	if kind == "buyTool" then
		Rules.buyTool(data, Tools.get(id))
	else
		local step = if kind == "buy" then Rules.gearStep(data, Economy, id) elseif kind == "hire" then Workers.step(data, id) else Rules.weaponStep(data, Economy, id)
		Rules.climb(data, step, if all then "tier" else "one")
	end
	panel.draw(state())
end }

local frames, marks = {}, {}
local function film(seconds: number)
	for _ = 1, math.floor(seconds * FPS + 0.5) do
		table.insert(frames, write.gui(root))
		Mock.step(1 / FPS, 1 / FPS)
	end
end
local function press(name: string)
	for _, d in root:GetDescendants() do
		if d.Name == name then
			d.Activated:Fire()
			return
		end
	end
	error("no " .. name)
end
panel = screen("Upgrades").panel(root, phone, actions, "tools", "hammer")
panel.draw(state())
-- the stage has to know its shape, which only Roblox works out
for _, d in root:GetDescendants() do
	if d.Name == "View" then
		rawget(d, "_props").AbsoluteSize = if phone then roblox.Vector2.new(262, 274) else roblox.Vector2.new(320, 492)
	end
end
Mock.step(0.8)
marks.level = #frames
film(0.5)
press("Act")
film(1.3)
marks.tier = #frames
press("Act")
film(4.4)
marks.buy = #frames
press("Card_dynamite")
film(0.7)
press("Act")
film(3.8)
press("Section_workers")
for _, d in root:GetDescendants() do
	if d.Name == "View" then
		rawget(d, "_props").AbsoluteSize = if phone then roblox.Vector2.new(262, 274) else roblox.Vector2.new(320, 492)
	end
end
marks.worker = #frames
film(0.6)
press("Act")
film(4.2)
fs.writeFile(out, serde.encode("json", { images = images, still = { class = "Frame", BackgroundTransparency = 1, Size = { 1, 0, 1, 0 }, children = {} },
	frames = frames, marks = marks, size = size, fps = FPS }))
print(`{#frames} frames`)
