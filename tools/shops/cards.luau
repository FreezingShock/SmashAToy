-- lune run tools/shops/cards <out.json>     then: node tools/ui-preview/render.mjs <out.json> <folder> "" "" 2
-- The prompt card of a walk-in shop's stand and BUY MAX station, in the states a player meets.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Arcade = require("../../tests/arcade")
local Mock = require("../../tests/mock")
local write = require("../ui-preview/write")
local V, CF = roblox.Vector3, roblox.CFrame

-- the frame art drawn as plain frames, decided before the screens load
local images = write.images(function(name)
	return Mock.require(Arcade.shared:FindFirstChild(name))
end, true)
local game = Arcade.start()
game.enter()
local session = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[game.player]
local data = session.data
data.tools.bat, data.toolLevels.bat, data.upgrades.bag = true, 3, 2
local service = Mock.game:GetService("ProximityPromptService")
local hall = Mock.workspace:FindFirstChild("Hall", true)
local gui = game.player:FindFirstChildOfClass("PlayerGui")
local root = game.player.Character:FindFirstChild("HumanoidRootPart")
Mock.require(Arcade.client:FindFirstChild("Settings")).set("guide", 0)
local screens = {}

local function shot(name: string, coins: number, shop: string, stand: string, prompts: { string })
	data.coins = coins
	Mock.game:GetService("ReplicatedStorage").ToServer:FireServer("sync")
	Mock.step(1)
	local model = hall:FindFirstChild(shop):FindFirstChild(stand)
	local point = model:FindFirstChild("ShopItemPoint") or model:FindFirstChild("ShopMaxAllPoint")
	local at = point.Position
	root.CFrame = CF.new(at + V.new(0, 0, 3))
	Mock.workspace.CurrentCamera.CFrame = CF.lookAt(at + V.new(0, 3, 14), at)
	for _, key in prompts do
		service.PromptShown:Fire(point:FindFirstChild(key), roblox.Enum.ProximityPromptInputType.Keyboard)
	end
	Mock.step(1.2)
	for _, view in gui:GetDescendants() do
		if view.Name == "Prompt" and view.ClassName == "BillboardGui" and view.Adornee == point then
			local screen = write.gui(view)
			screen.view = { 620, 320 }
			screens[name] = screen
		end
	end
	for _, key in prompts do
		service.PromptHidden:Fire(point:FindFirstChild(key))
	end
	root.CFrame = CF.new(at + V.new(0, 500, 0))
	Mock.step(1.2)
end

local both = { "ShopBuy", "ShopMax" }
shot("1-weapon-can-buy", 2000, "shop-tools", "Stand_drill", both)
shot("2-weapon-too-dear", 150, "shop-tools", "Stand_rocket", both)
shot("3-weapon-owned", 5000, "shop-tools", "Stand_bat", both)
shot("4-bag-later", 20000, "shop-bags", "Stand_duffel", both)
shot("5-max-weapons", 2000, "shop-tools", "MaxStation", { "ShopMaxAll" })
shot("6-pass-bag", 2000, "shop-bags", "Stand_blackhole", { "ShopBuy" })
shot("61-vip-bag", 2000, "shop-bags", "Stand_vip", { "ShopBuy" })
-- the longest names and numbers
data.upgrades.bag, data.tools.blackhole, data.toolLevels.blackhole = 0, nil, nil
shot("71-owned-bag-poor", 150, "shop-bags", "Stand_sack", both)
shot("72-owned-bag-rich", 500000000, "shop-bags", "Stand_sack", both)
shot("73-millions", 500000000, "shop-bags", "Stand_starforge", both)
shot("74-millions-too-dear", 150, "shop-bags", "Stand_starforge", both)
shot("75-long-weapon", 500000000, "shop-tools", "Stand_blackhole", both)
shot("76-weapon-too-dear-long", 150, "shop-tools", "Stand_blackhole", both)
shot("77-max-bags", 500000000, "shop-bags", "MaxStation", { "ShopMaxAll" })

-- the same card at a machine and at a character
local function show(name: string, coins: number, point: any, keys: { string })
	data.coins = coins
	Mock.game:GetService("ReplicatedStorage").ToServer:FireServer("sync")
	Mock.step(1)
	root.CFrame = CF.new(point.Position + V.new(0, 0, 3))
	Mock.workspace.CurrentCamera.CFrame = CF.lookAt(point.Position + V.new(0, 3, 14), point.Position)
	for _, key in keys do
		service.PromptShown:Fire(point:FindFirstChild(key), roblox.Enum.ProximityPromptInputType.Keyboard)
	end
	Mock.step(1.2)
	for _, view in gui:GetDescendants() do
		if view.Name == "Prompt" and view.ClassName == "BillboardGui" and view.Adornee == point then
			local screen = write.gui(view)
			screen.view = { 620, 320 }
			screens[name] = screen
		end
	end
	for _, key in keys do
		service.PromptHidden:Fire(point:FindFirstChild(key))
	end
	root.CFrame = CF.new(point.Position + V.new(0, 500, 0))
	Mock.step(1.2)
end
local seen = {}
for _, d in Mock.workspace:GetDescendants() do
	if d.ClassName == "ProximityPrompt" and d.Parent and not seen[d.Parent] then
		local style = d:GetAttribute("PromptStyle")
		local wanted = if style == "claw" then "8-claw" elseif style == "sell" then "9-penny" else nil
		if wanted and not seen[wanted] then
			seen[d.Parent], seen[wanted] = true, true
			local keys = {}
			for _, one in d.Parent:GetChildren() do
				if one.ClassName == "ProximityPrompt" then
					table.insert(keys, one.Name)
				end
			end
			show(wanted, 2000, d.Parent, keys)
		end
	end
end
fs.writeFile(process.args[1], serde.encode("json", { images = images, screens = screens }))
process.exit(0)
