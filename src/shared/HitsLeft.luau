--!strict
-- Pure: about how many more hits the toy on the pad takes with the weapon in hand. It uses the
-- server's own damage rules (Rules.voxelsPerSwing) with the weapon's level, passes and boosts.
local Shared = script.Parent
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)
local Starter = require(Shared.Starter)
local Store = require(Shared.Store)

local HitsLeft = {}

-- A hit also drops whatever it leaves hanging, so a toy takes fewer hits than its voxels alone say.
-- This is the share of them really needed, by cut (Tools.luau), measured by smashing the game's toys
-- with every weapon. tests/breaking.luau fails when a cut no longer fits its number.
local NEEDED: { [string]: number } = {
	ball = 0.73, pair = 0.69, tunnel = 0.57, scatter = 0.7, nibble = 0.75, crush = 0.98, layer = 0.57, burrow = 0.6,
}
-- nothing is left to hang near the end, so the last few hits count in full
local LAST = 3

-- `left` and `total` are voxels, the first without the Core, and `taken` is what one hit removes
function HitsLeft.estimate(left: number, taken: number, cut: string?): number
	if left <= 0 then
		return 0
	end
	local plain = left / math.max(1, taken)
	local share = NEEDED[cut or "ball"] or NEEDED.ball
	return math.max(1, math.floor(share * plain + (1 - share) * math.min(plain, LAST) + 0.5))
end

-- `state` is the server's state message, with a toy on the pad. nil without a toy or a weapon.
function HitsLeft.count(state: any, tool: any?): number?
	local toy = state.toy
	if not toy or not toy.power or not tool then
		return nil
	end
	local level = Rules.toolLevel(state, tool.id)
	local store = state.store
	local boost = if store then Store.perk("power", store.passes, store.boosts) else 1
	if toy.pace then
		local core = toy.core or 0
		return Starter.hits(toy.pace, Rules.toolDamage(Economy, tool, level) * boost, toy.total, toy.left - core, toy.total - core)
	end
	-- a double hit is counted by its chance, so one landing does not throw the number off
	local double = 1 + (Rules.toolPerk(Economy, tool, level))
	local taken = Rules.voxelsPerSwing(Rules.toolDamage(Economy, tool, level) * boost, toy.power, toy.total) * double
	-- one use of the Chompers is all of its bites
	return HitsLeft.estimate(toy.left - (toy.core or 0), taken * (tool.bites or 1), tool.cut)
end

return HitsLeft
