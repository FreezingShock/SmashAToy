-- Messages that open a window or show a pop-up, and the state every screen draws from.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StateDelta = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StateDelta"))

local Client = script.Parent.Parent
local Builds = require(Client.Builds)
local DailyWindow = require(Client.DailyWindow)
local Deals = require(Client.Deals)
local GearStands = require(Client.GearStands)
local Plays = require(Client.Plays)
local UpgradeCard = require(Client.UpgradeCard)
local UpgradeStand = require(Client.UpgradeStand)
local Hud = require(Client.Hud)
local KeeperShow = require(Client.KeeperShow)
local Rebirth = require(Client.Rebirth)
local Settings = require(Client.Settings)
local ShopStands = require(Client.ShopStands)
-- a pass bag's stand shows the pass in the Robux SHOP, where Roblox's own window sells it
ShopStands.openShop = function(item: string)
	Hud.open("shop", { tab = "passes", item = item })
end
local SoundLab = require(Client.SoundLab)
local Voxels = require(Client.Voxels)
local Weapons = require(Client.Weapons)

local held: { [string]: any } = {} -- the state so far: a message only says what changed
-- ask for a whole one, in case the first was sent before this screen was listening
(ReplicatedStorage:WaitForChild("ToServer") :: RemoteEvent):FireServer("sync")

return {
	state = function(message)
		local data = StateDelta.merge(held, message) :: any
		if not data then
			return -- the whole one is on its way
		end
		Settings.load(data.settings)
		SoundLab.load(data.settings)
		Weapons.rest(data.resting, data.strongest)
		Hud.setState(data)
		Deals.setState(data)
		Builds.setState(data)
		Plays.setState(data)
		ShopStands.setState(data)
		UpgradeCard.setState(data)
		UpgradeStand.setState(data)
		KeeperShow.setState(data)
		Voxels.setState(data)
		Rebirth.setState(data)
		DailyWindow.onState(data)
	end,
	playMachine = function(data)
		Hud.playMachine(data.play)
	end,
	openMachine = function()
		Hud.open("machine")
	end,
	openClawPath = function()
		Hud.open("clawpath")
	end,
	openDrop = function()
		Hud.open("drop")
	end,
	openDropPath = function()
		Hud.open("droppath")
	end,
	openRebirth = function()
		Hud.open("rebirth")
	end,
	openCannon = function()
		Hud.open("cannon")
	end,
	openChute = function()
		Hud.open("chute")
	end,
	openUpgrades = function()
		Hud.open("upgrades", { tab = "gear" })
	end,
	openArcade = function()
		Hud.open("upgrades", { tab = "arcade" })
	end,
	openKeepers = function()
		Hud.open("upgrades", { tab = "keepers" })
	end,
	openBook = function()
		Hud.open("book")
	end,
	openBags = function()
		Hud.open("bags")
	end,
	openTools = function(data)
		Hud.open("upgrades", { tab = "tools", item = data and data.item })
	end,
	toast = function(data)
		Hud.toast(data.text, data.tone, data.info)
	end,
} :: { [string]: (any) -> () }
