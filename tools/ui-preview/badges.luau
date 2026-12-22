-- lune run tools/ui-preview/badges <out.json>     (from the game folder)
-- Every badge shape with who or what it stands for, drawn by the game's own code. Render it with
-- render.mjs. A preview, not Roblox.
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
local Badges, Rarity, Cast, Workers, Notices = load("Badges"), load("Rarity"), load("Cast"), load("Workers"), load("Notices")
local Icons, Theme, Ticket, ToyPreview, Ui = screen("Icons"), screen("Theme"), screen("Ticket"), screen("ToyPreview"), screen("Ui")

local toyOf = {}
for _, module in shared.Toys:GetChildren() do
	local toy = Mock.require(module)
	if toy.rarity and (not toyOf[toy.rarity] or toy.id < toyOf[toy.rarity]) then
		toyOf[toy.rarity] = toy.id
	end
end

local page = Mock.Instance.new("Frame")
page.Size, page.BackgroundColor3 = roblox.UDim2.fromScale(1, 1), Theme.Colors.window
local function heading(text: string, y: number)
	Ui.text({ Position = roblox.UDim2.fromOffset(40, y), Size = roblox.UDim2.fromOffset(900, 28), FontFace = Theme.Fonts.button, TextSize = 24,
		TextColor3 = Theme.Colors.gold, TextXAlignment = roblox.Enum.TextXAlignment.Left, Text = text, Parent = page })
end
-- one badge, large and, unless `alone`, at the size a phone shows it
local function show(x: number, y: number, face: any, shape: string?, name: string, picture: (any, number) -> any, alone: boolean?)
	for _, at in if alone then { { 0, 0, 96 } } else { { 0, 0, 96 }, { 62, 34, 42 } } do
		local size = at[3]
		local medal = Ticket.seal(page, face, size, shape)
		medal.Position = roblox.UDim2.fromOffset(x + at[1], y + at[2])
		local art = picture(medal, size)
		art.AnchorPoint, art.Position, art.ZIndex = roblox.Vector2.new(0.5, 0.5), roblox.UDim2.fromScale(0.5, 0.5), 3
	end
	Ui.text({ AnchorPoint = roblox.Vector2.new(0.5, 0), Position = roblox.UDim2.fromOffset(x + 8, y + 54), Size = roblox.UDim2.fromOffset(150, 20), TextSize = 15,
		Text = name, Parent = page })
end
local function icon(name: string): (any, number) -> any
	return function(medal, size)
		return Icons.new(name, math.floor(size * 0.62), medal)
	end
end

heading("TOY RARITY", 14)
for i, rarity in Rarity.Order do
	local color = Rarity.Info[rarity].trim
	show(100 + (i - 1) * 172, 104, Ticket.face(roblox.Color3.fromRGB(color[1], color[2], color[3])), Badges.of({ rarity = rarity }), rarity, function(medal)
		local toy = ToyPreview.new(toyOf[rarity], medal)
		toy.Size = roblox.UDim2.fromScale(0.72, 0.72)
		return toy
	end)
end
heading("CHARACTERS", 188)
local people = { { "penny", "coin" }, { "rusty", "scrap" }, { "keeper_tools", "hammer" }, { "keeper_bags", "bag" }, { "pip", "map" }, { "nova", "book" }, { "gus", "trophy" } }
for _, worker in Workers.List do
	table.insert(people, { worker.cast, worker.icon })
end
for i, person in people do
	local info = Cast.List[person[1]]
	show(80 + (i - 1) * 112, 278, Ticket.face(info.color), Badges.of({ character = person[1] }), string.gsub(info.name, "Professor ", ""), icon(person[2]), true)
end
heading("NEWS AND STEPS", 362)
local kinds = { { "sold", "Coins" }, { "broke", "Not enough" }, { "bagFull", "Bag full" }, { "warn", "Hold on" }, { "tool", "New tool" }, { "claw", "Claw machine" },
	{ "good", "Nice" }, { "info", "Heads up" }, { "prize", "Reward" }, { "found", "Toy book" }, { "room", "Bigger Arcade" }, { "save", "Your save" },
	{ "smashed", "Smashed" }, { "frenzy", "Frenzy" }, { "top", "Maxed out" }, { "shelfFull", "Shelf full" } }
for i, one in kinds do
	local kind = Notices.Kinds[one[1]]
	show(90 + (i - 1) % 8 * 152, 452 + math.floor((i - 1) / 8) * 136, Theme.Faces[kind.face], Badges.of({ kind = one[1] }), one[2], icon(kind.icon))
end
fs.writeFile(process.args[1], serde.encode("json", { images = images, screens = { badges = write.gui(page) } }))
