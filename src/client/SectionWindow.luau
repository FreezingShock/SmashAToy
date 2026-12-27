-- A window with a list of sections on the left and room for the chosen one on the right.
-- The Robux shop (Shop.luau) and the coin menu (Upgrades.luau) are both built on it.
local Panels = require(script.Parent.Panels)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

local SectionWindow = {}

export type Section = { id: string, label: string, face: string, icon: string }
export type SectionWindow = {
	root: Frame,
	header: Frame,
	coins: TextLabel,
	body: Frame,
	foot: Frame?, -- under the sections, `props.foot` tall
	width: number, -- of the body
	choose: (id: string) -> (), -- lights this section's button
	badge: (id: string, count: number) -> (), -- the red number on a section's button, 0 hides it
}

function SectionWindow.new(parent: Instance, compact: boolean, props: {
	title: string,
	color: Color3,
	signWidth: number?,
	sections: { any }, -- each at least a Section
	foot: number?,
	close: () -> (),
	pick: (id: string) -> (),
}): SectionWindow
	local window, header = Panels.frame(parent, compact, props.color, props.title, props.signWidth)
	local coins = Panels.closeAndCoins(header, compact, props.close)
	local pad = if compact then 14 else 28
	local top = if compact then 62 else 100
	local railWidth = if compact then 122 else 184

	local rail = Panels.scroller({ Name = "Sections", Position = UDim2.fromOffset(pad - 8, top - 8),
		Size = UDim2.new(0, railWidth + 18, 1, -top - pad + 16 - (props.foot or 0)), Parent = window })
	local foot = props.foot and Ui.clear({ Name = "Foot", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, pad, 1, -pad),
		Size = UDim2.fromOffset(railWidth, props.foot), Parent = window })
	if compact then
		rail.ScrollBarThickness = 3
	end
	-- six fit a phone without scrolling, and four over a foot: none may hide behind it
	local many = compact and #props.sections > (if props.foot then 3 else 5)
	Ui.make("UIListLayout", { Padding = UDim.new(0, if many then 6 elseif compact then 9 else 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = rail })
	local buttons: { [string]: { button: Ui.Button, face: string, badge: (string?) -> () } } = {}
	for i, section in props.sections do
		local button = Ui.button({ parent = rail, face = section.face, text = section.label, glow = false, icon = section.icon,
			size = UDim2.new(1, 0, 0, if many then 40 elseif compact then 45 else 62), order = i, textSize = if compact then 15 else 23 }, function()
			props.pick(section.id)
		end)
		button.root.Name = "Section_" .. section.id
		-- a long word shrinks to the room beside its picture, or it runs under it (WORKERS on a phone)
		if compact then
			button.label.TextScaled = true
			Ui.make("UITextSizeConstraint", { MaxTextSize = 15, Parent = button.label })
		end
		buttons[section.id] = { button = button, face = section.face, badge = Ui.badge(button.body, if compact then 20 else 28, UDim2.new(1, -4, 0, if compact then 4 else 8)) }
	end

	local x = pad + railWidth + (if compact then 6 else 12)
	local body = Ui.clear({ Name = "Body", Position = UDim2.fromOffset(x, top - 8),
		Size = UDim2.new(1, -x - pad + 8, 1, -top - pad + 16), Parent = window })
	return {
		root = window,
		header = header,
		coins = coins,
		body = body,
		foot = foot,
		width = window.Size.X.Offset - x - pad + 8,
		choose = function(id)
			for name, entry in buttons do
				entry.button.setFace(if name == id then entry.face else "grey")
			end
		end,
		badge = function(id, count)
			buttons[id].badge(if count > 0 then tostring(count) else nil)
		end,
	}
end

return SectionWindow
