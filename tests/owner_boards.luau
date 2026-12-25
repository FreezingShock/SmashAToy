-- lune run tests/owner_boards        (from the game folder)
-- The card beside every Arcade's door: who gets one, what it says, and when it is put away.
local Arcade = require("./arcade")
local check = Arcade.check
local Mock = require("./mock")
local roblox = require("@lune/roblox")
local CF, V, Vector2 = roblox.CFrame, roblox.Vector3, roblox.Vector2
local function client(name: string): any
	return Mock.require(Arcade.client:FindFirstChild(name))
end
local function shared(name: string): any
	return Mock.require(Arcade.shared:FindFirstChild(name))
end

local game = Arcade.start()
game.enter()
local other = Mock.Instance.new("Player")
rawget(other, "_props").UserId = 8
other.Name, other.DisplayName = "mina", "Mina"
Mock.Instance.new("PlayerGui", other)
Mock.Instance.new("Backpack", other)
other.Parent = game.players
game.players.PlayerAdded:Fire(other)
Mock.step(3)

local OwnerBoards, Layout, Rooms = client("OwnerBoards"), shared("MapLayout"), shared("Rooms")
local Camera = Mock.workspace.CurrentCamera
local gui = game.player:FindFirstChildOfClass("PlayerGui")
local mine, theirs = game.player:GetAttribute("Room"), other:GetAttribute("Room")
local function board(room: number): any
	return gui:FindFirstChild("OwnerBoard" .. room)
end
local function says(room: number, text: string): boolean
	for _, d in board(room):GetDescendants() do
		if (d.ClassName == "TextLabel" or d.ClassName == "TextButton") and d.Text == text then
			return true
		end
	end
	return false
end

-- who gets one --------------------------------------------------------------------------
check(board(mine) and board(theirs) and mine ~= theirs, "an owner has no card")
for room = 1, #Layout.rooms do
	check((board(room) ~= nil) == (room == mine or room == theirs), `Arcade {room}: a free one has a card`)
	local spot = OwnerBoards.spot(room)
	check(not Rooms.contains(room, 0, spot), `Arcade {room}: its card hangs inside it`)
	local lot = Layout.rooms[room]
	check(
		math.abs(spot.X - lot.x) < 0.01 and math.abs(math.abs(lot.z - spot.Z) - (Layout.roomSize / 2 + Layout.wall.thickness / 2)) < 0.01,
		`Arcade {room}: its card is not in the middle of its archway`
	)
	check(spot.Y == Layout.door.height / 2, `Arcade {room}: its card is not mid-height`)
end

-- when it shows -------------------------------------------------------------------------
-- the running game updates them every frame
local function look(from: any)
	Camera.CFrame = CF.new(from)
	Mock.step(0.5)
end
local function hall(room: number, away: number): any
	local spot = OwnerBoards.spot(room)
	return V.new(spot.X, 6, spot.Z - math.sign(spot.Z) * away)
end
local function card(room: number): any
	return board(room):FindFirstChild("Card", true)
end
local function open(room: number, part: string): boolean
	return card(room):FindFirstChild(part).Visible
end
local function stage(room: number): number
	if not board(room).Enabled then
		return 0
	end
	return if open(room, "Info") then 3 elseif open(room, "Back") then 2 else 1
end
-- you stand `across` studs out from the door and `along` the hall from it, the camera behind you
local root = game.player.Character.HumanoidRootPart
local function walk(room: number, across: number, along: number?, behind: number?)
	local spot = OwnerBoards.spot(room)
	local side = -math.sign(spot.Z)
	local at = V.new(spot.X + (along or 0), 4, spot.Z + side * across)
	root.CFrame = CF.new(at)
	local away = (at - V.new(spot.X, 4, spot.Z)).Unit
	look(at + away * (behind or 12) + V.new(0, 4, 0))
end

-- far off: the name band and the owner, on nothing
walk(theirs, 40, 80)
check(stage(theirs) == 1 and not open(theirs, "Top"), "far off it is more than the name and the owner")
check(card(theirs):FindFirstChild("Band") and card(theirs):FindFirstChild("Figure"), "far off the band or the owner is missing")
check(not board(theirs).Active, "a far card takes taps")
walk(theirs, 46)
check(stage(theirs) == 1, "the big card opens before you are nearly at the door")
walk(theirs, 24)
check(stage(theirs) == 2 and open(theirs, "Top"), "closer, the back and top bar do not come")
check(not board(theirs).Active, "a card without a button takes taps")
walk(theirs, 18)
check(stage(theirs) == 3 and board(theirs).Active, "close, the rest does not come")
check(says(theirs, "Mina"), "a name is missing")
-- drawn just past your character, so you are in front of it and the Arcade's front is behind
do
	local eye, ahead = Camera.CFrame.Position, Camera.CFrame.LookVector
	local function depth(at: any): number
		return (at - eye):Dot(ahead)
	end
	local at = OwnerBoards.spot(theirs) + board(theirs).StudsOffsetWorldSpace
	check(not board(theirs).AlwaysOnTop, "the card covers your character")
	check(depth(at) > depth(root.Position) + 1, "the card is drawn in front of your character")
	check(depth(at) < depth(OwnerBoards.spot(theirs)) - 5, "the Arcade's front can cut the card")
end
check(not says(theirs, "★ YOUR ARCADE ★"), "theirs is marked as yours")
walk(theirs, 29)
check(stage(theirs) == 2, "walking off, the info stays")
walk(theirs, 40, 80)
check(stage(theirs) == 1, "walking off, the back stays")
walk(mine, 18)
check(says(mine, "Tester") and says(mine, "★ YOUR ARCADE ★"), "yours is not marked")
local big = board(mine).Size.Y.Scale
walk(theirs, 18)
check(big > board(theirs).Size.Y.Scale, "yours is not the bigger")

-- the name fills its band, long ones shrinking only as they must, and never by TextScaled: in a shrunken
-- card Roblox shrank that twice
local function name(): any
	return card(theirs):FindFirstChild("PlayerName", true)
end
check(not name().TextScaled and name().TextSize == 64, `a short name is {name().TextSize} tall in a 66 band`)
for _, long in { "ClawQueen_2041", "WWWWWWWWWWWWWWWWWWWW" } do
	other.DisplayName = long
	Mock.step(1)
	check(says(theirs, long), "a long name is missing")
	local least = if string.find(long, "WW") then 22 else 40
	check(name().TextSize >= least and name().TextSize <= 64, `{long} is {name().TextSize} tall`)
end
other.DisplayName = "Mina"
Mock.step(1)

-- its drawing on screen, in pixels: middle and size
local function onScreen(room: number): (any, number, number)
	local spot, gui = OwnerBoards.spot(room), board(room)
	local point = Camera:WorldToViewportPoint(spot + gui.StudsOffsetWorldSpace)
	local high = gui.Size.Y.Scale / point.Z * Camera.ViewportSize.Y / 2 / math.tan(math.rad(Camera.FieldOfView) / 2)
	return point, high * 340 / 500, high * (if open(room, "Back") then 500 else 262) / 500
end
-- smaller the farther it is, and still big enough to read, on a phone too; and always in its own arch
for _, view in { Vector2.new(1280, 720), Vector2.new(844, 390), Vector2.new(390, 844) } do
	rawget(Camera, "_props").ViewportSize = view
	local before = math.huge
	for _, along in { 0, 120, 220, 400 } do
		walk(theirs, 70, along)
		local _, wide, high = onScreen(theirs)
		check(stage(theirs) == 1 and high >= 69, `{view}, {along} along: a far card is {high} pixels high`)
		check(wide >= 90, `{view}, {along} along: a far band is {wide} pixels wide`)
		check(high < before * 0.95 or high < 85, `{view}, {along} along: farther, it is no smaller ({high}, {before})`)
		local eye = Camera.CFrame.Position
		local spot = OwnerBoards.spot(theirs)
		check((spot + board(theirs).StudsOffsetWorldSpace - eye).Unit:FuzzyEq((spot - eye).Unit, 1e-3), "it has left its arch")
		before = high
	end
end
rawget(Camera, "_props").ViewportSize = Vector2.new(1280, 720)

-- under the health bar
walk(theirs, 18)
local function top(): number
	local point, _, high = onScreen(theirs)
	return point.Y - high / 2
end
local free = top()
for _, ceiling in { free + 30, free + 90 } do
	for _ = 1, 3 do
		OwnerBoards.update(false, ceiling)
	end
	check(top() >= ceiling, `the health bar covers the card: its top is {top()} under a bar to {ceiling}`)
end

-- out of the way ------------------------------------------------------------------------
local Hud = client("Hud")
Hud.open("settings")
Mock.step(0.5)
check(stage(theirs) == 0 and stage(mine) == 0, "a window does not put them away")
check(#board(mine):GetChildren() == 0, "a hidden card still costs the screen")
Hud.closePanel()
walk(theirs, 18)
check(stage(theirs) == 3, "it does not come back")
walk(theirs, 6, 0, 20)
check(stage(theirs) == 0 and not board(theirs).Active, "it stays up in front of someone walking through")
walk(theirs, -20)
check(stage(theirs) == 0, "shown to someone who has walked in")
walk(theirs, 24, 0, -18)
check(stage(theirs) == 0, "it stays up in front of a camera in the doorway")
local lot = Layout.rooms[mine]
look(V.new(lot.x, 6, lot.z))
check(stage(mine) == 0 and stage(theirs) == 0, "shown from inside an Arcade")
-- drawn over everything, so it must be gone wherever a wall stands between
for _, shop in Layout.hallItems do
	if shop.kind == "shop" then
		look(V.new(shop.x, 6, shop.z))
		check(stage(mine) == 0 and stage(theirs) == 0, `shown through the walls of {shop.id}`)
	end
end
look(V.new(lot.x + Layout.roomSize / 2 + 4, 6, lot.z))
check(stage(mine) == 0 and stage(theirs) == 0, "shown from behind the hall's walls")
walk(theirs, 46, 600)
check(stage(theirs) == 0, "shown from beyond the hall")
walk(theirs, 46)

-- it follows the player -----------------------------------------------------------------
local Sessions = Mock.require(Arcade.server:FindFirstChild("Sessions"))
Sessions.all[other].data.rebirths = 7
Sessions.all[other].data.coins = 250000
Mock.step(1.5)
check(says(theirs, "7") and says(theirs, "250K"), "the numbers do not follow them")

local PlayerCard = client("PlayerCard")
local asked: number? = nil
local show = PlayerCard.show
PlayerCard.show = function(id: number)
	asked = id
end
board(theirs):FindFirstChild("View", true).Activated:Fire()
check(asked == 8, "VIEW does not open their card")
PlayerCard.show = show

other.Parent = nil
game.players.PlayerRemoving:Fire(other)
Mock.step(1)
check(board(theirs) == nil and board(mine) ~= nil, "their card stays after they leave")

Arcade.done("owner card")
