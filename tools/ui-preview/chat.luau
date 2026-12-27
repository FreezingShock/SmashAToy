-- lune run tools/ui-preview/chat <out.json>     (from the game folder)
-- The chat over the play screen for render.mjs: playing, both closed, CHAT open, NEWS open, typing. A preview, not Roblox:
-- the round button at the top left stands in for Roblox's own.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("./write")


local out = process.args[1]
local _, client, shared = Mock.loadProject(".")
local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local people = {}
for i, one in { { "Nova" }, { "Mina Smash", 4 }, { "Blockbeater", 12 }, { "FrostByte", 27, true }, { "Tiny Tim", 1 } } do
	local player = Mock.Instance.new("Player")
	local props = rawget(player, "_props")
	props.UserId, props.Name, props.DisplayName = i, one[1], one[1]
	player:SetAttribute("Room", i)
	player:SetAttribute("Rebirth", one[2] or 0)
	player:SetAttribute("GameOwner", one[3] == true)
	people[i] = player
end
Mock.localPlayer = people[1]
local players = rawget(Mock.game:GetService("Players"), "_props")
players.LocalPlayer = people[1]
players.GetPlayerByUserId = function(_, id: number)
	return people[id]
end
local images = write.images(load, true)
Mock.Instance.new("PlayerGui", people[1])
local input, camera = rawget(Mock.game:GetService("UserInputService"), "_props"), Mock.workspace.CurrentCamera
camera.ViewportSize = roblox.Vector2.new(1280, 720)
local News = load("ChatNews")
local Hud, Tools, Chat, Ui = Mock.require(client:FindFirstChild("Hud")), load("Tools"), Mock.require(client:FindFirstChild("Chat")), Mock.require(client:FindFirstChild("Ui"))
Mock.require(client:FindFirstChild("Fx")).play = function() end
Hud.init(function() end, function() end)
Chat.init()
local Economy, Rules = load("Economy"), load("Rules")
local data = Rules.newData()
local stats, costs = {}, {}
for key, upgrade in Economy.Upgrades do
	stats[key] = Rules.stat(data, Economy, key)
	costs[key] = { level = 0, max = #upgrade.cost, cost = upgrade.cost[1] }
end
local state = { coins = 6200, bagValue = 312, toyBonus = 0, bagVoxels = 60, capacity = stats.bag, tier = 1, upgrades = costs, stats = stats, tiers = {},
	bag = 3, bags = 3, stash = {}, stashMax = 9, tools = { nunchucks = true, bat = true }, diceKind = 1, diceWorn = 1, diceCount = 3, toolLevels = {}, settings = {}, won = {}, seen = {}, claimed = {}, grabs = 3,
	workers = {}, crew = {}, workerRoom = 0, workerTickets = 2, workerSince = 3, workerRolls = 4, loose = 0, keepers = {}, expansion = 0, plot = 1, rebirths = 0, run = 24000, clawStage = 1, capsules = 0, capsuleToys = 0, fuses = 0, tickets = 2, playing = false, toy = { id = "biscuit_bot", name = "Biscuit Bot", rarity = "Common", left = 600, total = 1000 },
	store = { boosts = {}, passes = {}, purchases = {}, member = false, restricted = false, testing = false } }
for i, info in Economy.ToyTiers do
	state.tiers[i] = { rarity = info.rarity, value = info.value, playCost = 10, toys = {} }
end
state.toy.trait, state.toy.power = "golden", 1250
Hud.setState(state)
Hud.setTool(Tools.List[1])
Hud.closeMenu()
Hud.meter(0.4)

local root = people[1]:FindFirstChildOfClass("PlayerGui"):FindFirstChildOfClass("ScreenGui"):FindFirstChild("Root")
local count = 0
local function say(from: number?, text: string, channel: string?)
	count += 1
	Mock.game:GetService("TextChatService").MessageReceived:Fire({ MessageId = "m" .. count, Text = text, Translation = "", Status = { Name = "Success" },
		TextSource = if from then { UserId = from } else nil, TextChannel = { Name = channel or "RBXGeneral" } })
	Mock.step(0.1)
end
local function talk()
	Chat.news("tip", News.tips(input.TouchEnabled)[1])
	Chat.news("join", News.joined("Mina Smash"))
	say(5, "how do i get a better claw")
	say(2, "win five uncommons then use the sign by your machine")
	Chat.news("lucky", "FrostByte won a Galaxy Dragon! 1 in 400")
	say(3, "one in 400 lol")
	say(4, "Everyone come to the Sky Arcade, we are smashing a Colossal one together!", nil)
	Chat.news("rebirth", News.rebirth("Mina Smash", 5))
	say(1, "omw")
	say(2, "nova save me a hammer spot")
end
local screens = {}
local ends = 64
local function find(name: string): any
	return root:FindFirstChild(name, true)
end
local function shoot(name: string)
	local scale = root:FindFirstChildOfClass("UIScale").Scale
	-- stand-ins for Roblox's own: the round menu button, then a microphone, a camera and so on in one dark pill
	local fake = Ui.clear({ Name = "RobloxButtons", Size = roblox.UDim2.fromScale(1, 1), ZIndex = 50, Parent = root })
	local function dark(x: number, wide: number)
		Ui.box({ Position = roblox.UDim2.fromOffset(x / scale, 12 / scale), Size = roblox.UDim2.fromOffset(wide / scale, 44 / scale),
			BackgroundColor3 = roblox.Color3.fromRGB(18, 18, 21), BackgroundTransparency = 0.1, Parent = fake }, math.floor(22 / scale))
	end
	local function white(x: number, y: number, w: number, h: number, round: number, turn: number?)
		Ui.box({ Position = roblox.UDim2.fromOffset(x / scale, y / scale), Size = roblox.UDim2.fromOffset(w / scale, h / scale), ZIndex = 2,
			BackgroundColor3 = roblox.Color3.new(1, 1, 1), Rotation = turn or 0, Parent = fake }, math.floor(round / scale))
	end
	dark(16, 44)
	white(30, 26, 16, 16, 2, 15)
	local more = math.floor((ends - 64) / 44)
	if more > 0 then
		dark(64, more * 44 - 4)
	end
	for i = 1, more do
		local x = 64 + (i - 1) * 44 + 20
		if i == 1 then
			white(x - 4, 22, 8, 14, 4)
			white(x - 1, 38, 2, 5, 1)
			white(x - 5, 43, 10, 2, 1)
		elseif i == 2 then
			white(x - 10, 27, 13, 14, 3)
			white(x + 5, 30, 5, 8, 1)
		else
			for dot = -1, 1 do
				white(x - 2 + dot * 7, 32, 4, 4, 2)
			end
		end
	end
	find("Messages").CanvasPosition = roblox.Vector2.new(0, 1e6) -- the engine stops it at the end
	screens[name] = write.gui(root)
	screens[name].view = { camera.ViewportSize.X, camera.ViewportSize.Y }
	fake:Destroy()
end
-- the last number is where Roblox's own buttons end: with voice chat there are more of them
for _, kind in { { "", 1280, 720, false, 64 }, { "-tablet", 1024, 768, true, 64 }, { "-phone", 844, 390, true, 64 },
	{ "-voice", 1280, 720, false, 108 }, { "-narrow", 549, 700, false, 160 }, { "-voice-phone", 844, 390, true, 108 }, { "-more", 1280, 720, false, 196 }, { "-big", 1920, 1080, false, 152 }, { "-more-phone", 844, 390, true, 196 }, { "-small-phone", 568, 320, true, 160 } } do
	ends = kind[5]
	rawget(Mock.game:GetService("GuiService"), "_props").TopbarInset = { Min = roblox.Vector2.new(ends, 0), Max = roblox.Vector2.new(kind[2], 58) }
	input.TouchEnabled = kind[4]
	if kind[1] ~= "" then
		-- the layout is only rebuilt by a change of kind
		camera.ViewportSize = roblox.Vector2.new(844, 390)
		Hud.resize()
	end
	camera.ViewportSize = roblox.Vector2.new(kind[2], kind[3])
	Hud.resize()
	Hud.setState(state)
	Hud.setTool(Tools.List[1])
	Mock.step(2)
	-- the first state greeted already; this one stands in for a longer visit
	talk()
	Mock.step(1)
	-- nothing is laid out here, so what the game leaves out for lack of room is left out by hand
	local rows = {}
	for _, row in find("Messages"):GetChildren() do
		if row.Name == "Message" then
			table.insert(rows, row)
		end
	end
	table.sort(rows, function(a, b)
		return a.LayoutOrder > b.LayoutOrder
	end)
	for i, row in rows do
		row.Visible = i <= (if kind[3] < 500 then 2 else 3)
	end
	shoot("playing" .. kind[1])
	Mock.step(9)
	shoot("closed" .. kind[1])
	Chat.toggle("chat")
	Mock.step(1)
	shoot("chat" .. kind[1])
	Chat.toggle("news")
	Mock.step(1)
	shoot("news" .. kind[1])
	Chat.toggle("news")
	local box = find("TextBox")
	box.Focused:Fire()
	box.Text = "anyone want to trade"
	Mock.step(1)
	shoot("typing" .. kind[1])
	box.Text = ""
	box.FocusLost:Fire(false)
	Mock.step(12)
	-- the menu slid away with its arrow
	if kind[1] == "" or kind[1] == "-phone" then
		find("MenuArrow").Activated:Fire()
		Mock.step(1)
		shoot("folded" .. kind[1])
		find("MenuArrow").Activated:Fire()
		Mock.step(1)
	end
end
fs.writeFile(out, serde.encode("json", { images = images, screens = screens }))
print("wrote " .. out)
process.exit(0)
