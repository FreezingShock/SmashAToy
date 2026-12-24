--!strict
-- Where the charms stand in their cabinet, in studs from its middle on the floor, front towards +Z.
-- Pure: the server builds the case from it and each client stands the charms.
local CharmShelves = {}

CharmShelves.WIDTH = 11
CharmShelves.BASE = 1.4 -- top of the plinth, where the last row stands
CharmShelves.STEP = 2.02 -- from one shelf to the next
CharmShelves.TOP = CharmShelves.BASE + CharmShelves.STEP * 7 + 0.1
CharmShelves.CELL = 0.113 -- one voxel of a charm

-- the top of a rarity's shelf, Common the highest
function CharmShelves.y(row: number): number
	return CharmShelves.BASE + (7 - row) * CharmShelves.STEP
end

function CharmShelves.slot(row: number, column: number): (number, number, number)
	return (column - 2.5) * 2.45, CharmShelves.y(row), 0.3
end

return CharmShelves
