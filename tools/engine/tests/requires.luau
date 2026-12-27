-- Every shared and server module loads in the real engine: its classes, properties, enums and fonts exist.
return function(t)
	local count = 0
	for _, root in { game:GetService("ReplicatedStorage").Shared, game:GetService("ServerScriptService").Game } do
		for _, module in root:GetDescendants() do
			if module:IsA("ModuleScript") then
				count += 1
				local ok, problem = pcall(require, module)
				t.check(ok, `{module:GetFullName()}: {problem}`)
			end
		end
	end
	t.check(count > 100, `only {count} modules found`)
	t.note(`{count} modules loaded`)
end
