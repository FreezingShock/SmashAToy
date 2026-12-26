--!strict
-- Pure: Sell Instantly. Walking up to a sell stand sells the bag, with no press. Everyone gets a few of these sales
-- for free, then it is a pass (Store, "sell_instantly"). The server decides (server/InstantSell).
local InstantSell = {}

InstantSell.Pass = "sell_instantly"
InstantSell.Free = 10 -- sales that try it out, one time ever (Nate)
InstantSell.Reach = 9 -- studs from the stand's prompt, as far as the prompt itself reaches
InstantSell.Leave = 12 -- this far away again before the next walk up sells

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
