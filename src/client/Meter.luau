-- The smash meter under the toy's name, on its own screen so the main HUD stays untouched.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors
local Settings = require(script.Parent.Settings)

local Meter = {}

local holder: Frame
local label: TextLabel
local fill: Frame
local scale: UIScale
local meter, full, ends, seconds = 0, 100, 0, 1

function Meter.init()
	local gui = Ui.make("ScreenGui", {
		Name = "SmashMeter",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	holder = Ui.clear({ Name = "Meter", AnchorPoint = Vector2.new(0.5, 0), Visible = false, Parent = gui })
	scale = Ui.make("UIScale", { Parent = holder })
	label = Ui.text({ Size = UDim2.new(1, 0, 0, 20), TextSize = 17, Text = "SMASH METER", Parent = holder })
	Theme.outline(label, nil, 0.14)
	local back = Ui.box({ Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 14),
		BackgroundColor3 = C.dark, Parent = holder }, 7)
	Ui.border(back, 2, C.edge)
	fill = Ui.box({ Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.gold, Parent = back }, 7)
end

function Meter.set(data: { meter: number, full: number, seconds: number })
	meter, full = data.meter, data.full
	if data.seconds > 0 then
		ends, seconds = os.clock() + data.seconds, data.seconds
	end
end

function Meter.frenzied(): boolean
	return os.clock() < ends
end

function Meter.update(hidden: boolean)
	local size = Workspace.CurrentCamera.ViewportSize
	local compact = size.Y < 500
	local factor = if compact then math.min(size.X / 844, size.Y / 390) else math.min(size.X / 1280, size.Y / 720)
	factor = math.clamp(factor, 0.5, 1.6)
	scale.Scale = factor
	holder.Size = UDim2.fromOffset(if compact then 210 else 300, 40)
	holder.Position = UDim2.new(0.5, 0, 0, (if compact then 72 else 108) * factor)
	local left = ends - os.clock()
	holder.Visible = not hidden and (meter > 0 or left > 0)
	if left > 0 then
		local calm = Settings.on("calm")
		local color = if calm then C.gold else Color3.fromHSV((os.clock() * 0.8) % 1, 0.75, 1)
		label.Text = `FRENZY!  {math.ceil(left)}s`
		label.TextColor3 = color
		fill.BackgroundColor3 = color
		fill.Size = UDim2.fromScale(math.clamp(left / seconds, 0, 1), 1)
	else
		label.Text = "SMASH METER"
		label.TextColor3 = C.cream
		fill.BackgroundColor3 = C.gold
		fill.Size = UDim2.fromScale(math.clamp(meter / full, 0, 1), 1)
	end
end

return Meter
