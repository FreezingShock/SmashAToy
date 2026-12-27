-- Keeps the best spot on the pad toy for the weapon in hand, so every attack aims itself. The
-- toy's voxels are read back from its parts, and a few spots are scored each frame (shared/Aim),
-- so a big toy never costs a slow frame. A close-up weapon attacks from a different side each time
-- (Combos), so its spot is looked for on the side the next strike comes from.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FrameCost = require(Shared:WaitForChild("FrameCost"))
local Aim = require(Shared:WaitForChild("Aim"))
local Keepers = require(Shared:WaitForChild("Keepers"))
local Tools = require(Shared:WaitForChild("Tools"))
local VoxelGrid = require(Shared:WaitForChild("VoxelGrid"))

local Combos = require(script.Parent.Combos)
local React = require(script.Parent.React)

local AutoAim = {}

local SPOTS = 14
local BUDGET = 0.003 -- seconds of scoring a frame (one spot at least)
local REST = 0.2 -- seconds between looks
local MOVE = 3 -- studs the player walks before the near side is judged again
local BITE = 30 -- voxels a hit is taken to remove until the first one says otherwise

local bite = BITE
local best: Vector3? = nil
local bestFrom: Vector3? = nil -- the side that spot is on
local bestToy: Instance? = nil
local round: any = nil
local nextRound = 0
local lastTool: any = nil
local seen: any = nil -- how the toy and player were when last looked at

local function info(): any
	local character = Players.LocalPlayer.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	if not tool then
		return character and Tools.get("fists") -- empty hands
	end
	return Tools.get(tool:GetAttribute("SmashTool"))
end

-- the toy's voxels that are still on it, or nil while it cannot be read
local function read(toy: Instance): any
	local module = Keepers.module(toy.Name)
	local floor, scale = toy:GetAttribute("Floor"), toy:GetAttribute("Scale")
	local body = toy:FindFirstChild("Body")
	if not module or not floor or not scale or not body then
		return nil
	end
	local grid = VoxelGrid.new(require(module) :: any)
	local left = {}
	for _, part in body:GetChildren() do
		if part:IsA("BasePart") then
			local at = floor:PointToObjectSpace(React.home(part).Position) / scale
			local size = part.Size / scale
			local x0 = math.floor(at.X - size.X / 2 + grid.gx / 2 + 0.5)
			local y0 = math.floor(at.Y - size.Y / 2 + 0.5)
			local z0 = math.floor(at.Z - size.Z / 2 + grid.gz / 2 + 0.5)
			for x = x0, x0 + math.floor(size.X + 0.5) - 1 do
				for y = y0, y0 + math.floor(size.Y + 0.5) - 1 do
					for z = z0, z0 + math.floor(size.Z + 0.5) - 1 do
						local key = grid:key(x, y, z)
						if grid.cells[key] then
							left[key] = grid.cells[key]
						end
					end
				end
			end
		end
	end
	grid.cells, grid.count, grid.coreCount = left, 0, 0
	for _, v in left do
		grid.count += 1
		if v.core then
			grid.coreCount += 1
		end
	end
	return grid
end

local function rootOf(): BasePart?
	local character = Players.LocalPlayer.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- changes when the toy loses voxels, or its parts arrive
local function stamp(toy: Instance): string
	local body = toy:FindFirstChild("Body")
	return `{toy:GetAttribute("Left")}/{if body then #body:GetChildren() else 0}`
end

local function start(toy: Instance, tool: any): any
	local root = rootOf()
	local full = root and read(toy)
	if not root or not full or full.count <= full.coreCount then
		return nil
	end
	local source, high = Combos.from(toy, tool)
	seen = { stamp = stamp(toy), from = root.Position, angle = Combos.angle(tool) }
	local grid, block = Aim.coarse(full)
	local floor, scale = toy:GetAttribute("Floor"), toy:GetAttribute("Scale") * block
	local from = floor:PointToObjectSpace(source or root.Position) / scale
	local fromX, fromZ = from.X + grid.gx / 2, from.Z + grid.gz / 2
	-- whoever jumps higher than this in a combo is above the room's ceiling, where nobody sees them
	local top = if source then math.min(grid.gy, Aim.Reach / scale) else grid.gy
	-- punches land level with the player's chest, or on top of a toy shorter than that
	local level = if tool.bare then (floor:PointToObjectSpace(root.Position).Y + 0.8) / scale else nil
	return {
		level = level,
		bite = math.max(2, math.floor(bite * grid.count / full.count + 0.5)),
		toy = toy, tool = tool, grid = grid, floor = floor, scale = scale, fromX = fromX, fromZ = fromZ,
		source = source, high = high, top = top, spots = Aim.candidates(grid, fromX, fromZ, level or top, SPOTS), next = 1, score = -math.huge,
	}
end

local function update()
	local tool = info()
	local toy = tool and React.toy()
	if not tool or not toy then
		best, bestToy, round, seen, lastTool = nil, nil, nil, nil, nil
		return
	end
	if toy ~= bestToy then
		best, bestToy, round, seen, bite, nextRound = nil, toy, nil, nil, BITE, 0
	end
	if tool ~= lastTool then
		lastTool, best, round, seen, nextRound = tool, nil, nil, nil, 0
	end
	local now = os.clock()
	if not round then
		-- only look again once something has changed: the toy, or where the player stands
		local root = rootOf()
		local moved = seen and seen.angle ~= Combos.angle(tool) -- the next strike comes from elsewhere
		if (moved or now >= nextRound) and root
			and (moved or not seen or stamp(toy) ~= seen.stamp or (root.Position - seen.from).Magnitude > MOVE) then
			nextRound = now + REST
			round = start(toy, tool)
			return -- reading the toy is this frame's work
		end
		return
	end
	repeat
		local spot = round.spots[round.next]
		if not spot then
			break
		end
		local score = Aim.score(round.grid, tool.cut, tool.shape, round.bite, spot, round.fromX, round.fromZ)
		if round.source then -- nobody swings from inside the toy
			score -= round.bite * 2.25 * Aim.blocked(round.grid, spot, round.fromX, round.fromZ, 1.5 / round.scale, 4.5 / round.scale)
		end
		-- a finisher comes down on top, unless somewhere lower breaks off much more
		if round.high and spot.y > round.top * 0.55 then
			score += round.bite * 0.5
		end
		if round.level then
			score -= round.bite * 0.3 * math.abs(spot.y - round.level) * round.scale
		end
		if score > round.score then
			round.score, round.spot = score, spot
		end
		round.next += 1
	until os.clock() - now > BUDGET
	if round.next > #round.spots then
		local spot, grid = round.spot, round.grid
		if spot then
			best = round.floor * (Vector3.new(spot.x - grid.gx / 2, spot.y, spot.z - grid.gz / 2) * round.scale)
			bestFrom = round.source
		end
		round = nil
	end
end

-- the spot to attack on that toy, if one has been worked out, and for a combo where round the toy
-- to attack it from
function AutoAim.spot(toy: Instance): (Vector3?, Vector3?)
	if toy ~= bestToy then
		return nil, nil
	end
	return best, bestFrom
end

-- how many voxels the last hit took
function AutoAim.hit(count: number)
	bite = math.clamp(count, 4, 200)
end

function AutoAim.init()
	RunService.Heartbeat:Connect(FrameCost.wrap("autoAim", update))
end

return AutoAim
