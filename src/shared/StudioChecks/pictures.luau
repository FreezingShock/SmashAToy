-- Preloading: how far it is, how long each step took and what each opened window had to wait.
-- Also counts pictures on screen right now that are still blank; run it right after opening a window.
return {
	contexts = { "Client" },
	order = 55,
	run = function()
		local playerGui = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui")
		local keeper = playerGui:FindFirstChild("KeepLoaded")
		if not keeper then
			return false, "the preloader has not started"
		end
		local lines = {}
		for name, value in keeper:GetAttributes() do
			table.insert(lines, `{name}={value}`)
		end
		table.sort(lines)
		local blank = {}
		for _, object in playerGui:GetDescendants() do
			if object:IsA("ImageLabel") and object.Image ~= "" and not object.IsLoaded then
				local shown, parent = true, object
				while parent and parent ~= playerGui do
					if (parent:IsA("GuiObject") and not parent.Visible) or (parent:IsA("ScreenGui") and not parent.Enabled) then
						shown = false
					end
					parent = parent.Parent
				end
				if shown then
					table.insert(blank, object.Name)
				end
			end
		end
		local missing = (keeper:GetAttribute("Total") or 0) - (keeper:GetAttribute("Loaded") or 0)
		local detail = `{missing} still loading, {#blank} blank on screen {table.concat(blank, " ", 1, math.min(#blank, 6))}; {table.concat(lines, " ")}`
		return missing == 0 and #blank == 0, detail
	end,
}
