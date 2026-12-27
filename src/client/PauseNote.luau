-- Roblox pauses a player whose surroundings have not streamed in yet. Its own box is off (src/first), so a
-- pause in play that lasts says so here; a short one shows nothing, and the title screen needs no word.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local HudLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HudLayout"))
local Anim = require(script.Parent.Anim)
local Hud = require(script.Parent.Hud)
local Pixel = require(script.Parent.Pixel)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

local PauseNote = {}

local AFTER = 1 -- seconds paused before the card shows
local WIDE, TALL = 220, 86
local BLOCK = 14

function PauseNote.start()
	local player = Players.LocalPlayer
	local gui = Ui.make("ScreenGui", {
		Name = "PauseNote",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 50, -- over windows and talk, under the loading screen and the teleport's cover
		Enabled = false,
		Parent = player:WaitForChild("PlayerGui"),
	})
	local card = Pixel.box({ Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4),
		Size = UDim2.fromOffset(WIDE, TALL), Parent = gui }, Theme.Colors.gold, 4)
	Pixel.box({ Name = "Face", Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), Parent = card }, Theme.Colors.card, 4)
	local scaler = Ui.make("UIScale", { Parent = card })
	Ui.text({ Name = "PauseWord", FontFace = Theme.Fonts.button, TextColor3 = Theme.Colors.gold, Text = "LOADING",
		Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 28), TextSize = 24, ZIndex = 2, Parent = card })
	local blocks = {}
	for i = 1, 3 do
		blocks[i] = Ui.box({ Name = "Block", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(BLOCK, BLOCK),
			BackgroundColor3 = Theme.Colors.gold, ZIndex = 2, Parent = card })
	end

	local paused = 0 -- seconds
	RunService.RenderStepped:Connect(function(dt: number)
		if not player.GameplayPaused or Hud.atTitle() then
			paused = 0
			gui.Enabled = false
			return
		end
		paused += dt
		if paused < AFTER then
			return
		end
		if not gui.Enabled then
			local size = (Workspace.CurrentCamera :: Camera).ViewportSize
			scaler.Scale = HudLayout.get(size.X, size.Y, game:GetService("UserInputService").TouchEnabled).factor
			gui.Enabled = true
		end
		for i, block in blocks do
			local hop = if Anim.reduced() then 0 else math.max(0, math.sin(paused * 6 - i * 0.9)) * 10
			block.Position = UDim2.new(0.5, (i - 2) * (BLOCK + 10), 0, 56 - hop)
		end
	end)
end

return PauseNote
