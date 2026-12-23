-- The words over the dive: which rebirth this is, and what it paid. The letters land one by one, the
-- way voxels would. At the end the words fly up and become the title of the upgrade tree.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Prestige = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Prestige"))

local Anim = require(script.Parent.Anim)
local Hud = require(script.Parent.Hud)
local Icons = require(script.Parent.Icons)
local RebirthTitle = require(script.Parent.RebirthTitle)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local RebirthCard = {}

RebirthCard.Size = { phone = 104, full = 208 } -- of a line of the words
local DOCK = 0.9 -- seconds on the way up to the title

-- not to be seen before its turn
local function late(object: GuiObject, seconds: number, entrance: any)
	object.Visible = false
	task.delay(seconds, function()
		if object.Parent then
			Anim.show(object, entrance)
		end
	end)
end

function RebirthCard.show(gain: { stars: number, rebirths: number })
	local parent, compact = Hud.stage()
	local size = RebirthCard.Size[if compact then "phone" else "full"]
	local root = Ui.clear({ Name = "RebirthCard", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromOffset(1, 1), ZIndex = 20, Parent = parent })
	local title = RebirthTitle.new(root, `REBIRTH {gain.rebirths}`, size, 21)
	for i, letter in title.letters do
		late(letter, i * 0.07, { from = 2.2, rise = -size * 0.5, seconds = 0.45 })
	end

	-- under it, what it paid
	local height = if compact then 36 else 58
	local pills: { GuiObject } = {}
	local row = Ui.clear({ Position = UDim2.fromOffset(0, size * 0.46), AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(if compact then 520 else 860, height), ZIndex = 21, Parent = root })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, if compact then 12 else 20),
		SortOrder = Enum.SortOrder.LayoutOrder, Parent = row })
	local text = if compact then 20 else 34
	for i, paid in {
		{ icon = "star", words = `+{gain.stars} {if gain.stars == 1 then "STAR" else "STARS"}`, color = Prestige.Arms.core.color },
		{ icon = "coins", words = `SALES +{math.round(gain.rebirths * Prestige.SaleBonus * 100)}%`, color = Prestige.Arms.fortune.color },
	} do
		local pill, inside = Ui.pill({ Name = "Paid" .. i, LayoutOrder = i, ZIndex = 21, Parent = row }, height, paid.color, C.window)
		Icons.new(paid.icon, math.floor(height * 0.72), inside).LayoutOrder = 1
		Ui.text({ LayoutOrder = 2, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), TextSize = text, TextColor3 = paid.color:Lerp(C.text, 0.35), Text = paid.words,
			TextWrapped = false, ZIndex = 22, Parent = inside })
		late(pill, 0.75 + i * 0.16, { from = 0.2, rise = 30, seconds = 0.35 })
		table.insert(pills, pill)
	end

	local card = {}
	-- the words shrink into the title of the tree, `small` pixels high at `place`; then `done`
	function card.dock(place: UDim2, small: number, done: () -> ())
		for _, pill in pills do
			Anim.close(pill)
		end
		Anim.tween(root, DOCK, { Position = place }, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut)
		local whole = Ui.make("UIScale", { Scale = 1, Parent = root })
		Anim.tween(whole, DOCK, { Scale = small / size }, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut)
		task.delay(DOCK, function()
			if root.Parent then
				card.destroy()
				done()
			end
		end)
	end
	function card.destroy()
		title.stop()
		root:Destroy()
	end
	return card
end

return RebirthCard
