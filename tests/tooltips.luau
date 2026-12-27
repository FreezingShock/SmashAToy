-- lune run tests/tooltips        (from the game folder)
-- The shared tooltip: where it goes, what opens and closes it, and that every tip can be drawn.
local process = require("@lune/process")
local fs = require("@lune/fs")
local Roblox = require("@lune/roblox")
local Mock = require("./mock")
local saves = require("./saves")

local root = if fs.isFile("default.project.json") then "." else ".."
local Enum, Vector2, Rect, UDim2 = Roblox.Enum, Roblox.Vector2, Roblox.Rect, Roblox.UDim2
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

local _, client, shared = Mock.loadProject(root)
local function load(name: string): any
	return Mock.require(client:FindFirstChild(name) or shared:FindFirstChild(name))
end
local Tooltip, TooltipCard, Tips = load("Tooltip"), load("TooltipCard"), load("Tips")
local Rules, Store, Tools = load("Rules"), load("Store"), load("Tools")
local Rarity, Traits, Economy = load("Rarity"), load("Traits"), load("Economy")
local Sheet, Drawn = load("IconSheet").Icons, load("Icons").Art

-- where a card goes ---------------------------------------------------------------
do
	local screen, size = Vector2.new(1280, 720), Vector2.new(300, 200)
	local side, corner, along = Tooltip.place(Rect.new(20, 300, 120, 360), size, screen, "right")
	check(side == "right" and corner.X >= 120 and math.abs(along - 0.5) < 0.01, "beside a button on the left edge")
	side = Tooltip.place(Rect.new(1180, 300, 1260, 360), size, screen, "right")
	check(side == "left", "no room on the right: it goes to the left")
	side, corner, along = Tooltip.place(Rect.new(1100, 10, 1270, 60), size, screen, "bottom")
	check(side == "bottom" and corner.X + size.X <= 1272 and along > 0.5, "in the corner it slides in, and the pointer stays on the target")
	for x = 0, 1240, 155 do
		for y = 0, 680, 85 do
			for _, want in { "right", "left", "top", "bottom" } do
				local target = Rect.new(x, y, x + 40, y + 40)
				local _, at, share = Tooltip.place(target, size, screen, want)
				check(at.X >= 8 and at.Y >= 8 and at.X + 300 <= 1272 and at.Y + 200 <= 712 and share >= 0 and share <= 1, `on the screen from {x}, {y} {want}`)
				check(at.X >= x + 40 or at.X + 300 <= x or at.Y >= y + 40 or at.Y + 200 <= y, `clear of its target at {x}, {y} {want}`)
			end
		end
	end
end

-- what opens and closes it ------------------------------------------------------------
local gui = Mock.Instance.new("ScreenGui")
gui.Parent = Mock.workspace
local home = Mock.Instance.new("Frame")
home.Parent = gui
local scale = Mock.Instance.new("UIScale")
scale.Scale = 1
scale.Parent = home
local compact = false
Tooltip.mount(home, scale, function()
	return compact
end)

local function target(class: string, parent: any?): any
	local object = Mock.Instance.new(class)
	object.Size = UDim2.fromOffset(60, 60)
	object.Visible = true
	object.Parent = parent or home
	return object
end
local function title(): string?
	local card = Tooltip.current()
	return if card then card:FindFirstChild("Title", true).Text else nil
end
local function touch(state: any): any
	return { UserInputType = Enum.UserInputType.Touch, UserInputState = state, Position = Roblox.Vector3.new(5, 5, 0) }
end

local one, two = target("TextButton"), target("TextButton")
local count = 1
Tooltip.attach(one, function()
	return { title = "One", rows = { { icon = "coin", name = "Count", value = `\{coin} {count}` } } }
end)
Tooltip.attach(two, function()
	return { title = "Two", text = "A line." }
end)
one.MouseEnter:Fire()
Mock.step(0.1)
check(not title(), "crossing something opens nothing")
Mock.step(0.3)
check(title() == "One", "resting on it does")
local card = Tooltip.current()
count = 2
Mock.step(0.3)
local value = card:FindFirstChild("Value", true)
local said = nil
for _, child in value:GetChildren() do
	said = if child.Name == "Words" then child.Text else said
end
check(Tooltip.current() == card and said == "2", "new numbers go into the same card")
one.MouseLeave:Fire()
two.MouseEnter:Fire()
Mock.step(0.05)
check(title() == "Two", "the next one opens at once")
check(#home:FindFirstChild("Tooltips"):GetChildren() == 1, "and the one before it is not left showing behind")
two.InputBegan:Fire({ UserInputType = Enum.UserInputType.MouseButton1 })
Mock.step(0.5)
check(not title(), "a click puts it away")
two.MouseLeave:Fire()
two.MouseEnter:Fire()
Mock.step(0.5)
check(title() == "Two", "until the pointer comes back")
two.Visible = false
Mock.step(0.5)
check(not title(), "nothing stays up for what was hidden")
Mock.step(1)
check(#home:FindFirstChild("Tooltips"):GetChildren() == 0, "closed cards are gone")
two.Visible = true
two.MouseLeave:Fire()

local inside = target("TextButton", one)
Tooltip.attach(inside, function()
	return { title = "Inside" }
end)
inside.MouseEnter:Fire()
one.MouseEnter:Fire()
Mock.step(0.5)
check(title() == "Inside", "the innermost one wins")
one:Destroy()
Mock.step(0.5)
check(not title(), "nor for what was destroyed")

two.SelectionGained:Fire()
Mock.step(0.6)
check(title() == "Two", "a gamepad's selection opens it")
two.SelectionLost:Fire()
Mock.step(0.5)
check(not title(), "and moving on closes it")

-- a list that scrolls away under a mouse that lies still, which Roblox does not call leaving
do
	local list = target("ScrollingFrame")
	list.ClipsDescendants = true
	list.AbsolutePosition, list.AbsoluteSize = Vector2.new(100, 100), Vector2.new(400, 300)
	local row = target("TextButton", list)
	row.AbsolutePosition, row.AbsoluteSize = Vector2.new(120, 200), Vector2.new(200, 60)
	Tooltip.attach(row, function()
		return { title = "Row" }
	end)
	local input = Mock.game:GetService("UserInputService")
	local function mouse(kind: any)
		input.InputChanged:Fire({ UserInputType = kind, Position = Roblox.Vector3.new(180, 215, 0) }, true)
	end
	mouse(Enum.UserInputType.MouseMovement)
	row.MouseEnter:Fire()
	Mock.step(0.5)
	check(title() == "Row", "a row of a list opens its card")
	row.AbsolutePosition = Vector2.new(120, 190)
	mouse(Enum.UserInputType.MouseWheel)
	Mock.step(0.5)
	check(title() == "Row", "a little scrolling, with the row still under the mouse, keeps it")
	row.AbsolutePosition = Vector2.new(120, 130)
	Mock.step(0.5)
	check(not title(), "scrolled out from under the mouse, it closes")
	row.AbsolutePosition = Vector2.new(120, 200)
	row.MouseEnter:Fire()
	Mock.step(0.5)
	check(title() == "Row", "and opens again when the mouse is back on it")
	row.MouseLeave:Fire()
	Mock.step(0.5)

	row.SelectionGained:Fire()
	row.AbsolutePosition = Vector2.new(120, 350)
	Mock.step(0.6)
	check(title() == "Row", "a gamepad has no pointer: its row may move")
	row.AbsolutePosition = Vector2.new(120, 420)
	Mock.step(0.5)
	check(not title(), "until the list has scrolled it out of sight")
	row.SelectionLost:Fire()

	row.AbsolutePosition = Vector2.new(120, 200)
	local held = touch(Enum.UserInputState.Begin)
	row.InputBegan:Fire(held)
	Mock.step(0.6)
	check(title() == "Row", "a finger opens it too")
	held.UserInputState = Enum.UserInputState.End
	row.AbsolutePosition = Vector2.new(120, 20)
	Mock.step(0.5)
	check(not title(), "and it goes with its row")
	list:Destroy()
end

-- a finger
local press = touch(Enum.UserInputState.Begin)
two.InputBegan:Fire(press)
Mock.step(0.2)
press.UserInputState = Enum.UserInputState.End
Mock.step(0.6)
check(not title() and two.Interactable ~= false, "a tap on a button is only a press")
press = touch(Enum.UserInputState.Begin)
two.InputBegan:Fire(press)
Mock.step(0.6)
check(title() == "Two" and two.Interactable == false, "holding opens it, and letting go will not press")
press.UserInputState = Enum.UserInputState.End
Mock.step(0.5)
check(title() == "Two" and two.Interactable == true, "it stays to be read, and the button works again")
Mock.step(4)
check(not title(), "then it goes")
press = touch(Enum.UserInputState.Begin)
two.InputBegan:Fire(press)
Mock.step(0.1)
press.Position = Roblox.Vector3.new(5, 90, 0)
Mock.step(0.6)
check(not title(), "a swipe is not a hold")
local chip = target("Frame")
Tooltip.attach(chip, function()
	return { title = "Chip" }
end, { tap = true })
local function tap(slide: number?)
	local at = touch(Enum.UserInputState.Begin)
	chip.InputBegan:Fire(at)
	Mock.step(0.05)
	at.Position += Roblox.Vector3.new(0, slide or 0, 0)
	Mock.step(0.05)
	at.UserInputState = Enum.UserInputState.End
	Mock.step(0.3)
end
tap(60)
check(not title(), "a swipe that starts on it only scrolls")
tap()
check(title() == "Chip" and chip.Active, "a tap opens what is no button")
tap()
check(not title(), "and another puts it away")

-- every tip can be drawn, with pictures that exist -----------------------------------------
local drawn = 0
local function draw(tip: any, about: string)
	check(tip, `{about}: nothing to say`)
	local function icon(name: string?)
		check(not name or Sheet[name] or Drawn[name], `{about}: no icon {name}`)
	end
	local function line(text: string?)
		for name in string.gmatch(text or "", "{([^}]*)}") do
			icon(name)
		end
		check(not string.find(text or "", "nan") and not string.find(text or "", "inf%f[%A]"), `{about}: "{text}"`)
	end
	icon(tip.icon)
	for _, row in tip.rows or {} do
		icon(row.icon)
		line(row.value)
		check(#row.name + #string.gsub(string.gsub(row.value, "<[^>]*>", ""), "{[^}]*}", "xx") + #(row.gain or "") <= 38, `{about}: "{row.name}" and "{row.value}" run into each other`)
	end
	for _, text in tip.lines or {} do
		line(text)
	end
	for _, small in { false, true } do
		local spot = Mock.Instance.new("Frame")
		spot.Parent = home
		local made = TooltipCard.new(spot, tip, small, function() end)
		made.point("left", 0.5)
		check(made.update(tip), `{about}: is not the same as itself`)
		local size = made.size()
		check(size.Y > 40 and size.Y < (if small then 330 else 460), `{about}: {size.Y} tall`)
		spot:Destroy()
	end
	drawn += 1
end

-- a real player's state, from the server
saves.put(42, { Data = { version = Rules.VERSION, coins = 5e6, starter = true, tier = 4, won = { biscuit_bot = 3 }, upgrades = { buyer = 1 },
	toolLevels = { hammer = 2 } }, MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
Mock.run(Mock.game:GetService("ServerScriptService"):FindFirstChild("Game"))
local events = Mock.game:GetService("ReplicatedStorage")
local state: any = nil
events:FindFirstChild("ToClient").OnClientEvent:Connect(function(kind, payload)
	if kind == "state" then
		state = Mock.state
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
events:FindFirstChild("ToServer"):FireServer("ready")
Mock.step(0.5)
check(state, "no state from the server")

for _, info in load("Windows").Buttons do
	draw(Tips.menu(info), info.text .. " before the first state")
end
draw(Tips.play(), "play before the first state")
check(not Tips.coins() and not Tips.bag() and not Tips.toy(), "nothing to say before the first state")
Tips.setState(state, { buys = 2, rewards = 1 })
draw(Tips.coins(), "coins")
draw(Tips.bag(), "bag")
draw(Tips.play(), "play")
draw(Tips.unlock(), "unlock")
draw(Tips.settings(), "settings")
draw(Tips.sprint(), "sprint")
draw(Tips.meter(), "meter")
draw(Tips.ticket(90), "ticket")
draw(Tips.queue(), "empty queue")
for _, info in load("Windows").Buttons do
	draw(Tips.menu(info), info.text)
end
for i in load("Goals").Steps do
	draw(Tips.step(i), `step {i}`)
end
for id in Store.Boosts do
	draw(Tips.boost(id, 700, 1800), id)
	check(not Tips.boost(id, 0, 1800), `{id}: a boost that ran out has nothing to say`)
end
for _, tool in Tools.List do
	draw(Tips.weapon(tool.id, "1", false), tool.id)
end
check(Tips.weapon("hammer", "1", true).hint == nil, "the weapon in hand needs no key")
for _, item in Store.All do
	draw(Tips.deal(item, Store.contents(item, state.tools, state.store.purchases, state.store.tier)), item.id)
end
check(not Tips.core("Divine"), "no Core, no tip")
state.bagCores = {}
for i, rarity in Rarity.Order do
	state.bagCores[rarity] = i
end
state.bagVoxels = state.capacity
draw(Tips.bag(), "full bag")
for _, rarity in Rarity.Order do
	draw(Tips.core(rarity), rarity)
end
for _, trait in Traits.List do
	draw(Tips.variant("trait", trait.id), trait.id)
end
for _, size in Traits.Sizes do
	draw(Tips.variant("size", size.id), size.id)
end
check(not Tips.variant("trait", "no such") , "an unknown trait has no tip")
local toy = state.tiers[7].toys[1]
state.toy = { id = toy.id, name = toy.name, rarity = "Divine", number = 9, power = 900, mult = 1, left = 700, total = 1000, core = 20, trait = "galaxy", size = "colossal" }
state.stash = { state.toy, state.toy, state.toy, state.toy, state.toy, state.toy }
draw(Tips.toy(), "toy")
draw(Tips.queue(), "full queue")
draw(Tips.padVariant(), "both labels")
draw(Tips.padVariant("size"), "size label")
draw(Tips.padVariant("trait"), "trait label")

-- every tooltip the windows hang on their own lists, drawn the same way
do
	local real, hung = Tooltip.attach, {}
	Tooltip.attach = function(object, make, options)
		table.insert(hung, make)
		real(object, make, options)
	end
	state.stash = { state.toy }
	local nothing = function() end
	local actions = { send = nothing, equip = nothing, held = function()
		return "hammer"
	end, play = nothing, close = nothing, menu = nothing, open = nothing, warn = nothing }
	for name, least in { Upgrades = 10, Inventory = 3, ClawMenu = 8, Book = 5, Shop = 10, ClawPath = 21 } do
		table.clear(hung)
		local screen = Mock.Instance.new("Frame")
		screen.Parent = home
		local window = load(name);
		(window.panel or window.new)(screen, false, actions).draw(state)
		if name == "Inventory" then -- its other two pages
			for _, page in { "bags", "tools" } do
				window.show(page)
				window.new(screen, false, actions).draw(state)
			end
		end
		Mock.step(1)
		check(#hung >= least, `{name} has only {#hung} tooltips`)
		for i, make in hung do
			local tip = make()
			if tip then
				draw(tip, `{name} {i} {tip.title}`)
			end
		end
		screen:Destroy()
	end
	table.clear(hung)
	local screen = Mock.Instance.new("Frame")
	screen.Parent = home
	load("Menu").build(screen, false, nothing)
	check(#hung == 9, `the title screen has {#hung} tooltips, not one for each button`)
	for i, make in hung do
		draw(make(), `title {i}`)
	end
	Tooltip.attach = real
end

-- a row has the color of a value that says something, else of its icon
do
	local StatRow, Theme = load("StatRow"), load("Theme")
	local C, hues = Theme.Colors, Theme.IconHues
	check(StatRow.hue({ icon = "coin", name = "", value = "1" }) == hues.coin, "a plain value leaves the row its icon's color")
	check(StatRow.hue({ icon = "coin", name = "", value = "1", color = C.green }) == C.green, "a green value makes it green")
	check(StatRow.hue({ icon = "machine", name = "", value = "1", color = C.text }) == hues.machine, "white says nothing")
	check(StatRow.hue({ icon = "trait_galaxy", name = "", value = "1" }) ~= nil, "a trait has its own color")
end

print(`OK: {passed} tooltip checks, {drawn} tips drawn`)
process.exit(0)
