-- lune run tools/ui-preview/cards <out.json> [phone] [still] [calm] [rolled] [seconds=4] [from=1] [to=15] [toy=id]     (from the game folder)
-- The claw's card for one toy of every rarity side by side, moving, for popups.mjs. `calm` is with "Reduce flashing".
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("./write")

local args: { [string]: string } = {}
for i = 2, #process.args do
	local key, value = string.match(process.args[i], "^(%w+)=(.+)$")
	args[key or process.args[i]] = value or "yes"
end
local FPS = 30
local phone = args.phone ~= nil
local _, client, shared = Mock.loadProject(".")
local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 1
Mock.localPlayer = player
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
local images = write.images(load, true)
local from, to = tonumber(args.from or "1") :: number, tonumber(args.to or "15") :: number
local across = math.min(if to - from >= 9 then 5 else 4, to - from + 1)
local wide, high = if phone then 246 else 350, if phone then 410 else 640
local size = { across * wide + 20, math.ceil((to - from + 1) / across) * high + 10 }
Mock.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(size[1], size[2])
if args.calm then
	Mock.require(client:FindFirstChild("Settings")).set("calm", true)
end

local page = Mock.Instance.new("Frame")
page.BackgroundTransparency, page.Size = 1, roblox.UDim2.fromScale(1, 1)
page.Parent = Mock.Instance.new("ScreenGui", Mock.Instance.new("PlayerGui", player))
local Card, ToyModel = Mock.require(client:FindFirstChild("ClawCard")), Mock.require(client:FindFirstChild("ToyModel"))
local Rarity, Economy, Traits = load("Rarity"), load("Economy"), load("Traits")
local IDS = { "burger_frog", "cupcake_pug", "boba_axolotl", "arcade_ape", "clockwork_phoenix", "abyss_angler", "celestial_stag", "zodiac_ram", "magma_rex",
	"trench_turtle", "sundial_golem", "checker_cat", "prism_peacock", "orbit_elephant", "horizon_hamster" }
if args.toy then -- one toy, to see a long name: toy=kraken_galleon from=5 to=5
	IDS[from] = args.toy
end
for tier = from, to do
	local at = tier - from
	local data = ToyModel.data(IDS[tier])
	assert(data.rarity == Rarity.All[tier], `{IDS[tier]} is {data.rarity}`)
	local trait, size_ = if args.rolled then "celestial" else nil, if args.rolled then "colossal" else nil
	local worth = Economy.toy(tier).value
	local card = Card.new(page, phone, roblox.UDim2.fromOffset(38 + at % across * wide, (if phone then 40 else 70) + at // across * high))
	card.set({ key = IDS[tier], id = IDS[tier], name = Traits.title(data.name, trait, size_), title = data.name, trait = trait, size = size_, rarity = data.rarity, worth = worth, core = worth // 5, oneIn = `1 in {tier * tier * 14}`, new = tier % 2 == 0,
		won = tier % 2, left = 3, hits = { count = tier * 9, tool = "hammer" }, place = math.max(1, 8 - tier), of = 13, highest = math.max(7, tier) }, 0.45)
end

local frames = {}
for _ = 1, if args.still then 1 else math.floor((tonumber(args.seconds or "4") :: number) * FPS) do
	Mock.step(1 / FPS, 1 / FPS)
	table.insert(frames, write.gui(page))
end
fs.writeFile(process.args[1], serde.encode("json", { images = images, frames = frames, marks = {}, size = size, fps = FPS }))
print(`{#frames} frames, {size[1]} x {size[2]}`)
