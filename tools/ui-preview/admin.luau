-- lune run tools/ui-preview/admin <out.json>     (from the game folder), then render.mjs
-- The owner's admin panel (src/server/OwnerKit) with a few players: every tab, the picker, an open question;
-- desktop and phone.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("./write")

local server, client, shared = Mock.loadProject(".")
local images = write.images(function(name: string)
	return Mock.require(shared:FindFirstChild(name))
end, true)
local players = Mock.game:GetService("Players")
for i, name in { "Freezing_Shock", "MiaBuilds", "LeoTheGreat", "xX_Smasher_Xx", "PixelPenny" } do
	local player = Mock.Instance.new("Player")
	rawget(player, "_props").UserId = -i
	player.Name, player.DisplayName = name, name
	player:SetAttribute("Room", i)
	player.Parent = players
	if i == 1 then
		Mock.localPlayer = player
		rawget(players, "_props").LocalPlayer = player
		Mock.Instance.new("PlayerGui", player)
	end
end
local AdminCommands = Mock.require(server:FindFirstChild("AdminCommands"))
local Panels = Mock.require(client:FindFirstChild("Panels"))
local Kit = { commands = AdminCommands.List, groups = AdminCommands.Groups, private = false, last = nil :: any, onChange = function() end, send = function() end, setPrivate = function() end }
local build = Mock.require(server.OwnerKit:FindFirstChild("Window"))(client, Kit)

local screens = {}
for _, compact in { false, true } do
	local function shoot(name: string, act: (any) -> ())
		Kit.last = nil
		local root = Mock.Instance.new("Frame")
		root.BackgroundTransparency = 1
		local panel = build(root, compact, { close = Panels.kit.clear })
		panel.draw({ coins = 4250 })
		act(function(button: string)
			root:FindFirstChild(button, true).Activated:Fire()
		end)
		Mock.step(0.8)
		screens[name .. (if compact then "-phone" else "")] = write.gui(root)
	end
	for _, group in AdminCommands.Groups do
		shoot("admin-" .. group.id, function(press)
			press("Tab_" .. group.id)
			press("Who_#-2")
		end)
	end
	shoot("admin-pick", function(press)
		press("Tab_give")
		press("Option_toy")
	end)
	shoot("admin-sure", function(press)
		press("Tab_keep")
		press("Who_me")
		Kit.private = true
		Kit.last = { text = "Reset a save for Freezing_Shock? Send it again within 15 seconds to do it.", confirm = true, line = "/reset me" }
		Kit.onChange()
		Kit.private = false
	end)
end
fs.writeFile(process.args[1], serde.encode("json", { images = images, screens = screens }))
