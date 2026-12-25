-- lune run tests/owner_boards        (from the game folder)
-- The card beside every Arcade's door: who gets one, what it says, and when it is put away.
local Arcade = require("./arcade")
local check = Arcade.check
local Mock = require("./mock")
local roblox = require("@lune/roblox")
local CF, V = roblox.CFrame, roblox.Vector3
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
check(stage(theirs) == 2 and open(theirs, "Top"), "closer, the back and top bar do not come")
check(not board(theirs).Active, "a card without a button takes taps")
walk(theirs, 24)
check(stage(theirs) == 3 and board(theirs).Active, "close, the rest does not come")
check(says(theirs, "Mina"), "a name is missing")
check(not says(theirs, "★ YOUR ARCADE ★"), "theirs is marked as yours")
walk(theirs, 46)
check(stage(theirs) == 2, "walking off, the info stays")
walk(theirs, 40, 80)
check(stage(theirs) == 1, "walking off, the back stays")
walk(mine, 24)
check(says(mine, "Tester") and says(mine, "★ YOUR ARCADE ★"), "yours is not marked")
local big = board(mine).Size.Y.Scale
walk(theirs, 24)
check(big > board(theirs).Size.Y.Scale, "yours is not the bigger")
check(big <= Layout.door.height, "it is taller than the archway")

-- out of the way ------------------------------------------------------------------------
local Hud = client("Hud")
Hud.open("settings")
Mock.step(0.5)
check(stage(theirs) == 0 and stage(mine) == 0, "a window does not put them away")
check(#board(mine):GetChildren() == 0, "a hidden card still costs the screen")
Hud.closePanel()
walk(theirs, 24)
check(stage(theirs) == 3, "it does not come back")
walk(theirs, 8, 0, 20)
check(stage(theirs) == 0 and not board(theirs).Active, "it stays up in front of someone walking through")
walk(theirs, -20)
check(stage(theirs) == 0, "shown to someone who has walked in")
walk(theirs, 24, 0, -18)
check(stage(theirs) == 0, "it stays up in front of a camera in the doorway")
local lot = Layout.rooms[mine]
look(V.new(lot.x, 6, lot.z))
check(stage(mine) == 0 and stage(theirs) == 0, "shown from inside an Arcade")
walk(theirs, 46, 300)
check(stage(theirs) == 0, "shown across the whole map")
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
