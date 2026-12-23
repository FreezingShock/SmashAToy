-- Buttons on the current screen that are smaller than a thumb or hang off the screen.
-- Run it again after opening each window, at desktop and phone size.
local MIN = 44

local function shown(object: any): boolean
	while object and not object:IsA("PlayerGui") do
		if object:IsA("GuiObject") and not object.Visible then
			return false
		end
		if object:IsA("ScreenGui") and not object.Enabled then
			return false
		end
		object = object.Parent
	end
	return true
end

return {
	contexts = { "Client" },
	order = 60,
	run = function()
		local playerGui = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui")
		local problems, buttons = {}, 0
		for _, object in playerGui:GetDescendants() do
			-- a prompt's card is a BillboardGui that moves with the world, so only screens are measured
			local screen = object:IsA("GuiButton") and object:FindFirstAncestorOfClass("ScreenGui")
			if screen and shown(object) then
				buttons += 1
				local at, size = object.AbsolutePosition, object.AbsoluteSize
				local view = screen.AbsoluteSize
				local scrolls = object:FindFirstAncestorOfClass("ScrollingFrame") ~= nil
				if size.X < MIN or size.Y < MIN then
					table.insert(problems, `{object.Name} is {math.floor(size.X)}x{math.floor(size.Y)}`)
				elseif not scrolls and (at.X < 0 or at.Y < -60 or at.X + size.X > view.X or at.Y + size.Y > view.Y) then
					table.insert(problems, `{object.Name} is off screen`)
				end
			end
		end
		if #problems > 0 then
			return false, table.concat(problems, "; ", 1, math.min(#problems, 8))
		end
		return true, `{buttons} buttons fit`
	end,
}
