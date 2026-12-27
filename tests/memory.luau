-- lune run tests/memory         (from the game folder)
-- The memory switches (shared/MemorySwitches): BOOK previews are not made at join and go when the window
-- does, and with MemPictures on a deal sheet is fetched only when something draws it.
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
local function screen(name: string)
	return Mock.require(client:FindFirstChild(name))
end
local Switches = load("MemorySwitches")
check(Switches.on("MemBook") and not Switches.on("MemPictures"), "the defaults")
Mock.game:GetService("ReplicatedStorage"):SetAttribute("MemPictures", true)
check(Switches.on("MemPictures"), "Studio can turn one on")

check(not Switches.skip("decor"), "nothing is skipped by itself")
Mock.game:GetService("ReplicatedStorage"):SetAttribute("MemSkip", "pictures decor")
check(Switches.skip("decor") and Switches.skip("pictures") and not Switches.skip("sounds"), "Studio can leave parts out")
Mock.game:GetService("ReplicatedStorage"):SetAttribute("MemSkip", nil)

local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 1
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
local gui = Mock.Instance.new("PlayerGui", player)
local Preload, Hud, DealCard = screen("Preload"), screen("Hud"), screen("DealCard")
Preload.start(screen("Theme").Fonts)
Hud.init(function() end, function() end)
Mock.step(60)

local sheets = load("StoreIds").sheets
for _, id in sheets do
	check(not Preload.loaded(`rbxassetid://{id}`), "no deal sheet loads before it is drawn")
end
local cell = load("DealSheet").hot_combo
local art = DealCard.art("hot_combo", "red", "power", 200, 100, Mock.Instance.new("Frame"))
check(art:FindFirstChild("Art"), "a stand-in while it loads")
Mock.step(10)
check(Preload.loaded(`rbxassetid://{sheets[cell[1]]}`) and not art:FindFirstChild("Art"), "drawing it fetches its sheet")

local Book, ToyPreview = screen("Book"), screen("ToyPreview")
local made = ToyPreview.template("biscuit_bot")
Book.warm()
Mock.step(4)
check(not gui:FindFirstChild("KeepLoaded"):GetAttribute("Models"), "the BOOK makes nothing ahead")
local drop = ToyPreview.hold()
local window = ToyPreview.new("biscuit_bot", Mock.Instance.new("Frame"))
local ids = {}
for _, module in shared:FindFirstChild("Toys"):GetChildren() do
	table.insert(ids, module.Name)
end
table.sort(ids)
local other = if ids[1] == "biscuit_bot" then ids[2] else ids[1]
local first = ToyPreview.template(other)
drop()
check(ToyPreview.template("biscuit_bot") == made, "blocks made before stay")
check(ToyPreview.template(other) ~= first, "blocks made since are dropped and made again")
check(#window:GetDescendants() > 1, "a picture on screen keeps its own blocks")

print(`OK: {passed} memory checks passed`)
process.exit(0)
