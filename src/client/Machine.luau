-- Finds a room's claw machine, Toy Drop or Toy Cannon on this client. Rooms load in as the player comes near, so the
-- machine can arrive long after the server first spoke of it, or in pieces after an upgrade.
-- The server names the room instead of sending the model, which would arrive as nil.
local Workspace = game:GetService("Workspace")

local Machine = {}

local function named(room: string?, name: string): Model?
	local factories = Workspace:FindFirstChild("Factories")
	local plot = factories and room and factories:FindFirstChild(room)
	return plot and plot:FindFirstChild(name) :: Model?
end

function Machine.find(room: string?): Model?
	return named(room, "ClawMachine")
end

-- Toy Drop
function Machine.drop(room: string?): Model?
	return named(room, "DropMachine")
end

function Machine.cannon(room: string?): Model?
	return named(room, "CannonMachine")
end

-- where new workers are rolled for
function Machine.chute(room: string?): Model?
	return named(room, "WorkerChute")
end

-- one of those, once every part of it is here
function Machine.complete(machine: Model?): Model?
	local expected = machine and machine:GetAttribute("Parts")
	if not machine or not expected then
		return nil
	end
	local count = 0
	for _, part in machine:GetDescendants() do
		count += if part:IsA("BasePart") then 1 else 0
	end
	return if count >= expected then machine else nil
end

function Machine.wholeDrop(room: string?): Model?
	return Machine.complete(Machine.drop(room))
end

-- the machine, once every part that the claw game moves is here
function Machine.whole(room: string?): Model?
	local machine = Machine.find(room)
	local claw = machine and machine:FindFirstChild("Claw")
	local expected = machine and machine:GetAttribute("ClawParts")
	if not claw or not expected then
		return nil
	end
	local count = 0
	for _, part in claw:GetDescendants() do
		count += if part:IsA("BasePart") then 1 else 0
	end
	return if count == expected then machine else nil
end

return Machine
