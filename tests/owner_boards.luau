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
		math.abs(spot.Z) < math.abs(lot.z) and math.abs(spot.X - lot.x) < Layout.roomSize / 2,
		`Arcade {room}: its card is not on its front`
	)
end

-- when it shows -------------------------------------------------------------------------
-- the running game updates them every frame
local function look(from: any)
	Camera.CFrame = CF.new(from)
	Mock.step(0.5)
end
local function hall(room: number, away: number): any
	local spot = OwnerBoards.spot(room)
	return V.new(spot.X, 8, spot.Z - math.sign(spot.Z) * away)
end
look(hall(mine, 40))
check(board(mine).Enabled, "yours is not shown from the hall")
check(says(mine, "Tester") and says(theirs, "Mina"), "a name is missing")
check(says(mine, "★ YOUR ARCADE ★") and not says(theirs, "★ YOUR ARCADE ★"), "yours is not marked, or both are")
local big = board(mine).Size.Y.Scale
look(hall(theirs, 40))
check(board(theirs).Enabled and big > board(theirs).Size.Y.Scale, "yours is not the bigger")
local Hud = client("Hud")
Hud.open("settings")
Mock.step(0.5)
check(not board(theirs).Enabled and not board(mine).Enabled, "a window does not put them away")
check(#board(mine):GetChildren() == 0, "a hidden card still costs the screen")
Hud.closePanel()
look(hall(theirs, 40))
check(board(theirs).Enabled, "it does not come back")
local lot = Layout.rooms[mine]
look(V.new(lot.x, 8, lot.z))
check(not board(mine).Enabled and not board(theirs).Enabled, "shown from inside an Arcade")
look(hall(theirs, 4))
check(not board(theirs).Enabled, "shown right under the nose")
look(hall(theirs, 400))
check(not board(theirs).Enabled, "shown across the whole map")
look(hall(theirs, 24))
local near = board(theirs).Size.Y.Scale
look(hall(theirs, 60))
check(near < board(theirs).Size.Y.Scale, "it does not shrink as you come close")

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
