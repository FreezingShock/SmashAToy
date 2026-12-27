-- lune run tests/claw_held            (from the game folder)
-- The toy in the claw's hand: every toy in every size hangs from the palm with the prongs at its sides, a die's change ends as
-- exactly one toy in the size it should have, and the last die leaves what the server says was won.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Mock = require("./mock")

local root = if fs.isFile("default.project.json") then "." else ".."
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

local _, client, shared = Mock.loadProject(root)
local function load(name)
	return Mock.require(shared:FindFirstChild(name))
end
local Config, Drift, Economy = load("Config"), load("Drift"), load("Economy")
local ClawHeld, ToyModel = Mock.require(client:FindFirstChild("ClawHeld")), Mock.require(client:FindFirstChild("ToyModel"))
local K = Config.Claw
local hub = roblox.CFrame.new(0, 20, 0)

local function take(id: string, trait: string?, size: string?): any
	local grid = ToyModel.data(id).grid
	local toy = ToyModel.new(Mock.workspace, id, K.ToySize / math.max(grid[1], grid[2], grid[3]), roblox.CFrame.new(0, 14, 0), trait, size, "glow", nil, true)
	return ClawHeld.new({}, toy, { id = id, trait = trait, size = size }, hub)
end

-- every toy, in the sizes at both ends and none
local wide, all = 0, 0
for _, file in shared:FindFirstChild("Toys"):GetChildren() do
	local id = file.Name
	local held = take(id)
	for _, size in { "tiny", false, "colossal" } :: { any } do
		held:turn({ id = id, size = size or nil }, Mock.workspace, roblox.Color3.new(1, 1, 1))
		held:settle(1)
		held:finish()
		local top = held.offset.Position.Y + held.toy.height
		check(top <= -K.PalmBelow + 1e-3, `{id}, {size}: it hangs under the palm, not in it`)
		check(math.abs(held.offset.Position.X) + math.abs(held.offset.Position.Z) < 1e-3, `{id}: in the middle of the claw`)
		check(#held.g.fit == #K.Prongs, "each prong has an angle of its own")
		for _, fit in held.g.fit do
			check(fit == fit and math.abs(fit) < 1, `{id}, {size}: no prong turns over ({fit})`)
			all += 1
			wide += if fit >= 0.7 then 1 else 0
		end
	end
	held.toy:destroy()
end
check(wide / all < 0.25, `few toys are wider than the claw opens ({wide} of {all})`)

-- what a die changes
local function change(from: any, to: any, kind: string?)
	local held = take(from.id, from.trait, from.size)
	held:settle(1)
	local before = held.toy.height
	check(held:turn(to, Mock.workspace, roblox.Color3.new(1, 1, 1)) == kind, `{kind}: it says what changed`)
	for _ = 1, 40 do
		Mock.step(1 / 60)
		held:step()
	end
	check(held.change == nil, `{kind}: it is over in time`)
	local models = 0
	for _, one in Mock.workspace:GetChildren() do
		models += if one.Name == from.id or one.Name == to.id then 1 else 0
		check(one.Name ~= "TurnLine", "the line of light is gone")
	end
	check(models == 1, `{kind}: one toy is left ({models})`)
	for i = 1, held.toy.solid do
		check(held.toy.parts[i].LocalTransparencyModifier == 0, "and all of it shows")
	end
	local after = held.toy.height
	held.toy:destroy()
	return before, after
end
local before, after = change({ id = "arcade_ape" }, { id = "arcade_ape", size = "large" }, "size")
check(after > before * 1.15, "a larger size can be seen")
before, after = change({ id = "arcade_ape", size = "small" }, { id = "arcade_ape", size = "tiny" }, "size")
check(after < before * 0.8, "and so can a smaller one")
before, after = change({ id = "arcade_ape", size = "huge" }, { id = "arcade_ape", size = "huge", trait = "golden" }, "trait")
check(math.abs(before - after) < 0.01, "a new trait leaves the size alone")
change({ id = "arcade_ape" }, { id = "bumble_blimp", size = "colossal", trait = "fiery" }, "toy")
change({ id = "arcade_ape" }, { id = "arcade_ape" }, nil)

do -- its floating name was put away before the claw came: showing the toy again does not bring it back
	local grid = ToyModel.data("arcade_ape").grid
	local toy = ToyModel.new(Mock.workspace, "arcade_ape", K.ToySize / grid[2], roblox.CFrame.new(), nil, "huge", "label")
	toy:label(false)
	toy:paint(roblox.Color3.new())
	toy:paint(nil)
	check(toy.aura:FindFirstChild("Label").Enabled == false, "no name floats over the revealed toy")
	toy:destroy()
end

-- the hand ends with what the server gives, whatever is rolled
math.randomseed(11)
local ids = {}
for _, file in shared:FindFirstChild("Toys"):GetChildren() do
	table.insert(ids, file.Name)
end
local RARE = { "grow", "enchant", "rankup", "mythic", "bigbang", "divine", "none", "gold" }
local traits = { "golden", "fiery", "galaxy" }
local sizes = { false, "tiny", "large", "huge" } :: { any }
for _ = 1, 400 do
	local toys, cards = {}, {}
	for i = 1, #K.Cells do
		toys[i] = { id = ids[math.random(#ids)], x = 0, z = 0, yaw = 0, rarity = math.random(1, 6), size = sizes[math.random(4)] or nil }
	end
	for i = 1, 4 do
		local kind = RARE[math.random(#RARE)]
		cards[i] = { id = kind, trait = if kind == "enchant" or kind == "bigbang" or kind == "divine" then traits[math.random(3)] else nil }
	end
	local index = math.random(#toys)
	local prize = toys[index]
	local into = Drift.become(table.clone(cards), prize, prize.rarity, function(tier)
		return `toy_of_{tier}`
	end)
	local look = ClawHeld.after(cards, #cards, toys, index, into, 1)
	check(look.id == into.id and look.trait == into.trait and look.size == into.size and look.rarity == into.tier, "the last die leaves what was won")
	local start = ClawHeld.after(cards, 0, toys, index, into, 1)
	check(start.id == prize.id and start.size == prize.size, "and the first one starts from what was grabbed")
end

-- held out to the player: the claw is behind it, whatever its size, with the tips a little under its feet
for _, id in { "boba_axolotl", "stormforge_titan", "orrery_dragon" } do
	for _, size in { "tiny", "colossal" } do
		local held = take(id, nil, size)
		held:settle(1)
		held:present(1)
		held:step()
		local toy = held.toy
		check(held:out() - math.min(toy.wide * held.size / 2, 1.2) > 1.1, `{id}, {size}: the claw stands clear behind it`)
		check(held.offset.Position.Y > -K.TipBelow and held.offset.Position.Y < -1, `{id}, {size}: its tips show under the toy`)
		held.spin = math.pi
		held:step()
		check(math.abs(held.offset.Position.X) < 1e-6 and held:out() > 1.1, "it turns on its own place, not round the claw")
		held.spin = 0
		held:present(0)
		check(math.abs(held:out()) < 1e-6, "and goes back into the claw")
	end
end

print(`OK: {passed} checks passed`)
