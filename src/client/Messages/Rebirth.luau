-- What the server says about rebirths, the way down and the upgrades their Stars buy.
local Client = script.Parent.Parent
local Rebirth = require(Client.Rebirth)

return {
	rebirthed = Rebirth.gained, -- what it paid; "below" follows
	below = Rebirth.start,
	star = Rebirth.answer, -- the answer to buying an upgrade: its id, or no
	surfaced = Rebirth.surfaced,
} :: { [string]: (any) -> () }
