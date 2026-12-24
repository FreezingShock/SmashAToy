-- lune run tests/pass_hits     (from the game folder)
-- What the passes promise about smashing, measured by playing: every tool's hit, every recharge, the pick-up range.
-- The words themselves and the other promises: tests/pass_effects.luau.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local saves = require("./saves")

local V, CF = roblox.Vector3, roblox.CFrame
local check, server = Arcade.check, Arcade.server
local function shared(name: string): any
	return Mock.require(Arcade.shared:FindFirstChild(name))
end
local function game_(name: string): any
	return Mock.require(server:FindFirstChild(name))
end
local Tools, Rules, Cuts, Economy = shared("Tools"), shared("Rules"), shared("Cuts"), shared("Economy")

local owned = {}
for _, tool in Tools.List do
	owned[tool.id] = true
end
saves.put(Arcade.USER, { Data = { version = Rules.VERSION, coins = 0, starter = true, tier = 3, won = {}, upgrades = {}, tools = owned, 
	pad = { id = "world_tree", mult = 1, removed = 0 } },
	MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
local game = Arcade.start()
game.enter()
Mock.step(6, 0.1)
local Sessions, ToyPad, Loose, Pickup, Room = game_("Sessions"), game_("ToyPad"), game_("Loose"), game_("Pickup"), game_("Room")
local me = Sessions.all[game.player]
local data = me.data
local home = me.plot.padPosition
local function own(...: string?)
	table.clear(me.passes)
	for _, id in { ... } do
		if id then
			me.passes[id] = true
		end
	end
	Room.paintSign(me)
end
local heard: { { to: any, kind: string, data: any } } = {}
local pass = Mock.onSent
Mock.onSent = function(to, kind, what)
	table.insert(heard, { to = to, kind = kind, data = what })
	if pass then
		pass(to, kind, what)
	end
end
local function near(got: number, want: number, about: string, slack: number?)
	check(math.abs(got - want) <= (slack or 0.01), `{about}: {got}, not {want}`)
end

-- every hit, with every tool, and the recharge of the big ones ---------------------------------------
local n: number? = nil
local pick = Cuts.pick
Cuts.pick = function(grid, cut, aim, wanted, ...)
	if me.pad and grid == me.pad.grid then -- workers in the hall hit toys too
		n = n or wanted
	end
	return pick(grid, cut, aim, wanted, ...)
end
local world = game_("ToyList").byId.world_tree
local function hit(tool: any): (number, number, number?)
	Loose.drain(game.player)
	ToyPad.set(me, world, 1, 0)
	-- so tough that each tool takes about 300 voxels: rounding is too small to see, and no tool runs out of toy
	me.padInfo.power = Rules.shownDamage(Economy, data, tool) * me.pad.grid.total / 300
	me.padInfo.first, me.padInfo.pace = false, nil
	me.risingUntil, me.busyUntil, me.unseen = 0, 0, nil
	table.clear(me.readyAt)
	me.frenzy.meter = 0
	game.humanoid:UnequipTools()
	for _, held in game.character:GetChildren() do
		if held:IsA("Tool") then
			held.Parent = game.backpack
		end
	end
	if not tool.bare then
		game.backpack:FindFirstChild(tool.name).Parent = game.character
	end
	game.rootPart.CFrame = CF.new(home + V.new(0, 3, 9))
	n = nil
	table.clear(heard)
	game.toServer:FireServer("swing", { tool = tool.id, aim = home + V.new(0, 4, 3) })
	local first, recharge
	for _ = 1, 50 do
		Mock.step(0.1, 0.1)
		for _, one in heard do
			first = first or (if one.kind == "hit" and one.to == game.player then one.data else nil)
			recharge = recharge or (if one.kind == "cooldown" and one.to == game.player then one.data.seconds else nil)
		end
		if first then
			break
		end
	end
	check(first and n, tool.id .. " hits")
	local lucky = if first.big then 2 else 1 -- a lucky double hit
	return n / lucky, first.count / lucky, recharge
end
local recharging = 0
for _, tool in Tools.List do
	own()
	local plain, _, wait = hit(tool)
	local quick: number? = nil
	for id, times in { vip = 1.25, titan_arms = 1.5 } do
		own(id, if id == "vip" then "quick_fuse" else nil) -- two in one hit: they change different things
		local wanted, broke, recharge = hit(tool)
		if id == "vip" then
			quick = recharge
		elseif wait then
			near(recharge / wait, 1, `{id}, the recharge of {tool.id}`)
		end
		near(wanted / plain, times, `{id}, a hit with {tool.id}`)
		check(broke >= wanted * 0.99, `{id}: {tool.id} breaks all {wanted} of them, got {broke}`)
	end
	check((wait ~= nil) == (tool.cooldown > 0), tool.id .. " recharges only if it is a big tool")
	if wait and quick then
		recharging += 1
		near(quick / wait, 0.5, `quick_fuse, the recharge of {tool.id}`)
	end
end
check(recharging >= 7, "every big tool was measured")
own("vip", "titan_arms")
near(game_("Checkout").perk(me, "power"), 1.75, "both add up")

-- pick-up range ----------------------------------------------------------------------------------
do
	-- whether real parts, put this far from the player, jump into the bag
	local hammer = Tools.get("hammer")
	local function picks(distance: number): boolean
		hit(hammer)
		local at = home + V.new(0, 1, 400)
		for _, piece in Loose.list(game.player) do
			piece.position, piece.lands = at, 0
		end
		data.bagVoxels, data.bagValue = 0, 0
		Pickup.step(me, { Position = at + V.new(distance, 0, 0) } :: any)
		return data.bagVoxels > 0
	end
	own()
	Mock.step(0.3) -- VIP's bag goes back
	local range = shared("Bags").get(Rules.equippedBag(data)).reach * Rules.stat(data, Economy, "magnet")
	check(picks(range * 0.98) and not picks(range * 1.02), `without it parts come from {range} studs`)
	own("mega_magnet")
	check(picks(range * 3 * 0.98) and not picks(range * 3 * 1.02), "mega_magnet: from three times as far")
end

Cuts.pick = pick

check(#Mock.errors == 0, "no errors: " .. table.concat(Mock.errors, " | "))
Arcade.done("pass hit")
