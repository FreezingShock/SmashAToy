-- lune run tests/stay
-- The free gift offered when Roblox's menu is opened: who is due one, the two gifts, once only, and the
-- window itself.
local Arcade = require("./arcade")
local Mock = require("./mock")

local check = Arcade.check
local function shared(name: string): any
	return Mock.require(Arcade.shared:FindFirstChild(name))
end
local Economy, Rules, Stay = shared("Economy"), shared("Rules"), shared("Stay")

-- who is due ---------------------------------------------------------------------------------------
local data = Rules.newData()
check(not Stay.due(data, 1e9, 1000), "not before a player has sold anything")
data.sold = true
check(not Stay.due(data, 1e9, Stay.After - 1), "not in the first minutes")
check(Stay.due(data, 1e9, Stay.After), "then once")
data.stayGift = 1e9
check(not Stay.due(data, 1e9 + Stay.Every - 1, 1000) and Stay.due(data, 1e9 + Stay.Every, 1000), "and not again the same day")
check(Rules.load({ version = Rules.VERSION, stayGift = 500 }, Economy).stayGift == 500, "the time is saved")

-- in the game --------------------------------------------------------------------------------------
local game = Arcade.start()
game.enter()
local Sessions = Mock.require(Arcade.server:FindFirstChild("Sessions"))
local Hud = Mock.require(Arcade.client:FindFirstChild("Hud"))
local Desk = Mock.require(Arcade.server:FindFirstChild("Features"):FindFirstChild("Stay"))
local me = Sessions.all[game.player]
local GuiService = Mock.game:GetService("GuiService")

local function named(name: string): any
	for _, d in game.gui:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	return nil
end
local function menu(shown: boolean)
	rawget(GuiService, "_props").MenuIsOpen = shown
	if shown then
		GuiService.MenuOpened:Fire()
	else
		GuiService.MenuClosed:Fire()
	end
	Mock.step(0.5)
end

me.data.sold = true
menu(true)
check(not named("Leaving"), "nothing in the first minutes")
menu(false)

Desk.step(me, Stay.After)
Mock.step(5) -- the starter toy lands on the pad
me.padInfo.first = false
menu(true)
check(named("Leaving") and named("Take_smash") and named("Take_toy"), "both gifts are offered")
for _, d in named("Leaving"):GetDescendants() do
	if d.Name == "Card" then
		-- the toy breathes about its middle; its words start below that, on any screen
		local stage, words = d:FindFirstChild("Stage"), d:FindFirstChild("About")
		local foot = stage.Position.Y.Offset + stage.Size.Y.Offset * (1 + 1.07) / 2
		local head = d.Parent.Size.Y.Offset + words.Position.Y.Offset - words.Size.Y.Offset
		check(foot <= head, "the words are clear of the toy")
	end
end
menu(false)
check(named("Leaving") and Hud.isPanelOpen(), "and are there when the menu shuts")
game.click("NoThanks")
Mock.step(0.5)
check(not named("Leaving") and me.data.stayGift == 0, "one press shuts it and nothing is given")
menu(true)
check(not named("Leaving"), "not twice in a visit")
menu(false)

-- smashing the toy on the pad
local Loose = Mock.require(Arcade.server:FindFirstChild("Loose"))
local toys, loose = #me.data.stash, Loose.count(game.player)
Desk.force(me)
Mock.step(0.5)
check(me.pad, "a toy is on the pad")
game.click("Take_smash")
Mock.step(0.3)
check(me.data.stayGift > 0 and not me.pad, "the toy is broken at once")
check(Loose.count(game.player) > loose, "and its parts drop")
check(not named("Leaving"), "and the window is out of the way")
local given = me.data.stayGift
Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToServer"):FireServer("stayTake", "toy")
Mock.step(0.3)
check(me.data.stayGift == given and #me.data.stash == toys, "one gift only, however often it is asked for")

-- a free toy
local grabs, won = me.data.grabs, 0
for _, count in me.data.won do
	won += count
end
Desk.force(me)
Mock.step(0.5)
game.click("Pick_toy") -- anywhere on the card
Mock.step(1)
local after = 0
for _, count in me.data.won do
	after += count
end
check(after == won + 1 and me.data.grabs == grabs, "a toy is rolled, without counting as a claw grab")
check(not named("Leaving") and named("Opening") and named("Won"), "and opens on the shared full-screen reveal")
Mock.step(4)
check(named("TakeReward"), "with a button to end it")
game.click("TakeReward")
Mock.step(1)
check(not named("Opening"), "then it goes")

-- the server is the one that says no
me.data.stayGift = os.time()
local stash = #me.data.stash
Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToServer"):FireServer("stayTake", "toy")
Mock.step(0.3)
check(#me.data.stash <= stash, "nothing without an offer")

Arcade.done("stay")
