-- The full loop: join, title screen, smash, collect, sell, win, upgrade, leave and rejoin.
-- Every tool is in tests/arsenal_*.luau and save outages in tests/outages.luau, to keep each suite short.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local saves = require("./saves")

local V = roblox.Vector3
local server, shared, check, load = Arcade.server, Arcade.shared, Arcade.check, Arcade.load
local Economy = load("Economy")
local Rules = load("Rules")
local Config = load("Config")

local game = Arcade.start()
local players, player, backpack, character, humanoid, plot = game.players, game.player, game.backpack, game.character, game.humanoid, game.plot
local toServer, last, find, goTo, texts, findButton = game.toServer, game.last, game.find, game.goTo, game.texts, game.findButton
local buttonNamed, click, shadowed, coins, play, smashAll = game.buttonNamed, game.click, game.shadowed, game.coins, game.play, game.smashAll
local collectAll, toyFolder, padPosition, rejoin = game.collectAll, game.toyFolder, game.padPosition, game.rejoin

-- the title screen comes up first, and PLAY closes it
check(buttonNamed("^ PLAY$"), "main menu shows on joining")
check(Mock.workspace.CurrentCamera.CameraType == roblox.Enum.CameraType.Scriptable, "the camera tour runs behind the title")
check(humanoid.WalkSpeed == 0, "the player stands still during the tour")
buttonNamed("^ PLAY$").Activated:Fire()
check(not findButton("^ PLAY$"), "a closing screen stops answering at once")
Mock.step(0.5)
check(not string.find(texts(), "CHANGELOG", 1, true), "PLAY closes the main menu")
check(Mock.workspace.CurrentCamera.CameraType == roblox.Enum.CameraType.Scriptable, "the camera is still flying into the character")
check(humanoid.WalkSpeed == 0, "who stands still until it lands")
Mock.step(0.8)
check(Mock.workspace.CurrentCamera.CameraType == roblox.Enum.CameraType.Custom, "PLAY gives the camera back")
check(humanoid.WalkSpeed == 16, "PLAY lets the player walk")

-- a new player has one free toy to smash before ever using the claw
do
	local view = Mock.workspace.CurrentCamera.CFrame
	local toToy = (find("PadTop").Position - view.Position) * V.new(1, 0, 1)
	check((view.LookVector * V.new(1, 0, 1)).Unit:Dot(toToy.Unit) > 0.7, "the camera faces their Arcade, where the starter toy is")
end
check(#toyFolder:GetChildren() == 1, "a starter toy is waiting on the pad")
smashAll()
-- A Core may hold a charm, and a new charm pays coins of its own: luck that any new sparkle on screen
-- reshuffles. This is about what the toy pays; tests/charms has the charms.
for _, piece in Mock.require(server:FindFirstChild("Loose")).list(player) do
	piece.charm = nil
end
collectAll()
local starter = coins()
-- the Core pays its bonus on top of the toy's value
local whole = Economy.ToyTiers[1].value * (1 + Economy.CoreShare * (Economy.CoreBonus - 1))
check(starter >= whole - 1 and starter <= whole + 1, "starter toy pays its value, got " .. starter)

local fee = load("Pool").price(Economy, 1, 1) -- a play of the first machine
local first = play(1)
check(first.state.toy.power > 0, "the toy on the pad carries its breaking power")
check(first.result.grade == "Mint", "the picked toy with no push is dead centre, got " .. first.result.grade)
check(coins() == starter - fee, "a play costs coins")
check(#toyFolder:GetChildren() == 1, "a toy is on the pad")
check(first.result.won == 1 and first.result.bonus > 0, "first win announces the bonus")

-- a charm in this toy's Core would pay on top of it (tests/charms), so none is found here
local Charms = Mock.require(Arcade.shared:FindFirstChild("Economy")).Charms
local charmChance = Charms.chance
Charms.chance = 0
smashAll()
collectAll()
Charms.chance = charmChance
local earned = coins()
-- a first toy is worth its own rarity's value at the Mint grade (a new player's machine can drop one above it), plus
-- the bonus of the toy just won
local Toys = Arcade.shared:FindFirstChild("Toys")
local won = Mock.run(Toys:FindFirstChild(first.result.id))
whole = Economy.ToyTiers[Config.Rarity[won.rarity].tier].value * (1 + Economy.CoreShare * (Economy.CoreBonus - 1))
local paid = earned - starter + fee
whole *= Economy.Qte.grades[1].multiplier
check(paid >= whole - 1 and paid <= whole * 1.05, "first win pays its value, got " .. paid)
check(math.abs(first.result.value - paid) <= 1, "the reveal promised what the toy paid")

-- a deal card may have come after that sale (tests/deals); its X would be found before a window's
local kit = game.gui:FindFirstChild("CloseDeal", true)
if kit then
	kit.Activated:Fire()
end

-- buy an upgrade through the shop menu
local shop = find("ShopPoint")
goTo(shop.Position)
shop:FindFirstChild("Shop").Triggered:Fire(player)
Mock.step(0.3)
check(findButton("^ GEAR"), "the upgrades sign opens UPGRADES on the gear")
buttonNamed("^ BUY 1 LEVEL ").Activated:Fire()
Mock.step(0.3)
check(coins() == earned - Economy.Upgrades.bag.cost[1], "bag upgrade charged")
check(string.find(texts(), "LV 1/16", 1, true), "the open window redraws after buying")
buttonNamed("WEAPONS").Activated:Fire()
click("Card_nuke")
check(string.find(texts(), "NEED ", 1, true), "a tool you cannot afford says how much more you need")
buttonNamed("^ X$").Activated:Fire()
Mock.step(0.4)
check(not findButton("^ GEAR"), "UPGRADES closes")

-- the toy's health bar is for the pad: gone at the claw (37 studs off) and the counter (46.6), there while
-- smashing and grabbing, and back for a moment when your own hit lands from farther away
do
	local Hud = Mock.require(Arcade.client:FindFirstChild("Hud"))
	local near = player:FindFirstChild("PlayerGui"):FindFirstChild("NearPad", true)
	local pad = padPosition
	local function at(spot: any)
		goTo(spot)
		Mock.step(1) -- the ticket's pieces take a moment to leave
		return near.Visible
	end
	local function off(studs: number)
		return pad + V.new(studs, 3, 0)
	end
	for id, name in { Claw = "claw", Sell = "counter" } do
		local prompt
		for _, child in plot:GetDescendants() do
			if child:IsA("ProximityPrompt") and child.Name == id then
				prompt = child
			end
		end
		local spot = prompt.Parent.Position
		local flat = ((spot - pad) * V.new(1, 0, 1)).Magnitude
		check(flat > 36 and flat < 48, `the {name} prompt is {flat} studs from the pad`)
		check(not at(spot), `the health bar stays up at the {name} prompt`)
	end
	check(at(off(20)), "no health bar at the pad's corner")
	check(at(off(33)), "it flickers just past the edge")
	check(not at(off(40)), "the health bar stays up across the room")
	check(not at(off(33)), "it comes back before you are near")
	Hud.struck()
	check(near.Visible, "a hit from farther off does not bring the bar up")
	Mock.step(3)
	check(near.Visible, "the bar goes too soon after a hit")
	Mock.step(2)
	check(not near.Visible, "the bar never goes after a hit")
	check(at(off(20)), "back at the pad")
end

-- the side buttons and the menu button open and close their screens
local function settings()
	Mock.game:GetService("UserInputService").InputBegan:Fire({ KeyCode = require("@lune/roblox").Enum.KeyCode.O }, false)
	Mock.step(0.1)
end
settings()
check(findButton("TITLE SCREEN"), "O opens settings")
settings()
check(not findButton("TITLE SCREEN"), "O closes settings again")
do -- and so does its row in the top bar's menu
	local Icon = Mock.require(Arcade.client:FindFirstChild("Vendor"):FindFirstChild("TopbarPlus")) :: any
	Icon.getIcon("Topbar_settings"):getInstance("ClickRegion").MouseButton1Click:Fire()
	Mock.step(0.1)
end
check(shadowed(), "shadows and glow are on by default")
for _, pick in { "sound_75%", "shake_OFF", "particles_OFF", "calm_ON", "shadows_OFF", "glow_OFF", "guide_OFF" } do
	Mock.step(0.1)
	click("Choice_" .. pick)
end
Mock.step(0.3)
check(Mock.game:GetService("Lighting").GlobalShadows == false, "world shadows turn off")
check(findButton("TITLE SCREEN"), "turning glow off rebuilds the screen with settings still open")
check(not shadowed(), "no glow is left on the rebuilt screen")
buttonNamed("TITLE SCREEN").Activated:Fire()
check(findButton("^ PLAY$") and findButton("^ SETTINGS$"), "settings leads back to the title screen")
buttonNamed("SHOP").Activated:Fire()
check(findButton("BUNDLES") and not findButton("^ GEAR"), "SHOP on the title screen opens the Robux shop alone")
-- the window's own X: a deal card put away under the title has one too
for _, d in game.gui:FindFirstChild("Windows", true):GetDescendants() do
	if d.ClassName == "TextButton" and d.Interactable ~= false and string.find(game.words(d), "^ X$") then
		d.Activated:Fire()
		break
	end
end
Mock.step(0.5)
buttonNamed("^ PLAY$").Activated:Fire()
Mock.step(0.5)
goTo(V.new(0, 3, 0))
buttonNamed("ODDS").Activated:Fire()
Mock.step(0.3) -- what a section writes itself comes a frame at a time
check(string.find(texts(), "LUCKY PLAY AFTER", 1, true), "ODDS counts to the Lucky Play")
table.clear(last)
buttonNamed("^ PLAY %d").Activated:Fire()
Mock.step(0.3)
check(not last.aim and string.find(texts(), "WORKS ON ALL 4 MACHINES", 1, true), "a far away PLAY offers the ROLL ANYWHERE pass")
click("NoThanks") -- and turning it down shows the way there
Mock.step(0.5)
buttonNamed("ODDS").Activated:Fire()
Mock.step(0.5)
buttonNamed("^ PLAY %d").Activated:Fire()
Mock.step(0.5)
check(string.find(texts(), "Press PLAY from anywhere", 1, true) and not findButton("NO THANKS"), "every time after it is the small card")
click("CloseDeal")
Mock.step(0.5)

-- a second win
local second = play(1)
check(second.result.grade == "Mint", "dead centre is Mint, got " .. second.result.grade)
smashAll()
collectAll()

-- the book: what has been found, claiming and the screen ---------------------
do
	goTo(plot.ClawMachine:FindFirstChild("PromptPoint", true).Position)
	Mock.step(0.5)
	check(last.state.seen.claw_machine, "standing at the claw machine adds it to the book")
	-- the rarity machines are found on the claw itself, as it is upgraded
	check(last.state.seen.claw_common_1, "standing at a Common claw finds the Common machine")
	check(not last.state.seen.claw_rare_1, "a rarity not reached yet is not in the book")

	local before = coins()
	toServer:FireServer("claim", "tools:half")
	toServer:FireServer("claim", 7)
	Mock.step(0.5)
	check(coins() == before, "an unearned reward pays nothing")

	click("Side_book")
	check(findButton("MACHINES"), "BOOK on the tray opens the book")
	check(string.find(texts(), "COMMON", 1, true) and string.find(texts(), "DIVINE", 1, true), "every rarity is on one page")
	click("Set_toys:Divine")
	check(string.find(texts(), "0/8", 1, true), "a side button goes to its rarity")
	buttonNamed("TOOLS").Activated:Fire()
	Mock.step(0.5) -- cards out of sight are built over the next frames
	click("Entry_nuke")
	check(findButton("GET IT"), "a locked tool points to UPGRADES")
	buttonNamed("MACHINES").Activated:Fire()
	check(string.find(texts(), "2/17", 1, true), "found machines are counted")
	buttonNamed("^ X$").Activated:Fire()
	Mock.step(0.4)
	check(not findButton("MACHINES"), "the book closes")
end

-- swinging from across the map does nothing
play(1)
goTo(padPosition + V.new(200, 0, 0))
local before = #toyFolder:GetDescendants()
toServer:FireServer("swing", { tool = "hammer", aim = padPosition })
Mock.step(1)
check(#toyFolder:GetDescendants() == before, "server rejects out-of-reach swings")

-- the save tests below want a bat and a nuke owned (every tool is tried in the arsenal suites)
rejoin(function(data)
	data.coins = 1e9
end)
for _, id in { "bat", "nuke" } do
	toServer:FireServer("buyTool", id)
	Mock.step(0.3)
end
humanoid:UnequipTools()
humanoid:EquipTool(backpack:FindFirstChild("Hammer") or character:FindFirstChild("Hammer"))

-- leave half way through a toy, then rejoin
goTo(padPosition + V.new(0, 0, 9))
for _ = 1, 1 do
	toServer:FireServer("swing", { tool = "hammer", aim = padPosition })
	Mock.step(0.6)
end
players.PlayerRemoving:Fire(player)
Mock.step(0.5)
local record = saves.record(42)
local save = record.Data
check(record.MetaData.ActiveSession == nil, "leaving releases the session lock")
check(save.version == Rules.VERSION and save.won, "the save is versioned")
check(save and save.pad and save.pad.removed > 0, "half-smashed toy is saved")
check(save.bagVoxels > 0, "loose parts are banked on leaving")
check(save.tools.nuke and save.tools.bat, "unlocked tools are saved")
check(save.settings.sound == 0.75 and save.settings.shake == 0 and save.settings.guide == 0, "settings are saved")
check(save.seen.claw_machine and save.seen.claw_common_1, "machines found are saved")
check(plot:GetAttribute("Owner") == nil and #toyFolder:GetChildren() == 0, "plot is freed")
players.PlayerAdded:Fire(player)
Mock.step(1)
check(#toyFolder:GetChildren() == 1, "toy is restored on rejoin")
check(saves.record(42).MetaData.ActiveSession, "playing holds the session lock")
toServer:FireServer("setting", { id = "sound", value = 40 })
Mock.step(0.3)
players.PlayerRemoving:Fire(player)
Mock.step(0.5)
check(saves.record(42).Data.settings.sound == 0.75, "a value the menu never offers is refused")
players.PlayerAdded:Fire(player)
Mock.step(1)

-- a hit makes the pad toy react and moves the smash meter
do
	humanoid:UnequipTools()
	humanoid:EquipTool(backpack:FindFirstChild("Hammer") or character:FindFirstChild("Hammer"))
	goTo(padPosition + V.new(0, 0, 9))
	Mock.step(1)
	table.clear(last)
	toServer:FireServer("swing", { tool = "hammer", aim = padPosition + V.new(0, 3, 0) })
	Mock.step(0.3)
	check(last.frenzy and last.frenzy.full == Config.Frenzy.Full, "the meter is sent after a hit")
	local onPad = toyFolder:GetChildren()[1]
	if onPad then
		check(onPad:GetAttribute("Left") < 1, "the toy knows how much of it is left")
		check(onPad:FindFirstChild("Face") or onPad:FindFirstChild("Bubble"), "the toy winces")
	end
	Mock.step(1)
end


Arcade.done("full loop")
