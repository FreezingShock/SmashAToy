-- Studio only: says that this play session is on a throwaway save, so buying and resetting here
-- does not touch the real one. The server sets the TestSave attribute (see Save.luau).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local HudLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HudLayout"))
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

local TestLabel = {}

local function build()
	local gui = Ui.make("ScreenGui", {
		Name = "TestSaveLabel",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = -1, -- windows open over it
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	local root = Ui.clear({ Name = "Root", Size = UDim2.fromScale(1, 1), Parent = gui })
	local scaler = Ui.make("UIScale", { Parent = root })
	local card = Ui.card({ Name = "Card", Parent = root }, Theme.Colors.gold)
	local title = Ui.text({ Name = "Title", FontFace = Theme.Fonts.button, TextColor3 = Theme.Colors.gold,
		Text = "TEST SAVE", ZIndex = 2, Parent = card })
	local hint = Ui.text({ Name = "Hint", FontFace = Theme.Fonts.body, Text = "Press Stop, then Play for yours",
		ZIndex = 2, Parent = card })

	local camera = Workspace.CurrentCamera
	local function place()
		local size = camera.ViewportSize
		local layout = HudLayout.get(size.X, size.Y, game:GetService("UserInputService").TouchEnabled)
		local at = layout.test
		scaler.Scale = layout.factor
		root.Size = UDim2.fromScale(1 / layout.factor, 1 / layout.factor)
		card.Position = UDim2.fromOffset(at.left, at.top)
		card.Size = UDim2.fromOffset(at.width, at.height)
		local top = math.floor(at.height * 0.45)
		title.Position, title.Size = UDim2.fromOffset(0, 4), UDim2.new(1, 0, 0, top)
		title.TextSize = if layout.compact then 15 else 22
		hint.Position, hint.Size = UDim2.fromOffset(6, top + 2), UDim2.new(1, -12, 1, -top - 4)
		hint.TextSize = if layout.compact then 8 else 12
	end
	place()
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
end

-- The server sets the attribute as it starts, before this client has its remotes, so one look is enough.
function TestLabel.start()
	if RunService:IsStudio() and ReplicatedStorage:GetAttribute("TestSave") then
		build()
	end
end

return TestLabel
