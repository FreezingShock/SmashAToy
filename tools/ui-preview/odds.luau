-- lune run tools/ui-preview/odds <out.json> [phone] [still] [toy=id] [trait=id] [size=id] [chance=1e-7] [note]     (from the game folder)
-- Films the words of a toy's reveal, its "1 in N" plate counting up first, for popups.mjs; the scene behind is
-- `tools/claw/film`'s. Without a toy: one of every rarity in a row, each with a mark. `still` keeps only the ends.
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
local stepTweens = require("./tweens")(Mock)
local size = if phone then { 844, 390 } else { 1280, 720 }
Mock.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(size[1], size[2])
rawget(Mock.game:GetService("UserInputService"), "_props").TouchEnabled = phone
screen("Fx").play = function() end

local page = Mock.Instance.new("Frame")
page.BackgroundTransparency, page.Size = 1, roblox.UDim2.fromScale(1, 1)
page.Parent = Mock.Instance.new("ScreenGui", Mock.Instance.new("PlayerGui", player))
screen("ClawHud").page = function()
	return page, phone, 1
end
local Cards, Dress, ToyModel, Rarity = screen("RevealCards"), screen("RarityDress"), screen("ToyModel"), load("Rarity")

-- `more` is what the server adds for the side cards (shared/WinFacts)
local shows: { any } = {
	{ id = "burger_frog", chance = 1 / 14, more = { won = 3, grade = "Win", gradeMult = 1, set = { found = 4, total = 9 } } }, { id = "cupcake_pug", chance = 1 / 65, trait = "wooden", more = { bests = { payout = 940 } } }, { id = "boba_axolotl", chance = 1 / 1249, more = { won = 2, bests = { rarest = 65 } } },
	{ id = "arcade_ape", chance = 1 / 38400, size = "huge" }, { id = "clockwork_phoenix", chance = 1 / 2.14e6, trait = "golden" },
	{ id = "abyss_angler", chance = 1 / 8.6e9, trait = "diamond", size = "large" }, { id = "celestial_stag", chance = 1 / 1.004e14, trait = "celestial", size = "colossal", more = { bests = { rarest = 8.6e9, payout = 1.2e6 }, set = { found = 1, total = 7 } } },
}
if args.toy then
	shows = { { id = args.toy, trait = args.trait, size = args.size, chance = tonumber(args.chance or "1e-7") } }
end

local frames, marks, blank = {}, {}, { class = "Frame", BackgroundTransparency = 1, Size = { 1, 0, 1, 0 }, children = {} }
for _, one in shows do
	local rarity = ToyModel.data(one.id).rarity
	local tier = table.find(Rarity.Order, rarity) :: number
	local color = Dress.color(tier)
	local s: any = { color = color, accent = color, tier = tier, pace = 1, done = false }
	marks[string.lower(rarity)] = #frames
	local result: any = { id = one.id, trait = one.trait, size = one.size, chance = one.chance, grade = "Mint", gradeMult = 1.25, gold = 1, bonus = 0.0125,
		value = 1200 * 4 ^ tier, core = 240 * 4 ^ tier, won = 1, stored = args.note ~= nil,
		set = { found = 6, total = 8 }, bests = {}, goal = { name = "Claw Stage 2", share = 0.62 }, hits = { count = 5 + tier * 3, tool = "hammer" } }
	for key, value in one.more or {} do
		result[key] = value
	end
	Mock.task.spawn(Cards.show, s, result, function()
		return true
	end)
	local finished: number? = nil
	for _ = 1, FPS * 12 do
		stepTweens()
		if not args.still then
			table.insert(frames, write.gui(page))
		end
		Mock.step(1 / FPS, 1 / FPS)
		if s.done and not finished then
			finished = Mock.now
			marks[string.lower(rarity) .. "_done"] = #frames
		elseif finished and Mock.now - finished > 1.2 then
			break
		end
	end
	if args.still then
		table.insert(frames, write.gui(page))
	end
	s.layer:Destroy()
end
fs.writeFile(process.args[1], serde.encode("json", { images = images, still = blank, frames = frames, marks = marks, size = size, fps = FPS }))
print(`{#frames} frames`, serde.encode("json", marks))
