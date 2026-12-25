-- Every tool: locked until bought, then each one breaks the toy. Split over tests/arsenal_*.luau,
-- which run at once, because one suite for all of them took minutes.
--   require("./arsenal")(part, of)   -- tries every `of`th tool, starting at `part`; part 1 also buys them all
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local saves = require("./saves")

local V = roblox.Vector3
local server, check, load = Arcade.server, Arcade.check, Arcade.load

return function(part: number, of: number)
	local Economy = load("Economy")
	local Config = load("Config")

	local game = Arcade.start()
	local players, player, backpack, character, humanoid = game.players, game.player, game.backpack, game.character, game.humanoid
	local toServer, goTo, coins, play = game.toServer, game.goTo, game.coins, game.play
	local collectAll, toyFolder, padPosition, rejoin = game.collectAll, game.toyFolder, game.padPosition, game.rejoin
	game.buttonNamed("^ PLAY$").Activated:Fire()
	Mock.step(0.4)

	local Tools = load("Tools")
	local function voxelsShown(): number
		local n = 0
		for _, d in toyFolder:GetDescendants() do
			-- the toy's face and mood bubble are looks, not voxels
			if d:IsA("BasePart") and d.Name ~= "Eye" and d.Name ~= "Bubble" then
				n += d.Size.X * d.Size.Y * d.Size.Z
			end
		end
		return n
	end
	local function use(id: string)
		toServer:FireServer("swing", { tool = id, aim = padPosition + V.new(0, 3, 0) })
	end

	if part == 1 then
		goTo(padPosition + V.new(0, 0, 9))
		Mock.step(2) -- a new player's toy is still dropping in, and its size is not exact until it lands
		local whole = voxelsShown()
		use("nuke")
		Mock.step(4)
		check(voxelsShown() == whole, "a locked tool does nothing")
		toServer:FireServer("buyTool", "nuke")
		Mock.step(0.3)
		check(not backpack:FindFirstChild("Mini Nuke") and not character:FindFirstChild("Mini Nuke"), "cannot buy a tool without coins")

		-- rejoin with a rich save that owns nothing yet, then buy every tool
		rejoin(function(data)
			data.coins = 100000000
		end)
		for _, tool in Tools.List do
			if tool.cost > 0 then
				local before = coins()
				toServer:FireServer("buyTool", tool.id)
				Mock.step(0.3)
				check(before - coins() == tool.cost, tool.id .. " charged once")
				check(character:FindFirstChild(tool.name), tool.id .. " is put in the player's hand")
			end
		end

		-- every tool owned: both tool rewards are waiting, and each pays once
		do
			local before = coins()
			for _ = 1, 2 do
				toServer:FireServer("claim", "tools:half")
				Mock.step(0.3)
				toServer:FireServer("claim", "tools:full")
				Mock.step(0.3)
			end
			check(coins() - before == Economy.CodexRewards.tools[1] + Economy.CodexRewards.tools[2], "tool rewards pay once")
			players.PlayerRemoving:Fire(player)
			Mock.step(0.5)
			check(saves.record(42).Data.claimed["tools:full"], "claimed rewards are saved")
			players.PlayerAdded:Fire(player)
			Mock.step(1)
			local again = coins()
			toServer:FireServer("claim", "tools:full")
			Mock.step(0.3)
			check(coins() == again, "a claimed reward stays claimed after rejoining")
		end
	else
		-- part 1 checks the buying; here they are already owned
		rejoin(function(data)
			data.coins = 100000000
			for _, tool in Tools.List do
				data.tools[tool.id] = true
			end
		end)
	end

	-- A frenzy clears cooldowns, and whether one starts during a tool's own hits depends on which toys were
	-- drawn before it. None here: the frenzy has a suite of its own.
	Mock.step(Config.Frenzy.Seconds)
	local served = Mock.require(Arcade.shared:FindFirstChild("Config")) -- the copy the server reads
	local full = served.Frenzy.Full
	served.Frenzy.Full = math.huge
	for i, tool in Tools.List do
		if i % of ~= part % of then
			continue
		end
		-- a tool that keeps biting is timed from an empty smash meter: a frenzy started by the tools before it
		-- would shorten its cooldown under the check below
		if tool.bites then
			rejoin()
		end
		-- a fresh, whole toy for each tool
		if #toyFolder:GetChildren() == 0 then
			play(1, true)
		end
		collectAll()
		humanoid:UnequipTools()
		if not tool.bare then
			humanoid:EquipTool(backpack:FindFirstChild(tool.name))
		end
		goTo(padPosition + V.new(0, 0, 9))
		Mock.step(1.2)
		local before = voxelsShown()
		use(tool.id)
		if tool.delay > 0 then
			Mock.step(0.1)
			check(voxelsShown() == before, tool.id .. " waits for its delay")
		end
		Mock.step(tool.delay + load("AttackPose").get(tool.id).hit + 0.3)
		check(voxelsShown() < before, tool.id .. " breaks the toy")
		if tool.bites and #toyFolder:GetChildren() > 0 then
			local first = voxelsShown()
			Mock.step(tool.bites * tool.biteGap)
			check(voxelsShown() < first, tool.id .. " keeps biting on its own")
		end
		check(Mock.require(server:FindFirstChild("Loose")).count(player) <= Config.Debris.MaxPerPlayer + 1, tool.id .. " stays within the debris budget")
		if tool.cooldown > 0 and #toyFolder:GetChildren() > 0 then
			local after = voxelsShown()
			use(tool.id)
			Mock.step(tool.delay + 0.3)
			check(voxelsShown() == after, tool.id .. " respects its cooldown")
		end
	end

	served.Frenzy.Full = full

	Arcade.done(`arsenal (part {part} of {of})`)
end
