-- lune run tests/loading
-- The loading screen (src/first): it covers the game until the save is here, and never longer.
local Arcade = require("./arcade")
local Mock = require("./mock")

local check = Arcade.check
local game = Arcade.start()

local function run(): any
	Mock.run(Mock.game:GetService("ReplicatedFirst"):FindFirstChild("Loading"))
	return game.player:FindFirstChildOfClass("PlayerGui"):FindFirstChild("Loading")
end

local function note(gui: any): string
	return gui:FindFirstChild("Note", true).Text
end
local function percent(gui: any): number
	return tonumber((gui:FindFirstChild("Percent", true).Text:gsub("%%", ""))) :: number
end
-- how many parts of the words are in view
local function seen(gui: any): number
	local count = 0
	for _, part in gui:FindFirstChild("Words", true):GetChildren() do
		if part:IsA("BasePart") and part.Transparency < 0.1 then
			count += 1
		end
	end
	return count
end

-- the save is here already: FREEZING, then NEXUS, then the screen lifts
local gui = run()
check(gui, "the loading screen goes up")
check(rawget(Mock.game:GetService("GuiService"), "_pausedNotice") == false, "Roblox's own pause box is off")
local parts, pictures = 0, 0
for _, object in gui:GetDescendants() do
	pictures += if object.ClassName == "ImageLabel" then 1 else 0
	parts += if object:IsA("BasePart") then 1 else 0
end
check(pictures == 0, "nothing on it waits for a picture")
print(parts, "parts")
check(parts < 1100, `it stays light: {parts} parts`)
Mock.step(1)
local first = seen(gui)
check(first > 100, "FREEZING is there after a second")
Mock.step(0.8)
check(seen(gui) > first + 50, "then NEXUS")
check(gui.Parent ~= nil, "it stays long enough to be seen")
Mock.step(1.2)
check(gui.Parent == nil, "and lifts once the save is here")

-- a slow connection: the bar follows what has arrived, always moving, never full before the save
local storage = Mock.game:GetService("ReplicatedStorage")
local shared = storage:FindFirstChild("Shared")
local props = rawget(Mock.game, "_props")
local isLoaded, arrived = props.IsLoaded, false
props.IsLoaded = function()
	return arrived
end
game.player:SetAttribute("TitleReady", nil)
shared.Parent = nil
gui = run()
Mock.step(2, 1 / 10)
check(note(gui) == "CONNECTING", "it says it is connecting")
local before = percent(gui)
shared.Parent = storage
Mock.step(2, 1 / 10)
check(note(gui) == "LOADING THE ARCADE" and percent(gui) > before, "then that the arcade is loading")
before = percent(gui)
local slow = false
for _ = 1, 70 do
	Mock.step(0.1, 1 / 10)
	slow = slow or note(gui) == "SLOW CONNECTION"
end
check(slow, "it says when the connection is slow")
check(percent(gui) > before and percent(gui) < 65, "the bar creeps but does not pass the next step")
Mock.step(12, 1 / 10)
check(gui.Parent ~= nil, "it does not open on an empty world")
arrived = true
Mock.step(4, 1 / 10)
check(gui.Parent == nil, "but lets the player in as soon as there is one")

-- the game but no save: it waits, then lets them in anyway
gui = run()
Mock.step(8, 1 / 10)
check(gui.Parent ~= nil, "it waits for the save")
Mock.step(14, 1 / 10)
check(gui.Parent == nil, "but never keeps anyone out")

-- nothing ever arrives
arrived = false
gui = run()
Mock.step(48, 1 / 10)
check(gui.Parent == nil, "not even with no game at all")
props.IsLoaded = isLoaded

-- reduced motion: whole at once, and it still leaves
rawget(Mock.game:GetService("GuiService"), "_props").ReducedMotionEnabled = true
game.player:SetAttribute("TitleReady", true)
gui = run()
Mock.step(0.1)
check(seen(gui) > first + 50, "with reduced motion both words are there at once")
Mock.step(3)
check(gui.Parent == nil, "and it leaves")

Arcade.done("loading screen")
