--!strict
-- Pure: Sell Instantly. Stepping into the green area before a sell stand sells the bag, with no press. Everyone gets a few of these sales
-- for free, then it is a pass (Store, "sell_instantly"). The server decides (server/InstantSell).
local InstantSell = {}

InstantSell.Pass = "sell_instantly"
InstantSell.Free = 10 -- sales that try it out, one time ever (Nate)
InstantSell.Leave = 3 -- studs outside the area again before the next step in sells; the counter is nearer than that

-- The area, from the stand's prompt: what the server sells in is what client/SellArea draws (Nate: the outline "is
-- there to show where the radius is"). `out` is studs from the prompt to its middle, the way the stand faces; `wide`
-- and `deep` are half its sides, to the outer edge of the light.
export type Area = { out: number, wide: number, deep: number }
InstantSell.Areas = {
	SellPoint = { out = 4.05, wide = 5.6, deep = 3.25 }, -- the counter in an Arcade: its edge meets the carpet's
	CartPoint = { out = -1.95, wide = 4.2, deep = 2.1 }, -- Rusty's cart, whose front is its -Z
} :: { [string]: Area }
local HIGH = 12 -- studs over the floor that still count, for a jump

-- the area's middle on the floor, for the frame of the prompt's part
function InstantSell.place(point: CFrame, area: Area): CFrame
	local flat = point * CFrame.new(0, 0, area.out)
	return CFrame.new(0, -flat.Position.Y, 0) * flat
end

-- whether someone at `at` stands in it, or within `spare` studs of it
function InstantSell.inside(place: CFrame, area: Area, at: Vector3, spare: number?): boolean
	local off, more = place:PointToObjectSpace(at), spare or 0
	return math.abs(off.X) <= area.wide + more and math.abs(off.Z) <= area.deep + more and off.Y > -2 and off.Y < HIGH
end

-- studs over the floor from `at` to its gold edge; 0 inside
function InstantSell.gap(place: CFrame, area: Area, at: Vector3): number
	local off = place:PointToObjectSpace(at)
	return math.sqrt(math.max(0, math.abs(off.X) - area.wide) ^ 2 + math.max(0, math.abs(off.Z) - area.deep) ^ 2)
end

export type View = {
	on: boolean, -- walking up sells now
	left: number?, -- free ones left; nil with the pass
}

-- `used` is how many free ones are gone. `unsure`: Roblox could not say whether the pass is theirs, so a sale is
-- given instead of taken from the free ones, or from someone who paid.
function InstantSell.view(used: number, owned: boolean, read: boolean, unsure: boolean): View
	local left = math.max(0, InstantSell.Free - used)
	if owned or unsure then
		return { on = true }
	elseif not read then
		return { on = left > 0 } -- a moment after joining: no count yet that might be wrong
	end
	return { on = left > 0, left = left }
end

-- What the sign over the stand says, and its plate. Nil while walking up sells nothing: then there is no sign, and the
-- stand looks as if there were no Sell Instantly at all (Nate: "go back to the old gold").
function InstantSell.sign(view: View): (string?, string?)
	if not view.on then
		return nil, nil
	end
	return "SELL INSTANTLY!", if view.left then `{view.left} LEFT` else nil
end

-- under the coins of a sale that nobody pressed for
function InstantSell.said(left: number): string
	if left == 0 then
		return "That was your last free instant sell"
	end
	return if left == 1 then "1 free instant sell left" else `{left} free instant sells left`
end

return InstantSell
