-- Hired workers: their rules, their jobs on the floor, and walking round the pad.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local saves = require("./saves")

local V, CF = roblox.Vector3, roblox.CFrame
local server, shared, check, load = Arcade.server, Arcade.shared, Arcade.check, Arcade.load
local Economy = load("Economy")
local Rules = load("Rules")
local VoxelGrid = load("VoxelGrid")

local game = Arcade.start()
game.enter()
local players, player, toServer, find, goTo, coins = game.players, game.player, game.toServer, game.find, game.goTo, game.coins
local play, toyFolder, padPosition, rejoin = game.play, game.toyFolder, game.padPosition, game.rejoin

-- hired workers: rules -------------------------------------------------------
local Workers = load("Workers")
do
	local data = Rules.newData()
	data.coins = 1e7
	check(not Workers.buy(data, "cashier"), "Sol needs Uncommon toys first")
	check(not Workers.buy(data, "nobody"), "unknown worker")
	check(Workers.buy(data, "sweeper") and data.coins == 1e7 - 250, "Dot hired at the listed price")
	while Workers.buy(data, "sweeper") do
	end
	check(data.workers.sweeper == Workers.MaxLevel and Workers.cost("sweeper", Workers.MaxLevel) == nil, "levels stop")
	for _, info in Workers.List do
		for _, list in { info.speed, info.work, info.rate, info.power, info.reach } do
			check(#list == Workers.MaxLevel, info.id .. " has a value for every level")
		end
		for _, rate in info.rate or {} do
			check(rate < 1, info.id .. " never pays as well as your own hands")
		end
	end
	data.bagValue, data.bagVoxels = 100, 5
	check(Rules.sell(data, Economy, 0, 0.8) == 80 and data.bagValue < 1, "a cut is taken from the sale")
	local kept = Rules.sanitize({ workers = { sweeper = 99, gone = 2 }, resting = { sweeper = true, basher = 1 } }, Economy)
	check(kept.workers.sweeper == Workers.MaxLevel and kept.workers.gone == 2, "saved workers are kept and clamped")
	check(kept.resting.sweeper and not kept.resting.basher, "only real breaks are restored")
end

-- hired workers on the floor -------------------------------------------------
do
	play(1, true) -- the Stocker only fetches a toy that was won before
	rejoin(function(data)
		data.coins, data.tier, data.pad, data.stash, data.workers = 1e7, 3, nil, {}, {}
		data.toolLevels.hammer = #Economy.Weapon.cost
		-- a nearly full bag, so even a small toy is enough to fill it
		data.bagValue, data.bagVoxels = 10, Rules.stat(data, Economy, "bag") - 20
	end)
	for _, info in Workers.List do
		for _ = 1, Workers.MaxLevel do
			toServer:FireServer("hire", info.id)
			Mock.step(0.15)
		end
	end
	local stateRoot = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("WorkerState")
	local function states(): { any }
		local out = {}
		for _, room in stateRoot:GetChildren() do
			for _, bot in room:GetChildren() do
				table.insert(out, bot)
			end
		end
		return out
	end
	check(#states() == 4, "four workers are on the floor")
	local drawn = Mock.workspace:FindFirstChild("WorkerViews")
	check(#drawn:GetChildren() == 4, "the client draws all four")
	for _, model in drawn:GetChildren() do
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				check(d.Anchored == (d == model.PrimaryPart) and not d.CanCollide and not d.CanQuery, model.Name .. " parts stay out of the way")
			end
		end
	end

	for _, name in { "sweeper", "basher" } do
		check(drawn:FindFirstChild(name):FindFirstChild("Held"), name .. " carries a tool")
	end

	-- a worker's tag stays the same size on screen when the camera is right beside it
	local head = drawn:FindFirstChild("sweeper"):FindFirstChild("Head")
	local tag, camera = head:FindFirstChildOfClass("BillboardGui"), Mock.workspace.CurrentCamera
	local before = camera.CFrame
	camera.CFrame = CF.new(head.Position + V.new(0, 0, 3.5))
	Mock.step(0.05)
	check(tag.Size.X.Scale < 2.5, "a tag shrinks in studs up close, got " .. tag.Size.X.Scale)
	camera.CFrame = CF.new(head.Position + V.new(0, 0, 40))
	Mock.step(0.05)
	check(math.abs(tag.Size.X.Scale - 7) < 0.01, "and is full size from afar")
	camera.CFrame = before

	-- the player stands far from the pad and does nothing
	goTo(padPosition + V.new(200, 0, 0))
	local coinsBefore, loads, sawWork = coins(), 0, {}
	local had = false
	for _ = 1, 480 do
		Mock.step(0.25)
		local has = #toyFolder:GetChildren() == 1
		if has and not had then
			loads += 1
		end
		had = has
		for _, bot in states() do
			if bot:GetAttribute("Act") == "work" then
				sawWork[bot.Name] = true
			end
		end
	end
	check(sawWork.sweeper and sawWork.basher and sawWork.stocker and sawWork.cashier, "every worker did its job")
	check(loads == 1 and #toyFolder:GetChildren() == 1, "an idle player gets one toy, not a farm: " .. loads)
	check(coins() > coinsBefore, "Sol sold a full bag")
	local earned = coins() - coinsBefore
	-- about half of what hand play on Rare earns in these two minutes (design/economy_sim.py: 6000; crew: 2260)
	check(earned < Economy.Income[3] * 2, "a full crew at top level earns less than hand play, got " .. earned)

	-- Bo has stopped at the floor and left the finish to the player
	players.PlayerRemoving:Fire(player)
	Mock.step(0.5)
	local left = saves.record(42).Data
	check(#states() == 0, "workers leave with their owner")
	check(left.pad and left.pad.stocked, "the fetched toy is saved as fetched")
	local toy = Mock.run(shared:FindFirstChild("Toys"):FindFirstChild(left.pad.id))
	local grid = VoxelGrid.new(toy)
	check(left.pad.removed < grid.total - grid.coreTotal, "the Basher never finishes a toy")
	check(left.pad.removed >= (grid.total - grid.coreTotal) * 0.5, "the Basher did soften it")

	players.PlayerAdded:Fire(player)
	Mock.step(1)
	for _, model in Mock.workspace.Factories:GetChildren() do
		if model:GetAttribute("Owner") == 42 then
			plot = model
		end
	end
	toyFolder = find("Toy")
	padPosition = find("PadTop").Position
	check(#states() == 4, "hired workers come back")
	-- resting workers do nothing
	for _, info in Workers.List do
		toServer:FireServer("restWorker", info.id)
		Mock.step(0.15)
	end
	-- long enough to walk the length of the biggest room, from the stations to the counter
	Mock.step(40)
	for _, bot in states() do
		check(bot:GetAttribute("Act") == "rest", bot.Name .. " takes a break")
	end
	-- a fetched toy never blocks the claw
	local result = play(1, true)
	check(result.result.won and #toyFolder:GetChildren() == 1, "the claw replaces a fetched toy")
	-- a fetched toy never joins the queue
	for _, info in Workers.List do
		toServer:FireServer("restWorker", info.id)
		Mock.step(0.15)
	end
	rejoin(function(data)
		data.pad.stocked, data.stash = true, { { id = data.pad.id, mult = 1.25, removed = 0 } }
	end)
	toServer:FireServer("placeToy", game.last.state.stash[1].number)
	Mock.step(0.3)
	players.PlayerRemoving:Fire(player)
	Mock.step(0.5)
	check(#saves.record(42).Data.stash == 0 and saves.record(42).Data.pad.mult == 1.25, "a fetched toy goes back when another is chosen")
	players.PlayerAdded:Fire(player)
	Mock.step(1)
end

-- walking goes round the smash pad ------------------------------------------
do
	local Layout = load("MapLayout")
	local Crew = Mock.run(server:FindFirstChild("Crew"))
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
