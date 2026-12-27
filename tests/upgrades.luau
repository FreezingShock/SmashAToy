-- lune run tests/upgrades     (from the game folder)
-- Tiers, levels and prices, what saved levels load as, the tier looks, the stage's math, then the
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
local UpgradeShow = load("UpgradeShow")
local Config = load("Config")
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
	local count, price = Rules.climb(data, Rules.weaponStep(data, Economy, "hammer"), "one")
	check(count == 1 and price == Economy.Weapon.cost[1] and data.toolLevels.hammer == 1 and data.coins == 1e9 - price, "one level")
	count, price = Rules.climb(data, Rules.weaponStep(data, Economy, "hammer"), "tier")
	check(count == 3 and data.toolLevels.hammer == 4 and price == Economy.Weapon.cost[2] + Economy.Weapon.cost[3] + Economy.Weapon.cost[4], "up to the next tier")
	data.toolLevels.hammer = 10
	local bat = Tools.get("bat")
	check(Rules.buyTool(data, bat) and data.toolLevels.bat == 8, "a new weapon arrives at the start of the best one's tier")
	check(Rules.weaponCost(data, Economy, 8) < Economy.Weapon.cost[9] / 3 and Rules.weaponCost(data, Economy, 10) == Economy.Weapon.cost[11], "catching up is cheap")
	data.coins = 0
	count, price = Rules.climb(data, Rules.weaponStep(data, Economy, "bat"), "tier")
	check(count == 0 and price > 0 and data.coins == 0 and data.toolLevels.bat == 8, "no coins, no levels")
	data.coins, data.toolLevels.hammer = 1e15, WEAPON
	check(Rules.climb(data, Rules.weaponStep(data, Economy, "hammer"), "one") == 0, "the top is the top")
	local double, left = Rules.toolPerk(Economy, bat, WEAPON)
	check(math.abs(double - 0.25) < 1e-9 and left == 1, "a plain weapon learns double hits")
	double, left = Rules.toolPerk(Economy, Tools.get("nuke"), WEAPON)
	check(double == 0 and math.abs(left - 0.7) < 1e-9, "a big one recharges sooner")
end

-- saved weapon levels -------------------------------------------------------------------------
do
	check(Rules.load({ version = Rules.VERSION, toolLevels = { hammer = 99, bat = "x" } }, Economy).toolLevels.hammer == WEAPON, "levels are kept in range")
end

-- looks ------------------------------------------------------------------------------------------
local things: { [string]: (number) -> { any } } = {}
for _, tool in Tools.List do
	things[tool.id] = function(tier)
		return UpgradeShow.fromSpecs(ToolModels.dressed(tool.id, tier))
	end
end
for _, id in Economy.GearOrder do
	things["gear " .. id] = function(tier)
		return UpgradeShow.fromSpecs(TierLook.dress(GearModels.get(id, Bags.List[1]), tier))
	end
end
for name, parts in things do
	local plain = parts(0)
	for tier = 1, Tiers.Top do
		local dressed = parts(tier)
		local most = if Tools.get(name) then 90 else #plain + 36 -- weapons may be a model of their own at every tier
		check(#dressed >= #plain and #dressed <= most, `{name} is a richer model at tier {tier}, but not a heavy one: {#plain} to {#dressed}`)
	end
	for _, part in UpgradeShow.fit(parts(Tiers.Top)) do
		local at = part.cf.Position
		check(math.abs(at.X) < 11 and at.Y > -1 and at.Y < 22 and math.abs(at.Z - 1.6) < 11, name .. " stands on the podium")
	end
end

-- the window and the server ---------------------------------------------------------------------
saves.put(42, { Data = { version = Rules.VERSION, coins = 5e6, starter = true, tier = 4, won = {}, upgrades = { buyer = 1 }, toolLevels = { hammer = 2 } },
	MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
Mock.run(Mock.game:GetService("ServerScriptService"):FindFirstChild("Game"))
local events = Mock.game:GetService("ReplicatedStorage")
local state: any, bought: any = nil, nil
events:FindFirstChild("ToClient").OnClientEvent:Connect(function(kind, payload)
	if kind == "state" then
		state = Mock.state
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
local inHand = "nunchucks" -- the hammer's second button buys a tier until it is the one in the hand
local panel = Upgrades.panel(screen, false, { send = function(kind, payload)
	toServer:FireServer(kind, payload)
	Mock.step(0.1)
end, equip = function() end, held = function()
	return inHand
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
local function stands(): boolean -- the thing is on the podium and not hidden behind cubes
	local n = 0
	for _, part in find("Thing"):GetDescendants() do
		if part:IsA("BasePart") then
			n += 1
			if part.Transparency >= 1 then
				return false
			end
		end
	end
	return n > 3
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
check(stands() and cubes() == 0, "the hammer stands on the podium")
local act = find("Act")
press("Act")
check(state.toolLevels.hammer == 3 and bought.key == "weapon" and bought.id == "hammer" and bought.tier == 0, "UPGRADE buys a level of this weapon")
Mock.step(0.15)
check(cubes() > 5 and stands(), "and voxels jump off it")
Mock.step(1)
check(cubes() == 0 and stands(), "then it is still again")
press("Act")
check(state.toolLevels.hammer == 4 and bought.tier == 1 and bought.from == 0, "the next level is a new tier")
Mock.step(1.1)
check(cubes() > 40 and cubes() <= 760 + 60 and not stands(), "cubes shift, within their budget")
Mock.step(4)
check(cubes() == 0 and stands(), "and the new look is there")
local held = player.Backpack:FindFirstChild("Hammer") or character:FindFirstChild("Hammer")
check(held and held:GetAttribute("Tier") == 1, "the weapon in the hand has it too")
press("Tier")
check(state.toolLevels.hammer == 8, "the second button buys a whole tier")
find("Stage").Activated:Fire()
check(cubes() == 0 and stands(), "a click ends the show")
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
Mock.step(1)
local shown = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("WorkerState")
check(shown, "workers are published")

-- requests that make no sense change nothing
local coins = state.coins
for _, payload in { "nope", { id = "nuke", tier = true }, { tier = true }, 5, { id = {} } } :: { any } do
	for _, kind in { "upgradeTool", "buy", "trainWorker", "releaseWorker", "workerOn" } do
		toServer:FireServer(kind, payload)
		Mock.step(0.05)
	end
end
check(state.coins == coins, "nonsense buys nothing")
Mock.step(1.5) -- so many requests at once are held back
toServer:FireServer("buy", { id = "core" })
Mock.step(0.3) -- long enough for the next state to arrive
check(state.coins < coins, "a request may name the thing in a table")

-- closing in the middle of a show leaves nothing running
press("Section_tools")
press("Card_hammer")
inHand = "hammer"
press("Act")
local at, purse = state.toolLevels.hammer, state.coins
local step = Rules.weaponStep(state, Economy, "hammer")
local count, total = Rules.reach(purse, step, "all")
local function said(): boolean
	for _, d in find("Tier"):GetDescendants() do
		if d:IsA("TextLabel") and d.Text == `MAX + {count} LEVELS` then
			return true
		end
	end
	return false
end
check(count > 1 and said(), "the weapon in the hand says how far the coins reach")
press("Tier")
check(state.toolLevels.hammer == at + count and state.coins == purse - (total :: number), "MAX buys every level the coins cover")
Mock.step(5)
warned, purse = nil, state.coins
press("Tier")
check(warned and state.toolLevels.hammer == at + count and state.coins == purse, "with too few coins MAX only says so")
panel.root:Destroy()
Mock.step(1)
print(`OK: {passed} upgrade checks passed`)
