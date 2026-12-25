-- What opens by itself when a player comes in, one after another: WELCOME BACK, then the day's chest. Each waits
-- until the player stands in the game with nothing open, and the next one follows as soon as one is shut.
--
--   Arrivals.put("daily", 2, function() Hud.open("daily") end)   -- the lowest number goes first
--   Arrivals.after(function() Hud.sale(coins) end)               -- once the last one is shut: coins into the counter
local Hud = require(script.Parent.Hud)
local Panorama = require(script.Parent.Panorama)
local Teleport = require(script.Parent.Teleport)

local Arrivals = {}

local TICK = 0.1 -- seconds between two looks
local CALM = 0.8 -- the screen has to be clear this long before the first
local NEXT = 0.25 -- and this long between two

type Arrival = { id: string, order: number, open: () -> () }
local waiting: { Arrival } = {}
local ends: { () -> () } = {}
local running = false

local function clear(): boolean
	return Hud.free() and not Hud.isPanelOpen() and not Panorama.active() and not Teleport.active()
end

local function run()
	local calm, need = 0, CALM
	while #waiting > 0 or #ends > 0 do
		task.wait(TICK)
		calm = if clear() then calm + TICK else 0
		if calm < need then
			continue
		end
		local now = table.remove(waiting, 1)
		if now then
			calm, need = 0, NEXT
			now.open()
		else
			local list = ends
			ends = {}
			for _, fn in list do
				fn()
			end
		end
	end
	running = false
end

local function start()
	if not running then
		running = true
		task.spawn(run)
	end
end

-- `id` is in the line once: putting it again replaces it
function Arrivals.put(id: string, order: number, open: () -> ())
	Arrivals.drop(id)
	table.insert(waiting, { id = id, order = order, open = open })
	table.sort(waiting, function(a, b)
		return a.order < b.order
	end)
	start()
end

-- not needed any more: it was opened another way
function Arrivals.drop(id: string)
	for i = #waiting, 1, -1 do
		if waiting[i].id == id then
			table.remove(waiting, i)
		end
	end
end

function Arrivals.after(fn: () -> ())
	table.insert(ends, fn)
	start()
end

return Arrivals
