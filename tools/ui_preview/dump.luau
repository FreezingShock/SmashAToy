-- lune run tools/ui_preview/dump <out folder> [width] [height]      (from the game folder)
-- Plays the game on the mock engine, opens each shop section and writes what is on screen as JSON.
-- render.mjs draws those files. A layout check, not a Roblox screenshot.
local process = require("@lune/process")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local Mock = require("../../tests/mock")

local out = assert(process.args[1], "where should the files go?")
local width, height = tonumber(process.args[2] or "1280"), tonumber(process.args[3] or "720")
if not fs.isDir(out) then
	fs.writeDir(out)
end

local server, client, shared = Mock.loadProject(".")
-- pretend ids, so uploaded and not yet uploaded sheets are both drawn; render.mjs knows them
local StoreIds = Mock.require(shared:FindFirstChild("StoreIds"))
for i = 1, #StoreIds.sheets do
	StoreIds.sheets[i] = 9000 + i
end
local IconIds = Mock.require(shared:FindFirstChild("IconIds"))
for i = 1, #IconIds do
	IconIds[i] = 8000 + i
end
rawget(Mock.workspace.CurrentCamera, "_props").ViewportSize = roblox.Vector2.new(width :: number, height :: number)

Mock.run(server)
local players = Mock.game:GetService("Players")
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 42
player.Name, player.DisplayName = "Tester", "Tester"
local gui = Mock.Instance.new("PlayerGui", player)
Mock.Instance.new("Backpack", player)
Mock.localPlayer = player
rawget(players, "_props").LocalPlayer = player
Mock.mouse = { Hit = roblox.CFrame.new() }
local character = Mock.Instance.new("Model", Mock.workspace)
local body = Mock.Instance.new("Part", character)
body.Name = "HumanoidRootPart"
Mock.Instance.new("Attachment", body).Name = "RootAttachment"
Mock.Instance.new("Humanoid", character)
player.Character = character
player.Parent = players
players.PlayerAdded:Fire(player)
Mock.run(client)
Mock.step(1)

local function plain(value: any): any
	local kind = typeof(value)
	if kind == "UDim2" then
		return { value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset }
	elseif kind == "UDim" then
		return { value.Scale, value.Offset }
	elseif kind == "Vector2" then
		return { value.X, value.Y }
	elseif kind == "Color3" then
		return { math.round(value.R * 255), math.round(value.G * 255), math.round(value.B * 255) }
	elseif kind == "EnumItem" then
		return value.Name
	elseif kind == "Font" then
		return value.Family
	elseif kind == "ColorSequence" then
		local stops = {}
		for _, key in value.Keypoints do
			table.insert(stops, { key.Time, plain(key.Value) })
		end
		return stops
	elseif kind == "string" or kind == "number" or kind == "boolean" then
		return value
	end
	return nil
end
local function tree(object: any): any
	local node = { class = object.ClassName, props = {}, children = {} }
	for key, value in rawget(object, "_props") do
		node.props[key] = plain(value)
	end
	for _, child in object:GetChildren() do
		table.insert(node.children, tree(child))
	end
	return node
end
local function shoot(name: string)
	fs.writeFile(`{out}/{name}.json`, serde.encode("json", { width = width, height = height, tree = tree(gui) }))
end
local function press(name: string)
	for _, d in gui:GetDescendants() do
		if d.Name == name then
			d.Activated:Fire()
			Mock.step(0.2)
			return
		end
	end
	error("no button " .. name)
end

for _, d in gui:GetDescendants() do
	if d.Name == "Label" and d.Text == "PLAY" then
		d.Parent.Parent.Activated:Fire()
		break
	end
end
press("Side_shop")
for _, section in { "deals", "passes", "bundles", "boosts", "coins", "tools", "upgrades" } do
	press("Section_" .. section)
	shoot(section)
	for _, d in gui:GetDescendants() do
		if d.Name == "Page" then
			d.CanvasPosition = roblox.Vector2.new(0, 330)
			shoot(section .. "_lower")
		end
	end
end
press("Section_bundles")
press("Buy_boost_buffet")
shoot("bought")
process.exit(0)
