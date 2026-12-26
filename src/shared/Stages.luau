--!strict
-- Pure: which parts of the play screen a player has met yet. A new player starts with only the
-- toy's health bar, the guide card and the hotbar; the rest arrives as it starts to matter.
local Builds = require(script.Parent.Builds)

local Stages = {}

export type Shown = {
	money: boolean, -- coins and the bag meter: from the first break
	menu: boolean, -- the menu buttons: from the first claw win
	tickets: boolean, -- from the first sale, when the guide card first points at the claw
	chips: boolean, -- the ticket counter and what hangs under it: once the claw machine stands to take one
	sprint: boolean, -- with the third claw play's buttons; Shift and L3 sprint all along
	players: boolean, -- the player list, with them
}

-- the claw play after which each menu button arrives, so they do not all land on the first win
local ARRIVES = { upgrades = 1, home = 1, book = 2, items = 2, machine = 3, rewards = 3, players = 3, sprint = 3, shop = 4,
	workers = 4 } :: { [string]: number }
local ALL = 4

-- whether the menu button that opens `opens` (nil: the way home) is there yet, once the menu is
function Stages.button(s: any, opens: string?): boolean
	local wins = 0
	for _ in s.won or {} do
		wins += 1
	end
	return (s.rebirths or 0) > 0 or wins >= ALL or (s.grabs or 0) >= (ARRIVES[opens or "home"] or 1)
end

-- `s` is the server's state
function Stages.of(s: any): Shown
	local played = (s.grabs or 0) > 0 or next(s.won or {}) ~= nil
	local sold = played or s.sold == true
	local broke = sold or (s.bagVoxels or 0) > 0 or (s.loose or 0) > 0
	return { money = broke, menu = played, tickets = sold, chips = sold and Builds.has(s, "claw"),
		sprint = Stages.button(s, "sprint"), players = Stages.button(s, "players") }
end

-- until the first sale: the guide counts nothing and only a few parts wear a price
function Stages.firstRound(s: any): boolean
	return not Stages.of(s).tickets
end

return Stages
