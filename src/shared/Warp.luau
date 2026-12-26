-- The teleport as pure math. Two numbers from 0 to 1 drive it, and each can turn round at any moment
-- without a jump, which is what makes it safe to press again halfway:
--   gone   how far the body has come apart: 0 whole, 1 nothing left (`split`, `piece`)
--   share  how much of the screen the voxels cover: 0 none, 1 all of it (`cells`, `cell`)
-- The server moves the player only once the screen is covered. Drawn by client/Teleport.luau.
local Warp = {}

Warp.BodySeconds = 0.42 -- to come apart, or back together
Warp.ScreenSeconds = 0.42 -- to cover the screen, or clear it
Warp.Cover = 0.55 -- the server waits this long before moving anyone
Warp.Respawn = 1.5 -- from dying to the new body; Roblox's own wait is 5 seconds
Warp.DeathBeat = 0.3 -- the fall is seen for this long before the cover starts to close
Warp.StreamMax = 2.5 -- and at most this long for the room to load on the player's side
Warp.Look = 0.45 -- the closed cover stays this long, so its picture can be read; pressing again skips it
Warp.LandMax = 1.5 -- the client then waits at most this long to see the floor

export type Piece = { offset: CFrame, size: Vector3, height: number, start: number, angle: number, reach: number, lift: number, spin: Vector3 }
export type Cell = { x: number, y: number, size: number, order: number, turn: number, shade: number }

local BODY_SPREAD, SCREEN_SPREAD = 0.5, 0.55 -- the share of the time spent on setting off one after another

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

-- the body -------------------------------------------------------------------------

local function counts(size: Vector3, cell: number): (number, number, number)
	local function n(length: number): number
		return math.max(1, math.floor(length / cell + 0.5))
	end
	return n(size.X), n(size.Y), n(size.Z)
end

-- the voxel size that keeps boxes of these sizes within `limit` cubes
function Warp.voxel(sizes: { Vector3 }, limit: number): number
	local cell = 0.5
	while cell < 8 do
		local total = 0
		for _, size in sizes do
			local x, y, z = counts(size, cell)
			total += x * y * z
		end
		if total <= limit then
			break
		end
		cell *= 1.15
	end
	return cell
end

-- cuts one body part into cubes. `low` and `high` are the whole body's feet and top, `at` the part's middle.
function Warp.split(size: Vector3, at: number, low: number, high: number, cell: number, random: () -> number): { Piece }
	local nx, ny, nz = counts(size, cell)
	local step = Vector3.new(size.X / nx, size.Y / ny, size.Z / nz)
	local pieces = {}
	for x = 1, nx do
		for y = 1, ny do
			for z = 1, nz do
				local offset = Vector3.new((x - 0.5) * step.X, (y - 0.5) * step.Y, (z - 0.5) * step.Z) - size / 2
				local height = math.clamp((at + offset.Y - low) / math.max(high - low, 0.1), 0, 1)
				table.insert(pieces, {
					offset = CFrame.new(offset),
					size = step,
					height = height,
					-- from the head down, so on the way back the feet land first
					start = ((1 - height) * 0.8 + random() * 0.2) * BODY_SPREAD,
					angle = 1.2 + random() * 1.6,
					reach = 1.4 + random() * 2.4,
					lift = 1 + random() * 3.5,
					spin = Vector3.new(random() - 0.5, random() - 0.5, random() - 0.5) * 9,
				})
			end
		end
	end
	return pieces
end

-- how far a cube has flown when the body is `gone`; 0 = still in its place
function Warp.flown(piece: Piece, gone: number): number
	return math.clamp((gone - piece.start) / (1 - BODY_SPREAD), 0, 1)
end

-- where a cube is and how big: it swirls up and out around the body, shrinking to nothing
function Warp.piece(piece: Piece, part: CFrame, middle: Vector3, gone: number): (CFrame, Vector3)
	local home = part * piece.offset
	local t = Warp.flown(piece, gone)
	if t <= 0 then
		return home, piece.size
	end
	local out = smooth(t)
	local from = home.Position - middle
	local flat = Vector3.new(from.X, 0, from.Z)
	local away = if flat.Magnitude > 0.05 then flat.Unit else Vector3.xAxis
	local turned = CFrame.Angles(0, piece.angle * out, 0) * (flat + away * piece.reach * out)
	local at = middle + turned + Vector3.new(0, from.Y + piece.lift * out, 0)
	local spin = piece.spin * out
	-- loose cubes even out into real cubes before they shrink away
	local side = math.min(piece.size.X, piece.size.Y, piece.size.Z)
	local size = piece.size:Lerp(Vector3.one * side, math.min(1, t * 3)) * (1 - math.max(0, t - 0.35) / 0.65)
	return CFrame.new(at) * home.Rotation * CFrame.Angles(spin.X, spin.Y, spin.Z), size
end

-- the screen -----------------------------------------------------------------------

-- square cells covering `width` by `height` pixels in `rows` rows, or more when that leaves too few columns.
-- Returns the cells row by row from the top left, and how many columns and rows there are.
function Warp.cells(width: number, height: number, rows: number, leastColumns: number, random: () -> number): ({ Cell }, number, number)
	local size = math.max(6, math.ceil(math.min(height / rows, width / leastColumns)))
	local columns, down = math.ceil(width / size), math.ceil(height / size)
	local left, top = (width - columns * size) / 2, (height - down * size) / 2
	local cells = {}
	for row = 0, down - 1 do
		for column = 0, columns - 1 do
			table.insert(cells, {
				x = left + (column + 0.5) * size,
				y = top + (row + 0.5) * size,
				size = size,
				order = random(),
				turn = (random() - 0.5) * 300,
				shade = 0.95 + random() * 0.08,
			})
		end
	end
	return cells, columns, down
end

-- where a cell is, its size and turn, when `share` of the cover is done. Cells fly out of (`fromX`, `fromY`),
-- the player on screen, and fill the far corners first, so the body stays in view until last.
function Warp.cell(cell: Cell, share: number, fromX: number, fromY: number, farthest: number): (number, number, number, number)
	local dx, dy = cell.x - fromX, cell.y - fromY
	local near = 1 - math.min(1, math.sqrt(dx * dx + dy * dy) / math.max(farthest, 1))
	local start = (near * 0.75 + cell.order * 0.25) * SCREEN_SPREAD
	local t = math.clamp((share - start) / (1 - SCREEN_SPREAD), 0, 1)
	if t <= 0 then
		return fromX, fromY, 0, 0
	end
	local fly = 1 - (1 - t) ^ 3
	-- one pixel of overlap, so no line shows between finished cells
	return fromX + dx * fly, fromY + dy * fly, (cell.size + 1) * (0.1 + 0.9 * smooth(t)), cell.turn * (1 - fly)
end

-- how far the farthest corner is from a point
function Warp.farthest(width: number, height: number, x: number, y: number): number
	local dx, dy = math.max(x, width - x), math.max(y, height - y)
	return math.sqrt(dx * dx + dy * dy)
end

return Warp
