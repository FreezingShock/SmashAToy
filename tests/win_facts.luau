-- lune run tests/win_facts
-- What a won toy says beyond its price (shared/WinFacts), the reveal's side cards made of it, and pressing
-- through the count: one set of words, whenever the press comes.
local roblox = require("@lune/roblox")
local Mock = require("./mock")

local _, client, shared = Mock.loadProject(".")
local function load(name: string): any
	return Mock.require(shared:FindFirstChild(name))
end
local function screen(name: string): any
	return Mock.require(client:FindFirstChild(name))
end
local Economy, Rules, WinFacts = load("Economy"), load("Rules"), load("WinFacts")
local checks = 0
local function check(ok: any, what: string)
	checks += 1
	assert(ok, "FAILED: " .. what)
end

-- records ------------------------------------------------------------------------------
local data = Rules.newData()
local first = WinFacts.record(data, 400, 100, 0, 0)
check(not first.rarest and not first.payout, "the first toy beats nothing")
check(data.bestOdds == 400 and data.bestPayout == 100, "but it is the record")
local close = WinFacts.record(data, 420, 110, 0, 0)
check(not close.rarest and not close.payout and data.bestOdds == 420 and data.bestPayout == 110, "a hair over it counts, quietly")
local both = WinFacts.record(data, 9000, 5000, 0, 0)
check(both.rarest == 420 and both.payout == 110, "a clear one says what it beat")
local worse = WinFacts.record(data, 14, 20, 0, 0)
check(not worse.rarest and not worse.payout and data.bestOdds == 9000 and data.bestPayout == 5000, "a lesser win changes nothing")
local common = Rules.newData()
WinFacts.record(common, 5, 1, 0, 0)
check(not WinFacts.record(common, 20, 1, 0, 0).rarest, "1 in 20 is never called rare")
local again = Rules.sanitize({ version = Rules.VERSION, bestOdds = 77, bestPayout = 8 }, Economy)
check(again.bestOdds == 77 and again.bestPayout == 8, "the records are saved")
local older = Rules.sanitize({ version = Rules.VERSION }, Economy)
check(older.bestOdds == 0 and older.bestPayout == 0, "a save from before starts without")

-- a save from before the records: its book stands in for them
local pools, odds = { { "a", "b" }, { "c" } }, { 90, 10 }
older.won = { a = 3, c = 1 }
local rare, pay = WinFacts.past(older, Economy, pools, odds, 1, "a")
check(math.abs(rare - 10) < 1e-6 and pay == Economy.ToyTiers[2].value * Economy.Worth, "the rarest toy it holds is the one to beat")
older.won = { a = 1 }
check(WinFacts.past(older, Economy, pools, odds, 1, "a") == 0, "the toy being won does not count as before")

local set = WinFacts.set({ won = { a = 2, x = 1 } }, { "a", "b" })
check(set.found == 1 and set.total == 2, "the set counts its own toys")
local goal = WinFacts.goal(data, Economy, Rules.nextClawStep(data, Economy).cost / 2)
check(goal.name == "Claw Stage 2" and math.abs(goal.share - 0.5) < 0.01, "half of the next stage")
data.tier, data.clawStage = #Economy.ToyTiers, #Economy.StageValue
check(WinFacts.goal(data, Economy, 1) == nil, "nothing to save for at the top")
local soft, hard = WinFacts.hits(data, Economy, 10), WinFacts.hits(data, Economy, 10000)
check(soft.tool == "hammer" and soft.count >= 1 and hard.count > soft.count, "a tougher toy takes more hits")

-- cards --------------------------------------------------------------------------------
local Cards = screen("RevealCards")
local function result(more: any): any
	local out: any = { id = "burger_frog", chance = 1 / 14, grade = "Win", gradeMult = 1, gold = 1, bonus = 0.01, value = 100, core = 20, won = 3,
		set = { found = 4, total = 9 }, bests = {}, goal = { name = "Claw Stage 2", share = 0.6 }, hits = { count = 5, tool = "hammer" } }
	for key, value in more do
		out[key] = value
	end
	return out
end
local gold = roblox.Color3.new(1, 1, 0)
local function specs(tier: number, more: any): { any }
	return Cards.specs({ tier = tier, color = gold }, result(more))
end
local before = 0
for tier = 1, 7 do
	for _, more in { {}, { won = 1 }, { grade = "Mint", gradeMult = 1.25 }, { bests = { rarest = 60 } }, { won = 1, grade = "Mint", gradeMult = 1.25, bests = { rarest = 60, payout = 5 } } } :: { any } do
		local list = specs(tier, more)
		local sides = { 0, 0 }
		for _, spec in list do
			sides[if spec.right then 2 else 1] += 1
		end
		check(list[1].title == "Smash Value" and list[2].title == "Core Value", "both values are always there")
		check(sides[1] <= 3 and sides[2] <= 3, "three a side at most")
		check((list[3].best == true) == (more.bests ~= nil), "Your best only when it is true")
	end
	local plain = #specs(tier, {})
	check(plain >= before, "a rarer toy never shows fewer")
	before = plain
end
check(#specs(1, {}) == 3, "a plain Common shows three")
check(#specs(7, { won = 1, bests = { rarest = 60 } }) == 6, "a Divine has every place taken")
check(specs(1, { won = 1, set = { found = 9, total = 9 } })[3].text == "COMPLETE!", "the last toy completes its set")

-- pressing ----------------------------------------------------------------------------
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 1
Mock.localPlayer = player
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
local page = Mock.Instance.new("Frame", Mock.Instance.new("ScreenGui", Mock.Instance.new("PlayerGui", player)))
screen("ClawHud").page = function()
	return page, false, 1
end
local function reveals(): number
	local n = 0
	for _, child in page:GetChildren() do
		n += if child.Name == "Reveal" then 1 else 0
	end
	return n
end
for _, at in { 0, 0.3, 0.8, 1.6 } do
	local s: any = { tier = 5, color = gold, pace = 1, done = false, hurried = at == 0 }
	Mock.task.spawn(Cards.show, s, result({ won = 1, chance = 1 / 2e6, bests = { rarest = 60 } }), function()
		return true
	end)
	Mock.step(math.max(at, 0.05))
	if at > 0 then
		s.finish()
	end
	check(s.done and reveals() == 1, `one reveal after a press at {at} s`)
	Mock.step(4)
	local shown, continues = 0, 0
	for _, d in s.layer:GetDescendants() do
		shown += if (d.Name == "Card" or d.Name == "Best") and d.Visible then 1 else 0
		continues += if d.Name == "Continue" then 1 else 0
	end
	check(shown == 6 and continues == 1, `every card and one TO CONTINUE after a press at {at} s ({shown}, {continues})`)
	if at == 0 then -- the panel follows the controls in use
		local input = Mock.game:GetService("UserInputService")
		local key = s.layer:FindFirstChild("Continue", true):FindFirstChild("Key", true)
		for kind, says in { Gamepad1 = "A", Touch = "TAP", MouseMovement = "SPACE" } do
			input.LastInputTypeChanged:Fire(roblox.Enum.UserInputType[kind])
			check(key.Text == says, `{kind}: press {says} ({key.Text})`)
		end
	end
	s.layer:Destroy()
end

-- a toy the claw still holds: only what it is worth, its core and the collection beside it, and nothing to press
do
	local s: any = { tier = 5, color = gold, pace = 1, done = false }
	Mock.task.spawn(Cards.show, s, result({ won = 1, chance = 1 / 2e6, bests = { rarest = 60 } }), function()
		return true
	end, true)
	Mock.step(6)
	local cards = 0
	for _, d in s.layer:GetDescendants() do
		check(d.Name ~= "Continue", "no TO CONTINUE in the claw's hand")
		cards += if (d.Name == "Card" or d.Name == "Best") and d.Visible then 1 else 0
	end
	check(cards == 3, `three cards ({cards})`)
	check(s.done, "and then it goes on")
	s.layer:Destroy()
end

print(`OK: {checks} win facts checks`)
