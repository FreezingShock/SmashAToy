-- lune run tests/coop
-- Smashing together: two players on a real server, one visiting the other's Arcade.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Mock = require("./mock")
local saves = require("./saves")

local V, CF = roblox.Vector3, roblox.CFrame
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end
local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6 * math.max(1, math.abs(a))
end
local server, _, shared = Mock.loadProject(if fs.isFile("default.project.json") then "." else "..")
local function load(name: string): any
	return Mock.require(shared:FindFirstChild(name))
end
local Rules, Tools, AttackPose, Coop, Config, Economy = load("Rules"), load("Tools"), load("AttackPose"), load("Coop"), load("Config"), load("Economy")
local C = Config.Coop

-- the rules -----------------------------------------------------------------------------
do
	check(Coop.boost(0) == 1 and Coop.boost(1) == 1, "alone, nothing changes")
	check(near(Coop.boost(2), 1 + C.Boost) and Coop.boost(50) == 1 + C.MaxBoost, "more of you hit harder, up to a limit")
	local team = Coop.new()
	local power, together = Coop.land(team, "a", 10)
	check(power == 1 and not together, "the first hit is a plain one")
	power, together = Coop.land(team, "a", 10.1)
	check(power == 1 and not together, "nobody makes a team hit with themselves")
	power, together = Coop.land(team, "b", 10.2)
	check(together and near(power, (1 + C.Boost) * C.TeamHit), "two hits at once are a team hit")
	_, together = Coop.land(team, "a", 10.3)
	check(not together, "a drill does not make one every time")
	_, together = Coop.land(team, "b", 10.3 + C.Again)
	check(not together, "nor do hits apart")
	check(Coop.smashers(team, 10.3 + C.Again) == 2 and Coop.smashers(team, 60) == 0, "whoever stops no longer counts")
	Coop.took(team, "a", 30)
	Coop.took(team, "b", 10)
	check(near(Coop.shares(team).a, 0.75) and near(Coop.shares(team).b, 0.25), "each gets their part of the credit")
	local value, space = Coop.cut(Economy, 1, 1)
	check(near(value, C.Share) and near(space, C.Share), "a helper's share of a toy like their own")
	value = Coop.cut(Economy, 7, 1)
	check(near(value * Economy.ToyTiers[7].value, C.Share * Economy.ToyTiers[1 + C.TiersAbove].value), "a Divine toy does not make a beginner rich")
	check(Coop.names({ { name = "A", share = 0.1 }, { name = "B", share = 0.3 }, { name = "C", share = 0.05 } }) == "B 30%, A 10% and 1 more", "names, the best first")
end

-- two players ---------------------------------------------------------------------------
Mock.run(server)
local players = Mock.game:GetService("Players")
local remotes = Mock.game:GetService("ReplicatedStorage")
local toServer = remotes:FindFirstChild("ToServer")
local Sessions, Loose, ToolView = Mock.require(server:FindFirstChild("Sessions")), Mock.require(server:FindFirstChild("Loose")), Mock.require(server:FindFirstChild("ToolView"))

local function join(id: number, tier: number): any
	saves.put(id, { Data = { version = Rules.VERSION, coins = 0, starter = true, tier = tier, won = {}, upgrades = {}, tools = { drill = true },
		pad = { id = "world_tree", mult = 1, removed = 0 } },
		MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
	local player = Mock.Instance.new("Player")
	rawget(player, "_props").UserId = id
	player.Name, player.DisplayName = "Player" .. id, "Player" .. id
	Mock.Instance.new("PlayerGui", player)
	Mock.Instance.new("Backpack", player)
	local character = Mock.Instance.new("Model", Mock.workspace)
	Mock.Instance.new("Part", character).Name = "HumanoidRootPart"
	Mock.Instance.new("Humanoid", character)
	player.Character = character
	player.Parent = players
	players.PlayerAdded:Fire(player)
	Mock.step(1)
	return Sessions.all[player]
end
local mia, leo = join(1, 7), join(2, 1)
local heard: { { to: any, kind: string, data: any } } = {}
Mock.onSent = function(player, kind, payload)
	table.insert(heard, { to = player, kind = kind, data = payload })
end
local function told(session: any, kind: string): any
	for i = #heard, 1, -1 do
		if heard[i].to == session.player and heard[i].kind == kind then
			return heard[i].data
		end
	end
	return nil
end
local function stand(session: any, at: any)
	session.player.Character:FindFirstChild("HumanoidRootPart").CFrame = CF.new(at)
end
local pad = mia.plot.padPosition
local function swing(session: any, id: string, host: any)
	local body = session.player.Character
	for _, d in body:GetChildren() do
		if d.ClassName == "Tool" then
			d:Destroy()
		end
	end
	ToolView.new(Tools.get(id)).Parent = body
	toServer.OnServerEvent:Fire(session.player, "swing", { tool = id, aim = pad + V.new(0, 3, 0), host = host.player.UserId })
end
local LAND = AttackPose.get("hammer").hit + 0.1

-- outside the Arcade nothing can be hit
stand(mia, pad + V.new(0, 3, 12))
stand(leo, pad + V.new(0, 3, 60))
Mock.step(0.5)
local whole = mia.pad.grid.count
swing(leo, "hammer", mia)
Mock.step(LAND + 0.5)
check(mia.pad.grid.count == whole, "a toy cannot be hit from outside its Arcade")

-- walking in
stand(leo, pad + V.new(0, 3, -12))
Mock.step(0.3)
local visit = told(leo, "coop")
check(visit and visit.host == 1 and visit.allowed and visit.toy.id == "world_tree" and visit.meter, "a visitor is shown the toy and its smash meter")
Mock.step(2)
check(string.find(told(leo, "toast").text, "Player1"), "and is told they can help")

-- helping: the owner gets every part, the helper gets their own on top
swing(leo, "hammer", mia)
Mock.step(LAND + 0.3)
local gone = whole - mia.pad.grid.count
check(gone > 0, "a visitor's hammer breaks the owner's toy")
local info = mia.padInfo
local voxels, core = Loose.left(mia.player)
check(near(voxels, gone * info.unit) and not core, "the owner has every part that came off")
local mine = 0
for _, piece in Loose.list(leo.player) do
	mine += piece.value
end
local share = Coop.cut(Economy, info.tier, 1)
check(near(mine, gone * info.perVoxel * share), "the helper has a share of their own")
check(Loose.count(leo.player) > 0 and Loose.count(leo.player, leo.plot.padPosition) == 0, "which is not taken for parts lying at home")
local hit = told(leo, "hit")
check(hit.host == 1 and near(hit.worth, mine), "and the number on their hit is what they get")
check(string.find(told(mia, "toast").text, "Player2 is smashing"), "the owner hears who came")
check(leo.pad.grid.count == leo.pad.grid.total, "their own toy is untouched")
Mock.step(1)

-- together
heard = {}
swing(leo, "hammer", mia)
swing(mia, "hammer", mia)
Mock.step(LAND + 0.3)
local teams = 0
for _, message in heard do
	teams += if message.kind == "hit" and message.to == mia.player and message.data.team then 1 else 0
end
check(teams == 1, `two hammers at once make one team hit, got {teams}`)
check(told(leo, "coop").team == 2 and told(mia, "coop").team == 2, "both screens count two smashers")
check(told(leo, "frenzy").meter == told(mia, "frenzy").meter, "they fill one meter")

-- one frenzy for both
Mock.step(1)
mia.frenzy.meter, leo.readyAt.drill = Config.Frenzy.Full - 0.001, Mock.now + 1e6
swing(leo, "hammer", mia)
Mock.step(LAND + 0.3)
check(told(leo, "frenzy").seconds > 0 and told(mia, "frenzy").seconds > 0 and told(mia, "frenzy").team, "a frenzy is everyone's")
check(leo.readyAt.drill == nil, "and readies everyone's weapons")

-- picking up: each only their own
Mock.step(5)
local before = Loose.count(mia.player)
for _, piece in table.clone(Loose.list(leo.player)) do
	stand(leo, piece.position)
	Mock.step(0.12)
end
Mock.step(1)
check(leo.data.bagValue > 0 or leo.data.bagVoxels > 0, "a helper bags their own parts")
check(Loose.count(mia.player) <= before and mia.data.bagVoxels >= 0, "the owner's stay theirs")

-- the owner can say no, and so can nobody they do not know
stand(leo, pad + V.new(0, 3, -12))
for _, choice in { 0, 0.5 } do
	mia.data.settings.coop = choice
	Mock.step(1)
	local left = mia.pad.grid.count
	swing(leo, "hammer", mia)
	Mock.step(LAND + 0.3)
	check(mia.pad.grid.count == left and not told(leo, "coop").allowed, `with the setting at {choice} a stranger breaks nothing`)
end
Mock.friends = function(player, id)
	return player == leo.player and id == 1
end
stand(leo, pad + V.new(0, 3, 60))
Mock.step(0.3)
stand(leo, pad + V.new(0, 3, -12))
Mock.step(1)
check(told(leo, "coop").allowed, "a friend may, with FRIENDS")
mia.data.settings.coop = 1

-- a toy the owner has not seen land yet is left alone
Mock.step(1)
mia.risingUntil = Mock.now + 1
local left = mia.pad.grid.count
swing(leo, "hammer", mia)
Mock.step(0.5)
check(mia.pad.grid.count == left, "a toy still arriving cannot be hit by a visitor")
Mock.step(1.5)

-- the end of the toy: the Core is the owner's, and the helper gets a bonus
heard = {}
local view = mia.pad
local keys = {}
for key, voxel in view.grid.cells do
	if not voxel.core then
		table.insert(keys, key)
	end
end
table.sort(keys)
table.remove(keys)
view:remove(keys)
local bonus = Loose.count(leo.player)
swing(leo, "hammer", mia)
Mock.step(LAND + 0.2)
check(mia.pad ~= view, "a visitor may land the last hit")
check(select(2, Loose.left(mia.player)) and not select(2, Loose.left(leo.player)), "the Core is the owner's")
check(Loose.count(leo.player) > bonus, "the helper gets a bonus piece")
local mias, leos = told(mia, "core"), told(leo, "core")
check(mias and string.find(mias.helpers, "Player2") and leos.owner == "Player1" and leos.share > 0, "both are told who smashed how much")

-- the owner leaving in the middle of it
swing(leo, "hammer", mia)
players.PlayerRemoving:Fire(mia.player)
mia.player.Parent = nil
Mock.step(1)
check(Sessions.all[mia.player] == nil and told(leo, "coop").host == nil, "when the owner leaves, the visitor is on their own again")

print(`OK: {passed} checks passed`)
process.exit(0)
