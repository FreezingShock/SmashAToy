-- The client's side of the arcade map: the moving arrows on the hall belts (local parts, so
-- they cost the server nothing) and the "My room" button.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Layout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MapLayout"))
local Ui = require(script.Parent.Ui)

local Map = {}

local SPACING = 8 -- studs between arrows
local arrows: { { part: BasePart, belt: any, start: number, offset: CFrame } } = {}
local parts: { BasePart } = {}
local frames: { CFrame } = {}

local function bar(parent: Instance, width: number): Part
	local part = Instance.new("Part")
	part.Name = "BeltArrow"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = Ui.Colors.gold
	part.Size = Vector3.new(0.5, 0.05, width)
	part.Parent = parent
	return part
end

function Map.init(send: (string, any?) -> ())
	local folder = Instance.new("Folder")
	folder.Name = "BeltArrows"
	folder.Parent = Workspace
	for _, belt in Layout.belts do
		local arm = belt.width * 0.45
		for start = 0, belt.x1 - belt.x0 - 1, SPACING do
			-- two bars make a chevron pointing the way the belt runs
			for _, side in { -1, 1 } do
				local offset = CFrame.new(0, 0.23, side * arm * 0.35) * CFrame.Angles(0, side * belt.dir * math.rad(45), 0)
				table.insert(arrows, { part = bar(folder, arm), belt = belt, start = start, offset = offset })
			end
		end
	end

	local gui = Ui.make("ScreenGui", {
		Name = "MapGui",
		ResetOnSpawn = false,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	Ui.button({
		Name = "MyRoom",
		Position = UDim2.fromOffset(150, 112),
		Size = UDim2.fromOffset(130, 42),
		BackgroundColor3 = Ui.Colors.blue,
		Text = "My room",
		Parent = gui,
	}, function()
		send("goRoom")
	end)
end

function Map.update()
	local now = Workspace:GetServerTimeNow()
	for i, arrow in arrows do
		local belt = arrow.belt
		local along = (arrow.start + now * belt.speed * belt.dir) % (belt.x1 - belt.x0)
		parts[i] = arrow.part
		frames[i] = CFrame.new(belt.x0 + along, 0, belt.z) * arrow.offset
	end
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

return Map
