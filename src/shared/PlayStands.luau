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

-- the clear floor between a machine's side and its stand, the same for all three at every stage (Nate)
PlayStands.Gap = 0.8

local TALL = 8.5 -- studs: what hangs higher than a stand cannot touch one

-- how far a model's parts (shared/Models specs) reach to the side of its middle, at a stand's height
function PlayStands.reach(parts: { any }): number
	local most = 0
	for _, spec in parts do
		if (spec.transparency or 0) >= 1 then
			continue
		end
		local rot = spec.rot or { 0, 0, 0 }
		local turn = CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
		local x, y, z = turn.RightVector, turn.UpVector, -turn.LookVector
		local wide = (math.abs(x.X) * spec.size[1] + math.abs(y.X) * spec.size[2] + math.abs(z.X) * spec.size[3]) / 2
		local high = (math.abs(x.Y) * spec.size[1] + math.abs(y.Y) * spec.size[2] + math.abs(z.Y) * spec.size[3]) / 2
		if spec.pos[2] - high < TALL then
			most = math.max(most, math.abs(spec.pos[1]) + wide)
		end
	end
	return most
end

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
