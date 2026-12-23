-- Messages that open a window or show a pop-up, and the state every screen draws from.
local Client = script.Parent.Parent
local GearStands = require(Client.GearStands)
local Hud = require(Client.Hud)
local Rebirth = require(Client.Rebirth)
local Settings = require(Client.Settings)
local SoundLab = require(Client.SoundLab)
local Voxels = require(Client.Voxels)

return {
	state = function(data)
		Settings.load(data.settings)
		SoundLab.load(data.settings)
		Hud.setState(data)
		GearStands.setState(data)
		Voxels.setState(data)
		Rebirth.setState(data)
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
	openCannonPath = function()
		Hud.open("cannonpath")
	end,
	openChute = function()
		Hud.open("chute")
	end,
	openUpgrades = function()
		Hud.open("upgrades", { tab = "gear" })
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
