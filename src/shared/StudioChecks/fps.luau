-- Frame rate and part count while the playtest sits still. Runs first, before anything adds parts.
return {
	contexts = { "Server", "Client" },
	order = 10,
	run = function(options: { seconds: number? })
		local heartbeat = game:GetService("RunService").Heartbeat
		local frames, total, worst = 0, 0, 0
		repeat
			local step = heartbeat:Wait()
			frames += 1
			total += step
			worst = math.max(worst, step)
		until total >= (options.seconds or 3)
		local parts = 0
		for _, d in workspace:GetDescendants() do
			if d:IsA("BasePart") then
				parts += 1
			end
		end
		local fps = math.floor(frames / total + 0.5)
		return fps >= 30, `{fps} fps, worst frame {math.floor(worst * 1000 + 0.5)} ms, {parts} parts`
	end,
}
