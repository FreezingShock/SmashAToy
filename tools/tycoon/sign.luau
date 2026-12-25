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
local U = roblox.UDim2

local _, client, shared = Mock.loadProject(".")
local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local function screen(name: string)
	return Mock.require(client:FindFirstChild(name))
end
local images = write.images(load, true)
local Economy = load("Economy")
local Builds, BuildSign = load("Builds"), screen("BuildSign")
local things = serde.decode("json", fs.readFile("tools/tycoon/things.json"))

-- the game's own billboard (client/BuildSign), with room round it for its glow
local MARGIN = 14
local function sign(id: string, state: string, price: number, missing: number?, needs: any?, building: boolean?): any
	local thing = Builds.get(id)
	local face = if thing.vip then "yellow" elseif state == "locked" then "grey" elseif state == "short" then "red" else "lime"
	local root = Mock.Instance.new("Frame")
	local made = BuildSign.draw(root, thing, { state = state, face = face, price = price, missing = missing or 0, needs = needs }, building)
	made.root.Position = U.fromOffset(MARGIN, MARGIN)
	root.Size, root.BackgroundTransparency = U.fromOffset(BuildSign.Wide + MARGIN * 2, made.height + MARGIN), 1
	local node = write.gui(root)
	node.view = { BuildSign.Wide + MARGIN * 2, made.height + MARGIN }
	return node
end

local screens = {}
for _, thing in things do
	local id = thing.id
	thing.price = if id == "cannon" then Economy.Cannon.build else Economy.Builds[id] or 0
	screens[id .. "_ready"] = sign(id, if thing.price == 0 then "free" else "ready", thing.price)
	screens[id .. "_built"] = sign(id, "ready", thing.price, 0, nil, true)
end
screens.state_1_ready = sign("drop", "ready", 200)
screens.state_2_short = sign("drop", "short", 200, 76)
screens.state_3_vip = sign("arch", "vip", 0, 0, "vip")
screens.state_4_vip_owner = sign("arch", "free", 0)
screens.state_5_locked = sign("cannon", "locked", 44000, 0, 6)
screens.state_6_built = sign("drop", "ready", 200, 0, nil, true)
fs.writeFile(process.args[1], serde.encode("json", { images = images, screens = screens }))
fs.writeFile((string.gsub(process.args[1], "%.json$", "_prices.json")), serde.encode("json", things))
process.exit(0)
