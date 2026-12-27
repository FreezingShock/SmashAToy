-- lune run tests/admin          (from the game folder)
-- The owner's admin commands: that nobody else can run one however they try, that a command never reaches the
-- chat, and what the commands, the chat box and the panel do.
local Arcade = require("./arcade")
local Mock = require("./mock")
local roblox = require("@lune/roblox")
local Vector2 = roblox.Vector2
local check = Arcade.check
local OWNER = 288851273
Arcade.USER = OWNER

local function server(name: string): any
	return Mock.require(Arcade.server:FindFirstChild(name, true))
end
local function client(name: string): any
	return Mock.require(Arcade.client:FindFirstChild(name))
end
local function shared(name: string): any
	return Mock.require(Arcade.shared:FindFirstChild(name))
end

-- what Roblox would be asked to do
local kicked, bans, unbans, published = {}, {}, {}, {}
Mock.onKick = function(player, reason)
	kicked[player.Name] = reason
end
local players = Mock.game:GetService("Players")
local props = rawget(players, "_props")
props.BanAsync = function(_, config)
	table.insert(bans, config)
end
props.UnbanAsync = function(_, config)
	table.insert(unbans, config)
end
props.GetUserIdFromNameAsync = function(_, name)
	return if string.lower(name) == "awayguy" then 555 else error("no such user")
end
props.GetNameFromUserIdAsync = function(_, id)
	return if id == 555 then "AwayGuy" else error("no such user")
end
Mock.service("TextService", {
	FilterStringAsync = function(_, text)
		local function clean()
			return (string.gsub(text, "badword", "#######"))
		end
		return { GetNonChatStringForBroadcastAsync = clean, GetNonChatStringForUserAsync = clean }
	end,
})
local heard: any = nil
Mock.service("MessagingService", {
	PublishAsync = function(_, topic, data)
		table.insert(published, data)
		heard({ Data = data, Topic = topic })
	end,
	SubscribeAsync = function(_, topic, fn)
		if topic == "OwnerSays" then
			heard = fn
		end
		return { Disconnect = function() end }
	end,
})

local got: { [any]: { any } } = {} -- every admin message, by who got it
local toasts: { [any]: { any } } = {}
Mock.onSent = function(player, kind, payload)
	local box = if kind == "admin" then got elseif kind == "toast" then toasts else nil
	if box then
		box[player] = box[player] or {}
		table.insert(box[player], payload)
	end
end

local game = Arcade.start()
game.enter()
local Sessions, Owner = server("Sessions"), server("Owner")
local Economy, Rules, Tools, Charms, ToyList = shared("Economy"), shared("Rules"), shared("Tools"), shared("Charms"), server("ToyList")
local me = game.player
local mine = Sessions.all[me]

local function join(id: number, name: string, display: string?): any
	local player = Mock.Instance.new("Player")
	rawget(player, "_props").UserId = id
	player.Name, player.DisplayName = name, display or name
	Mock.Instance.new("PlayerGui", player)
	Mock.Instance.new("Backpack", player)
	local character = Mock.Instance.new("Model", Mock.workspace)
	for _, part in { "HumanoidRootPart", "Head" } do
		Mock.Instance.new("Part", character).Name = part
	end
	Mock.Instance.new("Humanoid", character)
	player.Character = character
	player.Parent = players
	players.PlayerAdded:Fire(player)
	Mock.step(1.5)
	return player
end
local bob = join(77, "BobBuilds", "Bobby")
local bot = join(78, "BotMan")
-- everything about them that they, or Roblox's group page, could make look like the owner
local fake = join(79, "Freezing_Shock", "nate")
fake:SetAttribute("GameOwner", true)
fake:SetAttribute("UserId", OWNER)

local function answer(): any
	local list = got[me] or {}
	return list[#list]
end
local function run(line: string): any
	local before = #(got[me] or {})
	game.toServer:FireServer("admin", { line = line })
	Mock.step(0.4)
	check(#(got[me] or {}) > before, `"{line}" got no answer`)
	return answer()
end
local function good(line: string): any
	local said = run(line)
	check(said.ok, `"{line}": {said.text}`)
	return said
end
local function bad(line: string, why: string)
	local said = run(line)
	check(not said.ok and not said.confirm and string.find(said.text, why, 1, true), `"{line}" said: {said.text}`)
end

-- nobody else ----------------------------------------------------------------------------------------
check(Owner.is(me) and Owner.isId(OWNER), "the owner is not let in")
for _, other in { bob, bot, fake } do
	check(not Owner.is(other), `{other.Name} counts as the owner`)
	check(not other.PlayerGui:FindFirstChild("OwnerKit"), `{other.Name} got the panel's code`)
end
for _, thing in { OWNER, tostring(OWNER), { UserId = OWNER, Parent = players }, false } :: { any } do
	check(not Owner.is(thing), "something that is not a player counts as the owner")
end
check(not Owner.isId(tostring(OWNER)) and not Owner.isId(OWNER + 0.5) and not Owner.isId(nil), "an id that is not the id gets in")
local ghost = Mock.Instance.new("Player")
rawget(ghost, "_props").UserId = OWNER
check(not Owner.is(ghost), "a player who is not in the game counts as the owner")
check(not pcall(function()
	Owner.is = function()
		return true
	end
end), "the lock can be swapped at run time")

local AdminCommands = server("AdminCommands")
local function picture(): string
	local out = {}
	for player, session in Sessions.all do
		table.insert(out, `{player.Name}{session.data.coins}{session.data.tier}{session.data.tickets}{session.data.stars}{session.closing}{#session.data.stash}`)
	end
	table.sort(out)
	return table.concat(out, "|")
end
local before = picture()
for _, thief in { bob, fake } do
	for _, command in AdminCommands.List do
		for _, line in { `/{command.name}`, `/{command.name} me 5`, `/{command.name} all all`, `/{command.name} #{OWNER} 5`, `/{command.name} me max` } do
			for _ = 1, 2 do -- twice, as a dangerous one asks
				game.toServer.OnServerEvent:Fire(thief, "admin", { line = line, UserId = OWNER, player = me, owner = true, private = true })
				Sessions.all[thief].lastAction = 0
			end
		end
	end
	for _, junk in { "reset all", OWNER, true, { me }, { line = { "reset" } } } :: { any } do
		Sessions.all[thief].lastAction = 0
		game.toServer.OnServerEvent:Fire(thief, "admin", junk)
	end
	Mock.step(0.5)
	check(got[thief] == nil, `{thief.Name} got an answer to an admin command`)
end
check(picture() == before and next(kicked) == nil and #bans == 0 and #published == 0, "somebody else's command did something")

-- the only way in is one handler, and it asks
local Admin = Mock.require(Arcade.server.Features:FindFirstChild("Admin"))
local count = 0
for _ in Admin.handlers do
	count += 1
end
check(count == 1, "there is more than one way in to look after")
for _, module in Arcade.server:GetDescendants() do
	local source = Mock.source(module)
	if source and module.Name ~= "Admin" then
		check(not string.find(source, "require(Server.AdminCommands)", 1, true), `{module.Name} can run admin commands too`)
	end
end
for _, module in Arcade.shared:GetDescendants() do
	local source = Mock.source(module)
	check(not source or not string.find(source, tostring(OWNER), 1, true), `{module.Name} on the client side decides who the owner is`)
end

-- words reach nobody -------------------------------------------------------------------------------------
local general = Mock.game:GetService("TextChatService").TextChannels.RBXGeneral
local function delivered(userId: number, text: string): boolean
	return general.ShouldDeliverCallback({ Text = text, TextSource = { UserId = userId } }, {}) == true
end
check(delivered(77, "/reset") and delivered(77, "hi") and delivered(OWNER, "hello all"), "ordinary chat is held back")
check(not delivered(OWNER, "/coins 5k") and not delivered(OWNER, "  /ban bob"), "a command typed too early is given to everyone")
check(general.ShouldDeliverCallback({ Text = "system" }, {}) == true, "Roblox's own messages are held back")

-- reading a line --------------------------------------------------------------------------------------------
local coins = mine.data.coins
good("/coins 5k")
check(mine.data.coins == coins + 5000, "coins 5k is not 5000")
check(mine.data.earned == 0, "given coins count as earned")
good("coins bob 1.5m")
check(Sessions.all[bob].data.coins >= 1500000 and mine.data.coins == coins + 5000, "coins went to the wrong player")
good("/setcoins all 100")
check(mine.data.coins == 100 and Sessions.all[bot].data.coins == 100, "all is not everyone")
good("/setcoins others 7")
check(mine.data.coins == 100 and Sessions.all[bot].data.coins == 7, "others includes the owner")
good("/setcoins #78 9")
check(Sessions.all[bot].data.coins == 9, "#id does not find a player")
good("/setcoins @botman 10")
check(Sessions.all[bot].data.coins == 10, "@name does not find a player")
good("/setcoins bobby 11")
check(Sessions.all[bob].data.coins == 11, "a display name does not find a player")
good("/coins -1000000")
check(mine.data.coins == 0, "coins went below zero")
good("/setcoins 5qd")
check(mine.data.coins == 5e15, "the shown letters are not read back")
good("/setcoins 9999NONONGNTL")
check(mine.data.coins == 1e303, "a huge number is not held to what a save can hold")
good("/setcoins 0")
bad("/coins nan", "")
bad("/coins inf", "")
bad("/coins", "needs")
bad("/nonsense", "There is no /nonsense")
bad("/coins bo 5", "Which one")
bad("/coins zed 5", "Nobody here")
bad("/coins 5 5", "Nobody here")
bad("/toy zzzz", "There is no toy")
bad("/bring", "needs a player")
bad("/kick me", "can't kick yourself")
check(string.find(good("/help").text, "/reset", 1, true), "help leaves reset out")
check(string.find(good("/help coins").text, "/coins [player] amount", 1, true), "help does not explain a command")

-- giving -----------------------------------------------------------------------------------------------------
good("/tickets 5")
good("/capsules bot 3")
good("/stars 10")
check(mine.data.stars == 10 and Sessions.all[bot].data.capsules >= 3, "counters do not arrive")
local toy = ToyList.byTier[2][1]
good(`/toy bot {toy.name} golden huge`)
check(Sessions.all[bot].data.won[toy.id] == 1, "a given toy is not in the BOOK")
good("/tool all")
for _, tool in Tools.List do
	check(Rules.ownsTool(mine.data, tool), `/tool all left out {tool.id}`)
end
good("/charm all")
check(Charms.count(mine.data.charms) == Charms.Total, "/charm all is not all")
good("/boost all double 10")
good("/charge nuke 2")
good("/frenzy 20")
for _, command in AdminCommands.List do
	check(command.icon and command.about and command.title, `{command.name} is not finished`)
end

-- progress ----------------------------------------------------------------------------------------------------
good("/machine mythic 2")
check(mine.data.tier == 6 and mine.data.clawStage == 2, "/machine did not set the machine")
good("/gear 99")
for key, upgrade in Economy.Upgrades do
	check(mine.data.upgrades[key] == #upgrade.cost, `/gear left {key} below its top`)
end
good("/weaponlevel 3")
good("/buildall")
good("/rebirths 4")
good("/finish")
good("/sell")
mine.data.kept.bat, mine.data.receipts[1] = true, "paid-1"
local said = run("/preset early")
check(said.confirm and mine.data.tier == 6, "a preset does not ask first")
good("/preset early")
check(mine.data.kept.bat and mine.data.tools.bat and mine.data.receipts[1] == "paid-1", "a preset takes what was paid for")
Mock.step(1)

-- moving --------------------------------------------------------------------------------------------------------
good("/speed 60")
check(game.humanoid.WalkSpeed == 60, "/speed does nothing")
good("/freeze bob")
check(bob.Character.HumanoidRootPart.Anchored, "/freeze does nothing")
good("/unfreeze bob")
check(not bob.Character.HumanoidRootPart.Anchored, "/unfreeze does nothing")
good("/hide")
good("/show")
good("/confetti all")
good("/goto bob")
Mock.step(4)
good("/bring others")
Mock.step(4)
check((bot.Character.HumanoidRootPart.Position - game.rootPart.Position).Magnitude < 12, "/bring leaves them where they were")

-- people ----------------------------------------------------------------------------------------------------------
good("/stats bob")
said = run("/ban bob 3 a badword")
check(said.confirm and #bans == 0, "a ban does not ask first")
Mock.step(16)
check(run("/ban bob 3 a badword").confirm and #bans == 0, "a yes from long ago still counts")
check(run("/ban bot 3 a badword").confirm and #bans == 0, "a yes for one player bans another")
run("/ban bob 3 a badword")
good("/ban bob 3 a badword")
check(#bans == 1 and bans[1].UserIds[1] == 77 and bans[1].Duration == 3 * 86400, "the ban is not what was asked")
check(bans[1].DisplayReason == "a #######", "the reason is not filtered")
run("/ban awayguy 0")
good("/ban awayguy 0")
check(bans[2].UserIds[1] == 555 and bans[2].Duration == -1, "a player who left cannot be banned forever")
bad(`/ban #{OWNER}`, "That is you")
good("/unban awayguy")
check(unbans[1].UserIds[1] == 555, "/unban does nothing")
bad("/ban nobodyatall", "knows no account")
good("/kick bot be nice")
check(kicked.BotMan == "be nice", "/kick does not say why")
good("/say hello badword")
check(string.find(toasts[bob][#toasts[bob]].text, "hello #######", 1, true), "an announcement is not filtered")
run("/sayall hi")
good("/sayall hi")
check(#published == 1 and toasts[bob][#toasts[bob]].text == "hi", "/sayall does not arrive")
good("/lock")
join(90, "LateOne")
check(kicked.LateOne, "a locked server lets people in")
good("/unlock")

-- the chat box -----------------------------------------------------------------------------------------------------
local Chat, Hud = client("Chat"), client("Hud")
check(game.gui:FindFirstChild("OwnerKit"), "the owner did not get the panel")
local function box(): any
	return game.gui:FindFirstChild("Chat", true):FindFirstChild("TextBox", true)
end
local function type_(text: string)
	box().Text = text
	box().FocusLost:Fire(true)
	Mock.step(0.4)
end
local sent = #Mock.sent
local stars = mine.data.stars -- not coins: a worker may earn some in the same moment
type_("/stars 25")
check(mine.data.stars == stars + 25 and #Mock.sent == sent, "a command in the chat is sent, or does not run")
type_("/whatisthis")
check(#Mock.sent == sent, "an unknown command is sent to everyone")
type_("hello")
check(#Mock.sent == sent + 1 and Mock.sent[#Mock.sent] == "hello", "the owner cannot chat")
type_("/w @bobbuilds hi")
check(#Mock.sent == sent + 2, "Roblox's whisper is swallowed")
type_("/adminchat")
type_("this is a secret")
type_("/w @bobbuilds hi")
type_("/tickets 1")
check(#Mock.sent == sent + 2, "admin chat lets words out")
check(box().PlaceholderText ~= "Say something...", "admin chat does not show")
check(not delivered(OWNER, "even this"), "the server does not know of admin chat")
type_("/adminchat")
type_("back")
check(#Mock.sent == sent + 3 and delivered(OWNER, "hi"), "admin chat does not end")
type_("")
check(not Hud.isWindow("admin"), "Enter on an empty box opens the panel without /")
type_("/")
check(Hud.isWindow("admin"), "/ and Enter does not open the panel")
check(#Mock.sent == sent + 3, "opening the panel is said out loud")
do -- the same with the keys alone: "/" opens the box, Enter the panel
	Hud.closePanel()
	Mock.step(1)
	rawget(box(), "_props").CaptureFocus = function(self: any)
		self.Focused:Fire()
	end
	Mock.game:GetService("UserInputService").InputBegan:Fire({ KeyCode = require("@lune/roblox").Enum.KeyCode.Slash }, false)
	Mock.step(0.2)
	check(Chat.panel() and not Hud.isWindow("admin"), "/ does not open the owner's chat first")
	box().FocusLost:Fire(true)
	Mock.step(0.4)
	check(Hud.isWindow("admin") and #Mock.sent == sent + 3, "the / key and Enter do not open the panel, or say something")
end

-- the panel, on a computer and a phone --------------------------------------------------------------------------------
local camera = Mock.workspace.CurrentCamera
local function panel(): any
	return game.gui:FindFirstChild("Admin", true)
end
local function press(name: string)
	local found = panel():FindFirstChild(name, true)
	check(found, `the panel has no {name}`)
	found.Activated:Fire()
	Mock.step(0.4)
end
local function runButton(name: string): any
	for _, d in panel():FindFirstChild("Row_" .. name, true):GetDescendants() do
		if d.ClassName == "TextButton" and (string.find(game.words(d), "RUN") or string.find(game.words(d), "SURE")) then
			return d
		end
	end
	error("no RUN for " .. name)
end
for _, phone in { false, true } do
	Hud.closePanel()
	Mock.step(1)
	rawget(Mock.game:GetService("UserInputService"), "_props").TouchEnabled = phone
	camera.ViewportSize = if phone then Vector2.new(844, 390) else Vector2.new(1280, 720)
	Hud.resize()
	Mock.step(1)
	Hud.open("admin")
	Mock.step(1)
	local rows = 0
	for _, group in AdminCommands.Groups do
		press("Tab_" .. group.id)
		for _, command in AdminCommands.List do
			if command.group == group.id then
				rows += 1
				check(panel():FindFirstChild("Row_" .. command.name, true), `no line for {command.name}`)
			end
		end
	end
	check(rows == #AdminCommands.List, "a command is in no tab")
	press("Tab_give")
	press("Who_#77")
	panel():FindFirstChild("Row_setcoins", true):FindFirstChild("Box", true).Text = if phone then "41" else "42"
	runButton("setcoins").Activated:Fire()
	Mock.step(0.4)
	check(Sessions.all[bob].data.coins == (if phone then 41 else 42), "RUN does not reach the picked player")
	runButton("toy").Activated:Fire()
	Mock.step(0.4)
	if not phone then
		check(string.find(panel():FindFirstChild("Result", true).Text, "pick the toy", 1, true), "a missing field is not named")
	end
	press("Option_toy")
	press("Pick_" .. ToyList.byTier[1][phone and 2 or 1].id)
	local had = Sessions.all[bob].data.won[ToyList.byTier[1][phone and 2 or 1].id] or 0
	runButton("toy").Activated:Fire()
	Mock.step(0.4)
	check(Sessions.all[bob].data.won[ToyList.byTier[1][phone and 2 or 1].id] == had + 1, "the picker does not give the toy: " .. answer().text)
	check(not panel():FindFirstChild("Picker"), "the picker stays open")
end

-- resetting ----------------------------------------------------------------------------------------------------------------
press("Who_me")
press("Tab_keep")
mine.data.purchases.x_test, mine.data.coins = 1, 12345
mine.data.settings.music = 0
runButton("reset").Activated:Fire()
Mock.step(0.4)
check(string.find(game.words(runButton("reset")), "SURE"), "the reset button does not ask")
check(mine.data.coins == 12345 and not mine.closing, "one press resets the save")
runButton("reset").Activated:Fire()
Mock.step(0.4)
check(answer().ok, "reset: " .. answer().text)
local fresh = Rules.newData()
check(mine.data.coins == fresh.coins and mine.data.tier == 1 and mine.data.stars == 0 and next(mine.data.won) == nil and next(mine.data.charms) == nil, "the save is not new")
check(Rules.neverPlayed(mine.data), "the next visit is not a first visit")
check(mine.data.purchases.x_test == 1 and mine.data.receipts[1] == "paid-1" and mine.data.kept.bat and mine.data.tools.bat and mine.data.settings.music == 0, "a reset takes what was paid for")
check(kicked.Tester and mine.closing, "the player stays on in a wiped save")
for key, value in fresh :: any do
	check(type((mine.data :: any)[key]) == type(value), `a reset save has no {key}`)
end
Mock.step(2)
me.Parent = nil
players.PlayerRemoving:Fire(me)
Mock.step(1)
check(Rules.neverPlayed(mine.data) and not mine.data.starter, "leaving writes something into the wiped save")

Arcade.done("admin")
