-- What the player is using right now: keys and mouse, a gamepad or touch. The one rule every screen asks
-- before it names a key, so a phone never shows one, and a tablet that gets a keyboard does at once.
-- Never go by screen size or `TouchEnabled`: a laptop touches and a tablet types.
local UserInputService = game:GetService("UserInputService")

local Device = {}

export type Kind = "key" | "pad" | "touch"

local PREFERRED: { [string]: Kind } = { KeyboardAndMouse = "key", Gamepad = "pad", Touch = "touch" }

-- Roblox's own answer (UserInputService.PreferredInput)
local function preferred(): Kind?
	local ok, name = pcall(function()
		return (UserInputService :: any).PreferredInput.Name
	end)
	return if ok then PREFERRED[name] else nil
end

-- where that is missing: whatever was used last
local function of(input: any): Kind?
	local name: string = if input then input.Name else ""
	if string.find(name, "Gamepad") then
		return "pad"
	elseif name == "Touch" then
		return "touch"
	elseif name == "Keyboard" or string.find(name, "Mouse") then
		return "key"
	end
	return nil
end

local function last(): Kind?
	local ok, input = pcall(function()
		return UserInputService:GetLastInputType()
	end)
	return if ok then of(input) else nil
end

function Device.current(): Kind
	return preferred() or last() or (if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "touch" else "key")
end

-- calls `changed` now and each time the player takes up another device, until `root` is destroyed
function Device.watch(root: Instance, changed: (Kind) -> ())
	local device = Device.current()
	changed(device)
	local function look(input: any)
		local now = preferred() or of(input) or last() or device
		if now ~= device then
			device = now
			changed(now)
		end
	end
	local links = { UserInputService.LastInputTypeChanged:Connect(look) }
	pcall(function()
		table.insert(links, UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
			look(nil)
		end))
	end)
	root.Destroying:Connect(function()
		for _, link in links do
			link:Disconnect()
		end
	end)
end

return Device
