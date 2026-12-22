-- lune run tests/hud            (from the game folder)
-- The toy health bar and the shared HUD layout.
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
local HudLayout = Mock.require(shared:FindFirstChild("HudLayout"))

-- the three pieces never cover each other, the corners or the screen's edges ----------
for _, view in {
	{ 1280, 720, false }, { 1920, 1080, false }, { 2560, 1080, false }, { 1440, 900, false }, { 800, 600, false },
	{ 1024, 768, true }, { 1366, 1024, true }, { 2732, 2048, true },
	{ 844, 390, true }, { 667, 375, true }, { 932, 430, true }, { 568, 320, true },
} do
	local at = `{view[1]}x{view[2]}`
	local l = HudLayout.get(view[1], view[2], view[3])
	local w, h = l.screen.w, l.screen.h
	local left, right = (w - l.toy.width) / 2, (w + l.toy.width) / 2
	local corner, dock = l.corner, l.dock
	check(left >= dock.left + dock.width + 8, `{at}: health bar over the menu tray`)
	check(right <= w - corner.right - corner.width - corner.gap - corner.gear - 8, `{at}: health bar over the coins`)
	check(dock.top * l.factor >= 56, `{at}: menu tray under Roblox's buttons`)
	check(dock.top + dock.height <= h - l.bar.bottom - l.bar.height - 40, `{at}: menu tray reaches the bottom`)
	local label = l.test
	check(label.top >= dock.top + dock.height and label.top + label.height <= h, `{at}: test save label over the tray or off screen`)
	check(label.left + label.width <= left - 8 and label.left + label.width <= (w - l.bar.maxWidth) / 2, `{at}: test save label over the health bar or hotbar`)
	check(l.toy.top >= (l.toy.medal - l.toy.height) / 2, `{at}: the seal leaves the screen`)
	local lowest = l.toy.top + l.toy.height + l.toy.meter + l.toy.tag
	check(lowest < h - (l.hint.bottom + l.hint.height) - h * 0.3, `{at}: no room left to see the toy`)
	check(l.toolName.bottom >= l.bar.bottom + l.bar.height, `{at}: tool name over the hotbar`)
	check(l.hint.bottom >= l.toolName.bottom + l.toolName.height, `{at}: hint over the tool name`)
	check(l.bar.maxWidth >= 8 * l.bar.slot, `{at}: hotbar too narrow`)
	if l.kind ~= "desktop" then
		-- Roblox's jump button reaches this far in from the right, in real pixels
		local jump = if math.min(view[1], view[2]) <= 500 then 95 else 170
		check((w - l.bar.maxWidth) / 2 * l.factor >= jump, `{at}: hotbar under the jump button`)
	end
end

-- the test save label: only in Studio, only on a test save --------------------------
do
	local player = Mock.Instance.new("Player")
	local playerGui = Mock.Instance.new("PlayerGui", player)
	rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
	local TestLabel = Mock.require(client:FindFirstChild("TestLabel"))
	local storage = Mock.game:GetService("ReplicatedStorage")
	local function shown()
		TestLabel.start()
		return playerGui:FindFirstChild("TestSaveLabel")
	end
	check(not shown(), "a label without a test save")
	Mock.studio = false
	storage:SetAttribute("TestSave", "run1")
	check(not shown(), "a live player is shown the test label")
	Mock.studio = true
	check(shown(), "no label on a test save")
	storage:SetAttribute("TestSave", nil)
end

-- the health bar itself ---------------------------------------------------------------
local ToyHud = Mock.require(client:FindFirstChild("ToyHud"))
for _, view in { { 1280, 720 }, { 844, 390 } } do
	local layout = HudLayout.get(view[1], view[2], false)
	local moves = 0
	local page = Mock.Instance.new("Frame")
	local bar = ToyHud.new(page, layout, function()
		moves += 1
	end)
	local function find(name: string): any
		for _, child in bar.root:GetDescendants() do
			if child.Name == name then
				return child
			end
		end
		return nil
	end
	local toy = { id = "biscuit_bot", name = "Biscuit Bot", rarity = "Common", left = 1000, total = 1000 }
	bar.draw(nil)
	check(not bar.root.Visible and bar.bottom() == layout.toy.top, "shows a bar with no toy")
	bar.draw(toy)
	Mock.step(1)
	check(bar.root.Visible, "the bar stays hidden with a toy on the pad")
	check(find("Percent").Text == "100%", "a new toy is not at 100%: " .. find("Percent").Text)
	check(find("ToyName").Text == "Biscuit Bot", "name not shown")
	check(not find("Power").Visible, "power shows for a toy without it")
	check(not find("Variant").Visible, "a plain toy has a trait tag")
	check(find("HitsLeft").Text == "?", "hits left before the first hit: " .. find("HitsLeft").Text)
	local function waiting(count: number, text: string)
		bar.draw(toy, count)
		for _, child in find("Waiting"):GetDescendants() do
			if child.ClassName == "TextLabel" and child.Text == text then
				return true
			end
		end
		return false
	end
	check(waiting(0, if layout.compact then "0 WAITING" else "NO TOYS WAITING") and waiting(1, if layout.compact then "1 WAITING" else "1 TOY WAITING")
		and waiting(3, if layout.compact then "3 WAITING" else "3 TOYS WAITING"), "wrong count of toys waiting")
	local marks = 0
	for _, child in find("Health"):GetChildren() do
		marks += if child.Name == "Mark" then 1 else 0
	end
	check(marks == 9, `{marks + 1} segments in the health bar`)

	toy.left = 400
	bar.draw(toy)
	check(find("Damage") ~= nil and find("Damage").Text == "-60%", "no damage number on a hit")
	-- it stays inside the health bar, clear of the name above
	local damage, health = find("Damage"), find("Health")
	check(damage.Parent == health and damage.Size.Y.Offset <= health.Size.Y.Offset, "damage number leaves the bar")
	check(damage.Position.Y.Scale == 0.5 and damage.Position.Y.Offset == 0, "damage number is not level with the bar")
	Mock.step(1)
	check(find("Percent").Text == "40%", "health after a hit: " .. find("Percent").Text)
	check(find("Damage") == nil, "damage number stays on screen")
	check(math.abs(find("Health"):FindFirstChild("Fill").Size.X.Scale - 0.4) < 1e-6, "bar not at 40%")
	check(math.abs(find("Ghost").Size.X.Scale - 0.4) < 1e-6, "trailing chip does not catch up")

	-- hits like the last one, not counting the Core, which is never smashed
	toy.left, toy.core, toy.lastHit = 350, 100, 60
	bar.draw(toy)
	Mock.step(1)
	check(find("HitsLeft").Text == "5", "250 voxels at 60 a hit: " .. find("HitsLeft").Text)
	check(find("Percent").Text == "28%", "the Core counts as health: " .. find("Percent").Text)
	toy.left, toy.lastHit = 340, 0.1
	bar.draw(toy)
	Mock.step(1)
	check(find("HitsLeft").Text == "999+", "a huge count is not shortened: " .. find("HitsLeft").Text)
	toy.core, toy.lastHit = nil, nil

	toy.left, toy.trait, toy.size, toy.power = 1000, "golden", "huge", 1250
	bar.draw(toy)
	Mock.step(1)
	check(find("Variant").Visible, "no trait tag")
	check(bar.bottom() == layout.toy.top + layout.toy.height + layout.toy.tag, "pop-ups are not under the tags")
	check(find("Power").Visible, "power not shown")
	toy.power = 200000
	bar.draw(nil)
	Mock.step(1)
	bar.draw(toy)
	local long = false
	for _, child in find("Power"):GetChildren() do
		long = long or child.ClassName == "TextLabel" and child.Text == "200k"
	end
	check(long, "a big power number is not shortened")

	local before = bar.bottom()
	bar.meter(0.5)
	check(find("Meter").Visible and bar.bottom() == before + layout.toy.meter, "meter row does not grow the card")
	bar.meter(nil)
	check(not find("Meter").Visible and bar.bottom() == before, "meter row does not go away")

	toy.left = 50
	bar.draw(toy)
	Mock.step(1)
	bar.draw(nil)
	check(find("Percent").Text == "SMASHED!", "a broken toy does not say so")
	Mock.step(2)
	check(find("HitsLeft").Text == "0", "hits left on a smashed toy: " .. find("HitsLeft").Text)
	check(not bar.root.Visible, "bar stays after the toy is gone")
	bar.draw(toy)
	Mock.step(1)
	check(bar.root.Visible, "bar does not come back")
	-- swapped away while still healthy: gone at once, not "smashed"
	toy.left = 900
	bar.draw(toy)
	bar.draw(nil)
	Mock.step(1)
	check(not bar.root.Visible and find("Percent").Text ~= "SMASHED!", "a stored toy reads as smashed")
	check(moves > 0, "pop-ups are never told to move")

	-- after leaving and coming back, every backing is solid again
	local function solid(when: string)
		local ticket, clear = find("Ticket"), nil
		for _, child in ticket:GetDescendants() do
			if child.Name == "Fill" and child.BackgroundTransparency ~= 0 then
				clear = child
			end
		end
		check(clear == nil and find("Health").BackgroundTransparency == 0 and find("Well").BackgroundTransparency == 0,
			`{when}: the ticket is see-through`)
	end
	toy.left = 900
	bar.draw(toy)
	Mock.step(1)
	solid("back again")
	-- a new toy while the old card is still fading
	bar.draw(nil)
	Mock.step(0.05)
	bar.draw(toy)
	Mock.step(1)
	check(bar.root.Visible, "a toy put down mid-fade has no card")
	solid("swapped mid-fade")
end

print(`OK: {passed} checks passed`)
process.exit(0)
