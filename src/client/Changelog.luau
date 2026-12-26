-- The changelog window, opened from the title screen: a row for every release that opens onto its
-- changes and shuts again. The list itself is built from the git history (tools/changelog/build.py).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Data = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ChangelogData"))

local Controls = require(script.Parent.Controls)
local Anim = require(script.Parent.Anim)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Changelog = {}

local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
-- the releases' header colors, turned through as the major number goes up
local FACES = { "cyan", "lime", "yellow", "orange", "pink", "violet" }

-- the version the game is at
Changelog.Version = Data[1].version

local function day(date: string): string
	local month, number = string.match(date, "%d+%-(%d+)%-(%d+)")
	return if month then `{MONTHS[tonumber(month) :: number]} {tonumber(number)}` else date
end

function Changelog.panel(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	local rim = Theme.Faces.violet[1]
	local window, header = Panels.kit.frame(parent, compact, rim, "CHANGELOG", if compact then 250 else 430)
	local size = if compact then 50 else 58
	-- it is opened from the title screen, so shutting it goes back there
	local shut = Ui.button({ parent = header, face = "red", text = "X", size = UDim2.fromOffset(size, size), anchor = Vector2.new(1, 0),
		position = UDim2.fromScale(1, 0), textSize = if compact then 24 else 32 }, actions.menu)
	Controls.badge(shut, "back", { press = actions.menu, corner = "bottomLeft", scale = 0.85 })
	shut.root.Name = "Close"

	local pad = if compact then 16 else 28
	local top = if compact then 66 else 100
	local list = Panels.kit.scroller({ Name = "Releases", Position = UDim2.fromOffset(pad - 8, top - 8),
		Size = UDim2.new(1, -pad * 2 + 16, 1, -top - pad + 16), Parent = window })
	Ui.make("UIListLayout", { Padding = UDim.new(0, if compact then 8 else 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })

	local headHeight, rowHeight = if compact then 52 else 74, if compact then 32 else 34
	local sections: { (boolean) -> () } = {}
	local openCount = 0
	local allButton: Ui.Button

	local function relabel()
		allButton.label.Text = if openCount == #sections then "CLOSE ALL" else "OPEN ALL"
	end

	for i, release in Data do
		local holder = Ui.clear({ Name = "Release_" .. release.major, Size = UDim2.new(1, -4, 0, headHeight), LayoutOrder = i, Parent = list })
		local open = false
		local body: Frame? = nil
		local sign: TextLabel
		local set: (boolean) -> ()

		local head = Ui.button({ parent = holder, face = FACES[(release.major - 1) % #FACES + 1], glow = false,
			size = UDim2.new(1, 0, 0, headHeight) }, function()
			set(not open)
			relabel()
		end)
		head.root.Name = "Header"
		local icon = headHeight - (if compact then 12 else 16)
		local picture = Icons.new(release.icon, icon, head.body)
		picture.Position = UDim2.fromOffset(10, if compact then 3 else 4)
		picture.ZIndex = 3
		local left = icon + 22
		local name = Ui.text({ Name = "Title", Position = UDim2.fromOffset(left, if compact then 4 else 8),
			Size = UDim2.new(1, -left - 60, 0, if compact then 22 else 32), FontFace = Theme.Fonts.heading,
			TextSize = if compact then 18 else 28, Text = `v{release.version}  {string.upper(release.name)}`,
			TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 3, Parent = head.body })
		Theme.outline(name)
		local count = #release.changes
		local about = Ui.text({ Name = "About", Position = UDim2.fromOffset(left, if compact then 27 else 42),
			Size = UDim2.new(1, -left - 60, 0, if compact then 16 else 20), FontFace = Theme.Fonts.hint,
			TextSize = if compact then 11 else 15, TextColor3 = C.cream,
			Text = `{day(release.date)}  -  {count} {if count == 1 then "change" else "changes"}`,
			TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3, Parent = head.body })
		Theme.outline(about)
		sign = Ui.text({ Name = "Sign", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 0),
			Size = UDim2.new(0, 36, 1, -6), FontFace = Theme.Fonts.button, TextSize = if compact then 32 else 46, Text = "+",
			ZIndex = 3, Parent = head.body })
		Theme.outline(sign)

		-- the rows are made the first time the release is opened
		local function fill(): Frame
			local card = Ui.card({ Name = "Changes", Position = UDim2.fromOffset(0, headHeight + 6),
				Size = UDim2.new(1, 0, 0, count * rowHeight + 12), Parent = holder }, C.edge)
			for n, change in release.changes do
				local row = Ui.clear({ Name = "Change_" .. n, Position = UDim2.fromOffset(12, 6 + (n - 1) * rowHeight),
					Size = UDim2.new(1, -24, 0, rowHeight), Parent = card })
				local wide = if compact then 62 else 86
				Ui.text({ Name = "Version", Size = UDim2.new(0, wide, 1, 0), FontFace = Theme.Fonts.value,
					TextSize = if compact then 17 else 22, TextColor3 = C.gold, Text = "v" .. change[1],
					TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
				Ui.text({ Name = "What", Position = UDim2.fromOffset(wide + 8, 0), Size = UDim2.new(1, -wide - 8, 1, 0),
					FontFace = Theme.Fonts.body, TextSize = if compact then 13 else 18, TextColor3 = C.cream, Text = change[2],
					TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
			end
			return card
		end

		set = function(now: boolean)
			if now == open then
				return
			end
			open = now
			openCount += if open then 1 else -1
			if open then
				body = body or fill()
			end
			if body then
				body.Visible = open
			end
			sign.Text = if open then "-" else "+"
			holder.Size = UDim2.new(1, -4, 0, if open then headHeight + 6 + count * rowHeight + 12 else headHeight)
		end
		sections[i] = set
	end

	allButton = Ui.button({ parent = header, face = "violet", text = "OPEN ALL", glow = false,
		size = UDim2.fromOffset(if compact then 130 else 200, if compact then 40 else 54), anchor = Vector2.new(1, 0),
		position = UDim2.new(1, -size - 18, 0, 2), textSize = if compact then 17 else 26 }, function()
		local open = openCount < #sections
		for _, set in sections do
			set(open)
		end
		relabel()
	end)
	allButton.root.Name = "OpenAll"

	-- the newest release starts open
	sections[1](true)
	relabel()
	Anim.stagger({ list })
	return { name = "changelog", root = window, draw = function() end }
end

return Changelog
