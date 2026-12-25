-- lune run tools/ui-preview/tags <out.json>     (from the game folder)
-- Every state of the card over a loose piece, drawn by the game's own code: whole and small, plain,
-- piled, a Core, and with the bag full. Render it with render.mjs. A preview, not Roblox.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("./write")

local _, client, shared = Mock.loadProject(".")
local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local function screen(name: string)
	return Mock.require(client:FindFirstChild(name))
end
local images = write.images(load, true)
local Rarity = load("Rarity")
local PriceTag, Theme, Ui = screen("PriceTag"), screen("Theme"), screen("Ui")

local page = Mock.Instance.new("Frame")
page.Size, page.BackgroundColor3 = roblox.UDim2.fromScale(1, 1), roblox.Color3.fromRGB(92, 104, 138)
local holder = Mock.Instance.new("Folder")
local part = Mock.Instance.new("Part")

-- `wide` is how many pixels the card is across: 110 is about a piece near the player, 60 one further off
local function show(x: number, y: number, piece: any, full: boolean, wide: number, stuck: boolean?)
	PriceTag.setFull(stuck == true)
	piece.size = roblox.Vector3.one
	local tag = PriceTag.take(holder, part, piece)
	PriceTag.detail(tag, full)
	local box = Ui.clear({
		Position = roblox.UDim2.fromOffset(x, y),
		Size = roblox.UDim2.fromOffset(wide, wide * 143 / 210),
		Parent = page,
	})
	for _, child in tag.gui:GetChildren() do
		child.Parent = box
	end
end
local function heading(text: string, x: number, y: number)
	Ui.text({
		Position = roblox.UDim2.fromOffset(x, y),
		Size = roblox.UDim2.fromOffset(600, 24),
		FontFace = Theme.Fonts.button,
		TextSize = 20,
		TextXAlignment = roblox.Enum.TextXAlignment.Left,
		Text = text,
		Parent = page,
	})
end

heading("EVERY RARITY, ONE PIECE", 40, 16)
for i, rarity in Rarity.Order do
	show(
		40 + (i - 1) * 176,
		46,
		{ value = ({ 3, 12, 48, 230, 1250, 12500, 3.2e6 })[i], voxels = i * 8, rarity = rarity },
		true,
		150
	)
end
heading("PILES", 40, 164)
show(40, 194, { value = 96, voxels = 24, count = 3, rarity = "Uncommon" }, true, 210)
show(280, 194, { value = 4820, voxels = 310, count = 12, rarity = "Epic" }, true, 210)
show(520, 194, { value = 125000, voxels = 4200, count = 148, rarity = "Mythic" }, true, 210)
heading("CORE", 780, 164)
show(780, 194, { value = 9600, voxels = 6, core = true, rarity = "Legendary" }, true, 210)
heading("BAG FULL", 1020, 164)
show(1020, 194, { value = 840, voxels = 62, count = 7, rarity = "Rare" }, true, 210, true)
heading("FURTHER OFF, COINS ONLY", 40, 354)
show(40, 384, { value = 7, voxels = 8, rarity = "Common" }, false, 110)
show(180, 384, { value = 4820, voxels = 310, count = 12, rarity = "Epic" }, false, 110)
show(320, 384, { value = 9600, voxels = 6, core = true, rarity = "Legendary" }, false, 110)
show(460, 384, { value = 840, voxels = 62, rarity = "Rare" }, false, 110, true)
heading("AS SMALL AS ON A PHONE", 620, 354)
show(620, 384, { value = 1250, voxels = 40, rarity = "Divine" }, true, 72)
show(710, 384, { value = 125000, voxels = 4200, count = 148, rarity = "Mythic" }, true, 72)
show(800, 384, { value = 3.2e6, voxels = 8, rarity = "Uncommon" }, false, 52)
fs.writeFile(process.args[1], serde.encode("json", { images = images, screens = { tags = write.gui(page) } }))
