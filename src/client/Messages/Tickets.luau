-- The server rolled a claw ticket for a Core just bagged, a smashed toy made a capsule for Toy Drop, or
-- a frenzy a fuse for the Toy Cannon.
local Capsules = require(script.Parent.Parent.Capsules)
local Fuses = require(script.Parent.Parent.Fuses)
local Tickets = require(script.Parent.Parent.Tickets)

return {
	ticket = Tickets.won,
	capsule = Capsules.won,
	fuse = Fuses.won,
} :: { [string]: (any) -> () }
