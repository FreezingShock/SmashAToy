-- Drawn art: card sheets, icon sheets and pictures.
local Arcade = require("./arcade")
local Mock = require("./mock")

local server, client, check, load = Arcade.server, Arcade.client, Arcade.check, Arcade.load

-- card sheets ---------------------------------------------------------------
do
	local cards, traits = load("CardPicture"), load("Traits")
	for _, trait in traits.List do
		check(table.find(cards.Names, "trait_" .. trait.id), trait.name .. " has a card")
	end
	-- these cells are on uploaded sheets, so they can never move
	check(table.find(cards.Names, "trait_galaxy") == 12 and table.find(cards.Names, "size_colossal") == 17, "uploaded cards keep their cells")
	for _, size in traits.Sizes do
		check(table.find(cards.Names, "size_" .. size.id), size.name .. " has a card")
	end
	check(#load("CardIds") == math.ceil(#cards.Names / 9), "one id per card sheet")
end

-- icon sheets ---------------------------------------------------------------
do
	local sheet, ids = load("IconSheet"), load("IconIds")
	local used = {}
	for name, cell in sheet.Icons do
		local key = table.concat(cell, ",")
		check(ids[cell[1]] ~= nil, name .. " is on a sheet listed in IconIds")
		check(cell[2] < 5 and cell[3] < 5 and not used[key], name .. " has its own cell")
		used[key] = true
	end
	for _, name in { "coin", "bag", "claw", "deal", "book", "gear", "machine", "up", "lock" } do
		check(sheet.Icons[name], name .. " icon exists")
	end
	for _, tool in load("Tools").List do
		check(sheet.Icons[tool.id], tool.id .. " has an icon")
	end
	for _, bag in load("Bags").List do
		check(sheet.Icons["bag_" .. bag.index], bag.name .. " has an icon")
	end
	-- every name the code asks for by hand: on a sheet, or drawn in Icons.luau for as long as it is not
	local drawn = Mock.require(client:FindFirstChild("Icons")).Art
	for _, folder in { client, server } do
		for _, script in folder:GetDescendants() do
			local source = Mock.source(script)
			for _, pattern in { 'icon = "(%l[%w_]*)"', 'Icons%.new%("([%w_]+)"', 'Icons%.ready%("([%w_]+)"', 'Build%.icon%([^\n]-"([%w_]+)"%)' } do
				for name in string.gmatch(source or "", pattern) do
					check(sheet.Icons[name] or drawn[name], `{script.Name} uses the icon {name}`)
				end
			end
		end
	end
end

-- drawn art -----------------------------------------------------------------
do
	local sheet, ids = load("ArtSheet"), load("ArtIds")
	for name, info in sheet do
		check(ids[name] ~= nil, name .. " is listed in ArtIds")
		check(info.size[1] <= 1024 and info.size[2] <= 1024, name .. " is small enough to upload")
	end
	for name in ids do
		check(sheet[name], name .. " in ArtIds has a picture")
	end
end

Arcade.done("art")
