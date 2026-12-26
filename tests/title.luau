-- lune run tests/title
-- The title screen: its windows open over it and shut back to it, and only PLAY goes into the game.
local Arcade = require("./arcade")
local Mock = require("./mock")

local check = Arcade.check
local game = Arcade.start()

local function shown(name: string): any
	for _, d in game.gui:GetDescendants() do
		if d.Name == name and d.ClassName == "TextButton" and d.Interactable ~= false then
			local at = d
			while at and at.ClassName ~= "PlayerGui" do
				if at.ClassName ~= "ScreenGui" and at.Visible == false then
					return nil
				end
				at = at.Parent
			end
			return d
		end
	end
	return nil
end
local function press(name: string)
	local button = shown(name)
	check(button, "there is a " .. name)
	button.Activated:Fire()
	Mock.step(0.6)
end

local Hud = Mock.require(Arcade.client:FindFirstChild("Hud"))
check(shown("Title_play"), "joining lands on the title screen")

-- someone who has not played yet gets PLAY and the SETTINGS gear alone
check(shown("Title_gear"), "a new player has the SETTINGS gear")
check(game.gui:FindFirstChild("TapHand", true), "and a hand on PLAY")
for _, id in { "shop", "rewards", "howto", "progress", "settings", "changelog" } do
	check(not shown("Title_" .. id), "a new player is not shown " .. id)
end
press("Title_gear")
game.findButton("^ ?X$").Activated:Fire()
Mock.step(0.6)
check(shown("Title_play") and not shown("Title_shop"), "a window shutting keeps the slim title")

-- once they have smashed and sold, the rest of the title is there
press("Title_play")
Mock.step(1.2)
game.smashAll()
game.collectAll()
check(game.coins() > 0, "the starter toy sold")
Hud.openMenu()
Mock.step(0.6)
check(shown("Title_shop") and shown("Title_howto"), "a returning player has the whole title")
check(shown("Title_settings") and not shown("Title_gear"), "SETTINGS moved from the corner into the row")
for _, id in { "upgrades", "prizes", "items", "book" } do
	check(not shown("Title_" .. id), id .. " waits on the play screen's tray, not the title")
end

-- PLAY flies; the title or the claw machine can cut the flight short
local Panorama = Mock.require(Arcade.client:FindFirstChild("Panorama"))
press("Title_play")
check(Panorama.active(), "the camera is on its way")
Hud.openMenu()
Mock.step(1.5)
check(Panorama.active() and shown("Title_play"), "the title comes back mid-flight and the tour resumes")
press("Title_play")
Hud.setBusy(true)
check(not Panorama.active() and game.humanoid.WalkSpeed == 16, "the claw machine lands the camera at once")
Hud.setBusy(false)
Hud.openMenu()
Mock.step(0.6)

-- a deal card may be waiting on the hidden play screen; its X would be found before a window's
local deal = game.gui:FindFirstChild("CloseDeal", true)
if deal then
	deal.Activated:Fire()
	Mock.step(0.6)
end
for _, id in { "shop", "rewards", "settings", "howto", "progress", "changelog" } do
	press("Title_" .. id)
	check(Hud.isPanelOpen() and not shown("Title_play"), id .. " opens over the title")
	if id == "settings" then
		check(game.findButton("BACK"), "settings offers the way back")
		press("Choice_shake_OFF")
	end
	if id == "changelog" or id == "howto" or id == "progress" then
		press("Close")
	else
		local x = game.findButton("^ ?X$")
		check(x, id .. " has an X")
		x.Activated:Fire()
		Mock.step(0.6)
	end
	check(shown("Title_play"), id .. " shuts back to the title")
end

-- one window from another stays over the title
press("Title_howto")
press("Go_upgrade")
check(not shown("Title_play"), "a page's button opens its window")
game.findButton("^ ?X$").Activated:Fire()
Mock.step(0.6)
check(shown("Title_play"), "and that shuts back to the title")

press("Title_progress")
check(string.find(game.texts(), "TOYS  %d+/%d+") and string.find(game.texts(), "REBIRTH", 1, true), "progress shows the toys and the road")
press("Count1") -- the toys' card leads to the BOOK
game.findButton("^ ?X$").Activated:Fire()
Mock.step(0.6)

-- pressing faster than the animations: one window, and the title comes back whole
local function fire(button: any)
	button.Activated:Fire()
	Mock.step(0.03)
end
local shop = shown("Title_shop")
fire(shop)
check(not shown("Title_rewards"), "a title button on its way out answers no second press")
fire(game.findButton("^ ?X$")) -- shut while it is still arriving
fire(shown("Title_rewards")) -- and straight into another
fire(game.findButton("^ ?X$"))
Mock.step(1)
for _, name in { "Title_play", "Title_shop", "Title_rewards", "Title_settings", "Title_howto", "Title_changelog" } do
	check(shown(name), name .. " is back and answers")
end
check(not game.findButton("^ ?X$"), "no window is left behind")

press("Title_play")
check(not shown("Title_play") and not Hud.isPanelOpen(), "PLAY goes into the game")

Arcade.done("title screen")
