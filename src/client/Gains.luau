-- "+12" bag space and "+340" coins beside the bag meter while parts fly in. It counts up as each
-- part lands, and once they stop coming it slides into the meter. The meter itself holds back what
-- is still in the air, so both tick together.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local HudLayout = require(Shared:WaitForChild("HudLayout"))

local Anim = require(script.Parent.Anim)
local Hotbar = require(script.Parent.Hotbar)
local Icons = require(script.Parent.Icons)
local PriceTag = require(script.Parent.PriceTag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

local C = Theme.Colors

local Gains = {}

local root: Frame? = nil
local lines: { [string]: { row: Frame, label: TextLabel } } = {}
local place = UDim2.new()
local slide = Vector2.zero -- toward the meter
local voxels, value = 0, 0 -- this streak
local flyingVoxels, flyingValue = 0, 0
local last, showing, punched = -10, false, 0

local function line(parent: Frame, name: string, icon: string, color: Color3, size: number, at: UDim2, width: UDim2)
	local row = Ui.clear({ Name = name, Position = at, Size = width, Parent = parent })
	local art = math.floor(size * 1.15)
	local picture = Icons.new(icon, art, row)
	picture.AnchorPoint, picture.Position = Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5)
	local label = Ui.text({ Name = "Plus", Size = UDim2.new(1, -art - 4, 1, 0), FontFace = Theme.Fonts.value, TextSize = size,
		TextColor3 = color, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Right, Text = "", Parent = row })
	Theme.outline(label, nil, 0.16)
	lines[name] = { row = row, label = label }
end

-- a new one for a new screen build
function Gains.make(parent: Instance, layout: HudLayout.Layout)
	local spot = layout.gain
	place = UDim2.new(1, -spot.right, 0, spot.top)
	slide = if layout.compact then Vector2.new(0, -12) else Vector2.new(26, 0)
	local frame = Ui.clear({ Name = "Gains", AnchorPoint = Vector2.new(1, 0), Position = place, ZIndex = 4,
		Size = UDim2.fromOffset(spot.width, spot.height), Visible = false, Parent = parent })
	root = frame
	showing = false
	table.clear(lines)
	if layout.compact then -- side by side under the meter
		line(frame, "GainSpace", "bag", C.text, 16, UDim2.new(), UDim2.fromScale(0.44, 1))
		line(frame, "GainCoins", "coin", C.gold, 16, UDim2.fromScale(0.46, 0), UDim2.fromScale(0.54, 1))
	else -- level with the meter's own two lines
		line(frame, "GainSpace", "bag", C.text, 23, UDim2.new(), UDim2.fromScale(1, 0.48))
		line(frame, "GainCoins", "coin", C.gold, 27, UDim2.fromScale(0, 0.48), UDim2.fromScale(1, 0.52))
	end
end

-- parts set off for the bag
function Gains.leave(space: number, worth: number)
	flyingVoxels += space
	flyingValue += worth
	Hotbar.hold(flyingVoxels, flyingValue)
end

-- and one got there
function Gains.land(space: number, worth: number)
	flyingVoxels, flyingValue = math.max(0, flyingVoxels - space), math.max(0, flyingValue - worth)
	if flyingVoxels < 1e-6 then
		flyingVoxels, flyingValue = 0, 0
	end
	Hotbar.hold(flyingVoxels, flyingValue, true)
	local now = os.clock()
	if now - last > Config.Debris.Streak then
		voxels, value = 0, 0
	end
	last = now
	voxels += space
	value += worth
	local frame = root
	if not frame then
		return
	end
	lines.GainSpace.label.Text = `+{PriceTag.short(voxels)}`
	lines.GainCoins.label.Text = `+{PriceTag.short(value * PriceTag.rate())}`
	if not showing then
		showing = true
		Anim.show(frame, { from = 0.5, rise = 0 })
	end
	if now - punched > 0.07 then
		punched = now
		-- a longer streak hits harder
		local hard = 1.12 + math.min(0.2, voxels * 0.002)
		Anim.punch(lines.GainSpace.row, hard)
		Anim.punch(lines.GainCoins.row, hard)
	end
end

function Gains.update()
	local frame = root
	if showing and frame and flyingVoxels == 0 and os.clock() - last > Config.Debris.Streak then
		showing = false
		if Anim.reduced() then
			frame.Visible = false
			return
		end
		-- into the meter, which takes the bump
		Anim.tween(frame, 0.16, { Position = place + UDim2.fromOffset(slide.X, slide.Y) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.16, function()
			if root == frame then
				if not showing then
					frame.Visible = false
				end
				frame.Position = place
				Hotbar.bump()
			end
		end)
	end
end

-- for the tests
function Gains.shown(): (boolean, number, number, number)
	return showing, voxels, value, flyingVoxels
end

return Gains
