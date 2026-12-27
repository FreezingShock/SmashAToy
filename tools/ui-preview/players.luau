-- lune run tools/ui-preview/players <out folder> [bubbles]     (from the game folder)
-- `bubbles`: instead of all that, chat bubbles over the plates near, far and from above. Roblox draws the real ones;
-- these stand where the game hangs them, in its colors.
-- A full server in the hall: the player list, its hover card, the player card and the plates over heads,
-- on a computer, a tablet and a phone. Writes world.json for world.mjs (one background per screen) and
-- ui.json for render.mjs, which lays the play screen over them.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Arcade = require("../../tests/arcade")
local Mock = require("../../tests/mock")
local write = require("./write")
local V, CF, V2, UDim2 = roblox.Vector3, roblox.CFrame, roblox.Vector2, roblox.UDim2

local out = process.args[1]
local function client(name: string): any
	return Mock.require(Arcade.client:FindFirstChild(name))
end
local function shared(name: string): any
	return Mock.require(Arcade.shared:FindFirstChild(name))
end
local images = write.images(shared, true)
rawget(Mock.game, "_props").CreatorType, rawget(Mock.game, "_props").CreatorId = roblox.Enum.CreatorType.User, Arcade.USER

Arcade.tickets = true
local game = Arcade.start()
game.enter()
game.player.DisplayName, game.player.Name = "ArcadeBoss", "arcadeboss"
local Sessions = Mock.require(Arcade.server:FindFirstChild("Sessions"))
local Cast = shared("Cast")

-- one of the game's own characters stands in for an avatar
local function body(player: any, id: string, stand: any)
	local model = Cast.build(id, Mock.workspace, stand)
	local joints = {}
	for _, joint in model:GetDescendants() do
		if joint.ClassName == "Motor6D" then
			joints[joint.Part1] = { from = joint.Part0, at = joint.C0 * joint.C1:Inverse() }
		end
	end
	local function settle(part: any): any
		local link = joints[part]
		if link then
			part.CFrame = settle(link.from) * link.at
		end
		return part.CFrame
	end
	for part in joints do
		settle(part)
	end
	player.Character = model
	player.CharacterAdded:Fire(model)
end
local LOOKS = {}
local CREW = {
	{ "Blockbeater", "penny", 12, 3, V.new(-8, 3, -6) }, { "Mina", "nova", 4, 0, V.new(9, 3, -9) }, { "Robo_Tim", "gus", 0, 2, V.new(15, 3, -18) },
	{ "ClawQueen_2041", "keeper_tools", 27, 5, V.new(-16, 3, -14) }, { "Pixel", "rusty", 1, 0, V.new(-4, 3, -22) },
}
local folk = { [game.player] = { rebirths = 3, at = 0 } }
local others = {}
for i, one in CREW do
	local player = Mock.Instance.new("Player")
	rawget(player, "_props").UserId = 100 + i
	player.Name, player.DisplayName = string.lower(one[1]), one[1]
	Mock.Instance.new("PlayerGui", player)
	Mock.Instance.new("Backpack", player)
	player.Parent = game.players
	game.players.PlayerAdded:Fire(player)
	folk[player] = { rebirths = one[3], at = one[4] }
	LOOKS[100 + i] = one[2]
	table.insert(others, player)
end
LOOKS[Arcade.USER] = "pip"
-- the card asks Roblox for the avatar
rawget(game.players, "_props").CreateHumanoidModelFromUserIdAsync = function(_, id)
	return Cast.build(LOOKS[id], nil, CF.new())
end
Mock.step(1)
local eye = CF.lookAt(V.new(0, 11, 21), V.new(0, 5, -12))
body(game.player, "pip", CF.new(0, 3, 16))
for i, one in CREW do
	body(others[i], one[2], CF.lookAt(one[5], V.new(0, 3, 40)))
end
Mock.step(0.5)
game.player.Character:PivotTo(CF.lookAt(V.new(1, 3, 3), V.new(1, 3, -20)))
for i, one in CREW do
	others[i].Character:PivotTo(CF.lookAt(one[5], V.new(0, 3, 40))) -- the server had sent them home
end
for player, info in folk do
	local session = Sessions.all[player]
	session.data.coins, session.data.tier = 1200 + info.rebirths * 81350, math.min(7, 2 + info.rebirths)
	;(session.data :: any).rebirths = info.rebirths
end
Mock.step(0.7)
table.clear(Sessions.all) -- so the server leaves what follows alone
-- the bodies all stand in the hall for the picture; the list says they are all over
for player, info in folk do
	player:SetAttribute("Rebirth", info.rebirths)
	player:SetAttribute("At", info.at)
	player:SetAttribute("Found", 6 + info.rebirths * 3)
	player:SetAttribute("Premium", player == game.player or info.rebirths == 27 or info.rebirths == 1)
end

local Hud, Camera = client("Hud"), Mock.workspace.CurrentCamera
local root = game.gui.FactoryHud.Root
local Input = Mock.game:GetService("UserInputService")
local screens, spots = {}, {}
local function find(name: string): any
	return assert(root:FindFirstChild(name, true), "no " .. name)
end

-- the plates where the camera sees them, at the size Roblox would draw them
local function plates(view: any, factor: number)
	local tall = 2 * math.tan(math.rad(35))
	local layer = Mock.Instance.new("Frame")
	layer.Name, layer.Size, layer.BackgroundTransparency, layer.ZIndex = "Plates", UDim2.fromScale(1, 1), 1, -5
	for player in folk do
		local gui = player.Character.Head:FindFirstChild("PlayerPlate")
		local at = eye:PointToObjectSpace(player.Character.Head.Position + gui.StudsOffsetWorldSpace)
		local studs = gui.Size.Y.Scale * view.Y / (tall * -at.Z)
		local x, y = view.X / 2 + at.X / -at.Z * view.Y / tall, view.Y / 2 - at.Y / -at.Z * view.Y / tall
		local page = gui.Page
		local spot = Mock.Instance.new("Frame")
		spot.BackgroundTransparency, spot.AnchorPoint = 1, V2.new(0.5, 0.5)
		spot.Position, spot.Size = UDim2.fromOffset(x / factor, y / factor), UDim2.fromOffset(studs / factor * gui.Size.X.Scale / gui.Size.Y.Scale, studs / factor)
		spot.ZIndex = math.floor(at.Z)
		page:FindFirstChildOfClass("UIScale").Scale = studs / factor / page.Size.Y.Offset
		spot.Parent = layer
		local copy = write.gui(page)
		table.insert(screens.pending, { spot = write.gui(spot), page = copy })
		spot.Parent = nil
	end
	return write.gui(layer)
end
-- chat bubbles, stacked upward from the spot Roblox hangs them on
local SAID = { [Arcade.USER] = { "who wants to smash a Colossal?", "meet at my Arcade!" }, [104] = { "omw" } }
local function bubbles(view: any, factor: number)
	local look = Mock.game:GetService("TextChatService"):FindFirstChild("BubbleChatConfiguration")
	local clear, letters = look.BackgroundTransparency, look.TextSize
	local layer = Mock.Instance.new("Frame")
	layer.Name, layer.Size, layer.BackgroundTransparency, layer.ZIndex = "Bubbles", UDim2.fromScale(1 / factor, 1 / factor), 1, -4
	Mock.Instance.new("UIScale", layer).Scale = 1 / factor
	for player in folk do
		local at = eye:PointToObjectSpace(player.Character.Head:FindFirstChild(look.AdorneeName).WorldPosition)
		local x, y = view.X / 2 + at.X / -at.Z * view.Y / 2 / math.tan(math.rad(35)), view.Y / 2 - at.Y / -at.Z * view.Y / 2 / math.tan(math.rad(35))
		local lines = SAID[player.UserId] or {}
		for i = #lines, 1, -1 do
			local wide = math.min(#lines[i] * letters * 0.56, 300)
			local tall = math.ceil(#lines[i] * letters * 0.58 / 300) * letters * 1.2 + look:FindFirstChildOfClass("UIPadding").PaddingTop.Offset * 2
			if i == #lines then
				local cut = client("Ui").clear({ AnchorPoint = V2.new(0.5, 1), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(30, 10), ClipsDescendants = true, Parent = layer })
				client("Ui").box({ AnchorPoint = V2.new(0.5, 0.5), Position = UDim2.fromOffset(15, -2), Size = UDim2.fromOffset(15, 15), Rotation = 45,
					BackgroundColor3 = look.BackgroundColor3, BackgroundTransparency = clear, Parent = cut }, 1)
				y -= 10
			end
			local plate = client("Ui").box({ AnchorPoint = V2.new(0.5, 1), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(wide + 28, tall), BackgroundColor3 = look.BackgroundColor3, BackgroundTransparency = clear, Parent = layer }, 16)
			client("Ui").text({ AnchorPoint = V2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(wide + 6, tall), FontFace = look.FontFace, TextSize = letters,
				TextColor3 = look.TextColor3, TextWrapped = true, Text = lines[i], ZIndex = 3, Parent = plate })
			y -= tall + look.BubblesSpacing
		end
	end
	return write.gui(layer)
end
local function shoot(name: string, clear: boolean?, chatter: boolean?)
	Mock.step(0.8)
	Camera.CFrame = eye
	client("NameTags").update()
	client("PlayerPlates").update(false)
	local view = Camera.ViewportSize
	screens.pending = {}
	local layer = plates(view, root:FindFirstChildOfClass("UIScale").Scale)
	for _, one in screens.pending do
		one.spot.children = { one.page }
		table.insert(layer.children, one.spot)
	end
	screens.pending = nil
	local screen = write.gui(root)
	if chatter then
		screen.children = { screen.children[1], layer, bubbles(view, root:FindFirstChildOfClass("UIScale").Scale) }
	elseif not clear then
		table.insert(screen.children, 1, layer)
	end
	screens[name] = screen
	local at = write.round({ eye:GetComponents() })
	table.insert(spots, { name = name, from = at, to = at, fov = 70, view = { view.X, view.Y } })
end
local function size(width: number, height: number, touch: boolean)
	rawget(Input, "_props").TouchEnabled = touch
	Camera.ViewportSize = V2.new(844, 390)
	Hud.resize()
	Camera.ViewportSize = V2.new(width, height)
	Hud.resize()
	Mock.step(1)
end
local function hover(name: string, at: { number })
	local props = rawget(find(name), "_props")
	props.AbsolutePosition, props.AbsoluteSize = V2.new(at[1], at[2]), V2.new(at[3], at[4])
	find(name).MouseEnter:Fire()
end

local function save()
	fs.writeDir(out)
	fs.writeFile(out .. "/ui.json", serde.encode("json", { images = images, screens = screens }))
	fs.writeFile(out .. "/world.json", serde.encode("json", { parts = write.world(Mock.workspace), spots = spots }))
	print(#spots, "screens")
end
if process.args[2] == "bubbles" then
	for _, kind in { { "", 1280, 720, false }, { "-phone", 844, 390, true } } do
		size(kind[2], kind[3], kind[4])
		for name, from in { near = V.new(2, 9, 15), far = V.new(4, 12, 36), above = V.new(2, 15, 11) } do
			eye = CF.lookAt(from, V.new(1, if name == "above" then 5 else 7, 2))
			shoot(name .. kind[1], false, true)
		end
	end
	save()
	process.exit(0)
end

size(1280, 720, false)
Mock.step(4)
for i, line in { { 104, "who wants to help me smash a Colossal?" }, { 101, "omw" }, { 105, "just got my first rebirth!!" }, { Arcade.USER, "nice, come see my Arcade" } } do
	Mock.game:GetService("TextChatService").MessageReceived:Fire({ MessageId = "chat" .. i, Text = line[2], TextSource = { UserId = line[1] },
		Status = roblox.Enum.TextChatMessageStatus.Success })
end
shoot("list")
hover("Player_clawqueen_2041", { 1018, 398, 242, 40 })
shoot("hover")
find("Player_clawqueen_2041").MouseLeave:Fire()
client("PlayerCard").onMessage = function() end
local function card(id: number, name: string, press: string?)
	client("PlayerCard").open(id)
	Mock.step(0.6)
	if press then
		find("PlayerCard"):FindFirstChild(press, true).Activated:Fire()
	end
	shoot(name, true)
	Hud.closePanel()
	Mock.step(0.5)
end
card(104, "card")
card(101, "card-report", "Report")
card(Arcade.USER, "card-mine")
size(1024, 768, true)
shoot("list-tablet")
size(844, 390, true)
shoot("list-phone")
find("PlayersButton").Activated:Fire()
shoot("open-phone")
card(104, "card-phone")

save()
