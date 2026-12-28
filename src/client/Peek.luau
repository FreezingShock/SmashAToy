-- Says where this player aims at a machine, for the others watching (server/Spectate). Quiet while nobody is.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local EVERY = Config.Spectate.Peek

local Peek = {}

local send: (string, any?) -> () = function() end
local watched = false
local last, sentAt = "", 0

function Peek.init(sender: (string, any?) -> ())
	send = sender
end

function Peek.watched(on: boolean)
	watched, last = on, ""
end

-- called every frame with what is aimed at now; only a change goes out
local function say(key: string, what: { [string]: any })
	if key ~= last and os.clock() - sentAt >= EVERY then
		last, sentAt = key, os.clock()
		send("peek", what)
	end
end

function Peek.toy(index: number)
	if watched then
		say(`{index}`, { toy = index })
	end
end

function Peek.barrel(yaw: number, held: boolean)
	if watched then
		say(string.format("%.2f %s", yaw, tostring(held)), { yaw = yaw, held = held })
	end
end

-- the capsule in its fall: the pushes so far, and how long it has been falling
function Peek.fall(nudges: { number }, fell: number)
	if watched then
		say("fall " .. table.concat(nudges, " "), { nudges = nudges, fell = fell })
	end
end

return Peek
