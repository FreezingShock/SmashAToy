--!strict
-- What a worker is told to do and which weapon it was lent. Pure: the record is a worker in
-- `data.workers` (shared/Workers), and server/Crew carries it out.
local Tools = require(script.Parent.Tools)

local WorkerJobs = {}

export type Job = { id: string, name: string, about: string, icon: string, fights: boolean, one: boolean?, uses: string? }

WorkerJobs.Default = "smash"

-- `one`: only one worker at a time can do it. `uses`: the saved count that pays for a go.
WorkerJobs.List = {
	{ id = "smash", name = "Smash Zone", about = "Breaks its own toys for coins", icon = "hammer", fights = true },
	{ id = "pad", name = "Your Smash Pad", about = "Smashes your toys with you", icon = "toys", fights = true },
	{ id = "collect", name = "Collect and Sell", about = "Picks up your parts and sells full bags", icon = "bag", fights = false },
	{ id = "claw", name = "Claw Machine", about = "Wins toys with your claw tickets", icon = "claw", fights = false, one = true, uses = "tickets" },
	{ id = "drop", name = "Toy Drop", about = "Wins toys with your capsules", icon = "capsule", fights = false, one = true, uses = "capsules" },
	{ id = "cannon", name = "Toy Cannon", about = "Wins toys with your fuses", icon = "dynamite", fights = false, one = true, uses = "fuses" },
} :: { Job }

local byId: { [string]: Job } = {}
for _, job in WorkerJobs.List do
	byId[job.id] = job
end

function WorkerJobs.get(id: any): Job?
	return byId[id]
end

function WorkerJobs.of(record: any): Job
	return byId[record.job] or byId[WorkerJobs.Default]
end

local function equipped(data: any, uid: any): any
	return if type(uid) == "string" and table.find(data.crew, uid) then data.workers[uid] else nil
end

-- the toy machines that are there to be worked; the Cannon has to be built first
function WorkerJobs.open(data: any, id: string): boolean
	return byId[id] ~= nil and (id ~= "cannon" or (data.cannonTier or 0) > 0)
end

-- gives an equipped worker a job. Whoever had a one-worker job goes back to its own zone.
function WorkerJobs.setJob(data: any, uid: any, id: any): boolean
	local record = equipped(data, uid)
	local job = byId[id]
	if not record or not job or not WorkerJobs.open(data, id) then
		return false
	end
	if job.one then
		for _, other in data.crew do
			local held = data.workers[other]
			if other ~= uid and held and held.job == id then
				held.job = nil
			end
		end
	end
	record.job = if id == WorkerJobs.Default then nil else id
	return true
end

local function owns(data: any, tool: any): boolean
	return tool.cost == 0 or data.tools[tool.id] == true
end

-- the equipped worker holding this weapon, or nil: the player cannot use it meanwhile
function WorkerJobs.lent(data: any, toolId: string): string?
	for _, uid in data.crew do
		local record = data.workers[uid]
		if record and record.weapon == toolId then
			return uid
		end
	end
	return nil
end

-- Lends a weapon, or takes it back with nil. One that another worker holds changes hands.
-- Fists are nobody's to lend.
function WorkerJobs.setWeapon(data: any, uid: any, toolId: any): boolean
	local record = equipped(data, uid)
	if not record then
		return false
	end
	if toolId == nil then
		record.weapon = nil
		return true
	end
	local tool = Tools.get(toolId)
	if not tool or tool.bare or not owns(data, tool) then
		return false
	end
	local holder = WorkerJobs.lent(data, tool.id)
	if holder then
		data.workers[holder].weapon = nil
	end
	record.weapon = tool.id
	return true
end

-- what a worker really fights with: its weapon while the player still owns it, else its fists
function WorkerJobs.weapon(data: any, record: any): any
	local tool = record.weapon and Tools.get(record.weapon)
	return if tool and owns(data, tool) then tool else Tools.get("fists")
end

return WorkerJobs
