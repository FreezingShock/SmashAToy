-- Runs the engine tests one after another inside one Luau execution task and returns what each found.
-- A test is `return function(t) ... end`: t.check(condition, message) records a failure, t.note(message)
-- adds a line to the report. One test failing or hanging never stops the others.
return function(tests: { { any } }, options: { live: number, wait: number? })
	assert(game.GameId ~= options.live, "this is the live game: engine tests only run in the test experience")
	local results = {}
	for _, pair in tests do
		local name, run, limit = pair[1], pair[2], pair[3]
		local failures, notes, done = {}, {}, false
		local t = {
			options = options,
			check = function(condition: any, message: string)
				if not condition and #failures < 40 then
					table.insert(failures, string.sub(message, 1, 1000))
				end
				return condition
			end,
			note = function(message: string)
				table.insert(notes, string.sub(message, 1, 1000))
			end,
		}
		local started = os.clock()
		local thread = task.spawn(function()
			local ok, problem = xpcall(run, function(message)
				return `{message}\n{debug.traceback()}`
			end, t)
			t.check(ok, `stopped: {problem}`)
			done = true
		end)
		while not done and os.clock() - started < limit do
			task.wait(0.1)
		end
		if not done then
			task.cancel(thread)
			t.check(false, `did not finish within {limit} seconds`)
		end
		table.insert(results, { name = name, ok = #failures == 0, failures = failures, notes = notes, seconds = os.clock() - started })
		print(`{if #failures == 0 then "PASS" else "FAIL"} {name}`)
	end
	return results
end
