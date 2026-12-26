-- lune run tests/device          (from the game folder)
-- Nobody playing by touch is shown a keyboard key, and a tablet that gets a keyboard or a gamepad is at once.
local fs = require("@lune/fs")
local Mock = require("./mock")
local Roblox = require("@lune/roblox")
local Enum = Roblox.Enum :: any

local root = if fs.isFile("default.project.json") then "." else ".."
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end
local _, client = Mock.loadProject(root)
local UserInputService = Mock.game:GetService("UserInputService")
local input = rawget(UserInputService, "_props")
input.TouchEnabled, input.KeyboardEnabled = true, false

local Device = Mock.require(client:FindFirstChild("Device"))
local Controls = Mock.require(client:FindFirstChild("Controls"))
local KeyCap = Mock.require(client:FindFirstChild("KeyCap"))

local function take(kind: any)
	Mock.lastInput = kind
	UserInputService.LastInputTypeChanged:Fire(kind)
end

take(nil)
check(Device.current() == "touch", "a phone that has not been touched yet is taken for a computer")

local page = Mock.Instance.new("Frame", Mock.Instance.new("Frame"))
local cap = KeyCap.new({ parent = page, text = "E" })
local function drawn(): boolean
	return cap.root:FindFirstChild("Top").Visible
end
check(not drawn(), "a keyboard key is drawn on a phone")
cap.set("TAP", "touch")
check(drawn(), "the TAP cap is hidden on a phone")
cap.set("E")
check(not drawn(), "a cap set back to a key shows on a phone")

take(Enum.UserInputType.Keyboard)
check(Device.current() == "key" and drawn(), "a keyboard plugged in brings no keys")
take(Enum.UserInputType.Gamepad1)
check(Device.current() == "pad", "a gamepad is not noticed")
take(Enum.UserInputType.Touch)
check(Device.current() == "touch" and not drawn(), "the key stays after the screen is touched again")
check(Controls.device() == "touch", "Controls has its own idea of the device")

-- Roblox's own answer wins where there is one
input.PreferredInput = { Name = "KeyboardAndMouse" }
check(Device.current() == "key", "PreferredInput is not read")
input.PreferredInput = nil

-- no screen decides for itself, or writes a key into its words
local allowed = {
	-- shown only to a keyboard or a computer, checked in that file
	["Press /"] = "ChatNews", ["Press Esc"] = "PlayerCard", ["HOLD SHIFT"] = "Tips",
	["press L"] = "SoundLab", -- Studio only
}
for _, folder in { "src/client", "src/shared" } do
	local function walk(path: string)
		for _, name in fs.readDir(path) do
			local at = `{path}/{name}`
			if fs.isDir(at) then
				walk(at)
				continue
			end
			local source = fs.readFile(at)
			local module = string.match(name, "^(%w+)")
			for said in string.gmatch(source, '"([^"\n]*)"') do
				local key = string.match(said, "[Pp]ress [%u/]%f[%A]") or string.match(said, "Press Esc") or string.match(said, "[Pp]ress SPACE") or string.match(said, "HOLD SHIFT")
				check(not key or allowed[key] == module, `{at} writes a key into its words: "{said}". Ask Device first.`)
			end
			if module ~= "Device" and module ~= "DevClient" then
				check(not string.find(source, "Enum.UserInputType.Keyboard", 1, true), `{at} works out the keyboard by itself: ask Device`)
			end
		end
	end
	walk(`{root}/{folder}`)
end

print(`device: {passed} checks passed`)
