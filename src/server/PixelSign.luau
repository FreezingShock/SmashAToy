-- A lit sign in the world with stepped (pixel) corners: a thick stepped board, and on its front a
-- bright rim, a title and a plate that says one thing about it. The same look as the game's windows,
-- drawn from plain frames so nothing has to load.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fonts = require(ReplicatedStorage.Shared.Fonts)
local Build = require(script.Parent.Build)

local PixelSign = {}

local INK, NIGHT, DEEP = Color3.fromRGB(16, 14, 30), Color3.fromRGB(46, 40, 84), Color3.fromRGB(28, 24, 56)
local CREAM = Color3.fromRGB(255, 246, 220)
local STEP = 0.2 -- studs in one step of a corner
local SHARP = 100 -- pixels in a stud
local CORNER = { 2, 1 } -- steps missing from each row of a corner, outside in

local function frame(parent: Instance, position: UDim2, size: UDim2, color: Color3, z: number): Frame
	local box = Instance.new("Frame")
	box.Position, box.Size = position, size
	box.BackgroundColor3 = color
	box.BorderSizePixel = 0
	box.ZIndex = z
	box.Parent = parent
	return box
end

-- a box `inset` pixels in from its parent's edges, its corners in steps of `block` pixels
local function stepped(parent: Instance, inset: number, block: number, color: Color3, z: number)
	for row = 1, #CORNER + 1 do
		local x, y = inset + (CORNER[row] or 0) * block, inset + (row - 1) * block
		frame(parent, UDim2.fromOffset(x, y), UDim2.new(1, -2 * x, 1, -2 * y), color, z)
	end
end

local function write(parent: Instance, font: Font, text: string, size: number, color: Color3, z: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = font
	label.TextSize = size
	label.TextColor3 = color
	label.Text = text
	label.ZIndex = z
	label.Parent = parent
	return label
end

-- `at` is the middle of the board, facing +Z. Returns the plate's label.
function PixelSign.new(parent: Instance, name: string, at: CFrame, size: Vector3, title: string, rim: Color3, plate: Color3): TextLabel
	-- the board is built in rows that touch and never overlap, so nothing flickers
	local function row(wide: number, tall: number, y: number)
		Build.part(parent, { Name = name .. "Board", Size = Vector3.new(wide, tall, size.Z), CFrame = at * CFrame.new(0, y, 0), Color = INK, CanCollide = false })
	end
	row(size.X, size.Y - 2 * #CORNER * STEP, 0)
	for i, missing in CORNER do
		for _, s in { -1, 1 } do
			row(size.X - 2 * missing * STEP, STEP, s * (size.Y / 2 - (i - 0.5) * STEP))
		end
	end

	local face = Build.part(parent, { Name = name, Size = Vector3.new(size.X, size.Y, 0.05), CFrame = at * CFrame.new(0, 0, size.Z / 2 + 0.04), Transparency = 1, CanCollide = false, CanQuery = false })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = SHARP
	gui.LightInfluence = 0
	gui.Parent = face

	local block = STEP * SHARP
	stepped(gui, block * 0.4, block, rim, 1)
	stepped(gui, block * 1.1, block, INK, 2)
	-- the panel: lighter behind the title, darker behind the plate
	stepped(gui, block * 1.6, block, DEEP, 3)
	local upper = frame(gui, UDim2.new(), UDim2.fromScale(1, 0.53), NIGHT, 4)
	upper.BackgroundTransparency, upper.ClipsDescendants = 1, true
	local whole = frame(upper, UDim2.new(), UDim2.new(1, 0, 0, size.Y * SHARP), NIGHT, 4)
	whole.BackgroundTransparency = 1
	stepped(whole, block * 1.6, block, NIGHT, 4)

	local head = frame(gui, UDim2.fromOffset(0, block * 1.9), UDim2.new(1, 0, 0.5, -block * 1.6), INK, 5)
	head.BackgroundTransparency = 1
	local shade = write(head, Fonts.heading, title, 116, INK, 5)
	shade.Position = UDim2.fromOffset(0, 7)
	write(head, Fonts.heading, title, 116, CREAM, 6)

	local bar = frame(gui, UDim2.new(0.5, -210, 0.56, -6), UDim2.new(0, 420, 0.44, -block * 1.9), INK, 6)
	bar.BackgroundTransparency = 1
	stepped(bar, 0, 9, INK, 7)
	stepped(bar, 6, 9, plate:Lerp(Color3.new(), 0.28), 8)
	local top = frame(bar, UDim2.fromOffset(0, 0), UDim2.new(1, 0, 1, -9), INK, 9)
	top.BackgroundTransparency = 1
	stepped(top, 6, 9, plate, 9)
	local says = write(top, Fonts.value, "", 96, INK, 10)
	says.Name = "Says"
	local drop = Instance.new("UIPadding") -- Teko sits a little high (Theme.Value)
	drop.PaddingTop = UDim.new(0, 11)
	drop.Parent = says
	return says
end

return PixelSign
