-- lune run tests/traits         (from the game folder)
-- Toy traits and sizes: odds, looks on every shipped toy, scale limits, saves, and a real win on the mock engine.
local process = require("@lune/process")
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Mock = require("./mock")
local saves = require("./saves")

local root = if fs.isFile("default.project.json") then "." else ".."
local V, CF, Enum = roblox.Vector3, roblox.CFrame, roblox.Enum
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

math.randomseed(11)
local server, client, shared = Mock.loadProject(root)
local function load(name)
	return Mock.run(shared:FindFirstChild(name))
end
local Economy, Rules, VoxelGrid, Config, Traits =
	load("Economy"), load("Rules"), load("VoxelGrid"), load("Config"), Mock.require(shared:FindFirstChild("Traits"))

-- the lists match the numbers, and every material is real ----------------------
do
	local count = 0
	for _ in Economy.Traits do
		count += 1
	end
	check(count == #Traits.List, "every trait in Economy has a look")
	count = 0
	for _ in Economy.Sizes do
		count += 1
	end
	check(count == #Traits.Sizes, "every size in Economy has a scale")
	for i, trait in Traits.List do
		check(Enum.Material[trait.look.material], trait.id .. " material exists")
		check(not trait.look.dark or Enum.Material[trait.look.dark], trait.id .. " dark material exists")
		check(trait.look.ramp or trait.look.wave or trait.look.snow, trait.id .. " changes the toy")
		local look = trait.look
		check((look.reflect or 0) <= 0.2 and (not look.spark or look.spark.share <= 0.2),
			trait.id .. " glows gently enough to read the toy")
		local previous = Traits.List[i - 1]
		check(not previous or (trait.oneIn > previous.oneIn and trait.value > previous.value), trait.id .. ": rarer is worth more")
	end
end

-- odds shown are the odds rolled -------------------------------------------------
do
	local steps = 9000 * 4
	local traits, sizes = {}, {}
	for i = 0, steps - 1 do
		local roll = (i + 0.5) / steps
		local trait, size = Traits.roll(function()
			return roll
		end)
		traits[trait or ""] = (traits[trait or ""] or 0) + 1
		sizes[size or ""] = (sizes[size or ""] or 0) + 1
	end
	for _, trait in Traits.Always do
		check(math.abs(traits[trait.id] - steps / trait.oneIn) <= 1.01, trait.id .. " comes up as often as shown")
	end
	for _, size in Traits.Sizes do
		check(math.abs(sizes[size.id] - steps / size.oneIn) <= 1.01, size.id .. " comes up as often as shown")
	end
	-- a season's trait is one more way not to be plain
	local plain = if Mock.require(shared:FindFirstChild("Winter")).enabled then 0.85 else 0.9
	check(traits[""] > steps * plain and sizes[""] > steps * 0.8, "most toys stay plain")
end

-- winter's own trait ----------------------------------------------------------------
do
	local Winter = Mock.require(shared:FindFirstChild("Winter"))
	local was = Winter.enabled
	local function share(id: string): number
		local hits = 0
		for i = 0, 2999 do
			if Traits.roll(function()
				return (i + 0.5) / 3000
			end) == id then
				hits += 1
			end
		end
		return hits
	end
	Winter.enabled = false
	check(share("snowcapped") == 0 and share("wooden") > 0, "no snow out of season")
	check(Traits.get("snowcapped") ~= nil, "a saved snowy toy is still one in summer")
	Winter.enabled = true
	check(math.abs(share("snowcapped") - 100) <= 1, "snow comes up one time in thirty in winter")
	check(math.abs(share("wooden") - 3000 / 65) <= 1.01, "and takes nothing from the others")
	for i = 0, 999 do
		assert(Traits.sure(function()
			return (i + 0.5) / 1000
		end) ~= "snowcapped", "a sure trait is never the season's")
	end
	Winter.enabled = was

	local toy = Mock.run(shared:FindFirstChild("Toys"):FindFirstChild("sushi_sumo"))
	local plain, snowy = VoxelGrid.new(toy), VoxelGrid.new(Traits.dress(toy, "snowcapped"))
	check(Traits.dress(toy, "golden") == toy and Traits.dress(toy, nil) == toy, "only snow changes the toy")
	check(snowy.coreCount == plain.coreCount and snowy.count >= plain.count and snowy.count <= plain.count + 8,
		"snow keeps the Core and adds only a few icicles")
end

-- names, values and saved keys ---------------------------------------------------
check(Traits.title("Sushi Sumo", "galaxy", "huge") == "Huge Galaxy Sushi Sumo", "title puts size before trait")
check(Traits.title("Sushi Sumo", nil, nil) == "Sushi Sumo" and Traits.value(nil, nil) == 1, "plain toys are unchanged")
check(math.abs(Traits.value("golden", "huge") - Economy.Traits.golden.value * Economy.Sizes.huge.value) < 1e-9, "values multiply")
for _, pair in { { "galaxy", "huge" }, { "golden", nil }, { nil, "tiny" } } :: { any } do
	local trait, size = Traits.parseKey(Traits.key(pair[1], pair[2]))
	check(trait == pair[1] and size == pair[2], "key survives the round trip")
end
do
	local trait, size = Traits.best({ [":tiny"] = 9, ["golden:"] = 1, ["frozen:huge"] = 2, ["gone:"] = 1 })
	check(trait == "golden" and size == nil, "the shelf shows the most valuable find")
	check(Traits.best(nil) == nil and Traits.best({ ["gone:lost"] = 1 }) == nil, "unknown finds show the plain toy")
end

-- saves ----------------------------------------------------------------------------
do
	local data = Rules.newData()
	check(Rules.recordWin(data, "a", "galaxy:huge") and not Rules.recordWin(data, "a", nil), "only the first win is new")
	check(data.won.a == 2 and data.finds.a["galaxy:huge"] == 1, "finds are counted beside wins")
	data.pad = { id = "a", mult = 1.25, removed = 3, trait = "galaxy", size = "huge" }
	local again = Rules.sanitize(data, Economy)
	check(again.pad.trait == "galaxy" and again.pad.size == "huge" and again.finds.a["galaxy:huge"] == 1, "saves keep both")
	local old = Rules.sanitize({ won = { a = 1 }, pad = { id = "a", mult = 1, removed = 0 } }, Economy)
	check(old.pad.trait == nil and next(old.finds) == nil, "old saves load as plain toys")
	local bad = Rules.sanitize({ finds = { a = { x = "many", y = -1, ["new:"] = 2 }, b = 3 }, pad = { id = "a", trait = 7 } }, Economy)
	check(bad.finds.a["new:"] == 2 and bad.finds.a.x == nil and bad.finds.a.y == nil and bad.finds.b == nil, "bad finds are dropped, unknown ones kept")
	check(bad.pad.trait == nil, "a bad trait is dropped")
end

-- every look on every toy, and every size fits ----------------------------------------
local toyCount = 0
for _, module in shared:FindFirstChild("Toys"):GetChildren() do
	local toy = Mock.run(module)
	toyCount += 1
	local grid = VoxelGrid.new(toy)
	local boxes = grid:merge(grid:allKeys(), Config.MaxMergeEdge)
	for _, trait in Traits.List do
		local tones, ok = {}, true
		local worn = Traits.dress(toy, trait.id)
		local painted = if worn == toy then boxes else nil
		if not painted then
			local snowed = VoxelGrid.new(worn)
			painted = snowed:merge(snowed:allKeys(), Config.MaxMergeEdge)
		end
		for _, box in painted :: any do
			local entry = worn.palette[box.p]
			local paint = Traits.paint(trait.look, entry.color, entry.kind, (box.x + box.w / 2) / grid.gx,
				(box.y + box.h / 2) / grid.gy, (box.z + box.d / 2) / grid.gz, box.w * box.h * box.d)
			for _, c in paint.color do
				ok = ok and c >= 0 and c <= 255 and c % 1 == 0
			end
			tones[table.concat(paint.color, ",")] = true
		end
		local count = 0
		for _ in tones do
			count += 1
		end
		check(ok, `{trait.id} {toy.id} colors are valid`)
		check(count >= 4, `{trait.id} {toy.id} still has detail, {count} tones`)
	end
	local last = Traits.scale(toy.grid, Config.voxel(toy.grid), 1, Config.MaxToyWidth, Config.MaxToyHeight)
	check(last == Config.voxel(toy.grid), toy.id .. " plain size is unchanged")
	for _, size in Traits.Sizes do
		local scale = Traits.scale(toy.grid, Config.voxel(toy.grid), size.scale, Config.MaxToyWidth, Config.MaxToyHeight)
		check(math.max(toy.grid[1], toy.grid[3]) * scale <= Config.MaxToyWidth + 1e-6, `{size.id} {toy.id} fits the bay`)
		check(toy.grid[2] * scale <= Config.MaxToyHeight + 1e-6, `{size.id} {toy.id} fits under the ceiling`)
		check(if size.scale > 1 then scale > last else scale < last, `{size.id} {toy.id} looks its size`)
	end
end

-- win a Huge Golden toy for real ----------------------------------------------------------
Traits.roll = function()
	return "golden", "huge"
end
Mock.run(server)
local players = Mock.game:GetService("Players")
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 7
player.Name, player.DisplayName = "Tester", "Tester"
Mock.Instance.new("Backpack", player)
Mock.localPlayer = player
local character = Mock.Instance.new("Model", Mock.workspace)
local rootPart = Mock.Instance.new("Part", character)
rootPart.Name = "HumanoidRootPart"
local humanoid = Mock.Instance.new("Humanoid", character)
player.Character = character
saves.put(7, { Data = { version = Rules.VERSION, coins = 5, grabs = 1, starter = true, won = { biscuit_bot = 1 }, upgrades = { bag = 10 } }, MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
player.Parent = players
players.PlayerAdded:Fire(player)

local storage = Mock.game:GetService("ReplicatedStorage")
local toServer = storage:FindFirstChild("ToServer")
local last: any = {}
storage:FindFirstChild("ToClient").OnClientEvent:Connect(function(kind, payload)
	last[kind] = if kind == "state" then Mock.state else payload or true
end)
Mock.step(0.5)

local plot
for _, model in Mock.workspace.Factories:GetChildren() do
	if model:GetAttribute("Owner") == 7 then
		plot = model
	end
end
local function find(parent, name)
	for _, d in parent:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	return nil
end
local function goTo(position)
	rootPart.CFrame = CF.new(position + V.new(0, 2, 0))
end

-- the claw is played by its rules here; tests/claw.luau plays it through the screens
toServer:FireServer("ready")
Mock.step(0.2)
goTo(find(plot, "ClawMachine"):FindFirstChild("PromptPoint", true).Position)
-- no cards, so the claw stays over the toy it is dropped on
Mock.require(shared:FindFirstChild("Drift")).roll = function()
	return { { id = "none" } }
end
Mock.require(shared:FindFirstChild("Claw")).lit = function() -- and the light stays on the pick
	return 1
end
toServer:FireServer("play", 1)
Mock.step(0.3)
check(last.aim, "round starts")
local prize = last.pit.toys[1]
check(prize.trait == "golden" and prize.size == "huge", "the machine shows the roll")
toServer:FireServer("drop", { toy = 1, time = Mock.now })
Mock.step(0.3)
toServer:FireServer("settle")
Mock.step(0.1)
check(last.result and last.result.grade == "Mint", "round is won")
check(last.result.trait == "golden" and last.result.size == "huge", "the result carries the roll")
check(math.abs(last.result.mult - 1.25 * Traits.value("golden", "huge")) < 1e-6, "the result shows the full multiplier")
Mock.step(2)
toServer:FireServer("seen") -- the reveal is read: the arm takes it off the rail
Mock.step(5)

local toyFolder = plot:FindFirstChild("Toy")
local aura = find(toyFolder, "Aura")
check(aura and find(aura, "ParticleEmitter") and aura.Transparency == 1, "the toy on the pad has its aura")
local gold = find(toyFolder, "Plastic") or find(toyFolder, "Trim")
check(gold.Material == Enum.Material.Metal and math.abs(gold.Reflectance - (Traits.get("golden") :: any).look.reflect) < 1e-6, "the body is gold")
check(last.state.toy.trait == "golden" and last.state.toy.size == "huge", "the client is told")

-- the client animates the glow, and follows the player's effect settings when the build has them
do
	local module = client:FindFirstChild("Settings")
	local Settings = module and Mock.require(module)
	local Auras = Mock.require(client:FindFirstChild("Auras"))
	local Highlighter = Mock.require(client:FindFirstChild("Highlighter"))
	local emitter = find(aura, "ParticleEmitter")
	local rate = emitter.Rate
	Auras.update()
	check(Highlighter.stats().lights > 0 and find(toyFolder, "Highlight") == nil, "a trait asks for the shared outline, not one of its own")
	if Settings then
		check(emitter.Rate == rate * Settings.get("particles"), "particles follow the setting")
		Settings.set("particles", 0)
		Mock.now += 0.3
		Auras.update()
		check(emitter.Rate == 0, "particles can be turned off")
		Settings.set("particles", 1)
	else
		check(emitter.Rate == rate, "particles run at full strength without settings")
	end
end

-- rejoin half way: the roll survives
local pad = find(plot, "PadTop").Position
goTo(pad + V.new(0, 0, 9))
local hammer = player:FindFirstChildOfClass("Backpack"):FindFirstChild("Hammer") or character:FindFirstChild("Hammer")
if not hammer then
	-- tools are handed out on spawning, which this test skips
	hammer = Mock.run(server:FindFirstChild("ToolView")).new(load("Tools").List[1])
end
hammer.Parent = character
local tall = aura.Size.Y
local function swing()
	goTo(pad + V.new(0, 0, 9))
	toServer:FireServer("swing", { tool = "hammer", aim = pad + V.new(0, 20, 0) })
	Mock.step(0.6)
end
toServer:FireServer("seen") -- the reveal is over; no client is here to say so
Mock.step(0.2)
for _ = 1, 3 do
	swing()
end
check(aura.Size.Y < tall, "the aura shrinks with the toy")
players.PlayerRemoving:Fire(player)
Mock.step(0.3)
local save = saves.record(7).Data
check(save.pad.trait == "golden" and save.pad.size == "huge" and save.pad.removed > 0, "the roll is saved with the toy")
local finds = 0
for _, found in save.finds do
	finds += found["golden:huge"] or 0
end
check(finds == 1, "the find is saved")
players.PlayerAdded:Fire(player)
Mock.step(0.5)
check(find(toyFolder, "Aura"), "the roll is back after rejoining")

-- smash it all and sell: 40 coins x the Mint grade x the roll, plus the first-win bonuses
local before = save.coins
local Loose = Mock.require(server:FindFirstChild("Loose"))
for _ = 1, 60 do
	if #toyFolder:GetChildren() == 0 then
		break
	end
	swing()
	for _, piece in Loose.list(player) do
		check(math.max(piece.size.X, piece.size.Y, piece.size.Z) <= Config.Debris.MaxEdge + 1e-4, "debris stays small")
	end
end
check(#toyFolder:GetChildren() == 0, "the toy can be finished")
for _ = 1, 20 do
	Mock.step(1) -- the last ones land
	for _, piece in table.clone(Loose.list(player)) do
		goTo(piece.position + V.new(0, 1, 0))
		Mock.step(0.15)
	end
	local sell = find(plot, "SellPoint")
	goTo(sell.Position)
	sell:FindFirstChild("Sell").Triggered:Fire(player)
	Mock.step(0.3)
end
local earned = last.state.coins - before
local expected = Economy.ToyTiers[1].value * 1.25 * Traits.value("golden", "huge")
	* (1 + Economy.CoreShare * (Economy.CoreBonus - 1)) -- the Core's bonus
check(earned >= expected - 2 and earned <= expected * 1.02 + 2, `a Mint Huge Golden toy pays about {expected}, got {earned}`)
check(humanoid.Health == 100, "nobody was hurt")

for _, warning in Mock.warnings do
	print("warning: " .. warning)
end
print(`OK: {passed} trait checks passed on {toyCount} toys`)
process.exit(0)
