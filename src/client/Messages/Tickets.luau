-- The server rolled a claw ticket for a Core just bagged, or a smashed toy made a capsule for Toy Drop.
local Capsules = require(script.Parent.Parent.Capsules)
local Tickets = require(script.Parent.Parent.Tickets)

return {
	ticket = Tickets.won,
	capsule = Capsules.won,
} :: { [string]: (any) -> () }
