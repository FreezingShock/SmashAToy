-- lune run tests/goals            (from the game folder)
-- The guide card: what it says at each step, what to save for, and its buttons.
local process = require("@lune/process")
local fs = require("@lune/fs")
local Mock = require("./mock")

local root = if fs.isFile("default.project.json") then "." else ".."
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

local _, client, shared = Mock.loadProject(root)
local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local Goals, Economy, Tools, HudLayout = load("Goals"), load("Economy"), load("Tools"), load("HudLayout")

local function state(over: { [string]: any }?): any
	local s: any = {
		coins = 0, sold = true, grabs = 1, bagValue = 0, bagVoxels = 0, capacity = 220, loose = 0, stash = {}, playing = false, tier = 1, clawStage = 1,
		tiers = { { playCost = 20 } }, tools = { hammer = true }, diceKind = 1, diceWorn = 1, diceCount = 3, toolLevels = {}, workers = {}, crew = {},
		upgrades = { claw = { level = 0, cost = 45 }, bag = { level = 0, cost = 35 },
			buyer = { level = 0, cost = 80 }, room = { level = 0, cost = 600 } },
	}
	for key, value in over or {} do
		s[key] = value
	end
	return s
end

-- the loop, in order
local function step(over: { [string]: any }?): (string, any)
	local goal = Goals.now(state(over))
	return if goal.grab then "grab" else Goals.Steps[goal.step].id, goal
end
local id, goal = step()
check(id == "win" and goal.target == "claw" and goal.count == "PLAY 20" and goal.progress == 0, "a new player is not sent to the claw")
id, goal = step({ toy = { name = "Biscuit Bot", left = 600, total = 1000, core = 200 } })
check(id == "smash" and goal.target == "pad" and goal.count == "50%", "smashing does not count the Core out")
id, goal = step({ loose = 12 })
check(id == "grab" and goal.count == "12 LEFT" and not goal.progress, "loose parts")
id, goal = step({ loose = 12, grabs = 0, sold = false })
check(id == "grab" and goal.count == nil, "the first round counts no parts")
check(step({ loose = 3 }) == "grab", "an empty bag sends them for what is lying")
check(step({ loose = 3, looseCore = true, bagValue = 90, bagVoxels = 180 }) == "grab", "a Core is left behind")
check(step({ loose = 30, bagValue = 5, bagVoxels = 8 }) == "sell", "missed parts hold nobody back from selling")
check(step({ loose = 12, coming = true }) == "sell", "parts on their way are as good as in the bag")
check(step({ loose = 1, looseCore = true, coming = true }) == "sell", "a Core on its way is not fetched")
id, goal = step({ bagValue = 40, bagVoxels = 110 })
check(id == "sell" and goal.target == "sell" and goal.count == "BAG 50%", "selling")
id, goal = step({ bagValue = 195, bagVoxels = 1200, endless = true, capacity = 1e9, load = 450 })
check(id == "sell" and goal.count == "1,200 PARTS" and not goal.progress, "a bag that never fills shows its parts, not a share")
for held, said in { [399.9999999999991] = "400 PARTS", [1200.4] = "1,200 PARTS", [1.0000000001] = "1 PART" } do
	id, goal = step({ bagValue = 195, bagVoxels = held, endless = true, capacity = 1e9, load = 450 })
	check(goal.count == said, `{held} in the bag reads {goal.count}, not {said}`)
end
id, goal = step({ bagValue = 90, bagVoxels = 220, toy = { name = "x", left = 1, total = 2 } })
check(id == "sell" and goal.count == "BAG FULL", "a full bag does not come first")
id, goal = step({ stash = { {} } })
check(goal.action == "items", "a waiting toy sends the player to the claw")
-- after a new player's first sale the card moves on to the claw, whatever was left behind
local function sold(over: { [string]: any }): string
	local s = { grabs = 0, loose = 15, looseVoxels = 90, coins = 120 }
	for key, value in over do
		s[key] = value
	end
	return (step(s))
end
check(sold({}) == "win", "parts left on the pad hold a new player back from the claw")
check(sold({ bagValue = 40, bagVoxels = 60 }) == "win", "parts picked up in passing send a new player back to sell")
check(sold({ sold = false }) == "grab", "before the first sale the parts are picked up")
check(sold({ looseCore = true }) == "grab", "a new player leaves a Core behind")
check(sold({ bagValue = 90, bagVoxels = 220 }) == "sell", "a full bag is sold first")
check(sold({ grabs = 1 }) == "grab", "after the first claw play parts count again")
-- out in the hall, whoever buys parts closest by
local function hall(cart: boolean): any
	return Goals.now(state({ bagValue = 40, bagVoxels = 110, won = { x = 1 }, plot = 1, cart = "cart" }), true, cart)
end
check(hall(true).target == "cart" and string.find(hall(true).words, "Rusty"), "Rusty is closer")
check(hall(false).target == "sell", "the counter is closer")
check(Goals.now(state({ bagValue = 40, cart = "cart" }), false, true).target == "sell", "at home it is always the counter")
check(Goals.now(state({ playing = true })) == nil, "shows during the claw game")

-- short on coins for the newest rarity: the card names the Common play that is in reach
local two = { { playCost = 0 }, { playCost = 25 } }
id, goal = step({ tier = 2, coins = 4, tiers = two })
check(goal.target == "claw" and goal.count == "FREE PLAY" and string.find(goal.words, "Common for free"), "no free play offered: " .. goal.words)
id, goal = step({ tier = 2, coins = 20, tiers = { { playCost = 10 }, { playCost = 25 } } })
check(goal.count == "PLAY 10" and string.find(goal.words, "Common for 10"), "the cheaper play: " .. goal.words)
id, goal = step({ tier = 2, coins = 0, tiers = { { playCost = 0 }, { playCost = 0 } } })
check(goal.count == "FREE PLAY" and not string.find(goal.words, "Common"), "a ticket needs no fallback")

-- the claw machine's next step, once it can be paid for, comes before another play
local stage = Economy.ToyTiers[1].stageCost[1]
id, goal = step({ coins = stage })
check(id == "upgrade" and goal.target == "clawUp" and goal.action == "upgrade" and goal.count == `UPGRADE {stage}`, "no upgrade step")
-- a new player is sent to the claw first, however many coins they have
id, goal = step({ coins = stage, grabs = 0 })
check(id == "win" and goal.target == "claw", "asked to upgrade before the first claw play")
check(select(2, step({ coins = stage, grabs = 0, won = { x = 1 } })).target == "clawUp", "the upgrade step comes after the first win")
-- a ticket play says it is free, and how many there are
id, goal = step({ tickets = 3, tiers = { { playCost = 0, ticket = true } } })
check(goal.count == "FREE PLAY, 3 TICKETS" and goal.progress == nil, "a ticket play: " .. tostring(goal.count))
id, goal = step({ tickets = 1, tiers = { { playCost = 0, ticket = true } } })
check(goal.count == "FREE PLAY, 1 TICKET", "one ticket: " .. tostring(goal.count))
check(step({ coins = stage, toy = { name = "x", left = 1, total = 2 } }) == "smash", "not while there is a toy to smash")
id, goal = step({ coins = stage - 1 })
check(goal.target == "claw", "not before it can be paid")
check(id == "win" and goal.count == "1 TO UPGRADE" and goal.progress > 0.9, "the win step says what is left: " .. tostring(goal.count))
check(not Goals.upgraded(state()), "a new save has bought nothing")
check(Goals.upgraded(state({ clawStage = 2 })), "stage")
check(Goals.upgraded(state({ toolLevels = { hammer = 5 } })), "level")
check(Goals.upgraded(state({ built = { later = true } })), "building")

-- what to save for: the next claw machine, however cheap the rest is
local unlock = Goals.unlock(state({ coins = 15 }))
check(unlock.name == "Claw machine stage 2" and not unlock.focus and unlock.progress == 15 / stage and not unlock.ready, "next: " .. unlock.name)
unlock = Goals.unlock(state({ clawStage = #Economy.ToyTiers[1].stageCost + 1 }))
check(unlock.name == "Uncommon claw machine" and unlock.cost == Economy.ToyTiers[2].unlockCost, "next rarity: " .. unlock.name)
local all, maxed = {}, {}
for _, tool in Tools.List do
	all[tool.id], maxed[tool.id] = true, #Economy.Weapon.cost
end
-- at the top of the claw, the cheapest thing left
local top = { tier = #Economy.ToyTiers, clawStage = #Economy.ToyTiers[#Economy.ToyTiers].stageCost + 1, upgrades = {} }
unlock = Goals.unlock(state(top))
check(unlock.name == "Hammer level 1" and unlock.focus.tab == "tools" and unlock.focus.item == "hammer", "cheapest: " .. unlock.name)
top.tools, top.toolLevels, top.upgrades = all, maxed, {}
top.diceKind, top.diceCount = #Economy.Drift.cost, Economy.Drift.start + #Economy.Drift.slots
top.workers, top.crew = { w1 = { kind = "sweeper", name = "Dot", level = 10, stars = 1, look = 1 } }, { "w1" }
unlock = Goals.unlock(state(top))
check(unlock == nil or unlock.focus.tab == "workers", "offers something already maxed")

-- the card ---------------------------------------------------------------------------
local Quest = Mock.require(client:FindFirstChild("Quest"))
for _, view in { { 1280, 720 }, { 844, 390 }, { 667, 375 } } do
	local layout = HudLayout.get(view[1], view[2], false)
	local shown, homes, played, opened = 0, 0, 0, {}
	local quest = Quest.new(Mock.Instance.new("Frame"), layout, {
		show = function()
			shown += 1
		end,
		play = function()
			played += 1
		end,
		home = function()
			homes += 1
		end,
		open = function(name)
			table.insert(opened, name)
		end,
	})
	local function find(name: string): any
		for _, child in quest.root:GetDescendants() do
			if child.Name == name then
				return child
			end
		end
		return nil
	end
	-- the road waits for the first upgrade, so the four steps stay up until the loop has gone round once
	local function seasoned(): any
		return state({ toolLevels = { hammer = 5 } })
	end
	quest.draw(state())
	check(not find("RoadPanel").Visible and find("Strip").Visible, "the road covers the steps before the first upgrade")
	quest.draw(seasoned())
	quest.setVisible(true)
	Mock.step(1)
	local button = find("QuestButton")
	local function press(studs: number?): string
		quest.near(studs)
		button.Activated:Fire()
		return button:FindFirstChild("Body"):FindFirstChild("Label").Text
	end
	check(quest.root.Visible and find("Done") == nil, "a first draw celebrates")
	-- the road stands over the card from the first upgrade, and a press shows all of it
	check(find("Road").Visible and string.find(find("NextWords").Text, "NEXT: COMMON II", 1, true), "no road after the first upgrade")
	find("RoadButton").Activated:Fire()
	check(opened[1] == "progress", "the road does not open PROGRESS")
	table.clear(opened)
	-- the button beside the card hides the road and brings it back (Hud redraws on the setting)
	local height = find("Strip").Size.Y.Offset
	local function flip()
		find("RoadToggle").Activated:Fire()
		quest.draw(seasoned())
		Mock.step(1)
	end
	check(find("RoadPanel").Visible and not find("Strip").Visible, "the road does not stand in the strip's place")
	flip()
	check(not find("RoadPanel").Visible and find("Strip").Visible, "the button does not hide the road")
	-- the strip's ticket is drawn for one height: resized under it, the game showed through
	check(find("Strip").Size.Y.Offset == height, "the strip changed height")
	flip()
	check(find("RoadPanel").Visible, "the button does not bring the road back")
	-- V and R3 do what the button does
	for _, name in { "V", "ButtonR3" } do
		for _ = 1, 2 do
			local was = find("RoadPanel").Visible
			Mock.game:GetService("UserInputService").InputBegan:Fire({ KeyCode = require("@lune/roblox").Enum.KeyCode[name] }, false)
			quest.draw(seasoned())
			Mock.step(1)
			check(find("RoadPanel").Visible ~= was, name .. " does not show or hide the road")
		end
	end
	quest.aside(true)
	Mock.step(1)
	check(not find("RoadPanel").Visible and not find("RoadToggle").Visible and find("Strip").Visible, "the road stays up under an open phone chat")
	quest.aside(false)
	Mock.step(1)
	check(find("RoadPanel").Visible and find("RoadToggle").Visible, "the road does not come back when the chat closes")
	quest.draw(state({ grabs = 0, won = {} }))
	check(not find("Road").Visible and not find("UpNext").Visible, "a road before the first claw win")
	quest.draw(seasoned())
	check(press(40) == "SHOW ME" and shown == 1, "far from the claw")
	check(press(8) == "PLAY" and played == 1 and #opened == 0, "no PLAY at the claw")
	check(press(300) == "MY ARCADE" and homes == 1, "no way home")

	check(not find("Drawer").Visible, "drawer starts open")
	find("Card").Activated:Fire()
	Mock.step(1)
	check(find("Drawer").Visible, "tapping does not open the drawer")
	-- the price ends before its button, however long it is; pop-ups are told where the drawer begins
	local price, look = find("Price"), find("UnlockButton")
	check(price.AnchorPoint.X == 1 and price.Position.X.Offset <= layout.hint.width - 16 - look.Size.X.Offset,
		"the price runs under the button")
	check(quest.drawerTop() ~= nil, "nobody knows the drawer is open")
	check(string.find(find("UnlockName").Text, "Claw machine stage 2", 1, true), "no next unlock")
	quest.draw(state({ coins = Economy.ToyTiers[1].stageCost[1] }))
	check(find("UnlockPrice").Text == "READY!" and find("Badge").Visible, "an affordable unlock is not flagged")
	find("UnlockButton").Activated:Fire()
	Mock.step(1)
	check(shown == 2 and #opened == 0 and not find("Drawer").Visible, "the claw's row does not point at the sign")
	check(press(40) == "SHOW ME", "far from the sign")
	check(press(8) == "UPGRADE" and opened[1] == "clawpath", "no UPGRADE at the sign")
	quest.draw(seasoned())

	quest.draw(state({ toy = { name = "Biscuit Bot", left = 900, total = 1000 } }))
	check(find("Done") ~= nil, "no celebration for winning a toy")
	-- opened over a stamp, the drawer keeps its lines: the stamp steps above it
	local function stampBottom(): number
		return find("Done").Position.Y.Offset
	end
	local under = stampBottom()
	find("Card").Activated:Fire()
	Mock.step(0.1)
	check(find("Drawer").Visible and stampBottom() <= -(find("Drawer").Size.Y.Offset + 16), "the DONE! stamp covers the open drawer")
	find("Card").Activated:Fire()
	Mock.step(0.1)
	check(stampBottom() == under, "the stamp does not come back down")
	check(string.find(find("Words").Text, if layout.compact then "Smash" else "Biscuit Bot", 1, true), "words: " .. find("Words").Text)
	Mock.step(3)
	check(find("Done") == nil, "the stamp stays")
	quest.draw(seasoned())
	check(find("Done") == nil, "going backwards is not finishing")
	quest.setVisible(false)
	check(not quest.root.Visible, "the guide switch does not hide it")
end

print(`OK: {passed} checks passed`)
process.exit(0)
