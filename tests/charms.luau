-- lune run tests/charms         (from the game folder)
-- Charms: the pictures, what a Core may hold, the row rewards, saving, the find, the cabinet and the BOOK page.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local check, load = Arcade.check, Arcade.load

local V = roblox.Vector3
local Charms, CharmShelves, Economy, Rules, Rarity = load("Charms"), load("CharmShelves"), load("Economy"), load("Rules"), load("Rarity")

-- the pictures -----------------------------------------------------------------
local ids = {}
check(#Charms.Rows == #Rarity.Order and Charms.Total == 28, "four charms for each of the seven rarities")
for i, row in Charms.Rows do
	check(row.rarity == Rarity.Order[i] and #row.charms == 4, row.name .. " is a full row in its place")
	check(Economy.Charms.coins[row.rarity] > 0, row.name .. " pays")
	for _, charm in row.charms do
		check(not ids[charm.id], charm.id .. " is used once")
		ids[charm.id] = true
		check(Charms.Powers[charm.perk] and charm.amount > 0 and #charm.line > 0, charm.id .. " gives a power and says something")
		for _, flat in { false, true } do
			local seen = {}
			local boxes = Charms.boxes(charm.id, flat)
			check(#boxes > (if flat then 0 else 12) and #boxes <= 160, `{charm.id} is a figure of a few blocks, {#boxes}`)
			for _, box in boxes do
				check(box.x >= 0 and box.y >= 0 and box.z >= 0 and box.x + box.w <= Charms.WIDTH and box.y + box.h <= Charms.HEIGHT and box.z + box.d <= Charms.DEPTH, charm.id .. " stays inside its space")
				for x = box.x, box.x + box.w - 1 do
					for y = box.y, box.y + box.h - 1 do
						for z = box.z, box.z + box.d - 1 do
							local key = (y * 100 + x) * 100 + z
							check(not seen[key], charm.id .. " has no box over another")
							seen[key] = true
						end
					end
				end
			end
		end
	end
end
check(CharmShelves.STEP > Charms.HEIGHT * CharmShelves.CELL + 0.16, "a charm fits under the shelf above")

-- the powers ---------------------------------------------------------------------
do
	local Prestige = load("Prestige")
	local data = Rules.newData()
	check(Prestige.perk(data, "bag") == 0, "no charms, no power")
	local bag = Rules.stat(data, Economy, "bag")
	data.charms.lost_button = true
	check(Prestige.perk(data, "bag") == 0.03 and Rules.stat(data, Economy, "bag") > bag, "one charm's power works at once")
	for _, charm in Charms.Rows[1].charms do
		data.charms[charm.id] = true
	end
	check(Charms.full(data.charms, "Common") and Prestige.perk(data, "bag") == 0.06, "a full row doubles it")
	check(Charms.perk(nil, "bag") == 0, "a state without charms gives nothing")
	check(Charms.says("bag", 0.03) == "+3%" and Charms.says("frenzyTime", 0.5) == "+0.5s", "amounts read well")
end

-- what a Core holds --------------------------------------------------------------
local have: { [string]: boolean } = {}
local chance = Economy.Charms.chance
check(Charms.roll(have, "Rare", chance, chance, 0) == nil, "most Cores are empty")
for n = 1, 4 do
	local charm = Charms.roll(have, "Rare", chance, 0, 0.999)
	check(charm and charm.rarity == "Rare" and not have[charm.id], "a Rare Core gives a Rare charm not found yet")
	have[charm.id] = true
	check(Charms.count(have) == n and Charms.count(have, "Rare") == n and Charms.count(have, "Epic") == 0, "they are counted")
end
check(Charms.roll(have, "Rare", chance, 0, 0) == nil, "a full row holds nothing more")
check(Charms.roll(have, "Nope", chance, 0, 0) == nil, "an unknown rarity holds nothing")

-- saving ---------------------------------------------------------------------------
do
	local old = Rules.newData() :: any
	old.charms = nil
	check(next(Rules.load(old, Economy).charms) == nil, "a save from before charms has none")
	local data = Rules.newData()
	data.charms = { marble = true, from_a_newer_build = true }
	local again = Rules.load(data, Economy)
	check(again.charms.marble and again.charms.from_a_newer_build, "found ones are kept, unknown ones too")
	local Prestige = load("Prestige")
	again.tier, again.run = Prestige.Tier, 1e12
	check(Rules.rebirth(again, Economy, function()
		return 1
	end) and again.charms.marble, "a rebirth keeps them")
end

-- in the game ------------------------------------------------------------------------
local game = Arcade.start()
game.enter()
local server = Arcade.server
local function module(name: string): any
	return Mock.require(server:FindFirstChild(name))
end
local CharmFinds, Loose, Sessions, ToyPad = module("CharmFinds"), module("Loose"), module("Sessions"), module("ToyPad")
local session = Sessions.all[game.player]
local live = Mock.require(Arcade.shared:FindFirstChild("Economy")).Charms
local cabinet = game.plot.Charms

local function sign(): string
	for _, d in cabinet:GetDescendants() do
		if d.ClassName == "TextLabel" and d:GetAttribute("Count") then
			return d.Text
		end
	end
	return ""
end
check(sign() == "0 OF 28", "the sign counts what is found")

-- the Core of the toy on the pad, bagged by walking to it
session.data.sold = true -- past the first sale: a new player's pop-up would wait, and their parts fly in by themselves
live.chance = 1
game.goTo(game.padPosition + V.new(0, 0, 30))
local toy = session.pad.toy
local function finish()
	ToyPad.finish(session)
	Mock.step(3)
	local core: any = nil
	for _, piece in Loose.list(game.player) do
		core = if piece.core then piece else core
	end
	check(core, "the Core is on the floor")
	return core
end
local core = finish()
check(core.charm == true and Charms.count(session.data.charms) == 0, "nothing is found before the Core is picked up")
game.goTo(core.position)
Mock.step(0.3)
check(Charms.count(session.data.charms, toy.rarity) == 1, "its charm is of the toy's rarity")
check(game.last.charm and game.last.charm.found == 1, "the screen is told")
local id = game.last.charm.id
check(cabinet:GetAttribute("Charm_" .. id) == true and sign() == "1 OF 28", "it stands in the cabinet")
local CharmFind = Mock.require(Arcade.client:FindFirstChild("CharmFind"))
check(CharmFind.count() == 1, "it rises from the Core")
check(string.find(game.texts(), Charms.get(id).name, 1, true) and string.find(game.texts(), "1/4", 1, true), "the banner names it and its row")
Mock.step(5)
check(CharmFind.count() == 0 and not Mock.workspace:FindFirstChild("CharmLight"), "and clears itself away")

-- a Keeper leaves no Core, so no charm either
ToyPad.set(session, toy, 1, 0, nil, nil, nil, true)
game.goTo(game.padPosition + V.new(0, 0, 30))
ToyPad.finish(session)
Mock.step(3)
for _, piece in Loose.list(game.player) do
	check(not piece.core and not piece.charm, "a toy that was not won holds no charm")
end
check(Charms.count(session.data.charms) == 1, "and none was found")

-- left on the floor, it still counts
do
	local data = Rules.newData()
	local coins = data.coins
	check(CharmFinds.roll(data, { charm = true, rarity = "Epic" }) and Charms.count(data.charms, "Epic") == 1, "a Core left lying counts too")
	check(data.coins == coins + Economy.Charms.find.Epic, "and pays for the find")
	check(not CharmFinds.roll(data, { charm = nil, rarity = "Epic" }), "but not one without a charm in it")
end

-- a full row, claimed once
for _, charm in Charms.Rows[1].charms do
	session.data.charms[charm.id] = true
end
session.dirty = true
Mock.step(1)
local before = session.data.coins
game.toServer:FireServer("claim", "charms:Common:full")
Mock.step(0.5)
check(session.data.coins == before + Economy.Charms.coins.Common, "a full row pays its coins")
game.toServer:FireServer("claim", "charms:Common:full")
game.toServer:FireServer("claim", "charms:Rare:full")
Mock.step(0.5)
check(session.data.coins == before + Economy.Charms.coins.Common, "once, and only when it is full")

-- the cabinet close up -------------------------------------------------------------------
CharmFinds.show(session, Charms.get("marble"), game.padPosition)
local middle = cabinet.Middle.CFrame
game.goTo((middle * roblox.CFrame.new(0, 1, 5)).Position)
Mock.step(3)
local view = Mock.workspace.CharmView
local stood, colors = 0, {}
for _, model in view:GetChildren() do
	if model.ClassName == "Model" then
		stood += 1
		colors[model.Name] = model:GetChildren()[1].Color
	end
end
check(stood == 28, `every charm has its place, got {stood}`)
check(colors.Charm_marble ~= colors.Charm_halo_cloud and colors.Charm_halo_cloud == colors.Charm_wish_star, "the missing ones are plain shapes")
check(colors.Charm_halo_cloud.G > 0.4, "light enough to make out in a dark room")
local prompt = view.PromptPoint.Charms
check(prompt.Enabled, "the prompt answers from in front")
prompt.Triggered:Fire(game.player)
Mock.step(1)
check(string.find(game.texts(), "POCKET FINDS", 1, true), "and opens the BOOK on the charms")
check(string.find(game.texts(), "COMPLETE", 1, true), "where the full row is stamped")
-- one that arrives while the page is open shows up on it
local function counted(): string
	return `{Charms.count(session.data.charms)}/28`
end
check(string.find(game.texts(), counted(), 1, true), "the page counts them")
session.data.charms.halo_cloud = true
CharmFinds.show(session, Charms.get("halo_cloud"), game.padPosition)
Mock.step(1)
check(string.find(game.texts(), counted(), 1, true), "and counts a new one without being opened again")
local news = "Halo Cloud! Sky Box 1/4"
check(not string.find(game.texts(), news, 1, true) and not string.find(game.texts(), "New charm!", 1, true), "nothing covers the window")
Mock.require(Arcade.client:FindFirstChild("Hud")).closePanel()
Mock.step(0.5)
check(string.find(game.texts(), news, 1, true), "the news comes once it is closed")
game.goTo((middle * roblox.CFrame.new(0, 1, 30)).Position)
Mock.step(1)
check(not prompt.Enabled, "not from across the room")
game.goTo((middle * roblox.CFrame.new(0, 1, 200)).Position)
Mock.step(1)
check(#view:GetChildren() == 0, "and the charms go when nobody is near")

Arcade.done("charm")
