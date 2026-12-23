-- The workers at work, on the server: jobs, lent weapons and their own smash zones. The other jobs are in
-- tests/crew_jobs. How they look and fight on screen: tests/workers.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local V, CF = roblox.Vector3, roblox.CFrame
local server, check, load = Arcade.server, Arcade.check, Arcade.load
local Economy, Rules = load("Economy"), load("Rules")
local Tools, WorkerJobs = load("Tools"), load("WorkerJobs")

local function made(kind: string, more: any?): any
	local record: any = { kind = kind, name = kind, level = 1, stars = 1, look = 1 }
	for key, value in more or {} do
		record[key] = value
	end
	return record
end

-- jobs and lent weapons: rules ------------------------------------------------
do
	local data = Rules.newData()
	data.workers = { a = made("basher"), b = made("ninja"), c = made("chef") }
	data.crew = { "a", "b" }
	check(WorkerJobs.of(data.workers.a).id == "smash", "the zone is what a worker does unless told otherwise")
	check(WorkerJobs.setJob(data, "a", "claw") and WorkerJobs.of(data.workers.a).id == "claw", "a worker takes a job")
	check(WorkerJobs.setJob(data, "b", "claw") and not data.workers.a.job, "one worker at the claw: the other goes back to its zone")
	check(not WorkerJobs.setJob(data, "c", "pad"), "only workers at work get a job")
	check(not WorkerJobs.setJob(data, "a", "cannon") and not WorkerJobs.setJob(data, "a", {}), "no job at a machine that is not built, or that is no job")
	check(not WorkerJobs.setWeapon(data, "a", "drill"), "a weapon the player does not own cannot be lent")
	data.tools.drill = true
	check(WorkerJobs.setWeapon(data, "a", "drill") and WorkerJobs.lent(data, "drill") == "a", "an owned one can")
	check(WorkerJobs.setWeapon(data, "b", "drill") and WorkerJobs.lent(data, "drill") == "b" and not data.workers.a.weapon, "and changes hands")
	check(not WorkerJobs.setWeapon(data, "a", "fists"), "fists are not lent")
	check(WorkerJobs.weapon(data, data.workers.a).id == "fists" and WorkerJobs.weapon(data, data.workers.b).id == "drill", "without one a worker punches")
	data.tools.drill = nil
	check(WorkerJobs.weapon(data, data.workers.b).id == "fists", "a weapon the player no longer has is not used")
end

local game = Arcade.start()
game.enter()
local player, toServer, goTo, coins, rejoin = game.player, game.toServer, game.goTo, game.coins, game.rejoin
local stateRoot = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("WorkerState")

local function bots(): { [string]: any }
	local out = {}
	for _, room in stateRoot:GetChildren() do
		for _, bot in room:GetChildren() do
			out[bot.Name] = bot
		end
	end
	return out
end

-- steps until `ready` says so; returns whether it did
local function within(seconds: number, ready: () -> any): boolean
	for _ = 1, seconds * 4 do
		if ready() then
			return true
		end
		Mock.step(0.25)
	end
	return false
end

local function session(): any
	return Mock.require(server:FindFirstChild("Sessions")).all[player]
end

-- away from everything, doing nothing
local function idle()
	goTo(session().plot.padPosition + V.new(200, 0, 0))
end

local function crew(workers: { any }, more: ((any) -> ())?)
	rejoin(function(data)
		data.coins, data.tier, data.pad, data.stash, data.vault = 0, 3, nil, {}, {}
		data.workers, data.crew, data.starter = {}, {}, true
		data.tickets, data.capsules, data.fuses, data.bagVoxels, data.bagValue = 0, 0, 0, 0, 0
		for i, record in workers do
			data.workers["t" .. i] = record
			data.crew[i] = "t" .. i
		end
		if more then
			more(data)
		end
	end)
	idle()
end

-- its own zone ------------------------------------------------------------------
do
	crew({ made("basher"), made("ninja", { weapon = "bat" }), made("chef"), made("robot", { trait = "electric" }) }, function(data)
		data.tools.bat = true
	end)
	Mock.step(0.5)
	local seen = bots()
	check(seen.t1 and seen.t2 and seen.t3 and seen.t4, "four workers are in the Arcade")
	check(seen.t1:GetAttribute("Kind") == "basher" and seen.t1:GetAttribute("Weapon") == "fists" and seen.t2:GetAttribute("Weapon") == "bat",
		"clients know who they are and what they hold")
	check(not player.Backpack:FindFirstChild(Tools.get("bat").name), "the player cannot use a lent weapon")
	local weapons = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("WorkerWeapons")
	check(#weapons:GetChildren() == 1, "only a lent weapon has a model to copy")
	local loose = Mock.require(server:FindFirstChild("Loose"))
	check(within(60, function()
		return coins() > 0
	end), "workers earn while the player does nothing")
	local paid = {}
	check(within(90, function()
		local all = true
		for id, bot in bots() do
			paid[id] = (bot:GetAttribute("PaySeq") or 0) > 0
			all = all and paid[id]
		end
		return all
	end), "every zone pays")
	check(loose.count(player) == 0, "a zone's toy leaves nothing to pick up")
	check(#session().data.stash == 0 and not session().pad, "and nobody wins it")
	-- each in its own place
	local spots = {}
	for _, bot in bots() do
		local to = bot:GetAttribute("To")
		for _, other in spots do
			check((to - other).Magnitude > 3, "workers do not stand in each other")
		end
		table.insert(spots, to)
	end
	-- a weapon taken back comes home
	toServer:FireServer("workerWeapon", { id = "t2" })
	Mock.step(0.3)
	check(player.Backpack:FindFirstChild(Tools.get("bat").name), "a weapon taken back is in the backpack")
	toServer:FireServer("workerWeapon", { id = "t2", weapon = "bat" })
	Mock.step(0.3)
	check(not player.Backpack:FindFirstChild(Tools.get("bat").name) and bots().t2:GetAttribute("Weapon") == "bat", "and goes again when lent")
	-- rubbish from a client changes nothing
	for _, bad in { "t1", { id = 5, job = "pad" }, { id = "t1", job = "boss" }, { id = "nobody", weapon = "bat" }, { id = "t1", weapon = {} } } :: { any } do
		toServer:FireServer("workerJob", bad)
		Mock.step(0.1)
		toServer:FireServer("workerWeapon", bad)
		Mock.step(0.1)
	end
	check(not session().data.workers.t1.job and not session().data.workers.t1.weapon, "a broken message is ignored")
	-- sent home
	toServer:FireServer("workerOff", "t4")
	Mock.step(0.4)
	check(not bots().t4, "a worker off work leaves")
end

-- long, idle and rich in emotes: they stroll, and what a crew makes stays in bounds
do
	crew({ made("basher"), made("popcorn"), made("mechanic"), made("intern") }, function(data)
		data.toolLevels.hammer = 12
		for _, worker in data.workers do
			worker.job = "smash"
		end
	end)
	local acts = {}
	local before = coins()
	for _ = 1, 4 * 100 do
		Mock.step(0.25)
		for _, bot in bots() do
			acts[bot:GetAttribute("Act")] = true
		end
	end
	check(acts.fight and acts.walk and (acts.dance or acts.sit or acts.wave or acts.cheer or acts.laugh or acts.point), "they fight, walk about and enjoy themselves")
	local share = (coins() - before) / (100 / 60) / Economy.Income[3]
	print(`  a level 1 crew makes {math.floor(share * 100)}% of hand play`)
	check(share > 0.1 and share < 1, "a new crew is worth having, and hand play still pays more: " .. share)
end

-- walking goes round the smash pad ------------------------------------------
do
	local Layout = load("MapLayout")
	local Crew = Mock.require(server:FindFirstChild("Crew"))
	local bay, half = Layout.smashBay, Layout.smashBay.padSize / 2
	local room = { bayCFrame = CF.new(bay.x, 0, bay.z) }
	local points = {}
	for _, x in { -20, -16, 0, 16, 20 } do
		for _, z in { -20, -16, 0, 16, 20 } do
			if math.abs(x) > half + 1 or math.abs(z) > half + 1 then
				table.insert(points, V.new(bay.x + x, 0, bay.z + z))
			end
		end
	end
	check(#points > 8, "there are walks to try")
	for _, from in points do
		for _, to in points do
			local at = from
			for _, point in Crew.route(room, from, to) do
				for i = 0, 20 do
					local p = at:Lerp(point, i / 20)
					check(math.abs(p.X - bay.x) >= half - 0.01 or math.abs(p.Z - bay.z) >= half - 0.01, "no walking over the pad")
				end
				at = point
			end
			check((at - to).Magnitude < 0.01, "the walk ends where asked")
		end
	end
end

Arcade.done("crew")
