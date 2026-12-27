-- The one number of a claw win: what the toy in the claw pays, right under it. It climbs with every die that hits the toy, then
-- gets the toy's name and how rare it was. A press or a second later the toy is off to the pad.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Pool = require(Shared:WaitForChild("Pool"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Traits = require(Shared:WaitForChild("Traits"))

local Anim = require(script.Parent.Anim)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local RarityDress = require(script.Parent.RarityDress)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local ClawTally = {}

export type Tally = {
	set: (worth: number, color: Color3?) -> (), -- the number climbs there with a punch
	finish: (result: any, title: string, called: boolean) -> (), -- everything there is to say
	visible: (on: boolean) -> (),
	leave: () -> (), -- it drops away with the toy
	destroy: () -> (),
}

function ClawTally.new(page: Frame, compact: boolean, worth: number): Tally
	local k = if compact then 0.56 else 1
	local root = Ui.clear({
		Name = "Tally",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, if compact then 0.5 else 0.565),
		Size = UDim2.fromOffset(900 * k, 200 * k),
		ZIndex = 6,
		Parent = page,
	})
	local row = Ui.clear({ Name = "Row", Size = UDim2.fromOffset(900 * k, 92 * k), Parent = root })
	Ui.make(
		"UIListLayout",
		{
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 12 * k),
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = row,
		}
	)
	local coin = Icons.new("coin", math.floor(78 * k), row)
	coin.LayoutOrder = 1
	local label = Ui.text({
		Name = "Worth",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		FontFace = Theme.Fonts.button,
		TextSize = math.floor(84 * k),
		TextWrapped = false,
		TextColor3 = C.gold,
		Text = Ui.number(worth),
		LayoutOrder = 2,
		Parent = row,
	})
	Theme.outline(label, nil, 0.09)
	Anim.punch(label, 1.4)
	local now, token = worth, 0
	local self = {}
	function self.set(to: number, color: Color3?)
		token += 1
		local mine, from = token, now
		now = to
		label.TextColor3 = color or C.gold
		Anim.punch(label, 1.25)
		task.spawn(function()
			for i = 1, 6 do
				if token ~= mine or not label.Parent then
					return
				end
				label.Text = Ui.number(math.floor(from + (to - from) * i / 6 + 0.5))
				task.wait(0.03)
			end
			label.TextColor3 = C.gold
		end)
	end
	function self.finish(result: any, title: string, called: boolean)
		root.Visible = true
		self.set(result.value)
		local tier = result.tier
		local color, ink = RarityDress.color(tier), RarityDress.ink(tier)
		local name = Ui.text({
			Name = "Name",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 90 * k),
			Size = UDim2.fromOffset(860 * k, 52 * k),
			FontFace = Theme.Fonts.name,
			TextSize = math.floor(44 * k),
			TextWrapped = false,
			TextColor3 = ink:Lerp(C.text, 0.55),
			Text = title,
			Parent = root,
		})
		Theme.outline(name, nil, 0.11)
		local tags = Ui.clear({
			Name = "Tags",
			Position = UDim2.fromOffset(0, 146 * k),
			Size = UDim2.fromOffset(900 * k, 36 * k),
			Parent = root,
		})
		Ui.make(
			"UIListLayout",
			{
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 8 * k),
				SortOrder = Enum.SortOrder.LayoutOrder,
				Parent = tags,
			}
		)
		local specs: { any } = {
			if result.chance then Tag.odds(Rarity.All[tier], result.chance) else Tag.rarity(Rarity.All[tier]),
			Tag.trait(result.trait) or false,
			Tag.size(result.size) or false,
			if called then { tag = "first", text = "YOUR PICK x1.25" } else false,
			if result.won == 1 then { tag = "new", text = "New!" } else false,
		}
		for _, spec in specs do
			if spec then
				Tag.new(tags, spec, math.floor(20 * k), math.floor(34 * k))
			end
		end
		Anim.show(name, { from = 0.6, rise = 0, seconds = 0.2 })
		Anim.show(tags, { from = 0.8, rise = 0, seconds = 0.25 })
		Fx.play("card_stamp")
	end
	function self.visible(on: boolean)
		root.Visible = on
	end
	function self.leave()
		token += 1
		Anim.close(root, function()
			root:Destroy()
		end)
	end
	function self.destroy()
		token += 1
		root:Destroy()
	end
	return self :: any
end

-- what the dice made of `worth` so far is said by the same rule as the server's (Drift.value); `title` puts its words together
function ClawTally.title(name: string, result: any): string
	return Traits.title(name, result.trait, result.size)
end

-- a win that gets the whole show in the prize chamber: rarer than the machine, or a chance of 1 in 100 and more
function ClawTally.special(result: any, machine: number, rank: number): boolean
	return result.first == "ever"
		or result.tier > machine
		or rank >= 4
		or (result.chance ~= nil and Pool.rounded(result.chance) >= 100)
end

return ClawTally
