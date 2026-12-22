-- lune run tests/upgrades     (from the game folder)
-- Tiers, levels and prices, what old saves turn into, the tier looks, the stage's math, then the
-- UPGRADES window with its voxel shift, and buying on the server through the mock engine.
local Mock = require("./mock")
local saves = require("./saves")
local roblox = require("@lune/roblox")
local _, client, shared = Mock.loadProject(".")
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end
local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local models = shared:FindFirstChild("Models")
local Bags, Economy, Rules, Tiers, Tools, Workers = load("Bags"), load("Economy"), load("Rules"), load("Tiers"), load("Tools"), load("Workers")
local ClawMorph, Outfit, UpgradeShow = load("ClawMorph"), load("Outfit"), load("UpgradeShow")
local TierLook, GearModels, ToolModels = Mock.require(models:FindFirstChild("TierLook")), Mock.require(models:FindFirstChild("GearModels")),
	Mock.require(models:FindFirstChild("ToolModels"))
local WEAPON = #Economy.Weapon.cost

-- tiers ------------------------------------------------------------------------------------
for _, max in { 10, 15, 20 } do
	for tier = 1, Tiers.Top do
		local start = Tiers.start(tier, max)
		check(Tiers.of(start, max) == tier and Tiers.of(start - 1, max) == tier - 1, `tier {tier} of {max} starts where it says`)
	end
	check(Tiers.of(0, max) == 0 and Tiers.of(max, max) == Tiers.Top and Tiers.next(max, max) == nil, "the last level is the top tier")
end

-- every table is as long as its price list, and prices climb
for id, upgrade in Economy.Upgrades do
	check(#upgrade[Rules.StatField[id]] == #upgrade.cost + 1, id .. " has a value for every level")
	for i = 2, #upgrade.cost do
		check(upgrade.cost[i] > upgrade.cost[i - 1], `{id} level {i} costs more than the one before`)
	end
	check(table.find(Economy.GearOrder, id), id .. " is in the list")
end
check(#Economy.Weapon.damage == WEAPON + 1, "a damage for every weapon level")
for i = 2, WEAPON do
	check(Economy.Weapon.cost[i] > Economy.Weapon.cost[i - 1] and Economy.Weapon.damage[i] > Economy.Weapon.damage[i - 1], "weapon levels climb")
end

-- levels -------------------------------------------------------------------------------------
do
	local data = Rules.newData()
	data.coins = 1e9
	local count, price = Rules.climb(data, Rules.weaponStep(data, Economy, "hammer"), false)
	check(count == 1 and price == Economy.Weapon.cost[1] and data.toolLevels.hammer == 1 and data.coins == 1e9 - price, "one level")
	count, price = Rules.climb(data, Rules.weaponStep(data, Economy, "hammer"), true)
	check(count == 3 and data.toolLevels.hammer == 4 and price == Economy.Weapon.cost[2] + Economy.Weapon.cost[3] + Economy.Weapon.cost[4], "up to the next tier")
	data.toolLevels.hammer = 10
	local bat = Tools.get("bat")
	check(Rules.buyTool(data, bat) and data.toolLevels.bat == 8, "a new weapon arrives at the start of the best one's tier")
	check(Rules.weaponCost(data, Economy, 8) < Economy.Weapon.cost[9] / 3 and Rules.weaponCost(data, Economy, 10) == Economy.Weapon.cost[11], "catching up is cheap")
	data.coins = 0
	count, price = Rules.climb(data, Rules.weaponStep(data, Economy, "bat"), true)
	check(count == 0 and price > 0 and data.coins == 0 and data.toolLevels.bat == 8, "no coins, no levels")
	data.coins, data.toolLevels.hammer = 1e15, WEAPON
	check(Rules.climb(data, Rules.weaponStep(data, Economy, "hammer"), false) == 0, "the top is the top")
	local double, left = Rules.toolPerk(Economy, bat, WEAPON)
	check(math.abs(double - 0.25) < 1e-9 and left == 1, "a plain weapon learns double hits")
	double, left = Rules.toolPerk(Economy, Tools.get("nuke"), WEAPON)
	check(double == 0 and math.abs(left - 0.7) < 1e-9, "a big one recharges sooner")
end

-- old saves ------------------------------------------------------------------------------------
do
	local old = { version = 1, coins = 77, upgrades = { hammer = 14, claw = 3 }, tools = { bat = true, gone = true }, workers = { sweeper = 5, basher = 1 } }
	local new = Rules.load(old, Economy)
	check(new.version == 2 and new.coins == 77 and new.upgrades.claw == 3 and new.upgrades.hammer == nil, "an old save loads")
	check(new.toolLevels.hammer == 14 and new.toolLevels.bat == 14 and new.toolLevels.gone == 14, "every weapon keeps the hammer's level")
	for level = 0, 16 do -- damage was 10 x 1.45 ^ level
		check(math.abs(Economy.Weapon.damage[level + 1] / (10 * 1.45 ^ level) - 1) < 0.06, `level {level} hits as hard as before`)
	end
	check(new.workers.sweeper == 9 and new.workers.basher == 1, "workers keep their strength on the longer scale")
	check(Rules.load(new, Economy).workers.sweeper == 9, "and it happens only once")
	check(Rules.load({ version = 2, toolLevels = { hammer = 99, bat = "x" } }, Economy).toolLevels.hammer == WEAPON, "levels are kept in range")
end

-- looks ------------------------------------------------------------------------------------------
local things: { [string]: (number) -> { any } } = {}
for _, tool in Tools.List do
	things[tool.id] = function(tier)
		return UpgradeShow.fromSpecs(TierLook.dress(ToolModels[tool.id], tier))
	end
end
for _, id in Economy.GearOrder do
	things["gear " .. id] = function(tier)
		return UpgradeShow.fromSpecs(TierLook.dress(GearModels.get(id, Bags.List[tier + 1]), tier))
	end
end
for _, worker in Workers.List do
	things[worker.id] = function(tier)
		return UpgradeShow.fromModel(Outfit.build(worker.cast, tier, roblox.CFrame.identity))
	end
end
for name, parts in things do
	local plain = parts(0)
	for tier = 1, Tiers.Top do
		local dressed = parts(tier)
		check(#dressed > #plain and #dressed <= #plain + 36, `{name} gains a few pieces at tier {tier}, {#dressed - #plain}`)
	end
	for _, part in UpgradeShow.fit(parts(Tiers.Top)) do
		local at = part.cf.Position
		check(math.abs(at.X) < 11 and at.Y > -1 and at.Y < 22 and math.abs(at.Z - 1.6) < 11, name .. " stands on the podium")
	end
end

-- the ripple ends where it began, and the shift ends when it says
do
	local parts = UpgradeShow.fit(things.hammer(2))
	for _, chunk in ClawMorph.chunks(parts, 120) do
		for _, t in { 0, UpgradeShow.Ripple } do
			local cf, size = UpgradeShow.ripple(chunk, t, roblox.Color3.new(1, 1, 1))
			check((cf.Position - chunk.cf.Position).Magnitude < 1e-3 and size == chunk.size, "a rippling cube goes home")
		end
	end
	for grand = 1, 3 do
		local times, before = ClawMorph.times(grand), -1
		local seconds = UpgradeShow.seconds(times, grand)
		check(seconds > 2 and seconds < 4.5, `shift {grand} takes {seconds} s`)
		for i = 0, 40 do
			local t = UpgradeShow.warp(times, grand, seconds * i / 40)
			check(t > before, "time only runs forward")
			before = t
		end
		check(math.abs(before - times.total) < 1e-6, "and arrives at the end")
	end
	for tier = 1, Tiers.Top do
		check(#ClawMorph.word(Tiers.get(tier).name) >= 11 * #Tiers.get(tier).name * 0.7, Tiers.get(tier).name .. " can be spelled in cubes")
	end
	check(#ClawMorph.word("Yours") > 30 and #ClawMorph.word("Hired") > 30, "so can the words for new things")
end

-- the window and the server ---------------------------------------------------------------------
saves.put(42, { Data = { version = Rules.VERSION, coins = 5e6, starter = true, tier = 4, won = {}, upgrades = { claw = 1 }, toolLevels = { hammer = 2 } },
	MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
Mock.run(Mock.game:GetService("ServerScriptService"):FindFirstChild("Game"))
local events = Mock.game:GetService("ReplicatedStorage")
local state: any, bought: any = nil, nil
events:FindFirstChild("ToClient").OnClientEvent:Connect(function(kind, payload)
	if kind == "state" then
		state = payload
	elseif kind == "bought" then
		bought = payload
	end
end)
local Players = Mock.game:GetService("Players")
local player = Mock.Instance.new("Player")
player.Name, player.DisplayName = "Tester", "Tester"
rawget(player, "_props").UserId = 42
Mock.Instance.new("PlayerGui", player)
Mock.Instance.new("Backpack", player)
Mock.localPlayer = player
rawget(Players, "_props").LocalPlayer = player
local character = Mock.Instance.new("Model", Mock.workspace)
Mock.Instance.new("Part", character).Name = "HumanoidRootPart"
Mock.Instance.new("Humanoid", character)
player.Character = character
player.Parent = Players
Players.PlayerAdded:Fire(player)
Mock.step(1)
local toServer = events:FindFirstChild("ToServer")
toServer:FireServer("ready")
Mock.step(0.5)
check(state and state.toolLevels.hammer == 2, "the client is told the levels")

local Upgrades = Mock.require(client:FindFirstChild("Upgrades"))
local screen = Mock.Instance.new("Frame")
local warned = nil
local panel = Upgrades.panel(screen, false, { send = function(kind, payload)
	toServer:FireServer(kind, payload)
	Mock.step(0.1)
end, equip = function() end, held = function()
	return "hammer"
end, warn = function(text)
	warned = text
end } :: any, "tools", "hammer")
local function find(name: string): any
	for _, d in screen:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	return nil
end
local function press(name: string)
	find(name).Activated:Fire()
	Mock.step(0.05)
	panel.draw(state)
	Mock.step(0.05)
end
local function cubes(): number
	local folder = find("Cubes")
	local n = 0
	for _, part in if folder then folder:GetChildren() else {} do
		n += if part.Transparency < 1 then 1 else 0
	end
	return n
end
panel.draw(state)
Mock.step(0.1)
check(find("Thing") and #find("Thing"):GetChildren() > 3 and cubes() == 0, "the hammer stands on the podium")
local act = find("Act")
press("Act")
check(state.toolLevels.hammer == 3 and bought.key == "weapon" and bought.id == "hammer" and bought.tier == 0, "UPGRADE buys a level of this weapon")
check(cubes() > 20 and not find("Thing"), "and it ripples in cubes")
Mock.step(1)
check(cubes() == 0 and find("Thing"), "then stands there again")
press("Act")
check(state.toolLevels.hammer == 4 and bought.tier == 1 and bought.from == 0, "the next level is a new tier")
Mock.step(1.7)
check(cubes() > 40 and cubes() <= 220 + 60, "cubes shift, within their budget")
Mock.step(4)
check(cubes() == 0 and find("Thing"), "and the new look is there")
local held = player.Backpack:FindFirstChild("Hammer") or character:FindFirstChild("Hammer")
check(held and held:GetAttribute("Tier") == 1, "the weapon in the hand has it too")
press("Tier")
check(state.toolLevels.hammer == 8, "the second button buys a whole tier")
find("Stage").Activated:Fire()
check(cubes() == 0, "a click ends the show")
press("Act")
press("Act")
check(state.toolLevels.hammer == 10, "quick presses all count")
check(find("Act") == act, "on the same button")
press("Card_bat")
local before = state.coins
press("Act")
check(state.tools.bat and state.toolLevels.bat == 8 and state.coins == before - Tools.get("bat").cost, "a new weapon arrives strong")
press("Section_gear")
for _, id in Economy.GearOrder do
	press("Card_" .. id)
	local level = state.upgrades[id].level
	press("Act")
	check(state.upgrades[id].level == level + 1 and bought.key == "gear", id .. " goes up a level")
end
press("Section_workers")
press("Card_basher")
press("Act")
check(state.workers.basher == 1 and bought.key == "worker", "Bo is hired")
press("Act")
check(state.workers.basher == 2, "and reaches the next tier")
Mock.step(1)
local shown = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("WorkerState")
check(shown, "workers are published")

-- requests that make no sense change nothing
local coins = state.coins
for _, payload in { "nope", { id = "nuke", tier = true }, { tier = true }, 5, { id = {} } } :: { any } do
	for _, kind in { "upgradeTool", "buy", "hire" } do
		toServer:FireServer(kind, payload)
		Mock.step(0.05)
	end
end
check(state.coins == coins, "nonsense buys nothing")
Mock.step(1.5) -- so many requests at once are held back
toServer:FireServer("hire", { id = "stocker" })
Mock.step(0.1)
check(state.workers.stocker == 1, "a request may name the thing in a table")

-- closing in the middle of a show leaves nothing running
press("Section_tools")
press("Card_hammer")
press("Act")
panel.root:Destroy()
Mock.step(1)
print(`OK: {passed} upgrade checks passed`)
