-- The gloves are on show with empty hands and put away while a weapon is held.
local Arcade = require("./arcade")
local roblox = require("@lune/roblox")
local Mock = require("./mock")
local Instance, Vector3 = Mock.Instance, roblox.Vector3

local check = Arcade.check
local GloveView = Mock.require(Arcade.server:FindFirstChild("GloveView"))

local character = Instance.new("Model")
for _, name in { "RightHand", "LeftHand" } do
	local hand = Instance.new("Part")
	hand.Name, hand.Size, hand.Parent = name, Vector3.new(1, 0.3, 1), character
end

local function shown(): number
	local n = 0
	for _, part in character:FindFirstChild("Gloves"):GetChildren() do
		if part.Transparency < 1 then
			n += 1
		end
	end
	return n
end

GloveView.wear(character, 3)
local all = shown()
check(all > 0, "gloves show on empty hands")
local tool = Instance.new("Tool")
tool.Parent = character
check(shown() == 0, "gloves are put away while a weapon is held")
GloveView.wear(character, 4)
check(shown() == 0, "a new tier stays away too")
tool.Parent = nil
check(shown() > 0, "gloves come back with empty hands")

Arcade.done("glove")
