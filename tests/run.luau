-- lune run tests/run            (from the game folder)
local process = require("@lune/process")
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local ClawPlayer = require("./claw_player")
local Mock = require("./mock")

local root = if fs.isFile("default.project.json") then "." else ".."
local V, CF = roblox.Vector3, roblox.CFrame
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

math.randomseed(7)
local server, client, shared = Mock.loadProject(root)
local function load(name)
	return Mock.run(shared:FindFirstChild(name))
end
local Economy, Rules, VoxelGrid, Config = load("Economy"), load("Rules"), load("VoxelGrid"), load("Config")

-- pure rules ----------------------------------------------------------------
do
	local data = Rules.newData()
	check(Rules.judge(0.02, 0.06, 0.15) == "Perfect", "perfect window")
	check(Rules.judge(-0.1, 0.06, 0.15) == "Good", "good window")
	check(Rules.judge(0.3, 0.06, 0.15) == "Miss" and Rules.judge(nil, 0.06, 0.15) == "Miss", "miss")
	check(Rules.grade(Economy, { "Perfect", "Perfect", "Perfect" }) == "Mint", "mint")
	check(Rules.grade(Economy, { "Perfect", "Good", "Good" }) == "Clean", "clean")
	check(Rules.grade(Economy, { "Miss", "Miss", "Miss" }) == "Win", "a grab never loses the toy")
	check(Rules.playCost(1000, Economy, 2) == Economy.ToyTiers[2].playCost, "a play costs coins")
	check(Rules.playCost(Economy.ToyTiers[1].playCost - 1, Economy, 1) == 0, "a broke player's Common play is free")
	check(Rules.playCost(0, Economy, 2) == Economy.ToyTiers[2].playCost, "only Common is ever free")
	check(not Rules.buy(data, Economy, "claw"), "cannot buy without coins")
	data.coins = 1e7
	while Rules.buy(data, Economy, "claw") do
	end
	check(data.upgrades.claw == #Economy.Upgrades.claw.cost, "the claw caps at max level")
	for _ = 1, 3 do
		check(Rules.upgradeClaw(data, Economy), "the claw machine takes its next step")
	end
	check(data.tier == 2 and data.clawStage == 1, "two stages, then tier 2")
	data.bagValue, data.bagVoxels = 10.7, 5
	check(Rules.sell(data, Economy) == 10 and data.bagVoxels == 0, "sell floors and empties")
	local shelf = { a = { rarity = "Common" }, b = { rarity = "Legendary" } }
	data.won = { a = 3, b = 1, gone = 2 }
	local bonus = Rules.toyBonus(data, Economy, shelf)
	check(math.abs(bonus - 0.025) < 1e-9, "toy bonus counts each known toy once")
	data.upgrades.buyer = 0
	data.bagValue, data.bagVoxels = 100, 5
	check(Rules.sell(data, Economy, bonus) == 102, "toy bonus raises the sale")
	local bad = Rules.sanitize({ coins = -5, tier = 99, upgrades = { claw = "x", bag = 500 }, pad = { id = 3 } }, Economy)
	check(bad.coins == 0 and bad.tier == 7 and bad.upgrades.claw == 0 and bad.upgrades.bag == 10 and bad.pad == nil, "sanitize")
end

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

-- card sheets ---------------------------------------------------------------
do
	local cards, traits = load("CardPicture"), load("Traits")
	check(#cards.Names == #traits.List + #traits.Sizes, "every trait and size has a card")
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
	-- every name the code asks for by hand
	for _, folder in { client, server } do
		for _, script in folder:GetDescendants() do
			local source = Mock.source(script)
			for _, pattern in { 'icon = "(%l[%w_]*)"', 'Icons%.new%("([%w_]+)"', 'Icons%.ready%("([%w_]+)"', 'Build%.icon%([^\n]-"([%w_]+)"%)' } do
				for name in string.gmatch(source or "", pattern) do
					check(sheet.Icons[name], `{script.Name} uses the icon {name}`)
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

-- the title screen's camera tour ----------------------------------------------
do
	local Tour, Layout, Rooms = load("Tour"), load("MapLayout"), load("Rooms")
	for room = 1, #Layout.rooms do
		for level = 0, Rooms.MAX do
			local lot = Layout.rooms[room]
			local origin = CF.new(lot.x, 0, lot.z) * CF.Angles(0, math.rad(lot.yaw), 0)
			local half, back, front = Rooms.bounds(level)
			for _, spot in Tour.spots(room, level) do
				for _, at in { spot.from.Position, spot.to.Position } do
					local own = origin:PointToObjectSpace(at)
					local inRoom = math.abs(own.X) < half - 2 and own.Z > back + 2 and own.Z < front - 2
					local inHall = math.abs(at.Z) < Layout.hall.concourseHalfWidth - 2 and math.abs(at.X) < Layout.hall.maxX - 2
					check(inRoom or inHall, `{spot.name} camera stays indoors (room {room}, level {level})`)
					check(at.Y > 4 and at.Y < Layout.wall.height - 3, spot.name .. " camera is between floor and roof")
					-- never inside a machine or shop of the hall
					for _, thing in Layout.hallItems do
						check(math.abs(at.X - thing.x) > thing.w / 2 + 1 or math.abs(at.Z - thing.z) > thing.d / 2 + 1,
							`{spot.name} camera is clear of {thing.id}`)
					end
				end
			end
		end
	end
end

-- settings ------------------------------------------------------------------
do
	local Settings = load("Settings")
	local kept = Rules.sanitize({ settings = { sound = 0.25, shake = 7, later = 3, [1] = 1, glow = "off" } }, Economy).settings
	check(kept.sound == 0.25 and kept.later == 3 and not kept.shake and not kept.glow and not kept[1], "settings sanitize")
	for _, setting in Settings.List do
		check(Settings.valid(setting.id, setting.default), setting.id .. " default is one of its choices")
	end
end

-- the collection book -------------------------------------------------------
do
	local Codex = load("Codex")
	local Tools = load("Tools")
	local Catalog = Mock.run(shared:FindFirstChild("Models"):FindFirstChild("Catalog"))
	local toys = {}
	for _, module in shared:FindFirstChild("Toys"):GetChildren() do
		table.insert(toys, Mock.run(module))
	end
	local sets = Codex.build(Economy, toys, Tools.List, Catalog.List)
	local ids, listed = {}, 0
	for _, set in sets do
		check(#set.entries > 0, set.id .. " has entries")
		if set.category == "toys" then
			listed += #set.entries
		end
		for _, milestone in set.milestones do
			check(not ids[milestone.id], milestone.id .. " is used once")
			ids[milestone.id] = true
			check(milestone.coins > 0 and milestone.need >= 1 and milestone.need <= #set.entries, milestone.id .. " can be reached")
		end
	end
	check(listed == #toys, "every toy is in exactly one set")

	local progress = { won = {}, tools = {}, seen = {}, claimed = {} }
	check(Codex.waiting(progress, sets) == 0, "a new player has nothing to claim")
	check(Codex.has(progress, "tools", "hammer"), "the hammer counts from the start")
	local first = Codex.next(progress, sets, 1)
	check(first and first.missing > 0 and first.set.tier == 1, "the next reward is one the player can work on")
	local common = sets[1]
	check(common.id == "toys:Common", "sets follow the rarity ladder")
	local half = common.milestones[1]
	for i = 1, half.need - 1 do
		progress.won[common.entries[i].id] = 2
	end
	check(Codex.claim(progress, sets, half.id) == nil, "cannot claim one short")
	progress.won[common.entries[half.need].id] = 1
	check(Codex.waiting(progress, sets) == 1, "half a set is ready")
	local nextUp = Codex.next(progress, sets, 1)
	check(nextUp and nextUp.missing == 0 and nextUp.milestone.id == half.id, "a waiting reward is shown first")
	check(Codex.claim(progress, sets, half.id) == half.coins, "claim pays")
	check(Codex.claim(progress, sets, half.id) == nil, "a reward pays once")
	check(Codex.claim(progress, sets, "toys:Common:nope") == nil, "unknown reward pays nothing")

	for _, set in sets do
		for _, entry in set.entries do
			progress.won[entry.id], progress.tools[entry.id], progress.seen[entry.id] = 1, true, true
		end
		for _, milestone in set.milestones do
			progress.claimed[milestone.id] = true
		end
	end
	check(Codex.next(progress, sets, 7) == nil, "nothing left once everything is collected")
end

-- voxel grid on every shipped toy ------------------------------------------
local toyCount = 0
for _, module in shared:FindFirstChild("Toys"):GetChildren() do
	local toy = Mock.run(module)
	toyCount += 1
	local grid = VoxelGrid.new(toy)
	check(#grid:floating() == 0, toy.id .. " is one connected body")
	local seen, total = {}, 0
	for _, box in grid:merge(grid:allKeys(), Config.MaxMergeEdge) do
		for _, key in box.keys do
			check(not seen[key], toy.id .. " merge overlaps")
			seen[key] = true
			total += 1
		end
	end
	check(total == grid.total, toy.id .. " merge covers every voxel")
	local removed = grid:remove(grid:nearest(0, 0, 0, 60))
	local pieces, voxels = VoxelGrid.chunk(removed, 10), 0
	for _, piece in pieces do
		voxels += piece.voxels
	end
	check(#pieces <= 10 and voxels == #removed, toy.id .. " chunking keeps every voxel")
end

-- characters and conversations ---------------------------------------------
do
	local Cast, Dialogue = load("Cast"), load("Dialogue")
	local rich = { name = "T", coins = 0, bag = 50, voxels = 9, won = 3, toys = 50, bonus = 1 }
	local poor = { name = "T", coins = 0, bag = 0, voxels = 0, won = 0, toys = 50, bonus = 0 }
	local faces = { lime = true, cyan = true, yellow = true, orange = true, violet = true, grey = true }
	local IconSheet, Shots = load("IconSheet"), load("TalkShot").List
	for id, info in Cast.List do
		local floor = CF.new(10, 0, 4)
		local model = Cast.build(id, nil, floor)
		check(model.PrimaryPart and model.PrimaryPart.Anchored and model.PrimaryPart.Position.Y == 3, id .. " stands on the floor")
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				check(not d.CanQuery and not d.CanCollide, id .. " never blocks aim or movement")
				check(d == model.PrimaryPart or not d.Anchored, id .. " moves as one with its root")
				check(d.Position.Y - d.Size.Y / 2 > -0.1, id .. " keeps above the floor: " .. d.Name)
			end
		end
		if info.role ~= "worker" then
			check(Dialogue.Trees[id], id .. " has something to say")
		end
	end
	for id, tree in Dialogue.Trees do
		check(Cast.List[id] and tree.hello, id .. " is a character with a greeting")
		local reached = { hello = true }
		for nodeId in tree do
			for _, context in { rich, poor } do
				local text, choices = Dialogue.view(id, nodeId, context)
				local plain = text and Dialogue.plain(text) or ""
				check(#plain > 0, `{id}.{nodeId} says something`)
				check(#plain <= Dialogue.MaxText, `{id}.{nodeId} fits two lines, not {#plain} letters`)
				check(not plain:find("*", 1, true), `{id}.{nodeId} closes its stars`)
				check(Shots[Dialogue.shot(id, nodeId)], `{id}.{nodeId} has a camera angle`)
				check(#choices >= 1 and #choices <= 3, `{id}.{nodeId} offers 1 to 3 answers, not {#choices}`)
				for _, choice in choices do
					check(IconSheet.Icons[choice.icon], `{id}.{nodeId} has an icon for "{choice.label}"`)
					check(not choice.face or faces[choice.face], `{id}.{nodeId} has a color for "{choice.label}"`)
					check(#choice.label <= Dialogue.MaxLabel, `"{choice.label}" fits its button`)
					check(not choice.to or tree[choice.to], `{id}.{nodeId} leads somewhere real`)
					if choice.to then
						reached[choice.to] = true
					end
				end
			end
		end
		for nodeId in tree do
			check(reached[nodeId], `{id}.{nodeId} can be reached`)
		end
	end
end

-- every tool's cut, on every shipped toy ------------------------------------
do
	local Cuts, Tools = load("Cuts"), load("Tools")
	local function random(n: number): number
		return math.random(n)
	end
	for _, tool in Tools.List do
		check(Cuts.Patterns[tool.cut or "ball"], tool.id .. " names a cut that exists")
	end
	for _, module in shared:FindFirstChild("Toys"):GetChildren() do
		local toy = Mock.run(module)
		local grid = VoxelGrid.new(toy)
		local aim = { x = grid.gx / 2, y = grid.gy / 2, z = 0, fromX = grid.gx / 2, fromZ = -20 }
		for cut in Cuts.Patterns do
			local keys = Cuts.pick(grid, cut, aim, 40, { 1, 1, 1 }, random)
			local seen, distinct = {}, true
			for _, key in keys do
				distinct = distinct and not seen[key] and grid.cells[key] ~= nil and not grid.cells[key].core
				seen[key] = true
			end
			check(distinct and #keys == math.min(40, grid.count - grid.coreCount), `{toy.id} {cut} takes what it should`)
		end
	end
	-- on a solid block, each cut leaves its own shape
	local block = VoxelGrid.new({
		id = "block", name = "Block", rarity = "Common", grid = { 9, 9, 9 },
		palette = { { color = { 1, 1, 1 }, kind = "Plastic" } }, blocks = { { 0, 0, 0, 9, 9, 9, 1 } },
	})
	local aim = { x = 4.5, y = 4.5, z = 0, fromX = 4.5, fromZ = -20 }
	local function spread(cut: string, n: number)
		local low, high = { 9, 9, 9 }, { 0, 0, 0 }
		for _, key in Cuts.pick(block, cut, aim, n, { 1, 1, 1 }, random) do
			local v = block.cells[key]
			for i, value in { v.x, v.y, v.z } do
				low[i], high[i] = math.min(low[i], value), math.max(high[i], value)
			end
		end
		return low, high
	end
	local low, high = spread("tunnel", 9)
	check(high[1] - low[1] <= 1 and high[2] - low[2] <= 1 and high[3] == 8, "tunnel goes right through")
	low, high = spread("layer", 81)
	check(low[2] == 4 and high[2] == 4, "layer is one level slice")
	low, high = spread("crush", 40)
	check(low[2] >= 6 and high[2] == 8, "crush flattens from the top")
	low, high = spread("pair", 20)
	check(low[3] == 0 and high[3] == 8, "pair bites both sides")
	low, high = spread("scatter", 35)
	check(high[1] - low[1] >= 4, "scatter is spread out")
end

-- reactions and the smash meter -----------------------------------------------
do
	local Reactions, Frenzy = load("Reactions"), load("Frenzy")
	check(Reactions.mood(1) == "happy" and Reactions.mood(0.4) == "scared" and Reactions.mood(0.1) == "panic", "moods")
	local withEyes = 0
	for _, module in shared:FindFirstChild("Toys"):GetChildren() do
		local toy = Mock.run(module)
		local grid = VoxelGrid.new(toy)
		local eyes = Reactions.eyes(grid, toy.palette)
		if eyes then
			withEyes += 1
			check(#eyes.keys == 12 and eyes.x < eyes.mirror, toy.id .. " has two whole eyes")
			for _, key in eyes.keys do
				check(grid.cells[key] ~= nil, toy.id .. " eyes are voxels of the toy")
			end
		end
	end
	check(withEyes >= 20, "the shared face is found on most toys that use it, got " .. withEyes)

	local rules, state = Config.Frenzy, Frenzy.new()
	check(not Frenzy.add(state, rules, 5, 10) and state.meter == rules.MaxPerHit, "one blast cannot fill the meter")
	Frenzy.add(state, rules, 5, 10)
	check(Frenzy.add(state, rules, 5, 10), "a full meter starts a frenzy")
	check(state.meter == 0 and Frenzy.left(state, 10) == rules.Seconds, "the frenzy lasts its seconds")
	check(not Frenzy.add(state, rules, 5, 12) and state.meter == 0, "nothing fills during a frenzy")
	check(Frenzy.left(state, 30) == 0, "the frenzy ends")
end

-- every catalogued model ---------------------------------------------------
local models = shared:FindFirstChild("Models")
local Catalog = Mock.run(models:FindFirstChild("Catalog"))
local Rarity = load("Rarity")
do
	local ids = {}
	for _, entry in Catalog.List do
		check(not ids[entry.id], entry.id .. " is listed once")
		ids[entry.id] = true
		check(#entry.parts > 0 and #entry.parts <= (if entry.kind == "clawstage" then 480 else 400), entry.id .. " part count")
		for _, part in entry.parts do
			check(part.size[1] > 0 and part.size[2] > 0 and part.size[3] > 0, entry.id .. " has a flat part")
		end
	end
	for _, rarity in Rarity.Order do
		check(#Catalog.vending(rarity) >= 1, rarity .. " has a vending machine")
		for _, entry in Catalog.vending(rarity) do
			-- fits the 12 x 8 x 18 stud bay the rooms reserve for it
			for _, part in entry.parts do
				local rot = part.rot or { 0, 0, 0 }
				local turn = CF.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
				local r, u, l = turn.RightVector, turn.UpVector, turn.LookVector
				local s = part.size
				local half = {
					(math.abs(r.X) * s[1] + math.abs(u.X) * s[2] + math.abs(l.X) * s[3]) / 2,
					(math.abs(r.Y) * s[1] + math.abs(u.Y) * s[2] + math.abs(l.Y) * s[3]) / 2,
					(math.abs(r.Z) * s[1] + math.abs(u.Z) * s[2] + math.abs(l.Z) * s[3]) / 2,
				}
				-- cylinders and balls are round, so their box corners stick out less
				local p = part.pos
				check(
					math.abs(p[1]) + half[1] <= 6.3 and p[2] - half[2] >= -0.35 and p[2] + half[2] <= 18
						and math.abs(p[3]) + half[3] <= 4.2,
					`{entry.id}: {part.name} at {p[1]}, {p[2]}, {p[3]} leaves the bay`
				)
			end
		end
	end
end

-- end to end ------------------------------------------------------------------
local saves = require("./saves")
saves.rules(check, Rules, Economy)

-- prices are checked on plain toys here; tests/traits.luau covers traits and sizes
Mock.require(shared:FindFirstChild("Traits")).roll = function()
	return nil, nil
end
Mock.run(server)
local players = Mock.game:GetService("Players")
local player = Mock.Instance.new("Player")
player.Name = "Tester"
rawget(player, "_props").UserId = 42
player.DisplayName = "Tester"
local gui = Mock.Instance.new("PlayerGui", player)
local backpack = Mock.Instance.new("Backpack", player)
Mock.localPlayer = player
rawget(players, "_props").LocalPlayer = player
Mock.mouse = { Hit = CF.new() }

local character = Mock.Instance.new("Model", Mock.workspace)
local rootPart = Mock.Instance.new("Part", character)
rootPart.Name = "HumanoidRootPart"
Mock.Instance.new("Attachment", rootPart).Name = "RootAttachment"
local humanoid = Mock.Instance.new("Humanoid", character)
player.Character = character

player.Parent = players
players.PlayerAdded:Fire(player)
Mock.run(client)
Mock.step(1)

local plot
for _, model in Mock.workspace.Factories:GetChildren() do
	if model:GetAttribute("Owner") == 42 then
		plot = model
	end
end
check(plot, "player was given a plot")
check(character:FindFirstChild("Hammer") or backpack:FindFirstChild("Hammer"), "player has a hammer")

local function find(name)
	for _, d in plot:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	error("no " .. name)
end
local function goTo(position)
	rootPart.CFrame = CF.new(position + V.new(0, 2, 0))
end
local function texts(): string
	local out = {}
	for _, d in gui:GetDescendants() do
		if d.ClassName == "TextLabel" or d.ClassName == "TextButton" then
			table.insert(out, d.Text)
		end
	end
	return table.concat(out, " | ")
end
-- arcade buttons keep their words in a label inside them
local function words(button): string
	local out = { button.Text }
	for _, d in button:GetDescendants() do
		if d.ClassName == "TextLabel" then
			table.insert(out, d.Text)
		end
	end
	return table.concat(out, " ")
end
local function findButton(pattern)
	for _, d in gui:GetDescendants() do
		-- a screen that is animating shut has its buttons switched off
		if d.ClassName == "TextButton" and d.Interactable ~= false and string.find(words(d), pattern) then
			return d
		end
	end
	return nil
end
local function buttonNamed(pattern)
	return findButton(pattern) or error("no button " .. pattern .. " in: " .. texts())
end
local function click(name: string)
	for _, d in gui:GetDescendants() do
		if d.ClassName == "TextButton" and d.Name == name then
			d.Activated:Fire()
			return
		end
	end
	error("no button named " .. name)
end
local function shadowed(): boolean
	for _, d in gui:GetDescendants() do
		if d.ClassName == "UIShadow" then
			return true
		end
	end
	return false
end
local function shownCoins(): number
	Mock.step(0.6) -- coins roll up to their new value
	for _, d in gui:GetDescendants() do
		if d.Name == "Coins" then
			for _, label in d:GetDescendants() do
				if label.ClassName == "TextLabel" then
					return tonumber((label.Text:gsub("[^%d]", ""))) :: number
				end
			end
		end
	end
	error("no coin label")
end

-- the title screen comes up first, and PLAY closes it
check(buttonNamed("^ PLAY$"), "main menu shows on joining")
check(Mock.workspace.CurrentCamera.CameraType == roblox.Enum.CameraType.Scriptable, "the camera tour runs behind the title")
check(humanoid.WalkSpeed == 0, "the player stands still during the tour")
buttonNamed("^ PLAY$").Activated:Fire()
check(not findButton("^ PLAY$"), "a closing screen stops answering at once")
Mock.step(0.4)
check(not string.find(texts(), "NOW SHOWING", 1, true), "PLAY closes the main menu")
check(Mock.workspace.CurrentCamera.CameraType == roblox.Enum.CameraType.Custom, "PLAY gives the camera back")
check(humanoid.WalkSpeed == 16, "PLAY lets the player walk")
local remote = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToClient")
local last = {}
remote.OnClientEvent:Connect(function(kind, payload)
	last[kind] = payload or true
end)

local clawPlayer = ClawPlayer.new(player, plot)
local function play(tier: number, skill: boolean)
	last = {}
	last.result = clawPlayer:play(tier, skill)
	return last
end

local toyFolder = find("Toy")
local padPosition = find("PadTop").Position
local function smashAll()
	goTo(padPosition + V.new(0, 0, 9))
	for _ = 1, 400 do
		if #toyFolder:GetChildren() == 0 then
			return
		end
		Mock.mouse.Hit = CF.new(padPosition + V.new(math.random(-3, 3), math.random(1, 6), math.random(-3, 3)))
		local tool = character:FindFirstChild("Hammer")
		check(tool, "hammer is equipped")
		tool.Activated:Fire()
		tool.Deactivated:Fire()
		goTo(padPosition + V.new(0, 0, 9))
		Mock.step(0.6)
		check(#find("Loose"):GetChildren() <= Config.Debris.MaxPerPlayer + 1, "loose pieces stay within budget")
		if #toyFolder:GetChildren() > 0 then
			local hits: string? = nil
			for _, d in gui:GetDescendants() do
				hits = if d.Name == "HitsLeft" then d.Text else hits
			end
			check(hits and string.match(hits, "^%d+%+?$"), `the health bar counts the hits left after one, got {hits}`)
		end
	end
	error("toy never finished")
end
local function collectAll()
	local loose = plot:FindFirstChild("Loose")
	for _ = 1, 30 do
		for _, piece in loose:GetChildren() do
			goTo(piece.Position - V.new(0, 2, 0))
			Mock.step(0.15)
		end
		if #loose:GetChildren() == 0 then
			break
		end
		local sellPoint = find("SellPoint")
		goTo(sellPoint.Position)
		sellPoint:FindFirstChild("Sell").Triggered:Fire(player)
		Mock.step(0.3)
	end
	check(#loose:GetChildren() == 0, "every piece could be collected")
	local sellPoint = find("SellPoint")
	goTo(sellPoint.Position)
	sellPoint:FindFirstChild("Sell").Triggered:Fire(player)
	Mock.step(2) -- long enough for the coins to fly into the counter
end
local coins = shownCoins

-- a new player has one free toy to smash before ever using the claw
do
	local view = Mock.workspace.CurrentCamera.CFrame
	local toToy = (find("PadTop").Position - view.Position) * V.new(1, 0, 1)
	check((view.LookVector * V.new(1, 0, 1)).Unit:Dot(toToy.Unit) > 0.95, "the camera faces the starter toy")
end
check(#toyFolder:GetChildren() == 1, "a starter toy is waiting on the pad")
smashAll()
collectAll()
local starter = coins()
check(starter >= Economy.ToyTiers[1].value - 1 and starter <= Economy.ToyTiers[1].value + 1, "starter toy pays its value, got " .. starter)

local fee = Economy.ToyTiers[1].playCost
local first = play(1, false)
check(first.state.toy.power > 0, "the toy on the pad carries its breaking power")
check(first.result.grade == "Win", "a grab wins even with no presses, got " .. first.result.grade)
check(coins() == starter - fee, "a play costs coins")
check(#toyFolder:GetChildren() == 1, "a toy is on the pad")
check(first.result.won == 1 and first.result.bonus > 0, "first win announces the bonus")

smashAll()
collectAll()
local earned = coins()
-- a first Common toy is worth its tier value at x1.0, plus the bonus of the toy just won
local paid = earned - starter + fee
check(paid >= Economy.ToyTiers[1].value - 1 and paid <= Economy.ToyTiers[1].value * 1.05, "first win pays its value, got " .. paid)
check(math.abs(first.result.value - paid) <= 1, "the reveal promised what the toy paid")

-- buy an upgrade through the shop menu
local shop = find("ShopPoint")
goTo(shop.Position)
shop:FindFirstChild("Shop").Triggered:Fire(player)
Mock.step(0.3)
check(findButton("^ GEAR"), "the upgrades sign opens UPGRADES on the gear")
buttonNamed("^ UPGRADE$").Activated:Fire()
Mock.step(0.3)
check(coins() == earned - Economy.Upgrades.claw.cost[1], "claw upgrade charged")
check(string.find(texts(), "LV 1/10", 1, true), "the open window redraws after buying")
buttonNamed("WEAPONS").Activated:Fire()
click("Card_nuke")
check(findButton("NEED "), "a tool you cannot afford says how much more you need")
buttonNamed("^ X$").Activated:Fire()
Mock.step(0.4)
check(not findButton("^ GEAR"), "UPGRADES closes")

-- the side buttons and the menu button open and close their screens
click("SettingsButton")
check(findButton("TITLE SCREEN"), "the gear opens settings")
click("SettingsButton")
check(not findButton("TITLE SCREEN"), "the gear closes settings again")
click("SettingsButton")
check(shadowed(), "shadows and glow are on by default")
for _, pick in { "sound_50%", "shake_OFF", "particles_OFF", "calm_ON", "shadows_OFF", "glow_OFF", "guide_OFF" } do
	Mock.step(0.1)
	click("Choice_" .. pick)
end
Mock.step(0.3)
check(Mock.game:GetService("Lighting").GlobalShadows == false, "world shadows turn off")
check(findButton("TITLE SCREEN"), "turning glow off rebuilds the screen with settings still open")
check(not shadowed(), "no glow is left on the rebuilt screen")
buttonNamed("TITLE SCREEN").Activated:Fire()
check(findButton("^ PLAY$") and findButton("^ SETTINGS$"), "settings leads back to the title screen")
buttonNamed("SHOP").Activated:Fire()
check(findButton("BUNDLES") and not findButton("^ GEAR"), "SHOP on the title screen opens the Robux shop alone")
buttonNamed("^ X$").Activated:Fire()
click("SettingsButton")
buttonNamed("TITLE SCREEN").Activated:Fire()
buttonNamed("^ UPGRADES$").Activated:Fire()
check(findButton("^ GEAR") and not findButton("BUNDLES"), "UPGRADES on the title screen opens the coin menu alone")
buttonNamed("^ X$").Activated:Fire()
goTo(V.new(0, 3, 0))
buttonNamed("PRIZES").Activated:Fire()
check(string.find(texts(), "upgrades away", 1, true), "PRIZES says how far the next rarity is")
last = {}
buttonNamed("^ PLAY %d").Activated:Fire()
Mock.step(0.3)
check(not last.aim and string.find(texts(), "Walk to your claw machine"), "a far away PLAY says where to go")

-- a skilled round grades higher
local second = play(1, true)
check(second.result.grade == "Mint", "on-target presses give Mint, got " .. second.result.grade)
smashAll()
collectAll()

-- the book: what has been found, claiming and the screen ---------------------
do
	local toServer = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToServer")
	goTo(find("PromptPoint").Position)
	Mock.step(0.5)
	check(last.state.seen.claw_machine, "standing at the claw machine adds it to the book")
	-- the rarity machines stand only in the hall gallery, at their top stage
	local gallery = Mock.workspace.Factories.Hall.Gallery:FindFirstChild("claw_common_3")
	check(gallery, "the gallery row is standing")
	check(not last.state.seen.claw_common_1, "a far machine is not in the book yet")
	goTo(gallery:GetPivot().Position)
	Mock.step(0.5)
	check(last.state.seen.claw_common_1, "walking up to a gallery claw machine adds it")

	local before = coins()
	toServer:FireServer("claim", "tools:half")
	toServer:FireServer("claim", 7)
	Mock.step(0.5)
	check(coins() == before, "an unearned reward pays nothing")

	click("SettingsButton")
	buttonNamed("TITLE SCREEN").Activated:Fire()
	buttonNamed("^ BOOK$").Activated:Fire()
	check(findButton("MACHINES"), "BOOK on the title screen opens the book")
	check(string.find(texts(), "Common toys found", 1, true), "it opens on the Common set")
	check(string.find(texts(), "Next reward", 1, true) or string.find(texts(), "Reward ready", 1, true),
		"the next reward is always shown")
	click("Set_toys:Divine")
	check(string.find(texts(), "0 of 3 Divine toys found", 1, true), "a set chip switches sets")
	buttonNamed("TOOLS").Activated:Fire()
	click("Entry_nuke")
	check(findButton("^ UPGRADES$"), "a locked tool points to UPGRADES")
	buttonNamed("MACHINES").Activated:Fire()
	check(string.find(texts(), "2 of 8 machines found", 1, true), "found machines are counted")
	buttonNamed("^ X$").Activated:Fire()
	Mock.step(0.4)
	check(not findButton("MACHINES"), "the book closes")
end

-- swinging from across the map does nothing
play(1, true)
goTo(padPosition + V.new(200, 0, 0))
local before = #toyFolder:GetDescendants()
Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToServer"):FireServer("swing", { tool = "hammer", aim = padPosition })
Mock.step(1)
check(#toyFolder:GetDescendants() == before, "server rejects out-of-reach swings")

-- tools: locked until bought, then each one breaks the toy
local Tools = load("Tools")
local toServer = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToServer")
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
goTo(padPosition + V.new(0, 0, 9))
local whole = voxelsShown()
use("nuke")
Mock.step(4)
check(voxelsShown() == whole, "a locked tool does nothing")
toServer:FireServer("buyTool", "nuke")
Mock.step(0.3)
check(not backpack:FindFirstChild("Mini Nuke") and not character:FindFirstChild("Mini Nuke"), "cannot buy a tool without coins")

-- rejoin with a rich save that owns nothing yet, then buy every tool
players.PlayerRemoving:Fire(player)
Mock.step(0.5)
saves.edit(42, function(data)
	data.coins = 1000000
end)
players.PlayerAdded:Fire(player)
Mock.step(1)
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

for _, tool in Tools.List do
	-- a fresh, whole toy for each tool
	if #toyFolder:GetChildren() == 0 then
		play(1, true)
	end
	collectAll()
	humanoid:UnequipTools()
	humanoid:EquipTool(backpack:FindFirstChild(tool.name))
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
	check(#find("Loose"):GetChildren() <= Config.Debris.MaxPerPlayer + 1, tool.id .. " stays within the debris budget")
	if tool.cooldown > 0 and #toyFolder:GetChildren() > 0 then
		local after = voxelsShown()
		use(tool.id)
		Mock.step(tool.delay + 0.3)
		check(voxelsShown() == after, tool.id .. " respects its cooldown")
	end
end

if #toyFolder:GetChildren() == 0 then
	play(1, true)
end
humanoid:UnequipTools()
humanoid:EquipTool(backpack:FindFirstChild("Hammer"))

-- leave half way through a toy, then rejoin
goTo(padPosition + V.new(0, 0, 9))
for _ = 1, 1 do
	Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToServer"):FireServer("swing", { tool = "hammer", aim = padPosition })
	Mock.step(0.6)
end
players.PlayerRemoving:Fire(player)
Mock.step(0.5)
local record = saves.record(42)
local save = record.Data
check(record.MetaData.ActiveSession == nil, "leaving releases the session lock")
check(save.version == Rules.VERSION and save.won, "the save is versioned")
check(save and save.pad and save.pad.removed > 0, "half-smashed toy is saved")
check(save.bagVoxels > 0, "loose parts are banked on leaving")
check(save.tools.nuke and save.tools.bat, "unlocked tools are saved")
check(save.settings.sound == 0.5 and save.settings.shake == 0 and save.settings.guide == 0, "settings are saved")
check(save.seen.claw_machine and save.seen.claw_common_1, "machines found are saved")
check(plot:GetAttribute("Owner") == nil and #toyFolder:GetChildren() == 0, "plot is freed")
players.PlayerAdded:Fire(player)
Mock.step(1)
check(#toyFolder:GetChildren() == 1, "toy is restored on rejoin")
check(saves.record(42).MetaData.ActiveSession, "playing holds the session lock")
Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToServer"):FireServer("setting", { id = "sound", value = 40 })
Mock.step(0.3)
players.PlayerRemoving:Fire(player)
Mock.step(0.5)
check(saves.record(42).Data.settings.sound == 0.5, "a value the menu never offers is refused")
players.PlayerAdded:Fire(player)
Mock.step(1)

-- a hit makes the pad toy react and moves the smash meter
do
	humanoid:UnequipTools()
	humanoid:EquipTool(backpack:FindFirstChild("Hammer") or character:FindFirstChild("Hammer"))
	goTo(padPosition + V.new(0, 0, 9))
	Mock.step(1)
	last = {}
	toServer:FireServer("swing", { tool = "hammer", aim = padPosition + V.new(0, 3, 0) })
	Mock.step(0.3)
	check(last.frenzy and last.frenzy.full == Config.Frenzy.Full, "the meter is sent after a hit")
	local onPad = toyFolder:GetChildren()[1]
	if onPad then
		check(onPad:GetAttribute("Left") < 1, "the toy knows how much of it is left")
		check(onPad:FindFirstChild("Face") or onPad:FindFirstChild("Bubble"), "the toy winces")
	end
	Mock.step(1)
end

-- talking to the characters -------------------------------------------------
do
	local toServer = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToServer")
	local hall = Mock.workspace.Factories.Hall
	local Cast = load("Cast")
	local penny = plot.Sell:FindFirstChild("Character_penny")
	check(penny, "a buyer stands behind the counter")
	for _, id in { "keeper_tools", "rusty", "pip", "nova", "gus" } do
		check(hall:FindFirstChild("Character_" .. id), id .. " is in the hall")
	end
	local function talkTo(model)
		goTo(model.PrimaryPart.Position + V.new(0, -3, 5))
		last.talk, last.talkEnd = nil, nil
		model.PrimaryPart:FindFirstChild("Talk").Triggered:Fire(player)
		Mock.step(0.3)
	end
	local function answer(label: string)
		for i, choice in last.talk.choices do
			if choice.label == label then
				local serial = last.talk.serial
				toServer:FireServer("choose", { index = i, serial = serial })
				Mock.step(0.3)
				return
			end
		end
		error("no answer " .. label)
	end

	-- put something in the bag first
	players.PlayerRemoving:Fire(player)
	Mock.step(0.5)
	saves.edit(42, function(data)
		data.bagValue, data.bagVoxels = 100, 20
	end)
	players.PlayerAdded:Fire(player)
	Mock.step(1)

	local camera = Mock.workspace.CurrentCamera
	talkTo(penny)
	check(last.talk and last.talk.name == "Penny", "Talk opens a conversation")
	check(camera.CameraType == roblox.Enum.CameraType.Scriptable and camera.FieldOfView < 60, "the camera moves in")
	check(Mock.bound.Talk, "the number keys answer")
	local function platesOn(): boolean
		local a = penny.Head.NamePlate.Enabled ~= false
		local b = hall.Character_gus.Head.NamePlate.Enabled ~= false
		return a or b
	end
	check(not platesOn(), "name tags are hidden during a conversation")
	check(last.talk.choices[1].label == "Sell it all" and last.talk.choices[1].hint, "selling is answer 1, with its worth")
	local before = coins()
	local stale = last.talk.serial
	-- press 1
	Mock.bound.Talk("Talk", roblox.Enum.UserInputState.Begin, { KeyCode = roblox.Enum.KeyCode.One })
	Mock.step(0.3)
	check(coins() > before and last.sold.coins == coins() - before, "key 1 sells the bag")
	local after = coins()
	toServer:FireServer("choose", { index = 1, serial = stale })
	Mock.step(0.3)
	check(coins() == after and last.talk.text:find("Sold!"), "an old answer does nothing")
	answer("Back")
	check(last.talk.choices[1].label == "How do I get parts?", "an empty bag is not offered for sale")
	buttonNamed("Leave").Activated:Fire()
	Mock.step(0.5)
	check(not Mock.bound.Talk and camera.CameraType == roblox.Enum.CameraType.Custom, "Leave closes it")

	-- walking away
	talkTo(penny)
	goTo(rootPart.Position + V.new(7, -2, 0))
	Mock.step(0.5)
	check(not Mock.bound.Talk and camera.CameraType == roblox.Enum.CameraType.Custom, "walking away ends it")
	check(platesOn(), "name tags come back afterwards")
	do
		local head = hall.Character_gus.Head
		local tag, before = head.NamePlate, camera.CFrame
		camera.CFrame = roblox.CFrame.new(head.Position + roblox.Vector3.new(0, 0, 3.5))
		Mock.step(0.05)
		check(tag.Size.X.Scale < 2, "a talker's tag shrinks up close, got " .. tag.Size.X.Scale)
		camera.CFrame = roblox.CFrame.new(head.Position + roblox.Vector3.new(0, 0, 40))
		Mock.step(0.05)
		check(math.abs(tag.Size.X.Scale - 6) < 0.01, "and is full size from afar")
		camera.CFrame = before
	end
	talkTo(penny)
	Mock.bound.Talk("Talk", roblox.Enum.UserInputState.Begin, { KeyCode = roblox.Enum.KeyCode.Q })
	Mock.step(0.3)
	check(not Mock.bound.Talk, "Q ends it")

	-- a name tag never covers the sign behind it, wherever the player stands in front
	local function tagClear(name: string, sign, head, lift: number, height: number)
		local front = (head - sign.Position) * V.new(1, 0, 1)
		local back = math.abs(front:Dot(sign.CFrame.LookVector)) -- studs from the sign to the tag
		local top, bottom = head.Y + lift + height / 2, sign.Position.Y - sign.Size.Y / 2
		for _, eye in { 4.5, 7, 10, 16, 22 } do
			for _, away in { 14, 20, 30, 45 } do -- nearer, the tag shrinks
				-- where the line over the tag's top meets the sign
				local seen = top + (top - eye) * back / away
				check(seen < bottom, `{name}: the tag reaches {seen} on a sign that starts at {bottom}, from {away} studs`)
			end
		end
	end
	local rusty = hall:FindFirstChild("Character_rusty")
	tagClear("Rusty", hall:FindFirstChild("CartSign"), rusty.Head.Position, rusty.Head.NamePlate.StudsOffsetWorldSpace.Y, rusty.Head.NamePlate.Size.Y.Scale)
	for i, station in Mock.require(server:FindFirstChild("Stations")).get({ model = plot }) do
		-- 1.65 is the head over the root; 2.4 and 1.6 are WorkerView's tag
		tagClear("worker " .. i, station.model:FindFirstChild("Sign"), station.standPosition + V.new(0, Cast.RootHeight + 1.65, 0), 2.4, 1.6)
	end

	-- the guide beam stays out of the shot
	do
		local gus, beam = hall:FindFirstChild("Character_gus"), Mock.workspace.Terrain:FindFirstChildOfClass("Beam")
		local Settings = Mock.require(client:FindFirstChild("Settings"))
		Settings.set("guide", 1) -- switched off by the settings check above
		goTo(gus.PrimaryPart.Position + V.new(0, -3, 5))
		Mock.step(0.1)
		check(beam.Enabled, "the guide beam shows in the hall")
		talkTo(gus)
		check(Mock.bound.Talk and not beam.Enabled, "and hides during a conversation")
		goTo(rootPart.Position + V.new(7, -2, 0))
		Mock.step(0.5)
		check(not Mock.bound.Talk and beam.Enabled, "and comes back after walking away")
		Settings.set("guide", 0)
	end

	-- out of reach
	goTo(penny.PrimaryPart.Position + V.new(100, 0, 0))
	last.talk = nil
	penny.PrimaryPart:FindFirstChild("Talk").Triggered:Fire(player)
	Mock.step(0.3)
	check(not last.talk, "cannot talk from across the map")

	-- an answer that opens a screen
	talkTo(hall:FindFirstChild("Character_keeper_tools"))
	answer("Show me the tools")
	check(last.openTools and findButton("^ GEAR"), "the shopkeeper opens UPGRADES")
	buttonNamed("^ X$").Activated:Fire()
	talkTo(hall:FindFirstChild("Character_nova"))
	answer("Open my book")
	check(findButton("MACHINES"), "the collector opens the book")
	buttonNamed("^ X$").Activated:Fire()

	-- the cart sells in the hall
	players.PlayerRemoving:Fire(player)
	Mock.step(0.5)
	saves.edit(42, function(data)
		data.bagValue, data.bagVoxels = 100, 20
	end)
	players.PlayerAdded:Fire(player)
	Mock.step(1)
	local point = hall:FindFirstChild("CartPoint")
	goTo(point.Position)
	before = coins()
	point:FindFirstChild("Sell").Triggered:Fire(player)
	Mock.step(0.3)
	check(coins() > before, "the hall cart buys parts")
end

-- the map
do
	local Layout0 = load("MapLayout")
	local root = Mock.workspace.Factories
	check(root:FindFirstChild("Hall") and root.Hall:FindFirstChild("Belts"), "the hall and its belts are built")
	for i = 1, 6 do
		local room = root:FindFirstChild("Plot" .. i)
		check(room and not room:FindFirstChild("Vending") and room:FindFirstChild("ClawMachine"), "room " .. i .. " has one claw machine")
	end
	check(save.starter, "the starter toy is only given once")

	-- the walk-in shops
	local Tools = load("Tools")
	local tools, bags = root.Hall["shop-tools"], root.Hall["shop-bags"]
	for _, tool in Tools.List do
		local stand = tools:FindFirstChild("Stand_" .. tool.id)
		check(stand and stand:FindFirstChild("Display") and stand:FindFirstChild("ShopItemPoint"), tool.id .. " is on a stand")
		check(stand.ShopItemPoint:GetAttribute("ShopItem") == tool.id, tool.id .. " stand names its item")
	end
	for _, bag in load("Bags").List do
		local stand = bags:FindFirstChild("Stand_" .. bag.id)
		check(stand and stand:FindFirstChild("Display") and stand:FindFirstChild("ShopItemPoint"), bag.id .. " is on a stand")
	end
	for _, shop in { tools, bags } do
		check(shop:FindFirstChild("KeeperSpot") and shop.KeeperSpot:GetAttribute("Shop"), shop.Name .. " has a keeper spot")
	end
	local sent = {}
	Mock.game:GetService("ReplicatedStorage").ToClient.OnClientEvent:Connect(function(kind, payload)
		table.insert(sent, { kind = kind, item = payload and payload.item })
	end)
	tools.Stand_bat.ShopItemPoint.ShopItem.Triggered:Fire(player)
	Mock.step(0.1)
	local asked = false
	for _, message in sent do
		asked = asked or (message.kind == "openTools" and message.item == "bat")
	end
	check(asked, "a stand opens the tool screen on its item")
	toServer:FireServer("goRoom")
	Mock.step(1)
	local door = plot.Shell.Floor.Position
	check((rootPart.Position - door).Magnitude < Layout0.roomSize, "My room brings the player home")
end

-- roofs and the conveyor loop
do
	local Layout = load("MapLayout")
	local BeltPath = load("BeltPath")
	local root = Mock.workspace.Factories
	local loop = Layout.beltLoop

	-- the path closes on itself with no jumps, and each tangent points where it goes next
	local previousX, previousZ = BeltPath.at(0)
	local smooth, forward = true, true
	for i = 1, math.ceil(BeltPath.length) do
		local s = math.min(i, BeltPath.length)
		local x, z = BeltPath.at(s)
		local _, _, dx, dz = BeltPath.at(s - 0.5)
		smooth = smooth and math.sqrt((x - previousX) ^ 2 + (z - previousZ) ^ 2) <= 1.01
		forward = forward and (x - previousX) * dx + (z - previousZ) * dz > 0
		previousX, previousZ = x, z
	end
	check(smooth and forward, "the belt path is one smooth loop")

	-- a rider left on the middle of the belt goes all the way round, both corners of each end
	local x, z, corners = 0, loop.z0, {}
	local surfaces = {}
	for _, part in root.Hall.Belts:GetChildren() do
		if part.Name == "Belt" or part.Name == "Corner" then
			table.insert(surfaces, part)
		end
	end
	for _ = 1, 4000 do
		for _, part in surfaces do
			local d = V.new(x, 0.1, z) - part.Position
			if math.abs(d.X) <= part.Size.X / 2 and math.abs(d.Z) <= part.Size.Z / 2 then
				x += part.AssemblyLinearVelocity.X * 0.05
				z += part.AssemblyLinearVelocity.Z * 0.05
				if part.Name == "Corner" then
					corners[part] = true
				end
				break
			end
		end
	end
	local turned = 0
	for _ in corners do
		turned += 1
	end
	check(turned == 4 and math.abs(x) <= loop.x1 + loop.width and math.abs(z) <= loop.z1 + loop.width, "the belt carries a rider round")

	-- the tip of every arrow leads the way the belt carries
	local arrows = {}
	for _, part in Mock.workspace.BeltArrows:GetChildren() do
		if part.Name == "BeltArrow" then
			table.insert(arrows, part)
		end
	end
	local leading = #arrows > 0
	for i = 1, #arrows, 2 do
		local a, b = arrows[i].CFrame, arrows[i + 1].CFrame
		local function ends(c, size)
			return c * V.new(size / 2, 0, 0), c * V.new(-size / 2, 0, 0)
		end
		local a1, a2 = ends(a, arrows[i].Size.X)
		local b1, b2 = ends(b, arrows[i + 1].Size.X)
		local tip, near = V.zero, math.huge
		for _, p in { a1, a2 } do
			for _, q in { b1, b2 } do
				if (p - q).Magnitude < near then
					tip, near = (p + q) / 2, (p - q).Magnitude
				end
			end
		end
		local centre = (a.Position + b.Position) / 2
		-- nearest point of the path, for the direction of travel there
		local best, bx, bz = math.huge, 0, 0
		for s = 0, BeltPath.length, 0.5 do
			local px, pz, dx, dz = BeltPath.at(s)
			local d = (px - centre.X) ^ 2 + (pz - centre.Z) ^ 2
			if d < best then
				best, bx, bz = d, dx, dz
			end
		end
		leading = leading and near < 0.1 and (tip.X - centre.X) * bx + (tip.Z - centre.Z) * bz > 0
	end
	check(leading, "belt arrows point the way of travel")

	-- every roof piece lets the camera and players through, and hides from above
	local Collection = Mock.game:GetService("CollectionService")
	local roofs = Collection:GetTagged("Roof")
	local open = #roofs > 0
	for _, part in roofs do
		open = open and not part.CanCollide and part.Anchored
	end
	check(open, "roofs do not collide")
	for i = 1, 6 do
		check(root["Plot" .. i].Shell:FindFirstChild("Roof"), "room " .. i .. " has a roof")
	end
	check(root.Hall:FindFirstChild("Roof"), "the hall has a roof")
	-- the box over a smash pad stays empty up to the raised skylight
	local bay = Layout.smashBay
	local clear = true
	for _, part in root.Plot1.Shell.Roof:GetChildren() do
		local origin = CF.new(Layout.rooms[1].x, 0, Layout.rooms[1].z)
		local d = part.Position - origin * V.new(bay.x, 0, bay.z)
		local inside = math.abs(d.X) < 14.5 + part.Size.X / 2 - 0.5 and math.abs(d.Z) < 14.5 + part.Size.Z / 2 - 0.5
		if inside and part.Position.Y - part.Size.Y / 2 < 32 then
			clear = part.Name == "Lip" or part.Name == "LanternWall"
			if not clear then
				break
			end
		end
	end
	check(clear, "nothing hangs over the smash pad")
	local camera = Mock.workspace.CurrentCamera
	Mock.step(1) -- let a "face the player" turn finish first
	local was = camera.CFrame
	camera.CFrame = CF.new(0, 60, 0)
	Mock.step(0.1)
	check(roofs[1].LocalTransparencyModifier == 1, "roofs hide from a camera above them")
	camera.CFrame = CF.new(0, 8, 0)
	Mock.step(0.1)
	check(roofs[1].LocalTransparencyModifier == 0, "and show again indoors")
	camera.CFrame = was
end

-- the atmosphere: it shifts by area and the setting turns it off
do
	local Lighting = Mock.game:GetService("Lighting")
	local Collection = Mock.game:GetService("CollectionService")
	local grade = Lighting:FindFirstChild("MoodColor")
	check(grade and Lighting:FindFirstChild("ArcadeHaze"), "the mood effects are made")
	-- exactly one bloom and one colour grade are live, whatever the place brought with it
	local Lights = Mock.require(server:FindFirstChild("Lights"))
	local stray = Mock.Instance.new("BloomEffect", Lighting)
	Lights.apply(Lighting)
	local blooms, grades = 0, 0
	for _, child in Lighting:GetChildren() do
		if child:IsA("BloomEffect") and child.Enabled ~= false then
			blooms += 1
		elseif child:IsA("ColorCorrectionEffect") and child.Enabled ~= false then
			grades += 1
		end
	end
	check(stray.Enabled == false and blooms == 1 and grades == 1, "no doubled bloom or colour grade")
	local function tintAt(position)
		rootPart.CFrame = CF.new(position)
		Mock.step(3)
		return grade.TintColor
	end
	local hall = tintAt(V.new(0, 3, 0))
	local room = tintAt(V.new(load("MapLayout").rooms[1].x, 3, load("MapLayout").rooms[1].z))
	check(math.abs(hall.R - room.R) + math.abs(hall.G - room.G) + math.abs(hall.B - room.B) > 0.05, "a room has its own mood")
	local accents = Collection:GetTagged("MoodLight")
	check(#accents > 0, "there are accent lights")
	local choices = Mock.require(client:FindFirstChild("Settings"))
	for _, value in { 0, 1 } do
		choices.set("mood", value)
		Mock.step(0.3)
		local follows = grade.Enabled == (value == 1)
		for _, light in accents do
			follows = follows and light.Enabled == (value == 1)
		end
		check(follows, "the atmosphere setting turns the mood " .. (if value == 1 then "on" else "off"))
	end

	-- all three light types are used, and the costly shadows follow their setting
	local kinds, shafts = {}, 0
	for _, d in Mock.workspace.Factories:GetDescendants() do
		if d:IsA("Light") then
			kinds[d.ClassName] = true
		elseif d:IsA("Beam") then
			shafts += 1
		end
	end
	check(kinds.PointLight and kinds.SpotLight and kinds.SurfaceLight and shafts > 0, "point, spot, surface lights and shafts")
	local casting = Collection:GetTagged("ShadowLight")
	check(#casting > 0 and #casting <= 14, "only a few lamps cast shadows")
	for _, value in { 0, 1 } do
		choices.set("shadows", value)
		check(casting[1].Shadows == (value == 1), "shadow lamps follow the setting")
	end
end

-- the hall is finished: a gallery of all seven rarities, four landmarks, nothing "soon"
do
	local Layout = load("MapLayout")
	local hall = Mock.workspace.Factories.Hall
	local unfinished = 0
	for _, d in hall:GetDescendants() do
		if d:IsA("TextLabel") and string.find(d.Text, "SOON", 1, true) then
			unfinished += 1
		end
	end
	check(unfinished == 0, "nothing in the hall says soon")
	local machines = 0
	for _, d in hall.Gallery:GetChildren() do
		if d:IsA("Model") then
			machines += 1
		end
	end
	check(machines == 7, "the gallery has one machine of each rarity")
	local old, top = 0, 0
	for _, d in Mock.workspace:GetDescendants() do
		local id = d:GetAttribute("ModelId")
		if id then
			old += if string.match(id, "^vend_") then 1 else 0
			top += if string.match(id, "^claw_%a+_3$") and d:IsDescendantOf(hall.Gallery) then 1 else 0
		end
	end
	check(old == 0, "no old vending machine stands anywhere")
	check(top == 7, "the gallery shows each rarity's top claw machine")
	-- seen from the spawn, the parts cart covers none of the gallery
	local cart = hall:FindFirstChild("CartSign").Position
	for _, spec in Layout.hallItems do
		if spec.kind == "machine" and spec.x > 0 then
			for t = 0.1, 0.9, 0.02 do
				check(V.new(spec.x * t - cart.X, 0, spec.z * t - cart.Z).Magnitude > 6, `the cart is clear of {spec.id}`)
			end
		end
	end
	for _, id in { "fizz-bar", "toy-showcase", "decor-lab", "gumball-tower" } do
		local piece = hall:FindFirstChild(id)
		check(piece and #piece:GetChildren() > 10, id .. " is built")
	end
	-- the line from spawn to each shop front is clear of set pieces
	for _, shop in Layout.hallItems do
		if shop.kind == "shop" then
			for _, other in Layout.hallItems do
				if other ~= shop and other.kind ~= "shop" then
					for t = 0.1, 0.95, 0.05 do
						local x, z = shop.x * t, shop.z * t
						check(not (math.abs(x - other.x) < other.w / 2 and math.abs(z - other.z) < other.d / 2), other.id .. " stands between spawn and " .. shop.id)
					end
				end
			end
		end
	end
end

-- expanding the room: walls move out, wall fixtures move with them, and it is saved
do
	local Rooms = load("Rooms")
	local Layout = load("MapLayout")
	-- the copy the server reads, so switching it here reaches the game
	local Economy = Mock.require(shared:FindFirstChild("Economy"))
	local claw = plot.ClawMachine:GetPivot().Position
	local floor = plot.Shell.Floor.Size
	local startW, startD = Rooms.size(0)
	local maxW, maxD = Rooms.size(Rooms.MAX)
	local origin = plot.ClawMachine:GetAttribute("Origin").Position
	check(floor.X == startW and floor.Z == startD, "a room starts at its level 0 size")
	check(not Economy.RoomExpansions.open, "room expansions are switched off for now")
	Economy.RoomExpansions.open = true -- the rest keeps the switched-off code working
	players.PlayerRemoving:Fire(player)
	Mock.step(0.5)
	saves.edit(42, function(data)
	data.coins = 100000
end)
	players.PlayerAdded:Fire(player)
	Mock.step(1)
	local function toyOffset()
		local toy = plot:FindFirstChild("Toy")
		local at = toy and toy:GetPivot().Position - plot.Bay.PadTop.Position
		return if at then V.new(at.X, 0, at.Z).Magnitude else nil
	end
	local offset = toyOffset()
	for level = 1, Rooms.MAX do
		local before = coins()
		toServer:FireServer("expand")
		Mock.step(0.3)
		local width, depth = Rooms.size(level)
		local _, _, front = Rooms.bounds(level)
		floor = plot.Shell.Floor.Size
		check(floor.X == width and floor.Z == depth, `level {level} floor is {width} x {depth}`)
		check(plot:GetAttribute("Expansion") == level, "the plot says its level")
		check(before > coins(), "the expansion was charged")
		local x, z = Rooms.padPosition(level)
		check(x == 0 and z == (front - depth / 2), `level {level} pad is in the middle`)
		local middle = plot.Shell.Floor.Position
		local at = plot.Bay.PadTop.Position
		check(math.abs(at.X - middle.X) < 0.01 and math.abs(at.Z - middle.Z) < 0.01, "the pad moved to the new middle")
		check(offset == nil or math.abs(toyOffset() - offset) < 0.01, "the toy moved with the pad")
		local lips = 0
		for _, part in plot.Shell.Roof:GetChildren() do
			local d = part.Position - at
			if part.Position.Y < 32 and math.abs(d.X) < 14.5 and math.abs(d.Z) < 14.5 and part.Name ~= "Lip" and part.Name ~= "LanternWall" then
				lips += 1
			end
		end
		check(lips == 0, "the skylight is over the pad")
	end
	check(offset ~= nil, "a toy was on the pad to move")
	check(math.abs((plot.ClawMachine:GetPivot().Position - claw).Magnitude - (maxW - startW) / 2) < 0.01, "the claw moved out with the left wall")
	check(math.abs((plot.ClawMachine:GetAttribute("Origin").Position - origin).Magnitude - (maxW - startW) / 2) < 0.01, "the claw origin follows")
	local spent = coins()
	toServer:FireServer("expand")
	Mock.step(0.3)
	check(coins() == spent, "a full room cannot be expanded")
	players.PlayerRemoving:Fire(player)
	Mock.step(0.5)
	check(saves.record(42).Data.expansion == Rooms.MAX, "the room size is saved")
	check(plot.Shell.Floor.Size.Z == startD and (plot.ClawMachine:GetPivot().Position - claw).Magnitude < 0.01, "a freed room shrinks back")
	players.PlayerAdded:Fire(player)
	Mock.step(1)
	check(plot.Shell.Floor.Size.Z == maxD, "the room is restored on rejoin")

	-- switched off: a bought room loads at the normal size, sells nothing and keeps the saved level
	local function rejoinWith(open: boolean)
		players.PlayerRemoving:Fire(player)
		Mock.step(0.5)
		Economy.RoomExpansions.open = open
		players.PlayerAdded:Fire(player)
		Mock.step(1)
	end
	local rich = coins()
	rejoinWith(false)
	check(plot.Shell.Floor.Size.X == startW and plot.Shell.Floor.Size.Z == startD, "a bought room loads at the normal size")
	check(last.state.upgrades.room == nil and last.state.expansion == 0, "no bigger room is offered")
	toServer:FireServer("expand")
	Mock.step(0.3)
	check(coins() == rich and plot.Shell.Floor.Size.Z == startD, "the expansion cannot be bought")
	rejoinWith(true)
	check(saves.record(42).Data.expansion == Rooms.MAX and plot.Shell.Floor.Size.Z == maxD, "the bought size comes back")

	-- no two fixtures overlap, and all stay inside the walls, at every size
	for level = 0, Rooms.MAX do
		local edge, back, front = Rooms.bounds(level)
		local boxes = {}
		for _, spec in Layout.items do
			local x, z = Rooms.position(spec, level)
			local w, d = spec.w, spec.d
			if spec.id == "trophies" then
				w = Rooms.shelfWidth(spec, level)
			end
			if spec.yaw % 180 == 90 then
				w, d = d, w
			end
			check(x - w / 2 >= -edge and x + w / 2 <= edge and z - d / 2 >= back and z + d / 2 <= front, `{spec.id} is inside at level {level}`)
			for _, other in boxes do
				check(x + w / 2 <= other[1] or x - w / 2 >= other[2] or z + d / 2 <= other[3] or z - d / 2 >= other[4], `{spec.id} overlaps at level {level}`)
			end
			table.insert(boxes, { x - w / 2, x + w / 2, z - d / 2, z + d / 2 })
		end
	end
end

-- hired workers on the floor -------------------------------------------------
do
	players.PlayerRemoving:Fire(player)
	Mock.step(0.5)
	saves.edit(42, function(data)
		data.coins, data.tier, data.pad, data.workers = 1e7, 3, nil, {}
		data.toolLevels.hammer = #Economy.Weapon.cost
		-- a nearly full bag, so even a small toy is enough to fill it
		data.bagValue, data.bagVoxels = 10, Rules.stat(data, Economy, "bag") - 20
	end)
	players.PlayerAdded:Fire(player)
	Mock.step(1)
	for _, model in Mock.workspace.Factories:GetChildren() do
		if model:GetAttribute("Owner") == 42 then
			plot = model
		end
	end
	toyFolder = find("Toy")
	padPosition = find("PadTop").Position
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
	-- hand play clears well over two Rare toys in these two minutes
	check(earned < Economy.ToyTiers[3].value * 2, "a full crew at top level earns less than hand play, got " .. earned)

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
	-- a fetched toy cannot be hoarded in the inventory
	for _, info in Workers.List do
		toServer:FireServer("restWorker", info.id)
		Mock.step(0.15)
	end
	players.PlayerRemoving:Fire(player)
	Mock.step(0.5)
	saves.edit(42, function(data)
		data.pad.stocked, data.stash = true, {}
	end)
	players.PlayerAdded:Fire(player)
	Mock.step(1)
	toServer:FireServer("storeToy")
	Mock.step(0.3)
	players.PlayerRemoving:Fire(player)
	Mock.step(0.5)
	check(#saves.record(42).Data.stash == 0 and saves.record(42).Data.pad == nil, "a fetched toy is not stashed")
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

-- a saved asset replaces the parts version
do
	local ModelLoader = Mock.run(server:FindFirstChild("ModelLoader"))
	local assets = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
		or Mock.Instance.new("Folder", Mock.game:GetService("ReplicatedStorage"))
	assets.Name = "Assets"
	local mesh = Mock.Instance.new("Model", assets)
	mesh.Name = "vend_common_drop"
	local body = Mock.Instance.new("Part", mesh)
	body.Name = "Swapped"
	body.Size = V.new(2, 6, 2)
	body.CFrame = CF.new(100, 50, 100)
	local placed = ModelLoader.spawn(Mock.workspace, "vend_common_drop", CF.new(0, 0, 0))
	check(placed:FindFirstChild("Swapped"), "asset is swapped in")
	check((placed:FindFirstChild("Swapped").Position - V.new(0, 3, 0)).Magnitude < 0.01, "asset stands on the floor")
	mesh.Name = "claw_machine"
	local claw_ = ModelLoader.spawn(Mock.workspace, "claw_machine", CF.new())
	check(claw_:FindFirstChild("Claw"), "a claw asset without its moving parts is refused")
end

-- the smash pad leaves room for the biggest toy, and worker stations are ready to use ------
do
	local SmashPad = Mock.run(server:FindFirstChild("SmashPad"))
	local Stations = Mock.run(server:FindFirstChild("Stations"))
	local ToyView = Mock.run(server:FindFirstChild("ToyView"))
	local Layout = load("MapLayout")
	local room = Mock.Instance.new("Model", Mock.workspace)
	SmashPad.build(room, CF.new(), roblox.Color3.new(1, 0, 0))
	Stations.build(room, CF.new(), roblox.Color3.new(1, 0, 0))

	local fence = Layout.smashBay
	check(math.min(fence.fenceW, fence.fenceD) - 1 > Config.MaxToyWidth, "the debris fence stands clear of the biggest toy")

	local biggest = V.zero
	local shelf = {}
	for _, module in shared:FindFirstChild("Toys"):GetChildren() do
		local toy = Mock.run(module)
		local g = toy.grid
		biggest = V.new(math.max(biggest.X, g[1]), math.max(biggest.Y, g[2]), math.max(biggest.Z, g[3]))
		table.insert(shelf, toy)
	end
	biggest *= Config.VoxelSize * 1.75 -- a Colossal toy

	local bay = room:FindFirstChild("Bay")
	local deck = bay:FindFirstChild("PadTop")
	local top = deck.Position.Y + deck.Size.Y / 2
	check(math.abs(top - Layout.smashBay.padTop) < 0.01, "toys stand on the deck")
	for _, part in bay:GetChildren() do
		if part.Name ~= "DebrisFence" and part.Name ~= "Target" and part.Name ~= "Tick" then
			local p = deck.CFrame:PointToObjectSpace(part.Position)
			local half = part.Size / 2
			local inside = math.abs(p.X) - half.X < biggest.X / 2 - 0.01
				and math.abs(p.Z) - half.Z < biggest.Z / 2 - 0.01
				and part.Position.Y + half.Y > top + 0.01
				and part.Position.Y - half.Y < top + biggest.Y
			check(not inside, `{part.Name} stays out of the space a toy needs`)
		end
	end

	local plotStub = { model = room }
	local list = Stations.get(plotStub)
	check(#list == #Layout.stations, "every station in the layout is built")
	for i, station in list do
		for _, toy in shelf do
			local view = ToyView.new(station.toy, toy, station.toyCFrame, Stations.scaleFor(toy), false)
			view:destroy()
		end
		local standing = station.standPosition
		for _, part in station.model:GetDescendants() do
			if part:IsA("BasePart") and part.CanCollide and part.Name ~= "DebrisFence" then
				local p = part.CFrame:PointToObjectSpace(V.new(standing.X, part.Position.Y, standing.Z))
				local blocks = math.abs(p.X) < part.Size.X / 2 + 1
					and math.abs(p.Z) < part.Size.Z / 2 + 1
					and part.Position.Y + part.Size.Y / 2 > 0.5
				check(not blocks, `{part.Name} leaves station {i}'s worker room to stand`)
			end
		end
		Stations.setState(plotStub, i, "locked")
		Stations.setActive(plotStub, i, true)
		check(station.state == "locked", "a locked station stays dark")
		Stations.setState(plotStub, i, "idle")
		Stations.setActive(plotStub, i, true)
		check(station.state == "working", "an open station lights up")
	end
	-- the pad is centred, and the stations keep to the back wall as the room grows
	check(Layout.smashBay.x == 0 and Layout.smashBay.z == 0, "the smash zone is in the middle of the room")
	local Rooms = load("Rooms")
	for level = 0, Rooms.MAX do
		Stations.setLevel(plotStub, level)
		local _, back = Rooms.bounds(level)
		for i, station in list do
			local at = station.toyCFrame.Position
			check(at.Z - back > 0 and at.Z - back < 6, `station {i} stands against the back wall at level {level}`)
			check(math.abs(station.standPosition.Z - at.Z) < 0.01, "the worker's spot moves with its station")
			local mat = station.model:FindFirstChild("Mat")
			check(math.abs(mat.Position.Z - (back + 5)) < 0.01, "the station's parts move with it")
			check(station.toyCFrame.LookVector.Z > 0.99, "toys on the stations face into the room")
		end
	end
	Stations.setLevel(plotStub, 0)
	Stations.reset(plotStub)
	for _, station in list do
		check(station.state == "idle" and #station.toy:GetChildren() == 0, "a freed room's stations are empty")
	end
end

-- proximity prompts ----------------------------------------------------------
do
	local service = Mock.game:GetService("ProximityPromptService")
	local Styles = load("PromptStyles")
	local Anim = Mock.run(client:FindFirstChild("PromptAnim"))
	for name, preset in Styles.Presets do
		check(table.find(Anim.Names, preset.enter), name .. " uses a known animation")
	end
	for _, name in Anim.Names do
		local inside, gone = Anim.enter(name, 1), Anim.exit(name, 0)
		check(inside.scale == 1 and inside.x == 0 and inside.y == 0 and inside.rot == 0, name .. " settles")
		check(gone.scale == 0 and Anim.exit(name, 0.001).scale < 0.05 and Anim.enter(name, 0).scale < 0.05, name .. " starts and ends hidden")
	end
	for _, prompt in Mock.game:GetService("CollectionService"):GetTagged(Styles.Tag) do
		check(prompt.Style == roblox.Enum.ProximityPromptStyle.Custom, "prompt is custom")
		check(Styles.Presets[prompt:GetAttribute("PromptStyle")], "prompt names a preset")
	end

	local prompt = find("ClawMachine"):FindFirstChild("PromptPoint"):FindFirstChild("Claw")
	local function card()
		for _, view in gui:GetChildren() do
			if view.Name == "Prompt" and view.Adornee == prompt.Parent then
				return view
			end
		end
		return nil
	end
	-- out of the way, then close enough for the beacon but not the card
	rootPart.CFrame = CF.new(prompt.Parent.Position + V.new(0, 500, 0))
	Mock.step(1)
	check(not card(), "nothing shows from far away")
	rootPart.CFrame = CF.new(prompt.Parent.Position + V.new(0, 0, 18))
	Mock.step(0.6)
	check(card() and card().Beacon.Visible and not card().Card.Visible, "coming closer shows the beacon")
	service.PromptShown:Fire(prompt, roblox.Enum.ProximityPromptInputType.Keyboard)
	Mock.step(0.8)
	check(card().Card.Visible and not card().Beacon.Visible, "in reach opens the card")
	check(card().Card.Heading.Title.Text == "Claw Machine" and card().Card.Action.Text == "PLAY", "card says what it does")
	check(card().StudsOffsetWorldSpace.Y > 1, "the card floats over its part")
	prompt:SetAttribute("PromptRarity", "Divine")
	Mock.step(0.1)
	check(card().Card.Heading.Plate.Visible, "a rarity machine wears its rarity")
	local input = Mock.game:GetService("UserInputService")
	local top, face = card().Card.KeyCap.Top, card().Card.Face
	local rest = face.Position.Y.Offset
	input.InputBegan:Fire({ KeyCode = prompt.KeyboardKeyCode })
	Mock.step(0.3)
	check(top.Position.Y.Offset > 0 and face.Position.Y.Offset > rest, "the key and its button click down")
	input.InputEnded:Fire({ KeyCode = prompt.KeyboardKeyCode })
	Mock.step(0.3)
	check(top.Position.Y.Offset == 0 and face.Position.Y.Offset == rest, "and spring back")
	service.PromptTriggered:Fire(prompt, player)
	Mock.step(0.5)
	service.PromptHidden:Fire(prompt)
	Mock.step(0.6)
	check(card().Beacon.Visible and not card().Card.Visible, "stepping back folds it into the beacon")
	check(card().StudsOffsetWorldSpace.Y == 0, "the claw beacon stays under the prizes")
	rootPart.CFrame = CF.new(prompt.Parent.Position + V.new(0, 500, 0))
	Mock.step(0.6)
	check(not card(), "walking away removes it")

	-- an attribute restyles one object
	prompt:SetAttribute("PromptEnter", "spin")
	check(Styles.resolve(prompt).enter == "spin" and Styles.resolve(prompt).icon == "claw", "attributes override the preset")
	prompt:SetAttribute("PromptEnter", nil)

	do
		local input = Mock.game:GetService("UserInputService")
		local KeyCap = Mock.run(client:FindFirstChild("KeyCap"))
		local downs = {}
		local cap = KeyCap.new({
			text = "1",
			size = 30,
			onDown = function(down)
				table.insert(downs, down)
			end,
		})
		cap.bind({ roblox.Enum.KeyCode.One })
		input.InputBegan:Fire({ KeyCode = roblox.Enum.KeyCode.One })
		Mock.step(0.5)
		check(cap.isDown(), "a bound key holds the cap down")
		input.InputEnded:Fire({ KeyCode = roblox.Enum.KeyCode.One })
		Mock.step(0.3)
		check(not cap.isDown() and downs[1] == true and downs[2] == false, "letting go springs it back")
		cap.tap()
		check(cap.isDown(), "a tap clicks")
		Mock.step(0.3)
		check(not cap.isDown(), "and comes back up")
		cap.set("SPACE")
		check(cap.root.Size.X.Offset > 40, "a long name widens the cap")
		cap.root:Destroy()
	end
end

-- the model line-up built for looking over in Studio -------------------------
do
	local Lineup = Mock.run(server:FindFirstChild("Lineup"))
	local built = Lineup.build()
	local toys, machines, tools = built:FindFirstChild("Toys"), built:FindFirstChild("Machines"), built:FindFirstChild("Tools")
	local function count(folder, class)
		local n = 0
		for _, child in folder:GetChildren() do
			if child.ClassName == class then
				n += 1
			end
		end
		return n
	end
	check(count(toys, "Model") == toyCount, "every toy is in the line-up")
	check(count(machines, "Model") == #Catalog.List, "every machine is in the line-up")
	check(count(tools, "Model") == #load("Tools").List, "every tool is in the line-up")
	local parts = 0
	for _, d in built:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			check(d.Anchored, "line-up parts stay put")
		end
	end
	print(`line-up: {toyCount} toys, {#Catalog.List} machines, {count(tools, "Model")} tools, {parts} parts`)
	for _, folder in { toys, machines, tools } do
		local edges = {}
		for _, child in folder:GetChildren() do
			if child.Name == "Floor" then
				table.insert(edges, { child.Position.X - child.Size.X / 2, child.Position.X + child.Size.X / 2 })
			end
		end
		table.sort(edges, function(a, b)
			return a[1] < b[1]
		end)
		for i = 2, #edges do
			check(edges[i][1] > edges[i - 1][2], "line-up neighbours do not overlap")
		end
	end
	Lineup.build()
	Lineup.clear()
	check(not Mock.workspace:FindFirstChild("LineUp"), "line-up clears")
end

-- bags and the inventory
do
	local Bags = load("Bags")
	local Rules = load("Rules")
	local Economy = load("Economy")
	local data = Rules.newData()
	check(Rules.equippedBag(data) == 1 and Rules.stat(data, Economy, "bag") == Bags.List[1].capacity, "starts with the sack")
	check(not Rules.equipBag(data, Economy, 2), "cannot wear a bag that is not bought")
	for tier, fits in { 1, 2, 3, 5, 7, 9, 11 } do
		check(Bags.List[fits].capacity >= Economy.ToyTiers[tier].voxels, "a whole toy of tier " .. tier .. " fits bag " .. fits)
	end
	check(Bags.List[1].capacity < Economy.ToyTiers[1].voxels * Economy.ColossalBulk, "a Colossal toy overflows the first bag")
	data.coins = 100000
	for _ = 1, 3 do
		check(Rules.buy(data, Economy, "bag"), "buys bags in order")
	end
	check(Rules.equippedBag(data) == 4 and Bags.List[4].reach > Bags.List[5].reach, "a new bag is put on; magnet reaches far")
	data.bagVoxels = Bags.List[2].capacity + 20 -- fits bag 3, not bag 2
	check(not Rules.equipBag(data, Economy, 2), "a bag too small for the load is refused")
	check(Rules.equipBag(data, Economy, 3) and Rules.stat(data, Economy, "bag") == Bags.List[3].capacity, "swaps back")
	local back = Rules.sanitize({ upgrades = { bag = 1 }, bag = 9, stash = { { id = "biscuit_bot", mult = 1.1, removed = 4 }, "junk", { mult = 1 } } }, Economy)
	check(back.bag == 0 and #back.stash == 1 and back.stash[1].removed == 4, "bad saved bags and toys are dropped")
	local kept = Rules.sanitize({ stash = { { id = "biscuit_bot", mult = 1, removed = 0, trait = "golden", size = "huge" } } }, Economy)
	check(kept.stash[1].trait == "golden" and kept.stash[1].size == "huge", "a stored toy keeps its trait and size")
	local full = {}
	for i = 1, 30 do
		full[i] = { id = "biscuit_bot", mult = 1, removed = 0 }
	end
	check(#Rules.sanitize({ stash = full }, Economy).stash == Rules.StashMax, "the shelf of stored toys is capped")
end

-- the inventory on screen: put the toy away, win another, swap, and wear an old bag
do
	collectAll()
	goTo(padPosition + V.new(0, 0, 9))
	if #toyFolder:GetChildren() == 0 then
		play(1, true)
	end
	local first = toyFolder:GetChildren()[1].Name
	click("Side_items")
	check(findButton("PUT AWAY"), "the inventory shows the toy on the pad")
	buttonNamed("PUT AWAY").Activated:Fire()
	Mock.step(0.3)
	check(#toyFolder:GetChildren() == 0 and findButton("^ SMASH$"), "the toy moves to the inventory")
	buttonNamed("^ X$").Activated:Fire()
	play(1, true)
	check(#toyFolder:GetChildren() == 1, "an empty pad takes the next win")
	play(1, true) -- with the pad busy, this win goes to the inventory
	toServer:FireServer("placeToy", 1)
	Mock.step(0.3)
	check(toyFolder:GetChildren()[1].Name == first, "a stored toy goes back on the pad")
	players.PlayerRemoving:Fire(player)
	Mock.step(0.5)
	check(#saves.record(42).Data.stash == 2 and saves.record(42).Data.pad.id == first, "stored toys are saved")
	saves.edit(42, function(data)
	data.upgrades.bag = 4
end)
	players.PlayerAdded:Fire(player)
	Mock.step(1)
	click("Side_items")
	buttonNamed("BAGS").Activated:Fire()
	check(findButton("WEAR"), "owned bags can be worn")
	toServer:FireServer("equipBag", 2)
	Mock.step(0.3)
	check(character:FindFirstChild("BagOnBack"), "the bag shows on the back")
	for _, name in { "TOOLS", "TOYS" } do
		buttonNamed(name).Activated:Fire()
	end
	buttonNamed("^ X$").Activated:Fire()
	-- the backpack opens and shuts from the keyboard and from the bag meter
	local input = Mock.game:GetService("UserInputService")
	local function press(name: string)
		input.InputBegan:Fire({ KeyCode = roblox.Enum.KeyCode[name] }, false)
		Mock.step(0.5)
	end
	press("B")
	check(findButton("BAGS"), "B opens the backpack")
	press("B")
	check(not findButton("BAGS"), "B shuts it again")
	for _, object in gui:GetDescendants() do
		if object.Name == "BagMeter" then
			object.Activated:Fire()
		end
	end
	Mock.step(0.5)
	check(findButton("BAGS"), "the bag meter opens the backpack")
	-- a worker sweeping redraws the open backpack all the time: the buttons must outlive it
	local function named(name: string)
		for _, object in gui:GetDescendants() do
			if object.ClassName == "TextButton" and object.Name == name then
				return object
			end
		end
		return nil
	end
	local bigger, shelf = named("BiggerBag"), findButton("^ SMASH$") or findButton("^ SWAP IN$")
	toServer:FireServer("placeToy", 1) -- changes what the backpack shows
	Mock.step(0.3)
	check(bigger and named("BiggerBag") == bigger, "BIGGER BAG is the same button after a redraw")
	check(shelf and shelf.Parent, "a toy's button is the same after a redraw")
	buttonNamed("^ X$").Activated:Fire()
	Mock.step(0.5)
end

saves.servers(check, { player = player, server = server, shared = shared, character = character })

for _, warning in Mock.warnings do
	print("warning: " .. warning)
end
-- animations: hover, press, reduced motion and closing ------------------------
do
	local Anim = Mock.run(client:FindFirstChild("Anim"))
	local screen = Mock.Instance.new("ScreenGui", gui)
	local button, body = Anim.tile({ Name = "AnimProbe", Parent = screen }, { hover = 1.1, press = 0.9, lift = 4 })
	local scale = body:FindFirstChild("AnimScale")
	button.GuiState = roblox.Enum.GuiState.Hover
	Mock.step(0.1)
	check(math.abs(scale.Scale - 1.1) < 1e-4 and body.Position.Y.Offset == -4, "hover grows and lifts")
	button.GuiState = roblox.Enum.GuiState.Press
	Mock.step(0.1)
	check(math.abs(scale.Scale - 0.9) < 1e-4, "press squashes")
	button.GuiState = roblox.Enum.GuiState.Idle
	Mock.step(0.1)
	check(scale.Scale == 1 and body.Position.Y.Offset == 0, "release rests where it started")
	button.SelectionGained:Fire()
	Mock.step(0.1)
	check(math.abs(scale.Scale - 1.1) < 1e-4, "gamepad selection looks like hover")
	button.SelectionLost:Fire()
	Mock.step(0.1)

	Anim.setReducedMotion(true)
	button.GuiState = roblox.Enum.GuiState.Hover
	Mock.step(0.1)
	check(scale.Scale == 1, "reduced motion keeps buttons still")
	Anim.open(body)
	check(scale.Scale == 1, "reduced motion opens without a pop")
	Anim.setReducedMotion(false)

	local frame = Mock.Instance.new("Frame", screen)
	frame.BackgroundTransparency = 0.25
	Anim.hide(frame)
	Mock.step(0.05)
	Anim.show(frame)
	Mock.step(0.5)
	check(frame.Visible and math.abs(frame.BackgroundTransparency - 0.25) < 1e-4, "showing again cancels a hide")
	Anim.hide(frame)
	Mock.step(0.5)
	check(not frame.Visible and math.abs(frame.BackgroundTransparency - 0.25) < 1e-4, "a hidden thing is left whole")
	Anim.close(screen:FindFirstChild("AnimProbe"))
	check(button.Interactable == false, "a closing button stops answering")
	Mock.step(0.5)
	check(not screen:FindFirstChild("AnimProbe"), "closing destroys")

	local label = Mock.Instance.new("TextLabel", screen)
	Anim.count(label, 5, tostring)
	Anim.count(label, 40, tostring)
	Mock.step(1)
	check(label.Text == "40", "numbers roll to their new value")
	screen:Destroy()
end

print(`OK: {passed} checks passed, {toyCount} toys, coins {save.coins}`)
process.exit(0)
