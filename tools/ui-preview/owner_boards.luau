-- lune run tools/ui-preview/owner_boards <out folder> [phone] [film] [pictures=<folder of name.png>]     (from the game folder)
-- The cards in the Arcades' archways (client/OwnerBoards) with six players, seen from the hall, one picture
-- per stage. With `film`: a walk up to your door. Writes
-- world.json for world.mjs, then ui.json for render.mjs (laid over each picture, same names), or with
-- `film` screen.json for popups.mjs: the cards arriving. Only Roblox can draw an avatar, so a stand-in
-- shows unless `pictures` has one for each name in lower case.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Arcade = require("../../tests/arcade")
local Mock = require("../../tests/mock")
local write = require("./write")
local V, CF, V2, UDim2 = roblox.Vector3, roblox.CFrame, roblox.Vector2, roblox.UDim2

local out_ = process.args[1]
local phone, film = false, false
local pictures: string? = nil
for i = 2, #process.args do
	pictures = string.match(process.args[i], "^pictures=(.+)") or pictures
	phone = phone or process.args[i] == "phone"
	film = film or process.args[i] == "film"
end
local function client(name: string): any
	return Mock.require(Arcade.client:FindFirstChild(name))
end
local function shared(name: string): any
	return Mock.require(Arcade.shared:FindFirstChild(name))
end
local images = write.images(shared, true)

Arcade.tickets = true
local game = Arcade.start()
game.enter()
game.player.DisplayName, game.player.Name = "nate", "nate"
local Sessions = Mock.require(Arcade.server:FindFirstChild("Sessions"))
local Layout = shared("MapLayout")

local folk = { [game.player] = { rebirths = 3, coins = 48210, found = 37, tier = 4 } }
for i, one in
	{
		{ "Blockbeater", 12, 912000, 61, 6 },
		{ "Mina", 4, 15300, 22, 3 },
		{ "Robo_Tim", 0, 640, 5, 1 },
		{ "ClawQueen_2041", 27, 4800000, 88, 7 },
		{ "Pixel", 1, 2210, 11, 2 },
	}
do
	local player = Mock.Instance.new("Player")
	rawget(player, "_props").UserId = 100 + i
	player.Name, player.DisplayName = string.lower(one[1] :: string), one[1]
	Mock.Instance.new("PlayerGui", player)
	Mock.Instance.new("Backpack", player)
	player.Parent = game.players
	game.players.PlayerAdded:Fire(player)
	folk[player] = { rebirths = one[2], coins = one[3], found = one[4], tier = one[5] }
end
Mock.step(3)
for player, info in folk do
	local session = Sessions.all[player]
	session.data.coins, session.data.tier = info.coins, info.tier;
	(session.data :: any).rebirths = info.rebirths
end
Mock.step(0.7)
Mock.require(Arcade.server:FindFirstChild("Room")).paintSign(Sessions.all[game.player])
table.clear(Sessions.all) -- so the server leaves what follows alone
for player, info in folk do
	player:SetAttribute("Found", info.found)
	player:SetAttribute("Premium", info.rebirths == 27 or info.rebirths == 4)
end
game.player:SetAttribute("GameOwner", true)
Mock.step(0.5)

local size = if phone then V2.new(844, 390) else V2.new(1280, 720)
local Camera, Hud = Mock.workspace.CurrentCamera, client("Hud")
rawget(Mock.game:GetService("UserInputService"), "_props").TouchEnabled = phone
Camera.ViewportSize = V2.new(844, 390)
Hud.resize()
Camera.ViewportSize = size
Hud.resize()
Mock.step(1)

-- a picture from the folder in place of the one Roblox would draw; without one, the card's stand-in shows
local function figure(player: any, page: any)
	local picture = page:FindFirstChild("Figure", true)
	local file = pictures and `{pictures}/{string.lower(player.Name)}.png`
	if picture and file and fs.isFile(file) then
		picture.Image = "figure:" .. player.Name
		images[picture.Image] = file
		local stand = page:FindFirstChild("StandIn", true)
		if stand then
			stand.Visible = false
		end
	end
end

local OwnerBoards, Anim = client("OwnerBoards"), client("Anim")
local gui = game.player:FindFirstChildOfClass("PlayerGui")
local root_ = game.gui.FactoryHud.Root
local factor = root_:FindFirstChildOfClass("UIScale").Scale
local mine = game.player:GetAttribute("Room")
local lot = Layout.rooms[mine]
local side = math.sign(lot.z) -- which row yours is in
local door = side * (math.abs(lot.z) - Layout.roomSize / 2 - Layout.wall.thickness / 2)

-- you stand `across` studs out from your door and `along` the hall from it, the camera 14 behind you
local out = -side -- from your door into the hall
local function at(across: number, along: number): any
	return V.new(lot.x + along, 3, door + out * (across - 0.5))
end
local root = game.player.Character:FindFirstChild("HumanoidRootPart")
local function behind(body: any, heading: any): any
	local eye = body - heading * 14 + V.new(0, 9, 0)
	return CF.lookAt(eye, eye + heading * 14 - V.new(0, 3.5, 0))
end
-- one picture for each stage
local views = {
	far = { at(38, -62), V.new(1, 0, out * -0.42).Unit },
	mid = { at(25, -2), V.new(0.14, 0, -out).Unit },
	near = { at(18, 0), V.new(0, 0, -out) },
	-- along your own front, where its pillars and sign stand between you and the arch
	side = { at(14, -34), V.new(1, 0, out * -0.3).Unit },
	-- the other places to see the whole hall's cards from: an end, its middle, the far side
	["end"] = { V.new(-185, 3, 0), V.new(1, 0, 0.04).Unit },
	middle = { V.new(0, 3, side * 14), V.new(0.55, 0, -side).Unit },
	across = { V.new(70, 3, -side * 40), V.new(-0.75, 0, side * 0.66).Unit },
}

-- the new player's tapping hand points at a toy this walk has left behind
local function tidy(node: any): any
	for i = #node.children, 1, -1 do
		if node.children[i].Name == "Hand" then
			table.remove(node.children, i)
		else
			tidy(node.children[i])
		end
	end
	return node
end

local seen = {} -- every card's page, by player

-- the boards where the camera sees them, at the size Roblox would draw them, far ones first
local function overlay(eye: any): any
	local tall = 2 * math.tan(math.rad(35))
	local layer = {
		class = "Frame",
		Name = "Boards",
		BackgroundTransparency = 1,
		Size = { 1, 0, 1, 0 },
		ZIndex = -5,
		children = {},
	}
	local players = {}
	for player in folk do
		local room = player:GetAttribute("Room")
		local board = gui:FindFirstChild("OwnerBoard" .. room)
		if board and board.Enabled then
			local spot = board.Adornee.Position + board.StudsOffsetWorldSpace
			local at = eye:PointToObjectSpace(spot)
			if at.Z < -1 then
				table.insert(players, { player = player, board = board, at = at, spot = spot, room = room })
			end
		end
	end
	table.sort(players, function(a, b)
		return a.at.Z < b.at.Z
	end)
	for i, one in players do
		local at = one.at
		local studs = one.board.Size.Y.Scale * size.Y / (tall * -at.Z)
		local x, y = size.X / 2 + at.X / -at.Z * size.Y / tall, size.Y / 2 - at.Y / -at.Z * size.Y / tall
		local page = one.board.Page
		seen[one.player] = page
		figure(one.player, page)
		page:FindFirstChildOfClass("UIScale").Scale = studs / factor / page.Size.Y.Offset
		local spot = Mock.Instance.new("Frame")
		spot.BackgroundTransparency, spot.AnchorPoint = 1, V2.new(0.5, 0.5)
		spot.Position = UDim2.fromOffset(x / factor, y / factor)
		spot.Size = UDim2.fromOffset(studs / factor * page.Size.X.Offset / page.Size.Y.Offset, studs / factor)
		spot.ZIndex = i
		local node = write.gui(spot)
		node.children = { write.gui(page) }
		table.insert(layer.children, node)
	end
	return layer
end

fs.writeDir(out_)
local spots = {}
local function spot(name: string, eye: any)
	local at = write.round({ eye:GetComponents() })
	table.insert(spots, { name = name, from = at, to = at, fov = 70, view = { size.X, size.Y } })
end
if film then
	-- walking up from along the hall, through every stage and in at the door
	local from, to = at(64, -46), at(9, 0)
	local heading = (to - from).Unit
	local frames = {}
	local stepTweens = require("./tweens")(Mock)
	local still = tidy(write.gui(root_))
	still.children = { { class = "UIScale", Scale = factor, children = {} } }
	local COUNT = 165
	local function stand(t: number): any
		local body = from:Lerp(to, t)
		root.CFrame = CF.new(body)
		return behind(body, heading)
	end
	Camera.CFrame = CF.new(lot.x, 8, lot.z) -- inside your Arcade: all put away
	stand(0)
	Mock.step(1)
	for i = 1, COUNT do
		local eye = stand(math.clamp((i - 1) / (COUNT - 30), 0, 1)) -- the last second stands still
		Camera.CFrame = eye
		Mock.step(1 / 30)
		stepTweens()
		table.insert(frames, overlay(eye))
	end
	local a, b = write.round({ stand(0):GetComponents() }), write.round({ stand(1):GetComponents() })
	table.insert(spots, { name = "walk", from = a, to = b })
	fs.writeFile(out_ .. "/screen.json", serde.encode("json", { images = images, size = { size.X, size.Y }, fps = 30, still = still, frames = frames }))
else
	local screens = {}
	for name, view in views do
		root.CFrame = CF.new(view[1])
		local eye = behind(view[1], view[2])
		local key = if phone then name .. "-phone" else name
		Camera.CFrame = eye
		Mock.step(1.5)
		local screen = tidy(write.gui(root_))
		table.insert(screen.children, 1, overlay(eye))
		screens[key] = screen
		spot(key, eye)
	end
	-- yours beside two others, close up, at their sizes to each other
	local row =
		{ class = "Frame", Name = "Cards", BackgroundColor3 = { 24, 20, 52 }, Size = { 1, 0, 1, 0 }, children = {} }
	local names = if phone then {} else { "clawqueen_2041", "nathan", "mina" }
	for i, name in names do
		for player in folk do
			if string.lower(player.Name) == name and seen[player] then
				-- a card has its page only while it is shown: keep the one seen in the pictures above
				local page = seen[player]
				figure(player, page)
				Anim.scale(page.Card).Scale = 1
				local tall = if player == game.player then 640 else 547 -- 1.17 apart, as in the world
				page:FindFirstChildOfClass("UIScale").Scale = tall / page.Size.Y.Offset
				local spot = Mock.Instance.new("Frame")
				spot.BackgroundTransparency, spot.AnchorPoint = 1, V2.new(0.5, 0.5)
				spot.Position, spot.Size =
					UDim2.fromScale(0.2 + (i - 1) * 0.3, 0.5), UDim2.fromOffset(tall * 0.68, tall)
				local node = write.gui(spot)
				node.children = { write.gui(page) }
				table.insert(row.children, node)
			end
		end
	end
	if #names > 0 then
		screens.cards = row
	end
	fs.writeFile(out_ .. "/ui.json", serde.encode("json", { images = images, screens = screens }))
end
fs.writeFile(out_ .. "/world.json", serde.encode("json", { parts = write.world(Mock.workspace), spots = spots }))
print(#spots, "pictures")
