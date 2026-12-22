-- The full loop: join, title screen, smash, collect, sell, win, upgrade, every tool, leave and rejoin, save outages.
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
Mock.step(0.4)
check(not string.find(texts(), "NOW SHOWING", 1, true), "PLAY closes the main menu")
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
collectAll()
local starter = coins()
-- the Core pays its bonus on top of the toy's value
local whole = Economy.ToyTiers[1].value * (1 + Economy.CoreShare * (Economy.CoreBonus - 1))
check(starter >= whole - 1 and starter <= whole + 1, "starter toy pays its value, got " .. starter)

local fee = Economy.ToyTiers[1].playCost
local first = play(1, false)
check(first.state.toy.power > 0, "the toy on the pad carries its breaking power")
check(first.result.grade == "Win", "a grab wins even with no presses, got " .. first.result.grade)
check(coins() == starter - fee, "a play costs coins")
check(#toyFolder:GetChildren() == 1, "a toy is on the pad")
check(first.result.won == 1 and first.result.bonus > 0, "first win announces the bonus")

smashAll()
collectAll()
local earned = coins()
-- a first Common toy is worth its tier value at x1.0, plus the bonus of the toy just won
local paid = earned - starter + fee
check(paid >= whole - 1 and paid <= whole * 1.05, "first win pays its value, got " .. paid)
check(math.abs(first.result.value - paid) <= 1, "the reveal promised what the toy paid")

-- buy an upgrade through the shop menu
local shop = find("ShopPoint")
goTo(shop.Position)
shop:FindFirstChild("Shop").Triggered:Fire(player)
Mock.step(0.3)
check(findButton("^ GEAR"), "the upgrades sign opens UPGRADES on the gear")
buttonNamed("^ UPGRADE$").Activated:Fire()
Mock.step(0.3)
check(coins() == earned - Economy.Upgrades.claw.cost[1], "claw upgrade charged")
check(string.find(texts(), "LV 1/10", 1, true), "the open window redraws after buying")
buttonNamed("WEAPONS").Activated:Fire()
click("Card_nuke")
check(findButton("NEED "), "a tool you cannot afford says how much more you need")
buttonNamed("^ X$").Activated:Fire()
Mock.step(0.4)
check(not findButton("^ GEAR"), "UPGRADES closes")

-- the toy's health bar is for the pad: gone at the claw and the counter (46.6 studs off), there while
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
		check(flat > 45 and flat < 48, `the {name} prompt is {flat} studs from the pad`)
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
click("SettingsButton")
check(findButton("TITLE SCREEN"), "the gear opens settings")
click("SettingsButton")
check(not findButton("TITLE SCREEN"), "the gear closes settings again")
click("SettingsButton")
check(shadowed(), "shadows and glow are on by default")
for _, pick in { "sound_50%", "shake_OFF", "particles_OFF", "calm_ON", "shadows_OFF", "glow_OFF", "guide_OFF" } do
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
buttonNamed("^ X$").Activated:Fire()
click("SettingsButton")
buttonNamed("TITLE SCREEN").Activated:Fire()
buttonNamed("^ UPGRADES$").Activated:Fire()
check(findButton("^ GEAR") and not findButton("BUNDLES"), "UPGRADES on the title screen opens the coin menu alone")
buttonNamed("^ X$").Activated:Fire()
goTo(V.new(0, 3, 0))
buttonNamed("PRIZES").Activated:Fire()
check(string.find(texts(), "upgrades away", 1, true), "PRIZES says how far the next rarity is")
table.clear(last)
buttonNamed("^ PLAY %d").Activated:Fire()
Mock.step(0.3)
check(not last.aim and string.find(texts(), "Walk to your claw machine"), "a far away PLAY says where to go")

-- a skilled round grades higher
local second = play(1, true)
check(second.result.grade == "Mint", "on-target presses give Mint, got " .. second.result.grade)
smashAll()
collectAll()

-- the book: what has been found, claiming and the screen ---------------------
do
	goTo(find("PromptPoint").Position)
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

	click("SettingsButton")
	buttonNamed("TITLE SCREEN").Activated:Fire()
	buttonNamed("^ BOOK$").Activated:Fire()
	check(findButton("MACHINES"), "BOOK on the title screen opens the book")
	check(string.find(texts(), "Common toys found", 1, true), "it opens on the Common set")
	check(string.find(texts(), "Next reward", 1, true) or string.find(texts(), "Reward ready", 1, true),
		"the next reward is always shown")
	click("Set_toys:Divine")
	check(string.find(texts(), "0 of 8 Divine toys found", 1, true), "a set chip switches sets")
	buttonNamed("TOOLS").Activated:Fire()
	click("Entry_nuke")
	check(findButton("^ UPGRADES$"), "a locked tool points to UPGRADES")
	buttonNamed("MACHINES").Activated:Fire()
	check(string.find(texts(), "2 of 8 machines found", 1, true), "found machines are counted")
	buttonNamed("^ X$").Activated:Fire()
	Mock.step(0.4)
	check(not findButton("MACHINES"), "the book closes")
end

-- swinging from across the map does nothing
play(1, true)
goTo(padPosition + V.new(200, 0, 0))
local before = #toyFolder:GetDescendants()
toServer:FireServer("swing", { tool = "hammer", aim = padPosition })
Mock.step(1)
check(#toyFolder:GetDescendants() == before, "server rejects out-of-reach swings")

-- tools: locked until bought, then each one breaks the toy
local Tools = load("Tools")
local function voxelsShown(): number
	local n = 0
	for _, d in toyFolder:GetDescendants() do
		-- the toy's face and mood bubble are looks, not voxels
		if d:IsA("BasePart") and d.Name ~= "Eye" and d.Name ~= "Bubble" then
			n += d.Size.X * d.Size.Y * d.Size.Z
		end
	end
	return n
end
local function use(id: string)
	toServer:FireServer("swing", { tool = id, aim = padPosition + V.new(0, 3, 0) })
end
goTo(padPosition + V.new(0, 0, 9))
local whole = voxelsShown()
use("nuke")
Mock.step(4)
check(voxelsShown() == whole, "a locked tool does nothing")
toServer:FireServer("buyTool", "nuke")
Mock.step(0.3)
check(not backpack:FindFirstChild("Mini Nuke") and not character:FindFirstChild("Mini Nuke"), "cannot buy a tool without coins")

-- rejoin with a rich save that owns nothing yet, then buy every tool
rejoin(function(data)
	data.coins = 1000000
end)
for _, tool in Tools.List do
	if tool.cost > 0 then
		local before = coins()
		toServer:FireServer("buyTool", tool.id)
		Mock.step(0.3)
		check(before - coins() == tool.cost, tool.id .. " charged once")
		check(character:FindFirstChild(tool.name), tool.id .. " is put in the player's hand")
	end
end

-- every tool owned: both tool rewards are waiting, and each pays once
do
	local before = coins()
	for _ = 1, 2 do
		toServer:FireServer("claim", "tools:half")
		Mock.step(0.3)
		toServer:FireServer("claim", "tools:full")
		Mock.step(0.3)
	end
	check(coins() - before == Economy.CodexRewards.tools[1] + Economy.CodexRewards.tools[2], "tool rewards pay once")
	players.PlayerRemoving:Fire(player)
	Mock.step(0.5)
	check(saves.record(42).Data.claimed["tools:full"], "claimed rewards are saved")
	players.PlayerAdded:Fire(player)
	Mock.step(1)
	local again = coins()
	toServer:FireServer("claim", "tools:full")
	Mock.step(0.3)
	check(coins() == again, "a claimed reward stays claimed after rejoining")
end

for _, tool in Tools.List do
	-- a fresh, whole toy for each tool
	if #toyFolder:GetChildren() == 0 then
		play(1, true)
	end
	collectAll()
	humanoid:UnequipTools()
	if not tool.bare then
		humanoid:EquipTool(backpack:FindFirstChild(tool.name))
	end
	goTo(padPosition + V.new(0, 0, 9))
	Mock.step(1.2)
	local before = voxelsShown()
	use(tool.id)
	if tool.delay > 0 then
		Mock.step(0.1)
		check(voxelsShown() == before, tool.id .. " waits for its delay")
	end
	Mock.step(tool.delay + load("AttackPose").get(tool.id).hit + 0.3)
	check(voxelsShown() < before, tool.id .. " breaks the toy")
	if tool.bites and #toyFolder:GetChildren() > 0 then
		local first = voxelsShown()
		Mock.step(tool.bites * tool.biteGap)
		check(voxelsShown() < first, tool.id .. " keeps biting on its own")
	end
	check(Mock.require(server:FindFirstChild("Loose")).count(player) <= Config.Debris.MaxPerPlayer + 1, tool.id .. " stays within the debris budget")
	if tool.cooldown > 0 and #toyFolder:GetChildren() > 0 then
		local after = voxelsShown()
		use(tool.id)
		Mock.step(tool.delay + 0.3)
		check(voxelsShown() == after, tool.id .. " respects its cooldown")
	end
end

if #toyFolder:GetChildren() == 0 then
	play(1, true)
end
humanoid:UnequipTools()
humanoid:EquipTool(backpack:FindFirstChild("Hammer"))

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
check(save.settings.sound == 0.5 and save.settings.shake == 0 and save.settings.guide == 0, "settings are saved")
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
check(saves.record(42).Data.settings.sound == 0.5, "a value the menu never offers is refused")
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

saves.servers(check, { player = player, server = server, shared = shared, character = character })

Arcade.done("full loop")
