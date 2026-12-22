-- The server rolled a claw ticket for a Core just bagged.
local Tickets = require(script.Parent.Parent.Tickets)

return {
	ticket = Tickets.won,
} :: { [string]: (any) -> () }
