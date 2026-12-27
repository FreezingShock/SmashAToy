-- The camera tour behind the title screen: slow moves past the arcade's best corners.
-- Every spot is worked out from MapLayout.json and the player's own room, so it follows the map
-- when the layout changes. The client flies it (client/Panorama.luau); the server uses the same
-- list to load the map around the next spot.
local DecorLayout = require(script.Parent.DecorLayout)
local Layout = require(script.Parent.MapLayout)
local Rooms = require(script.Parent.Rooms)
local Winter = require(script.Parent.Winter)

local Tour = {}

Tour.Seconds = 9 -- on each spot
Tour.Fade = 0.5

export type Spot = {
	name: string, -- the caption on the title screen
	from: CFrame,
	to: CFrame,
	lamp: number?, -- brightness of a light carried by the camera, for a stop the hall lights miss
	focus: Vector3, -- what the map is loaded around
}

local function find(list: { any }, id: string): any
	for _, entry in list do
		if entry.id == id then
			return entry
		end
	end
	return nil
end

-- true inside, or right up against, something that stands in the hall
local function blocked(at: Vector3): boolean
	for _, thing in DecorLayout.hallItems() do
		if math.abs(at.X - thing.x) < thing.w / 2 + 2 and math.abs(at.Z - thing.z) < thing.d / 2 + 2 then
			return true
		end
	end
	return false
end

-- moves around a thing, from `a` to `b` degrees off its front
local function around(name: string, frame: CFrame, distance: number, a: number, b: number, eye: number, look: number): Spot
	local target = (frame * CFrame.new(0, look, 0)).Position
	local function view(angle: number): CFrame
		local turn = math.rad(angle)
		return CFrame.lookAt((frame * CFrame.new(math.sin(turn) * distance, eye, math.cos(turn) * distance)).Position, target)
	end
	return { name = name, from = view(a), to = view(b), focus = target }
end

-- slides from one point to another while looking the same way
local function slide(name: string, frame: CFrame, from: Vector3, to: Vector3, look: Vector3): Spot
	local function view(at: Vector3): CFrame
		return CFrame.lookAt((frame * CFrame.new(at)).Position, (frame * CFrame.new(at + look)).Position)
	end
	return { name = name, from = view(from), to = view(to), focus = (frame * CFrame.new((from + to) / 2 + look)).Position }
end

-- `room` is the player's room number, `level` how far it has been expanded
function Tour.spots(room: number, level: number): { Spot }
	local lot = Layout.rooms[room] or Layout.rooms[1]
	local origin = CFrame.new(lot.x, 0, lot.z) * CFrame.Angles(0, math.rad(lot.yaw), 0)
	local halfWidth, _back, front = Rooms.bounds(level)
	local function fixture(id: string): CFrame
		local spec = find(Layout.items, id)
		local x, z = Rooms.position(spec, level)
		return origin * CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(spec.yaw), 0)
	end
	local spots: { Spot } = {}

	-- down the aisle between the hall machines and the belt
	-- on the far side from the winter cart, whose sign filled the picture on the near one (tests/camera)
	local loop = Layout.beltLoop
	local aisle = -(loop.z1 - loop.width / 2 - 2)
	table.insert(spots, slide("ARCADE HALL", CFrame.new(), Vector3.new(-50, 14, aisle), Vector3.new(-16, 12, aisle),
		Vector3.new(40, -2, 5)))
	table.insert(spots, around("CLAW MACHINE", fixture("claw"), 24, -34, 22, 9, 8))
	local center = find(DecorLayout.hallItems(), "centerpiece")
	if Winter.enabled then
		-- the Great Tree instead, looking up at the star. From the benches' side, beside the gate:
		-- from the spawn's side the gate's sign filled the picture (tests/camera)
		local tree = DecorLayout.Tree
		local spot = around("THE GREAT TREE", CFrame.new(tree.x, 0, tree.z), 30, -14, 26, 12.5, 11)
		spot.lamp = 0.6
		table.insert(spots, spot)
	elseif center then
		-- from the spawn's side, circling the mallet
		local spot = around("THE BIG SMASH", CFrame.new(center.x, 0, center.z) * CFrame.Angles(0, -math.pi / 2, 0), 36, -24, 24, 13, 9)
		spot.lamp = 0.8
		table.insert(spots, spot)
	end
	local shop = find(Layout.hallItems, "shop-tools")
	if shop then
		local front = CFrame.new(shop.x, 0, shop.z) * CFrame.Angles(0, math.rad(shop.yaw), 0)
		local spot = around("TOOL SHOP", front, 25, -30, 16, 9, 6.5)
		if blocked(spot.from.Position) or blocked(spot.to.Position) then
			-- something stands across the aisle, so look along it instead
			spot = around("TOOL SHOP", front, 34, -66, -58, 9, 6.5)
		end
		table.insert(spots, spot)
	end
	local bay = Layout.smashBay
	local bayX, bayZ = Rooms.padPosition(level)
	table.insert(spots, around("SMASH PAD", origin * CFrame.new(bayX, bay.padTop, bayZ), 18 + bay.padSize / 2, 38, -14, 13, 5))
	-- the whole room from toward a front corner, under the roof. In from the corner itself, where the Sell
	-- Stand's coin filled the picture (tests/camera)
	local corner = Vector3.new(halfWidth - 18, 19, front - 18)
	table.insert(spots, slide("YOUR ARCADE", origin, corner, corner - Vector3.new(16, 2, 3), Vector3.new(-halfWidth, -13, -front)))
	return spots
end

return Tour
