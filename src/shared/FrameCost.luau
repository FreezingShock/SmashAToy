-- How long each system takes, for Studio performance checks. Off unless someone is measuring, and
-- then only a clock read either side. Name the work with `wrap`, then ask either side for
-- `cost` (StudioKit: { "cost", { seconds = 10 } }).
local FrameCost = {}

type Entry = { calls: number, total: number, worst: number }

local entries: { [string]: Entry }? = nil

-- counts time already spent, for work that cannot be wrapped: `began` is an os.clock reading
function FrameCost.record(name: string, began: number)
	local book = entries
	if not book then
		return
	end
	local took = os.clock() - began
	local entry = book[name]
	if not entry then
		entry = { calls = 0, total = 0, worst = 0 }
		book[name] = entry
	end
	entry.calls += 1
	entry.total += took
	entry.worst = math.max(entry.worst, took)
end

-- `fn` with its time counted under `name`. For functions that return nothing and never yield.
function FrameCost.wrap<T...>(name: string, fn: (T...) -> ()): (T...) -> ()
	return function(...: T...)
		if not entries then
			return fn(...)
		end
		local began = os.clock()
		fn(...)
		FrameCost.record(name, began)
	end
end

-- Counts for `seconds`, then says what each named system cost: ms a frame on average, its worst
-- single call, and how often it ran. Dearest first. `step` waits one frame and returns its length.
function FrameCost.measure(seconds: number, step: () -> number): string
	entries = {}
	local frames, total, worst = 0, 0, 0
	repeat
		local took = step()
		frames, total, worst = frames + 1, total + took, math.max(worst, took)
	until total >= seconds
	local book = entries :: { [string]: Entry }
	entries = nil
	local names = {}
	for name in book do
		table.insert(names, name)
	end
	table.sort(names, function(a, b)
		return book[a].total > book[b].total
	end)
	local out = { `{frames} frames, {math.floor(frames / total + 0.5)} fps, worst frame {math.floor(worst * 1000 + 0.5)} ms` }
	for _, name in names do
		local e = book[name]
		table.insert(out, string.format("%s: %.3f ms a frame, worst %.2f ms, %d calls", name, e.total * 1000 / frames, e.worst * 1000, e.calls))
	end
	return table.concat(out, "\n")
end

return FrameCost
