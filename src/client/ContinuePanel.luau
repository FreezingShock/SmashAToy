-- "TO CONTINUE" at the bottom of every reveal: a pixel plate in the reveal's color with a cap that says what
-- to press (CLICK, TAP, or the controller's A) and clicks by itself. It follows a change of controls.
-- A press anywhere goes on, so the panel is no button and lets presses through.
local UserInputService = game:GetService("UserInputService")

local Anim = require(script.Parent.Anim)
local Icons = require(script.Parent.Icons)
local KeyCap = require(script.Parent.KeyCap)
local RarityDress = require(script.Parent.RarityDress)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local ContinuePanel = {}

local WIDE = { size = Vector2.new(300, 64), cap = 42, text = 28, note = 18, icon = 24, plate = 34, edge = 26, gap = 12 }
local PHONE = { size = Vector2.new(196, 42), cap = 28, text = 18, note = 12, icon = 16, plate = 24, edge = 10, gap = 8 }
local EVERY = 1.5 -- seconds between the cap's clicks

local function cap(last: Enum.UserInputType?): (string, KeyCap.Kind)
	if last and string.find(last.Name, "Gamepad") then
		return "A", "pad"
	elseif last == Enum.UserInputType.Touch or (UserInputService.TouchEnabled and (not last or not UserInputService.KeyboardEnabled)) then
		return "TAP", "touch"
	end
	return "CLICK", "key"
end

-- a dark plate with a color washing in from the middle
local function plate(props: { [string]: any }, color: Color3): Frame
	local face = Ui.card(props, color)
	face.BackgroundColor3 = C.text
	Ui.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(color:Lerp(C.window, 0.55), C.window), Parent = face })
	return face
end

local function row(parent: Instance, gap: number): Frame
	local line = Ui.clear({ Name = "Row", Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = parent })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, gap), Parent = line })
	return line
end

-- `note` is one more line on a small plate over it, with its icon, such as where the toy went; `tier` dresses
-- the panel for a rarity
function ContinuePanel.new(parent: Instance, compact: boolean, color: Color3, note: { text: string, icon: string }?, tier: number?): Frame
	local L = if compact then PHONE else WIDE
	local root = Ui.clear({ Name = "Continue", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -L.edge),
		Size = UDim2.fromOffset(L.size.X, L.size.Y + (if note then L.plate else 0)), ZIndex = 4, Parent = parent })
	if note then
		-- tucked behind the panel's top edge
		local small = plate({ Name = "Note", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0),
			Size = UDim2.new(0.94, 0, 0, L.plate + 8), Parent = root }, C.blue)
		local line = row(small, 6)
		line.Size = UDim2.new(1, 0, 1, -8)
		Icons.new(note.icon, L.icon, line).LayoutOrder = 1
		Ui.text({ Name = "Text", Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, FontFace = Theme.Fonts.body, TextSize = L.note,
			TextWrapped = false, TextColor3 = C.cream, Text = note.text, LayoutOrder = 2, Parent = line })
	end
	local face = plate({ Name = "Plate", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, L.size.Y), ZIndex = 2, Parent = root }, color)
	if tier then
		-- never brighter than the plate over it, so it stops at Legendary's
		local dressed = Ui.clear({ Name = "Dressed", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, L.size.Y), ZIndex = 1, Parent = root })
		RarityDress.new(dressed, L.size.X, L.size.Y, compact, { delay = 1.2 })(math.min(tier, 5), color)
	end
	local line = row(face, L.gap)
	local ok, last = pcall(function()
		return UserInputService:GetLastInputType()
	end)
	local text, kind = cap(if ok then last else nil)
	local key = KeyCap.new({ parent = line, text = text, kind = kind, size = L.cap, order = 1, zIndex = 2, accent = Theme.Faces.lime[1] })
	-- the word on the cap is half of the sentence here, so it is as easy to read as the rest
	local function enlarge(word: string)
		local legend = key.root:FindFirstChild("Key", true) :: TextLabel
		if #word > 1 then
			legend.TextSize = math.floor(L.cap * 0.5)
			key.root.Size = UDim2.fromOffset(math.floor(#word * legend.TextSize * 0.5 + L.cap * 0.7), L.cap)
		end
	end
	enlarge(text)
	local words = Ui.text({ Name = "Words", Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, FontFace = Theme.Fonts.button,
		TextSize = L.text, TextWrapped = false, TextColor3 = C.cream, Text = "TO CONTINUE", LayoutOrder = 2, Parent = line })
	Theme.outline(words, nil, 0.12)

	local changed = UserInputService.LastInputTypeChanged:Connect(function(now: Enum.UserInputType)
		local word, shape = cap(now)
		key.set(word, shape)
		enlarge(word)
	end)
	root.Destroying:Connect(function()
		changed:Disconnect()
	end)
	Anim.open(root, { from = 0.7, rise = L.size.Y / 2, seconds = 0.28 })
	task.spawn(function()
		while root.Parent and root:IsDescendantOf(game) do
			task.wait(EVERY)
			key.tap()
		end
	end)
	return root
end

return ContinuePanel
