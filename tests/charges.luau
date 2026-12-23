-- lune run tests/charges          (from the game folder)
-- Things bought to be used once: saving them, and the bomb, the frenzy and the confetti in play. Also the
-- First Smash Kit card after the first sale, and the two passes that only change looks.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local saves = require("./saves")

local V, CF = roblox.Vector3, roblox.CFrame
local check, load = Arcade.check, Arcade.load
local Rules, Store, Economy = load("Rules"), load("Store"), load("Economy")

-- the save ---------------------------------------------------------------------------
do
	local data = Rules.newData()
	for _, content in (Store.contents(Store.get("boom_combo"), {}, {}, 1)) do
		Rules.give(data, content)
	end
	Rules.give(data, { charge = "nuke", count = 3 })
	check(data.charges.nuke == 4 and data.charges.frenzy == 1, "charges add up")
	local again = Rules.sanitize(data, Economy)
	check(again.charges.nuke == 4 and again.charges.frenzy == 1, "and survive a save")
	again = Rules.sanitize({ charges = { nuke = -2, frenzy = "x", confetti = 2.7, later = 1 } }, Economy)
	check(not again.charges.nuke and not again.charges.frenzy and again.charges.confetti == 2 and again.charges.later == 1, "broken ones are dropped, unknown ones kept")
	check(next(Rules.sanitize({ coins = 5 }, Economy).charges) == nil, "a save from before has none")
	check(Rules.useCharge(data, "frenzy") and not Rules.useCharge(data, "frenzy"), "the last one is used once")
	for _, item in Store.Products.quick do
		check(item.price >= 4 and item.price <= 49, item.id .. " costs 4 to 49")
		local apart = 0
		for _, part in item.of or {} do
			apart += Store.get(part.id).price * part.count
		end
		check(not item.of or item.price < apart, item.id .. " costs less than its parts")
	end
end

-- in play ------------------------------------------------------------------------------
saves.put(Arcade.USER, { Data = { version = Rules.VERSION, coins = 0, starter = true, tier = 1, won = {}, upgrades = {}, tools = {}, charges = { nuke = 2, frenzy = 1, confetti = 1 },
	pad = { id = "burger_frog", mult = 1, removed = 0 } },
	MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
local game = Arcade.start()
game.enter()
local sent: { { kind: string, data: any } } = {}
local pass = Mock.onSent
Mock.onSent = function(to, kind, data)
	table.insert(sent, { kind = kind, data = data })
	if pass then
		pass(to, kind, data)
	end
end
local function count(kind: string): number
	local n = 0
	for _, one in sent do
		n += if one.kind == kind then 1 else 0
	end
	return n
end
local Sessions = Mock.require(Arcade.server:FindFirstChild("Sessions"))
local me = Sessions.all[game.player]
local data = me.data
local toServer = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToServer")
local function use(id: any)
	toServer.OnServerEvent:Fire(game.player, "useCharge", id)
	Mock.step(0.3)
end
local home = me.plot.padPosition
Mock.step(6, 0.1)
check(me.pad, "a toy is on the pad")

for _, bad in { "nope", 5, {}, "coins" } do
	use(bad)
end
use(nil)
check(data.charges.nuke == 2, "nonsense uses nothing")

me.player.Character.HumanoidRootPart.CFrame = CF.new(home + V.new(0, 3, 400))
use("nuke")
Mock.step(4)
check(me.pad and data.charges.nuke == 2, "from far away it is kept")
me.player.Character.HumanoidRootPart.CFrame = CF.new(home + V.new(0, 3, 14))
me.padInfo.first = true
use("nuke")
Mock.step(4)
check(me.pad and data.charges.nuke == 2, "the first toy is not for bombs")
me.padInfo.first = false

local fuses, before = data.fuses, #sent
use("frenzy")
check(not data.charges.frenzy and me.frenzy.ends - Mock.now > 12, "a bought frenzy runs longer than an earned one")
check(data.fuses == fuses and count("fuse") == 0, "and gives no Toy Cannon fuse")
check(count("frenzy") > 0 and #sent > before, "the screen hears of it")
data.charges.frenzy = 1
use("frenzy")
check(data.charges.frenzy == 1, "a second one waits until the first is over")
Mock.step(Store.FrenzySeconds, 0.1)

local view, meter = me.pad, me.frenzy.meter
local whole = (view.grid.count - view.grid.coreCount) * me.padInfo.perVoxel
local value = 0
local Loose = Mock.require(Arcade.server:FindFirstChild("Loose"))
local add = Loose.add
Loose.add = function(player, piece, ...)
	if not piece.core then
		value += piece.value
	end
	return add(player, piece, ...)
end
use("nuke")
use("nuke")
check(data.charges.nuke == 2 and me.pad == view, "nothing is spent while the bomb falls")
Mock.step(4)
Loose.add = add
check(data.charges.nuke == 1, "one press after another is still one bomb")
check(me.pad ~= view and count("core") == 1, "the whole toy is smashed")
check(math.abs(value - whole) < whole * 0.01, `it pays what the toy is worth: {value} of {whole}`)
check(me.frenzy.meter == meter, "and does not fill the smash meter")
use("nuke")
Mock.step(3)
check(me.pad or data.charges.nuke == 1, "with no toy there it is kept")

use("confetti")
check(not data.charges.confetti and count("confetti") == 1, "confetti pops")

-- the looks ---------------------------------------------------------------------------
local Room, ToyPad, Coop = Mock.require(Arcade.server:FindFirstChild("Room")), Mock.require(Arcade.server:FindFirstChild("ToyPad")), Mock.require(Arcade.server:FindFirstChild("Coop"))
me.passes.rainbow_claw, me.passes.confetti_smash = true, true
Room.paintSign(me)
check(me.plot.machine:GetAttribute("Rainbow") == true, "the machine is marked for everyone")
me.player.Character.HumanoidRootPart.CFrame = CF.new(home + V.new(0, 3, 14))
local function claw(): { [any]: any }
	local colors = {}
	for _, part in me.plot.machine:FindFirstChild("Claw"):GetDescendants() do
		if part:IsA("BasePart") then
			colors[part] = part.Color
		end
	end
	return colors
end
local old = claw()
Mock.workspace.CurrentCamera.CFrame = CF.new(me.plot.machine:GetAttribute("Origin").Position + V.new(0, 5, 10))
local Rainbow = Mock.require(Arcade.client:FindFirstChild("RainbowClaw"))
Mock.step(1.5)
Rainbow.update()
local changed = 0
for part, color in claw() do
	changed += if old[part] and old[part] ~= color then 1 else 0
end
check(changed > 0, "the claw changes color")
if not me.pad then
	ToyPad.set(me, view.toy, 1, 0)
end
Coop.finish(me)
check(count("confetti") == 2, "a finished toy bursts into confetti")

-- the kit ------------------------------------------------------------------------------
local Hud, Sales = Mock.require(Arcade.client:FindFirstChild("Hud")), Mock.require(Arcade.server:FindFirstChild("Sales"))
local function card(): any
	for _, d in game.gui:GetDescendants() do
		if d.Name == "FirstDeal" then
			return d
		end
	end
	return nil
end

data.sold, data.bagValue, data.bagVoxels = false, 50, 10
Sales.sell(me, home)
Mock.step(0.5)
local kit = false
for _, one in sent do
	kit = kit or (one.kind == "sold" and one.data.first == true)
end
check(kit, "a Studio test hears that the kit may be offered")
check(not card(), "not on top of the sale")
Mock.step(9, 0.1)
check(card(), "it comes when the screen is quiet")
Hud.open("shop")
Mock.step(1)
Hud.closePanel()
Mock.step(1)
check(card(), "a window only hides it")
for _, d in card():GetDescendants() do
	if d.Name == "CloseDeal" then
		for _, b in d:GetDescendants() do
			if b:IsA("GuiButton") then
				b.Activated:Fire()
				break
			end
		end
		if d:IsA("GuiButton") then
			d.Activated:Fire()
		end
		break
	end
end
Mock.step(1)
check(not card(), "X closes it")
data.bagValue, data.bagVoxels = 50, 10
Sales.sell(me, home)
Mock.step(9, 0.1)
check(not card(), "and it never comes back")

check(#Mock.errors == 0, "no errors: " .. table.concat(Mock.errors, " | "))
Arcade.done("bought charges")
