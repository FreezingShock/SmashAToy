-- lune run tests/pool_screen
-- The mixed pool on screen: an open PRIZES window follows a Lucky Potion, and no rarity reads as a chance
-- it does not have.
local Arcade = require("./arcade")
local Mock = require("./mock")
local check = Arcade.check

local storage = Mock.game:GetService("ServerStorage")
storage:SetAttribute("TestSave", "pool_screen")
storage:SetAttribute("Dev", "menu")
local game = Arcade.start()
storage:SetAttribute("TestSave", nil)
storage:SetAttribute("Dev", nil)
Mock.step(1)

local bridge = storage:FindFirstChild("DevBridge")
local function run(name: string, argument: any)
	local done = false
	Mock.task.spawn(function()
		bridge:Invoke(name, argument)
		done = true
	end)
	for _ = 1, 200 do
		if done then
			break
		end
		Mock.step(0.05)
	end
end

local function said(): string
	local lines = {}
	for _, item in game.gui:GetDescendants() do
		if item:IsA("TextLabel") or item:IsA("TextButton") then
			table.insert(lines, item.Text)
		end
	end
	return table.concat(lines, "\n")
end

run("send", { kind = "openPrizes" })
local Hud = Mock.require(Arcade.client:FindFirstChild("Hud"))
Hud.open("machine")
Mock.step(0.5)
local before = said()
check(string.find(before, "Lucky Play after", 1, true), "PRIZES is open:\n" .. before)
check(string.find(before, "won · 92%", 1, true), "Common before the potion:\n" .. before)
run("set", { boosts = { luck = 600 } })
Mock.step(1)
check(not string.find(said(), "won · 92%", 1, true), "the open window follows the potion:\n" .. said())
Arcade.done("pool screen")
