-- The owner's admin panel. Its code is not in here: the server puts it in the owner's own PlayerGui
-- (server/OwnerKit) and only then sends the first of these messages. Nobody else gets either.
local Players = game:GetService("Players")

local Client = script.Parent.Parent
local kit: any = nil

return {
	admin = function(payload)
		if not kit then
			local home = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("OwnerKit", 60)
			local module = home and home:WaitForChild("Kit", 60)
			kit = kit or (module and (require(module) :: any)(Client))
		end
		if kit then
			kit.receive(payload)
		end
	end,
} :: { [string]: (any) -> () }
