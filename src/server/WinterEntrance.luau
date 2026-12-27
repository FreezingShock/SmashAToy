-- Winter on the way into an Arcade (server/Entrance): snow on the marquee and its machine, icicles, fairy lights and a
-- fir tree on each side. It stays whatever the owner upgrades inside. The hall's own floor snow banks against the
-- walls beside it (shared/WinterHall). Does nothing while Winter.enabled is off.
local Shared = game:GetService("ReplicatedStorage").Shared
local Layout = require(Shared.MapLayout)
local Kit = require(Shared.ArcadePieces.Kit)
local Snow = require(Shared.ArcadePieces.Winter)
local Winter = require(Shared.Winter)
local WinterKit = require(Shared.WinterKit)
local WinterMesh = require(Shared.WinterMesh)
local WinterShell = require(script.Parent.WinterShell)

local WinterEntrance = {}

local V, at = Vector3.new, CFrame.new
local LOW = Layout.door.height + 0.2 -- the marquee's underside and top (server/Entrance)
local HIGH = Layout.door.height + 4.8

-- In the entrance's space: x along the wall, z out of it into the hall. `seed` makes every door a little different.
function WinterEntrance.pieces(seed: number): { any }
	local pen = Kit.pen(seed)
	local out: { any } = pen.out
	for side = -1, 1, 2 do
		local s = seed * 10 + side
		-- the marquee's top, either side of the machine, and the blocks at its ends
		WinterKit.snowCap(out, at(side * 10.7, HIGH + 0.04, 1.35), 12.6, 2.5, { seed = s, thick = 0.6, over = 0.3, mounds = 2 })
		WinterKit.snowCap(out, at(side * 18, HIGH + 0.28, 1.4), 1.3, 2.8, { seed = s, thick = 0.55, over = 0.2, mounds = 1, plain = true })
		-- under it, over the posters; none over the door
		WinterKit.icicles(out, V(side * 8.2, LOW - 0.03, 2.2), V(side * 17.4, LOW - 0.03, 2.2), { seed = s, long = 1.7, gap = 0.9, bunch = 0.9, plain = true })
		-- lights from the tall tubes to the machine
		WinterKit.lights(out, V(side * 20.4, Layout.wall.height - 2.2, 1.5), V(side * 4.3, HIGH + 6.1, 2.2), 2.2, { seed = seed + side, gap = 2, size = 0.46, plain = true })
		Snow.fir(pen, side * 22.6, 2.9, 7.4, s)
	end
	WinterKit.snowCap(out, at(0, HIGH + 6.62, 2.1), 7.1, 2.1, { seed = seed, thick = 0.6, over = 0.25, mounds = 2 })
	return out
end

function WinterEntrance.build(front: Instance, origin: CFrame)
	if not Winter.enabled then
		return
	end
	WinterMesh.ready()
	local face = Layout.roomSize / 2 + Layout.wall.thickness
	local folder = Instance.new("Folder")
	folder.Name = "Winter"
	WinterShell.place(folder, WinterEntrance.pieces(math.round(math.abs(origin.X)) % 97 + 1), origin * at(0, 0, face))
	folder.Parent = front
end

return WinterEntrance
