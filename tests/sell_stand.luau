-- lune run tests/sell_stand          (from the game folder)
-- The sell stand in each room's corner: it keeps inside the room at every size, moves out with
-- the wall with its buyer and moving parts, and the cashier's spots are clear of it.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Mock = require("./mock")

local root = if fs.isFile("default.project.json") then "." else ".."
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

local server, _, shared = Mock.loadProject(root)
Mock.run(server)
local World = Mock.require(server:FindFirstChild("World"))
World.furnishAll()
local SellStand = Mock.require(server:FindFirstChild("SellStand"))
local Rooms = Mock.require(shared:FindFirstChild("Rooms"))

local model = Mock.workspace.Factories.Plot1
local stand = model.Sell
local origin = stand:GetAttribute("Origin")
local roomCentre = Mock.require(shared:FindFirstChild("MapLayout")).rooms[1]
local plot = { index = 1, level = 0, model = model, origin = roblox.CFrame.new(roomCentre.x, 0, roomCentre.z),
	machine = model.ClawMachine, drop = model.DropMachine, decor = model.Decor }

local penny = stand:FindFirstChild("Character_penny")
check(penny, "the buyer is part of the stand")

-- the stand's own frame: nothing a worker stands on is inside the counter or the vault
for _, spot in { SellStand.CashierWait, SellStand.CashierWork } do
	local world = origin * spot
	for _, part in stand:GetChildren() do
		if part:IsA("BasePart") and part.CanCollide then
			local at = part.CFrame:PointToObjectSpace(world + roblox.Vector3.new(0, part.Position.Y, 0))
			check(math.abs(at.X) > part.Size.X / 2 or math.abs(at.Z) > part.Size.Z / 2, "a cashier spot is clear of " .. part.Name)
		end
	end
end

local Look = Mock.require(shared:FindFirstChild("InstantSell"))
check(Look.inside(Look.place(stand.SellPoint.CFrame, Look.Areas.SellPoint), Look.Areas.SellPoint, (origin * SellStand.CashierWait) + roblox.Vector3.new(0, 3, 0)),
	"a worker steps into the sell area to sell")

local function inside(level: number)
	local edge, back, front = Rooms.bounds(level)
	for _, part in stand:GetDescendants() do
		if part:IsA("BasePart") and not part:IsDescendantOf(penny) then
			local at = plot.origin:PointToObjectSpace(part.Position)
			check(at.X > 16 and at.X < edge and at.Z > back and at.Z < front, `{part.Name} is in its corner at level {level}`)
		end
	end
end

inside(0)
local offset = penny.PrimaryPart.Position - stand:GetAttribute("Origin").Position
for level = 1, Rooms.MAX do
	World.setSize(plot, level)
	inside(level)
	local frame = stand:GetAttribute("Origin")
	check((frame.Position - World.itemCFrame(plot, "sell").Position).Magnitude < 0.01, "the moving parts follow")
	check((penny.PrimaryPart.Position - frame.Position - offset).Magnitude < 0.01, "so does the buyer")
	local sellPoint = stand.SellPoint
	check((sellPoint.Position - (frame * roblox.CFrame.new(0, 3, 5)).Position).Magnitude < 0.01, "and the sell prompt")
end

print(`OK: {passed} sell stand checks`)
