-- Client: starts every screen and runs the frame clock. It decides nothing.
-- What a message from the server does is in Messages/, the weapon in hand in Weapons.luau.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local FrameCost = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FrameCost"))

local Actors = require(script.Actors)
local Anim = require(script.Anim)
local ArcadeShow = require(script.ArcadeShow)
local Attack = require(script.Attack)
local AutoAim = require(script.AutoAim)
local Auras = require(script.Auras)
local BagFills = require(script.BagFills)
local BeltQueue = require(script.BeltQueue)
local Builds = require(script.Builds)
local Book = require(script.Book)
local RewardsWindow = require(script.RewardsWindow)
local Chat = require(script.Chat)
local ChatFeed = require(script.ChatFeed)
local ClawGame = require(script.ClawGame)
local CannonGame = require(script.CannonGame)
local ChuteGame = require(script.ChuteGame)
local DropGame = require(script.DropGame)
local ClawIdle = require(script.ClawIdle)
local ClawUpgrade = require(script.ClawUpgrade)
local CombatCam = require(script.CombatCam)
local CharmShelf = require(script.CharmShelf)
local Collection = require(script.Collection)
local Deals = require(script.Deals)
local DevClient = require(script.DevClient)
local FirstView = require(script.FirstView)
local Fx = require(script.Fx)
local GearStands = require(script.GearStands)
local KeeperShelf = require(script.KeeperShelf)
local KeeperShow = require(script.KeeperShow)
local Plays = require(script.Plays)
local Guide = require(script.Guide)
local Highlighter = require(script.Highlighter)
local Hud = require(script.Hud)
local Map = require(script.Map)
local Meter = require(script.Meter)
local Music = require(script.Music)
local NameTags = require(script.NameTags)
local OwnerBoards = require(script.OwnerBoards)
local Pace = require(script.Pace)
local React = require(script.React)
local RainbowClaw = require(script.RainbowClaw)
local Rebirth = require(script.Rebirth)
local Panorama = require(script.Panorama)
local Particles = require(script.Particles)
local Preload = require(script.Preload)
local PlayerPlates = require(script.PlayerPlates)
local PurchaseReveal = require(script.PurchaseReveal)
local Prompts = require(script.Prompts)
local Settings = require(script.Settings)
local SoundLab = require(script.SoundLab)
local Sprint = require(script.Sprint)
local Peek = require(script.Peek)
local Spectate = require(script.Spectate)
local Steps = require(script.Steps)
local Talk = require(script.Talk)
local Teleport = require(script.Teleport)
local PauseNote = require(script.PauseNote)
local TestLabel = require(script.TestLabel)
local Theme = require(script.Theme)
local Ui = require(script.Ui)
local UpgradeCard = require(script.UpgradeCard)
local UpgradeStand = require(script.UpgradeStand)
local Voxels = require(script.Voxels)
local Walk = require(script.Walk)
local Weapons = require(script.Weapons)
local WorkerNews = require(script.WorkerNews)
local WorkerView = require(script.WorkerView)
local WorkerSigns = require(script.WorkerSigns)
local ZoneClaws = require(script.ZoneClaws)

local player = Players.LocalPlayer
local toClient = ReplicatedStorage:WaitForChild("ToClient") :: RemoteEvent
local toServer = ReplicatedStorage:WaitForChild("ToServer") :: RemoteEvent

local function send(kind: string, payload: any?)
	if kind == "goRoom" then
		Teleport.nudge()
	end
	toServer:FireServer(kind, payload)
end

-- our tool slots replace Roblox's backpack bar, Leaderboard.luau its player list and Chat.luau its chat.
-- Without Chat off here, Roblox's chat button stays in the top bar with nothing to open.
for _, part in { Enum.CoreGuiType.Backpack, Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Chat } do
	pcall(function()
		game:GetService("StarterGui"):SetCoreGuiEnabled(part, false)
	end)
end

-- Roblox's own shop, in its menu, lists every pass by itself. It stays away until ours opens; after that it is where
-- free trials of passes start.
local shopOpen = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Store")).Open
if not shopOpen then
	pcall(function()
		game:GetService("StarterGui"):SetCoreGuiEnabled((Enum.CoreGuiType :: any).ExperienceShop, false)
	end)
end
-- a deal can pop up before SHOP was ever opened, and has to show the price Roblox will ask
if shopOpen or game:GetService("RunService"):IsStudio() then
	require(script.Prices).load("start", function() end)
end

Settings.init(function(id, value)
	send("setting", { id = id, value = value })
end)
Settings.changed(function(id)
	if id == "shadows" then
		Lighting.GlobalShadows = Settings.on("shadows")
	end
end)
local MemorySwitches = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MemorySwitches"))
if not MemorySwitches.skip("sounds") then
	Music.init()
	Fx.init()
end
TestLabel.start()
PauseNote.start()

-- the player stands still while the title screen's camera is away
local function onTitle(showing: boolean)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid and not ClawGame.playing() then
		Walk.set(humanoid, not showing)
	end
	local body = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not showing and body then
		local fresh = Hud.freshStart()
		Map.face((body :: BasePart).CFrame, fresh)
		if fresh then
			Builds.arrive(FirstView.arrive)
		end
	end
end
Hud.onTitle = onTitle
Ui.onPress = function(sound: string?)
	if not SoundLab.showing() then -- its buttons play the sound being picked
		Fx.play(sound or "button")
	end
end
Anim.onHover = function()
	if not SoundLab.showing() then
		Fx.play("hover")
	end
end
if not MemorySwitches.skip("pictures") then
	Preload.start(Theme.Fonts)
end
Particles.sharpen(Preload.loaded)
Hud.onShow = Guide.show
Hud.init(send, Weapons.use)
Map.init()
SoundLab.init(send)
BeltQueue.init()
Peek.init(send)
Spectate.init()
if not MemorySwitches.skip("previews") then
	Book.warm()
	RewardsWindow.warm()
end
Actors.init()
PlayerPlates.init()
OwnerBoards.init()
Talk.init(send, function(busy: boolean)
	Hud.setTalking(busy)
end)
Plays.init()
Prompts.init(function()
	Fx.play("prompt")
end)
UpgradeCard.init(send)
WorkerSigns.init(send)
Builds.init(send)
WorkerView.init()
GearStands.init()
KeeperShelf.init()
ArcadeShow.covered = function()
	return Hud.isPanelOpen() or Panorama.active()
end
ArcadeShow.news = Hud.banner
KeeperShow.init()
Collection.init(function(id: string)
	Hud.openToy(id)
end)
CharmShelf.init(Hud.openCharms)
Attack.init()
CombatCam.init()
Voxels.init()
AutoAim.init()
Sprint.init()
Chat.init()
ChatFeed.start()

-- claw machine --------------------------------------------------------------

local function freeze(frozen: boolean)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	if frozen then
		humanoid:UnequipTools()
	end
	Walk.set(humanoid, not frozen)
	if not frozen then
		Weapons.equipSelected()
	end
end

ClawGame.init(send, freeze)
DropGame.init(send, freeze)
CannonGame.init(send, freeze)
ChuteGame.init(send, freeze)
ClawUpgrade.init(freeze)
Rebirth.init(send, freeze)

Weapons.init(send)
PurchaseReveal.init(send)
Deals.init(send)

player.CharacterAdded:Connect(Talk.leave)
player.CharacterAdded:Connect(ClawGame.leave)
player.CharacterAdded:Connect(DropGame.leave)
player.CharacterAdded:Connect(CannonGame.leave)
player.CharacterAdded:Connect(ChuteGame.leave)
player.CharacterAdded:Connect(ClawUpgrade.leave)
player.CharacterAdded:Connect(Rebirth.leave)
player.CharacterAdded:Connect(function(character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	-- Roblox does not hand the camera to a new body that stood up while a show had the camera
	if humanoid and player.Character == character then
		workspace.CurrentCamera.CameraSubject = humanoid :: Humanoid
	end
	if Panorama.active() then
		onTitle(true)
	end
end)

-- Every module in Messages returns a table of what the server may say and what to do about it.
local handlers: { [string]: (any) -> () } = {}
for _, module in script.Messages:GetChildren() do
	for kind, handler in require(module) :: any do
		assert(not handlers[kind], `two modules handle "{kind}"`)
		-- timed too, for `cost`: a long frame in a fight is often one message's work
		handlers[kind] = FrameCost.wrap(`msg {kind}`, handler)
	end
end

toClient.OnClientEvent:Connect(function(kind, payload)
	local handler = handlers[kind]
	if handler then
		handler(payload)
	end
end)

-- everything that runs each frame, in order, each counted by name (shared/FrameCost)
local function timed(name: string, fn: (number) -> ()): (number) -> ()
	return FrameCost.wrap(name, fn)
end
local frame = {
	timed("builds", Builds.update), -- first: the others ask it what stands
	timed("arcadeShow", ArcadeShow.update), -- how what stands looks
	timed("clawGame", ClawGame.update),
	timed("dropGame", DropGame.update),
	timed("cannonGame", CannonGame.update),
	timed("chuteGame", ChuteGame.update),
	timed("spectate", function(dt)
		Spectate.update(dt, ClawGame.playing() or Panorama.active())
	end),
	timed("sprint", Sprint.update),
	timed("steps", Steps.update),
	timed("pace", Pace.update),
	timed("clawIdle", ClawIdle.update),
	timed("clawUpgrade", ClawUpgrade.update),
	timed("plays", function()
		Plays.update(ClawGame.playing() or ClawUpgrade.watching())
	end),
	timed("upgradeStand", UpgradeStand.update),
	timed("rainbowClaw", RainbowClaw.update),
	timed("rebirth", Rebirth.update),
	timed("gearStands", function()
		GearStands.update(Hud.isPanelOpen() or Panorama.active())
	end),
	timed("hud", function()
		Hud.update()
		Guide.setGoal(Hud.goal())
	end),
	timed("bagFills", BagFills.update),
	timed("purchaseReveal", PurchaseReveal.update),
	timed("deals", Deals.update),
	timed("react", React.update),
	timed("meter", Meter.update),
	timed("map", Map.update),
	timed("beltQueue", BeltQueue.update),
	timed("collection", Collection.update),
	timed("charms", CharmShelf.update),
	timed("workerView", function()
		WorkerView.update(ClawGame.playing())
	end),
	timed("workerNews", WorkerNews.update),
	timed("zoneClaws", ZoneClaws.update),
	timed("playerPlates", function()
		-- your own name stays off while you stand at your toy, which it would cover
		local own, me = React.toy(), player.Character
		local root = me and me:FindFirstChild("HumanoidRootPart")
		local floor = own and own:GetAttribute("Floor")
		local atPad = floor ~= nil and root ~= nil and ((root :: BasePart).Position - floor.Position).Magnitude < 20
		-- and on a phone while the health bar is up: your bubble hangs from the name, and would end behind the bar
		local _, phone = Hud.stage()
		PlayerPlates.update(atPad or (phone and Hud.ceiling() > 0) or ClawGame.playing() or Hud.isPanelOpen() or Panorama.active() or CombatCam.active(), Builds.overlaps)
	end),
	timed("ownerBoards", function()
		OwnerBoards.update(ClawGame.playing() or Hud.isPanelOpen() or Panorama.active() or CombatCam.active(), Hud.ceiling())
	end),
	timed("nameTags", NameTags.update),
	timed("auras", Auras.update),
	timed("music", function(dt)
		local diving, below = Rebirth.music()
		Music.update(dt, { title = Panorama.active(), window = Hud.isPanelOpen(), hush = SoundLab.showing() or diving, below = below })
	end),
	timed("prompts", function(dt)
		Prompts.update(dt, ClawGame.playing() or Hud.isPanelOpen() or Panorama.active())
	end),
	timed("upgradeCard", UpgradeCard.update),
	timed("giveWay", function()
		Hud.giveWay(function(from, to)
			return Prompts.covers(from, to) or UpgradeCard.covers(from, to)
		end)
	end),
	timed("workerSigns", function()
		WorkerSigns.update(ClawGame.playing() or Hud.isPanelOpen() or Panorama.active() or Prompts.quiet())
	end),
	timed("guide", Guide.update),
	timed("firstHand", FirstView.update),
	timed("teleport", Teleport.update), -- after everything that moves the camera
	timed("highlighter", Highlighter.update), -- last, so outlines sit on where things are now
}

RunService.RenderStepped:Connect(function(dt)
	for _, update in frame do
		update(dt)
	end
end)

DevClient.start(send) -- Studio only
send("ready")
