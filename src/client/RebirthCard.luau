-- The words over the dive: which rebirth this is, and what it paid. The letters land one by one, the
-- way voxels would, and leave the same way.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Prestige = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Prestige"))

local Anim = require(script.Parent.Anim)
local Fx = require(script.Parent.Fx)
local Hud = require(script.Parent.Hud)
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local RebirthCard = {}

function RebirthCard.show(gain: { stars: number, rebirths: number })
	local parent, compact = Hud.stage()
	local size = if compact then 54 else 104
	local root = Ui.clear({ Name = "RebirthCard", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(1, 1), ZIndex = 20, Parent = parent })
	local word = `REBIRTH {gain.rebirths}`
	local wide = size * 0.82
	local letters: { GuiObject } = {}
	for i = 1, #word do
		local letter = string.sub(word, i, i)
		if letter ~= " " then
			local label = Ui.text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((i - (#word + 1) / 2) * wide, 0), Size = UDim2.fromOffset(wide * 1.3, size * 1.2),
				FontFace = Theme.Fonts.sign, TextSize = size, Text = letter, TextWrapped = false, ZIndex = 21, Parent = root })
			Theme.neon(label, C.pink)
			Anim.open(label, { from = 2.6, rise = -size, seconds = 0.4, delay = i * 0.055 })
			table.insert(letters, label)
		end
	end

	-- under it, what it paid
	local height = if compact then 36 else 58
	local pills: { GuiObject } = {}
	local row = Ui.clear({ Position = UDim2.fromOffset(0, size * 0.75), AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(if compact then 520 else 860, height), ZIndex = 21, Parent = root })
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
		Anim.open(pill, { from = 0.2, rise = 30, seconds = 0.35, delay = 0.65 + i * 0.16 })
		table.insert(pills, pill)
	end
	Fx.play("up_word")
	Fx.play("up_cheer", 0.9)

	local card = {}
	function card.hide()
		for i, letter in letters do
			task.delay(i * 0.03, function()
				if root.Parent then
					Anim.close(letter)
				end
			end)
		end
		for _, pill in pills do
			Anim.close(pill)
		end
		task.delay(0.8, function()
			root:Destroy()
		end)
	end
	function card.destroy()
		root:Destroy()
	end
	return card
end

return RebirthCard
