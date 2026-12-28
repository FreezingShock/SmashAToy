-- Where the pieces of a bag are when it is `share` full and at a moment: pure math, shared by the bag
-- on a back (client/BagFills), the menus and the previews. Pieces come from BagKit.
local BagPose = {}

BagPose.Shown = 0.65 -- how full a bag looks in a menu

-- how far along the bar of a bag without an end is
function BagPose.endless(voxels: number): number
	return 0.94 * voxels / (voxels + 4000)
end

-- How much of one cell of the fill shows, 0 to 1. A cell pops in while the fill passes over it.
function BagPose.cell(share: number, cell: number, cells: number): number
	return math.clamp(share * cells - cell + 1, 0, 1)
end

-- the size and middle of a piece at a share, in the bag's own space. A size of zero is not drawn.
function BagPose.filled(spec: any, bar: any, share: number): ({ number }, { number })
	local size, at = spec[1], spec[2]
	if spec.part == "cap" then
		return size, { at[1] + bar.way * bar.w * share, at[2], at[3] }
	elseif spec.part ~= "fill" then
		return size, at
	end
	local k = BagPose.cell(share, spec.cell, spec.cells)
	if k <= 0.004 then
		return { 0, 0, 0 }, at
	elseif bar.pop then
		local full = 0.35 + 0.65 * k
		return { size[1] * full, size[2] * full, size[3] }, at
	end
	return { size[1] * k, size[2], size[3] }, { at[1] - bar.way * size[1] * (1 - k) / 2, at[2], at[3] }
end

-- the size again for a popping coin, whose long side is its thickness
function BagPose.size(spec: any, bar: any, share: number): { number }
	local size = BagPose.filled(spec, bar, share)
	if spec.part == "fill" and bar.pop and spec[5] == "Cylinder" and size[1] > 0 then
		return { spec[1][1], size[2], size[2] }
	end
	return size
end

-- moves a piece by itself: `rest` is where it stands in the bag. Also how many times its size it is.
function BagPose.moved(anim: any, t: number, rest: CFrame): (CFrame, number)
	if anim.kind == "turn" then
		local at, axis = anim.at, anim.axis or { 0, 1, 0 }
		local pivot = CFrame.new(at[1], at[2], at[3])
		-- `t` is the server's clock: a CFrame keeps too few digits for an angle that big, and would stand still
		local turn = math.rad((anim.speed * t + (anim.phase or 0) * 360) % 360)
		return pivot * CFrame.fromAxisAngle(Vector3.new(axis[1], axis[2], axis[3]).Unit, turn) * pivot:Inverse() * rest, 1
	end
	local wave = math.sin((t * (anim.speed or 1) + (anim.phase or 0)) * math.pi * 2)
	if anim.kind == "bob" then
		return CFrame.new(0, (anim.amp or 0.1) * wave, 0) * rest, 1
	elseif anim.kind == "pulse" then
		return rest, 1 + (anim.amp or 0.1) * wave
	end
	return rest, 1
end

return BagPose
