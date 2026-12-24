-- lune run tools/ui-preview/items <out.json> [phone]     (from the game folder)
-- Films looking through ITEMS and picking a toy, a bag and a tool, for popups.mjs. A preview, not Roblox.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("./write")

local out, phone = process.args[1], process.args[2] == "phone"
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
write.fonts(screen("Theme"))

local size = if phone then { 844, 390 } else { 1280, 720 }
Mock.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(size[1], size[2])
local Bags = load("Bags")
local function toy(number: number, id: string, left: number, trait: string?, grown: string?): any
	local info = Mock.require(shared:FindFirstChild("Toys"):FindFirstChild(id))
	return { number = number, id = id, name = info.name, rarity = info.rarity, left = left, mult = 1, power = 10 * number, trait = trait, size = grown }
end
local pad, stash = toy(1, "biscuit_bot", 0.6), { toy(2, "sir_quackers", 1, "golden"), toy(3, "burger_frog", 1, nil, "huge") }
local bag, held = 6, "hammer"
local root = Mock.Instance.new("Frame")
root.BackgroundTransparency, root.Size = 1, roblox.UDim2.fromScale(1, 1)
local panel: any
local function state(): any
	local up = table.clone(pad)
	up.left, up.total = pad.left * 1000, 1000
	return { coins = 152000, tier = 5, toy = up, stash = stash, stashMax = load("Rules").StashMax, bag = bag, bags = 7, bagVoxels = 210, bagValue = 312,
		capacity = Bags.List[bag].capacity, stats = { buyer = 1.4 }, toyBonus = 0.1, bagCores = { Rare = 1 },
		tools = { nunchucks = true, bat = true, saw = true }, diceKind = 1, diceWorn = 1, diceCount = 3, toolLevels = { hammer = 10, nunchucks = 8, bat = 4, saw = 14 } }
end
local nothing = function() end
local actions = { play = nothing, close = nothing, menu = nothing, open = nothing, warn = nothing, held = function()
	return held
end, equip = function(id: string)
	held = id
end, send = function(kind: string, payload: any)
	if kind == "equipBag" then
		bag = payload
	else
		for i, record in stash do
			if record.number == payload then
				pad, stash[i] = record, pad
				break
			end
		end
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
			break
		end
	end
	-- the stage has to know its shape, which only Roblox works out
	for _, d in root:GetDescendants() do
		if d.Name == "View" then
			rawget(d, "_props").AbsoluteSize = if phone then roblox.Vector2.new(262, 274) else roblox.Vector2.new(320, 492)
		end
	end
end
panel = screen("Inventory").new(root, phone, actions)
panel.draw(state())
press("")
Mock.step(0.8)
for _, step in { { "look", "Card_toy2", 1.4 }, { "pad", "Act", 2.6 }, { "bags", "Section_bags", 0.5 }, { "bag", "Card_vacuum", 1.3 }, { "wear", "Act", 2.4 },
	{ "tools", "Section_tools", 0.5 }, { "tool", "Card_saw", 1.3 }, { "equip", "Act", 2.4 } } do
	marks[step[1]] = #frames
	press(step[2] :: string)
	film(step[3] :: number)
end
fs.writeFile(out, serde.encode("json", { images = images, still = { class = "Frame", BackgroundTransparency = 1, Size = { 1, 0, 1, 0 }, children = {} },
	frames = frames, marks = marks, size = size, fps = FPS }))
print(`{#frames} frames`)
