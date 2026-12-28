-- Builds every toy, machine and tool in the real engine (the model line-up), then removes it.
return {
	contexts = { "Server" },
	order = 50,
	run = function()
		local Lineup = require(game:GetService("ServerScriptService").Game.Lineup) :: any
		local built = Lineup.build()
		local counts = {}
		for _, name in { "Toys", "Machines", "Tools" } do
			local n = 0
			for _, child in built:FindFirstChild(name):GetChildren() do
				if child:IsA("Model") then
					n += 1
				end
			end
			table.insert(counts, `{n} {string.lower(name)}`)
		end
		Lineup.clear()
		return true, `built {table.concat(counts, ", ")}`
	end,
}
