--!strict
-- The stand beside each toy machine, where what a play costs is piled up and a play starts: tickets for
-- the claw, capsules for Toy Drop, fuses for the Toy Cannon. The server builds the stands
-- (server/PlayStand) and each owner's client piles up the plays (client/PlayStand).
local PlayStands = {}

export type Stand = {
	id: string, -- its item in MapLayout.json
	name: string, -- of its model in the room
	machine: string, -- the machine's model
	play: string, -- the key of the machine's prompt
	title: string,
	style: string, -- PromptStyles
	plate: string,
	one: string,
}

PlayStands.Tag = "PlayStand"

PlayStands.List = {
	{ id = "tickets", name = "TicketStand", machine = "ClawMachine", play = "claw", title = "Claw Machine", style = "claw", plate = "TICKETS", one = "ticket" },
	{ id = "capsules", name = "CapsuleStand", machine = "DropMachine", play = "drop", title = "Toy Drop", style = "capsule", plate = "CAPSULES", one = "capsule" },
	{ id = "fuses", name = "FuseStand", machine = "CannonMachine", play = "cannon", title = "Toy Cannon", style = "fuse", plate = "FUSES", one = "fuse" },
} :: { Stand }

function PlayStands.get(id: string): Stand
	for _, stand in PlayStands.List do
		if stand.id == id then
			return stand
		end
	end
	error("no stand " .. id)
end

return PlayStands
