-- The tag over a loose piece: the coins it sells for and the bag space it takes.
-- Tags are kept and used again; client/Voxels.luau decides which pieces get one.
local Anim = require(script.Parent.Anim)
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local C = Theme.Colors
local WIDE, TALL = 2.2, 1.2 -- studs, about the room a piece keeps around itself (Config.Debris.TagRoom)

local PriceTag = {}

export type Tag = { gui: BillboardGui, value: TextLabel, space: TextLabel, spaceRow: Frame, valueRow: Frame, full: boolean? }

local spare: { Tag } = {}
local rate = 1 -- coins a raw coin of parts sells for now

-- 0.5, 3, 12, 1,250, 12.5K, 3.2M
function PriceTag.short(n: number): string
	if n >= 1e6 then
		return `{string.gsub(string.format("%.1f", n / 1e6), "%.0$", "")}M`
	elseif n >= 1e4 then
		return `{string.gsub(string.format("%.1f", n / 1e3), "%.0$", "")}K`
	elseif n < 9.95 then
		return (string.gsub(string.format("%.1f", n), "%.0$", ""))
	end
	return Ui.number(n)
end

-- returns true if it changed, so tags already up need new numbers
function PriceTag.setRate(now: number): boolean
	local changed = math.abs(now - rate) > 1e-6
	rate = now
	return changed
end

function PriceTag.rate(): number
	return rate
end

local function row(parent: Instance, icon: string, color: Color3): (Frame, TextLabel)
	local line = Ui.clear({ Parent = parent })
	local picture = Icons.new(icon, 40, line)
	picture.Size = UDim2.fromScale(0.36, 1)
	picture.Position = UDim2.fromScale(0.02, 0)
	Ui.make("UIAspectRatioConstraint", { AspectRatio = 1, Parent = picture })
	local label = Ui.text({ Position = UDim2.fromScale(0.34, 0), Size = UDim2.fromScale(0.66, 1), FontFace = Theme.Fonts.value,
		TextScaled = true, TextWrapped = false, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left, Text = "", Parent = line })
	local drop = label:FindFirstChild("Drop")
	if drop then
		drop:Destroy() -- that padding is in pixels, and this text is any size
	end
	label.RichText = true
	Theme.outline(label, nil, 0.16)
	return line, label
end

local function build(): Tag
	local gui = Ui.make("BillboardGui", { Name = "PriceTag", AlwaysOnTop = true, LightInfluence = 0, Active = false,
		MaxDistance = Config.Debris.LabelRange + 12, Size = UDim2.fromScale(WIDE, TALL), ResetOnSpawn = false }) :: BillboardGui
	local valueRow, value = row(gui, "coin", C.gold)
	local spaceRow, space = row(gui, "bag", C.text)
	return { gui = gui, value = value, space = space, valueRow = valueRow, spaceRow = spaceRow, full = nil }
end

type Priced = { voxels: number, value: number, size: Vector3, count: number?, core: boolean? }

-- Roblox draws the nearer of two tags on top, so a Core's hangs this many studs closer to the camera
local FRONT = 2.5
local ROOM = 1.1 -- how much more than its own size a Core's tag keeps free

local function lift(piece: Priced): Vector3
	return Vector3.new(0, piece.size.Y / 2 + TALL / 2 + 0.05, 0)
end

-- where a tag is on the screen, as slopes from the middle of the view, and half its size; nil behind it
local function onScreen(view: CFrame, piece: Priced, at: Vector3): (number?, number, number)
	local seen = view:PointToObjectSpace(at + lift(piece))
	local deep = -seen.Z - (if piece.core then FRONT else 0)
	if deep < 0.5 then
		return nil, 0, 0
	end
	return seen.X / deep, seen.Y / deep, 0.5 / deep
end

-- would the tag of `piece` touch the tag of `core`, as the camera sees them?
function PriceTag.touches(view: CFrame, piece: Priced, at: Vector3, core: Priced, coreAt: Vector3): boolean
	local x, y, half = onScreen(view, piece, at)
	local cx, cy, coreHalf = onScreen(view, core, coreAt)
	if not x or not cx then
		return false
	end
	local reach = half + coreHalf * ROOM
	return math.abs(x - cx) < WIDE * reach and math.abs(y - cy) < TALL * reach
end

function PriceTag.set(tag: Tag, piece: Priced)
	local worth = PriceTag.short(piece.value * rate)
	-- a pile says how many pieces are in it
	tag.value.Text = if (piece.count or 1) > 1 then `{worth} <font color="#ffffff">x{piece.count}</font>` else worth
	tag.space.Text = PriceTag.short(piece.voxels)
end

function PriceTag.take(parent: Instance, part: BasePart, piece: Priced): Tag
	local tag = table.remove(spare) or build()
	PriceTag.set(tag, piece)
	tag.gui.Adornee = part
	tag.gui.StudsOffsetWorldSpace = lift(piece)
	tag.gui.StudsOffset = Vector3.new(0, 0, if piece.core then FRONT else 0)
	tag.gui.Enabled = true
	if tag.gui.Parent ~= parent then
		tag.gui.Parent = parent
	end
	if Anim.reduced() then
		tag.gui.Size = UDim2.fromScale(WIDE, TALL)
	else
		tag.gui.Size = UDim2.fromScale(WIDE * 0.3, TALL * 0.3)
		Anim.tween(tag.gui, 0.24, { Size = UDim2.fromScale(WIDE, TALL) }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end
	return tag
end

-- both lines close by; from further off only the value, bigger
function PriceTag.detail(tag: Tag, full: boolean)
	if tag.full == full then
		return
	end
	tag.full = full
	tag.spaceRow.Visible = full
	tag.valueRow.Size = UDim2.fromScale(1, if full then 0.54 else 0.8)
	tag.valueRow.Position = UDim2.fromScale(0, if full then 0 else 0.2)
	tag.spaceRow.Size, tag.spaceRow.Position = UDim2.fromScale(1, 0.44), UDim2.fromScale(0, 0.55)
end

function PriceTag.free(tag: Tag)
	tag.gui.Enabled = false
	tag.gui.Adornee = nil
	table.insert(spare, tag)
end

return PriceTag
