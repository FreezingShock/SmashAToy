-- lune run tools/tycoon/sign <out.json>     (from the game folder)
-- The billboard over a tycoon button, drawn by the game's own screen kit: every thing of things.json
-- when it can be bought and when coins are short, and the other states of one. Render with render.mjs.
-- `price` is left out of the two main states where the film counts it itself: <id>_ready, <id>_short.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("../ui-preview/write")
local U, V2, C3, Enum = roblox.UDim2, roblox.Vector2, roblox.Color3, roblox.Enum

local _, client, shared = Mock.loadProject(".")
local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local function screen(name: string)
	return Mock.require(client:FindFirstChild(name))
end
local images = write.images(load, true)
local Economy = load("Economy")
local Amount, Icons, Theme, Ui = screen("Amount"), screen("Icons"), screen("Theme"), screen("Ui")
local C, F = Theme.Colors, Theme.Fonts
local things = serde.decode("json", fs.readFile("tools/tycoon/things.json"))

local W, H, PLATE = 340, 176, 46
-- state: ready, short, free, locked, bought. `price` false leaves the plate empty
local function sign(thing: any, state: string, price: any, have: number?, after: string?): any
	local face = if state == "short" then "orange" elseif state == "locked" then "grey" elseif state == "bought" then "yellow" elseif state == "free" then "cyan" else "lime"
	local tone = Theme.Faces[face][1]
	local root = Mock.Instance.new("Frame")
	root.Size, root.BackgroundTransparency = U.fromOffset(W + 16, H + 34), 1
	local card = Ui.card({ Position = U.fromOffset(8, 8), Size = U.fromOffset(W, H), BackgroundColor3 = C.window, Parent = root }, tone)
	-- the tail: steps down to the button
	for i, wide in { 40, 26, 12 } do
		Ui.box({ AnchorPoint = V2.new(0.5, 0), Position = U.new(0.5, 0, 0, H + 8 + (i - 1) * 7), Size = U.fromOffset(wide, 7), BackgroundColor3 = tone, Parent = root })
	end
	local well = Ui.box({ Position = U.fromOffset(12, 12), Size = U.fromOffset(78, 78), BackgroundColor3 = C.well, Parent = card }, 9)
	Ui.rim(well, tone)
	local art = Icons.new(if state == "locked" then "lock" else thing.icon, 62, well)
	art.AnchorPoint, art.Position = V2.new(0.5, 0.5), U.fromScale(0.5, 0.5)
	local left = Enum.TextXAlignment.Left
	local name = Ui.text({ Position = U.fromOffset(102, 11), Size = U.fromOffset(W - 114, 38), FontFace = F.name, TextSize = 30, TextScaled = true, TextXAlignment = left,
		TextColor3 = C3.new(1, 1, 1), Text = thing.name, Parent = card })
	Ui.make("UITextSizeConstraint", { MaxTextSize = 30, Parent = name })
	Ui.text({ Position = U.fromOffset(102, 50), Size = U.fromOffset(W - 114, 40), FontFace = F.body, TextSize = 17, TextWrapped = true, TextXAlignment = left,
		TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = C.cream, Text = if state == "locked" then `Build the {after} first` else thing.about, Parent = card })
	local lit = state == "ready" or state == "free" or state == "bought"
	local plate = Ui.box({ Position = U.fromOffset(12, 100), Size = U.fromOffset(W - 24, if state == "short" then PLATE - 6 else 64), BackgroundColor3 = if lit then Theme.Faces[face][3] else C.well, Parent = card }, 9)
	Ui.rim(plate, tone)
	if state == "free" or state == "bought" then
		Ui.text({ Size = U.fromScale(1, 1), FontFace = F.button, TextSize = 38, TextColor3 = C3.new(1, 1, 1), Text = if state == "free" then "FREE" else "BUILDING!", Parent = plate })
	elseif price then
		local row, _, value = Amount.new(plate, { unit = "coins", size = if state == "short" then 34 else 46, icon = if state == "short" then 34 else 46, align = Enum.HorizontalAlignment.Center,
			text = Ui.number(price), color = if state == "short" then C.red elseif state == "locked" then C.cream else C3.new(1, 1, 1) })
		row.Name, value.ZIndex = "Price", 3
	end
	if state == "short" then
		local share = if have then have / price else 0
		local _, set = Ui.bar(card, U.fromOffset(12, 146), U.fromOffset(W - 24, 20), "orange")
		set(share)
	end
	local node = write.gui(root)
	node.view = { W + 16, H + 34 }
	return node
end

local screens = {}
for _, thing in things do
	thing.price = if thing.free then 0 else thing.price or Economy.price(thing.tier, thing.minutes)
	screens[thing.id .. "_ready"] = sign(thing, if thing.free then "free" else "ready", false)
	screens[thing.id .. "_built"] = sign(thing, "bought", false)
end
local drop = things[8]
screens.state_1_ready = sign(drop, "ready", drop.price)
screens.state_2_short = sign(drop, "short", drop.price, drop.price * 0.62)
screens.state_3_locked = sign(things[10], "locked", things[10].price, nil, "Toy Drop")
screens.state_4_free = sign(things[2], "free", 0)
screens.state_5_built = sign(drop, "bought", 0)
fs.writeFile(process.args[1], serde.encode("json", { images = images, screens = screens }))
fs.writeFile((string.gsub(process.args[1], "%.json$", "_prices.json")), serde.encode("json", things))
local minutes = 0
for _, thing in things do
	minutes += if thing.minutes then thing.minutes else 0
	print(thing.name, thing.price)
end
print("minutes of play for all of it", minutes)
process.exit(0)
