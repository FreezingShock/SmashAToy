-- The admin panel: who on the left, what on the right, one line per command. The lines are drawn from the
-- server's own list of commands, so a new command shows up here by itself. RUN writes the same line that
-- could be typed in the chat.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LEFT = Enum.TextXAlignment.Left
local SURE = 15 -- as long as the server waits for the second yes
local FACES = { give = "yellow", progress = "cyan", move = "lime", keep = "orange", server = "violet" }

-- kept while the panel is shut
local tab = "give"
local who: string? = "me" -- "me", "all", "others" or "#id"
local typed: { [string]: { [number]: string } } = {} -- what the fields hold, by command

return function(Client: Instance, Kit: any)
	local function get(name: string): any
		return require(Client:FindFirstChild(name) :: any)
	end
	local Anim, Icons, Panels, Pixel, PlayerCard, Theme, Ui = get("Anim"), get("Icons"), get("Panels"), get("Pixel"), get("PlayerCard"), get("Theme"), get("Ui")
	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local PlayerTag = require(Shared:WaitForChild("PlayerTag")) :: any
	local Rarity = require(Shared:WaitForChild("Rarity")) :: any
	local C = Theme.Colors

	local function short(n: number): string
		for _, unit in { { 1e6, "M" }, { 1e3, "K" } } do
			if n >= unit[1] then
				return `{n / unit[1]}{unit[2]}`
			end
		end
		return tostring(n)
	end

	return function(parent: Frame, compact: boolean, actions: any): any
		local kit = Panels.kit
		local function pick<T>(phone: T, wide: T): T
			return if compact then phone else wide
		end
		local window, header = kit.frame(parent, compact, C.red, "ADMIN", pick(140, 250))
		window.Name = "Admin"
		local coins = kit.closeAndCoins(header, compact, actions.close)
		local pad, top, gap = pick(16, 28), pick(62, 98), pick(8, 14)
		local inner, tall = pick(804, 1120) - pad * 2, pick(350, 620) - top - pick(12, 24)
		local column = pick(150, 236)
		local wide = inner - column - gap
		local tabsHigh, footHigh = pick(38, 48), pick(40, 66)
		local listHigh = tall - tabsHigh - footHigh - gap * 2

		-- the text box all fields are made of
		local function field(props: { [string]: any }, text: string, hint: string, changed: (string) -> ()): TextBox
			local well = Pixel.box(props, C.well, 3)
			local box = Ui.make("TextBox", { Name = "Box", Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 1, 0), BackgroundTransparency = 1,
				ClearTextOnFocus = false, MultiLine = false, TextWrapped = false, ClipsDescendants = true, FontFace = Theme.Fonts.body, TextSize = pick(13, 17), TextColor3 = C.text,
				PlaceholderText = hint, PlaceholderColor3 = C.muted, TextXAlignment = LEFT, Text = text, ZIndex = 4, Parent = well })
			box:GetPropertyChangedSignal("Text"):Connect(function()
				changed(box.Text)
			end)
			return box
		end

		-- admin chat: a switch beside the title
		local chat: any
		local function paintChat()
			chat.label.Text = if Kit.private then "ADMIN CHAT: ON" else "ADMIN CHAT: OFF"
			chat.setFace(if Kit.private then "pink" else "grey")
		end
		chat = Ui.button({ parent = header, face = "grey", text = "ADMIN CHAT: OFF", size = UDim2.fromOffset(pick(190, 270), pick(40, 50)), position = UDim2.fromOffset(pick(160, 290), pick(2, 5)),
			textSize = pick(16, 24) }, function()
			Kit.setPrivate(not Kit.private)
		end)

		-- who ------------------------------------------------------------------------
		local people = kit.scroller({ Name = "People", Position = UDim2.fromOffset(pad, top), Size = UDim2.fromOffset(column, tall), Parent = window })
		Ui.make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, pick(5, 8)), Parent = people })
		Ui.make("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 10), PaddingBottom = UDim.new(0, 3), Parent = people })
		local marks: { [string]: (boolean) -> () } = {}
		local function choose(id: string)
			who = id
			for other, mark in marks do
				mark(other == id)
			end
		end
		local function person(order: number, id: string, name: string, about: string?, player: Player?, icon: string?)
			local high = pick(38, 52)
			local root = Ui.make("TextButton", { Name = "Who_" .. id, LayoutOrder = order, Size = UDim2.new(1, 0, 0, high), BackgroundTransparency = 1, AutoButtonColor = false, Text = "", Parent = people })
			local card, rim = Ui.card({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.card, Parent = root }, C.edge)
			local art = high - pick(10, 14)
			if player then
				local info = PlayerTag.of(player)
				local portrait, show = PlayerCard.portrait(card, art, "AvatarHeadShot")
				portrait.Position = UDim2.fromOffset(6, math.floor((high - art) / 2))
				show(info)
			else
				Icons.new(icon, art, card).Position = UDim2.fromOffset(6, math.floor((high - art) / 2))
			end
			local x = art + pick(12, 16)
			Ui.text({ Position = UDim2.fromOffset(x, if about then pick(3, 6) else 0), Size = UDim2.new(1, -x - 4, if about then 0.5 else 1, 0), TextSize = pick(13, 18), Text = name, TextWrapped = false,
				TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = LEFT, Parent = card })
			if about then
				Ui.text({ Position = UDim2.new(0, x, 0.54, 0), Size = UDim2.new(1, -x - 4, 0.36, 0), FontFace = Theme.Fonts.body, TextSize = pick(10, 13), TextColor3 = C.muted, Text = about,
					TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = LEFT, Parent = card })
			end
			marks[id] = function(on)
				rim(if on then C.gold else C.edge)
				card.BackgroundColor3 = if on then C.card:Lerp(C.gold, 0.25) else C.card
			end
			root.Activated:Connect(function()
				Ui.onPress()
				choose(id)
			end)
		end
		local function drawPeople(leaving: Player?)
			kit.clear(people)
			table.clear(marks)
			local me = Players.LocalPlayer
			person(1, "me", "Me", me.Name, me)
			person(2, "all", "Everyone", nil, nil, "friends")
			person(3, "others", "Everyone else", nil, nil, "friends")
			local others = {}
			for _, player in Players:GetPlayers() do
				if player ~= me and player ~= leaving then
					table.insert(others, player)
				end
			end
			table.sort(others, function(a, b)
				return string.lower(a.Name) < string.lower(b.Name)
			end)
			for i, player in others do
				person(3 + i, `#{player.UserId}`, player.DisplayName, "@" .. player.Name, player)
			end
			-- the picked player left: nobody is picked, so nothing lands on the wrong one
			if who and not marks[who] then
				who = nil
			elseif who then
				choose(who)
			end
		end

		-- what ---------------------------------------------------------------------------
		local right = Ui.clear({ Name = "Right", Position = UDim2.fromOffset(pad + column + gap, top), Size = UDim2.fromOffset(wide, tall), Parent = window })
		local list = kit.scroller({ Name = "Commands", Position = UDim2.fromOffset(0, tabsHigh + gap), Size = UDim2.fromOffset(wide, listHigh), Parent = right })
		Ui.make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, pick(5, 8)), Parent = list })
		Ui.make("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 12), PaddingBottom = UDim.new(0, 3), Parent = list })

		local result: TextLabel
		local function tell(text: string, color: Color3)
			result.Text, result.TextColor3 = text, color
			;(result.Parent :: ScrollingFrame).CanvasPosition = Vector2.zero
		end

		local runs: { [string]: any } = {} -- the RUN buttons, by command
		local sure: { name: string, line: string }? = nil -- the one the server asked about
		local function calm()
			if sure then
				local button = runs[sure.name]
				if button then
					button.label.Text = "RUN"
					button.setFace(FACES[tab])
				end
				sure = nil
			end
		end

		-- the line a row stands for, or what is still missing
		local function lineOf(command: any): (string?, string?)
			local values = typed[command.name] or {}
			local parts = { "/" .. command.name }
			if command.who then
				local name = string.match(values[0] or "", "^%s*(%S+)")
				if not name and not who then
					return nil, "Pick a player on the left first."
				end
				table.insert(parts, name or who)
			end
			for i, arg in command.args do
				local value = values[i] or ""
				if string.match(value, "^%s*$") then
					if arg.need then
						return nil, `{command.title}: {if arg.kind == "option" then "pick" else "type"} the {arg.name} first.`
					end
				else
					table.insert(parts, value)
				end
			end
			return table.concat(parts, " ")
		end

		-- choosing from a list: it lies over the commands
		local picker: Frame? = nil
		local function closePicker()
			if picker then
				picker:Destroy()
				picker = nil
			end
		end
		local function choice(arg: any, done: (any) -> ())
			closePicker()
			local over = Ui.box({ Name = "Picker", Position = UDim2.fromOffset(-6, -6), Size = UDim2.fromOffset(wide + 12, tabsHigh + gap + listHigh + 12), BackgroundColor3 = C.window, Active = true, ZIndex = 20, Parent = right }, 9)
			Ui.make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), Parent = over })
			picker = over
			local bar = pick(36, 46)
			local grid = kit.scroller({ Name = "Choices", Position = UDim2.fromOffset(0, bar + gap), Size = UDim2.new(1, 0, 1, -bar - gap), Parent = over })
			local across = if compact then 4 else 5
			Ui.make("UIGridLayout", { SortOrder = Enum.SortOrder.LayoutOrder, CellPadding = UDim2.fromOffset(6, 6), CellSize = UDim2.fromOffset(math.floor((wide - 14) / across) - 6, pick(34, 44)), Parent = grid })
			Ui.make("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingLeft = UDim.new(0, 3), Parent = grid })
			local function fill(filter: string)
				kit.clear(grid)
				local function add(order: number, id: string?, name: string, color: Color3)
					local button = Ui.make("TextButton", { Name = "Pick_" .. (id or "none"), LayoutOrder = order, BackgroundTransparency = 1, AutoButtonColor = false, Text = "", Parent = grid })
					local card = Ui.card({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = color:Lerp(C.window, 0.72), Parent = button }, color:Lerp(C.window, 0.25))
					Ui.text({ Position = UDim2.fromOffset(6, 0), Size = UDim2.new(1, -12, 1, 0), TextSize = pick(12, 16), TextColor3 = color:Lerp(C.text, 0.55), TextWrapped = false,
						TextTruncate = Enum.TextTruncate.AtEnd, Text = name, Parent = card })
					button.Activated:Connect(function()
						Ui.onPress()
						closePicker()
						done(if id then { id = id, name = name } else nil)
					end)
				end
				if not arg.need then
					add(0, nil, `No {arg.name}`, C.edge)
				end
				for i, option in arg.options do
					if string.find(string.lower(option.name), string.lower(filter), 1, true) then
						local trim = option.rarity and Rarity.Info[option.rarity].trim
						add(i, option.id, option.name, if trim then Color3.fromRGB(trim[1], trim[2], trim[3]) else C.blue)
					end
				end
			end
			field({ Name = "Find", Size = UDim2.new(1, -pick(110, 150), 0, bar), Parent = over }, "", `Find a {arg.name}...`, fill)
			Ui.button({ parent = over, face = "grey", text = "BACK", size = UDim2.fromOffset(pick(98, 136), bar), anchor = Vector2.new(1, 0), position = UDim2.fromScale(1, 0), textSize = pick(16, 24) }, closePicker)
			fill("")
			if not Anim.reduced() then
				Anim.slide(over, Vector2.new(0, 24))
			end
		end

		local function row(order: number, command: any)
			local high = pick(46, 62)
			local face = FACES[command.group]
			local card = Ui.card({ Name = "Row_" .. command.name, LayoutOrder = order, Size = UDim2.new(1, 0, 0, high), BackgroundColor3 = C.card, Parent = list }, Theme.Faces[face][1]:Lerp(C.window, 0.45))
			local art = high - pick(14, 18)
			Icons.new(command.icon, art, card).Position = UDim2.fromOffset(8, math.floor((high - art) / 2))
			local values = typed[command.name] or {}
			typed[command.name] = values

			local tallField = high - pick(12, 16)
			local at = pick(74, 104) -- from the right edge: RUN first, then the fields from the last to the first
			local run = Ui.button({ parent = card, face = face, text = "RUN", size = UDim2.fromOffset(pick(62, 88), tallField), anchor = Vector2.new(1, 0.5), position = UDim2.new(1, -8, 0.5, 0), textSize = pick(16, 24) }, function()
				local line, missing = lineOf(command)
				if not line then
					tell(missing :: string, C.orange)
					return
				end
				if sure and sure.line ~= line then
					calm()
				end
				Kit.send(line)
			end)
			runs[command.name] = run
			local function place(width: number): { [string]: any }
				local props = { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -at, 0.5, 0), Size = UDim2.fromOffset(width, tallField), Parent = card }
				at += width + 6
				return props
			end
			for i = #command.args, 1, -1 do
				local arg = command.args[i]
				if arg.kind == "option" then
					local room = if #command.args >= 3 then pick(92, 128) else pick(130, 176)
					local props = place(room)
					local button
					local function show()
						local id = values[i]
						local name = `{string.upper(arg.name)}{if arg.need then "" else "?"}`
						for _, option in arg.options do
							if option.id == id then
								name = option.name
							end
						end
						button.label.Text = name
						button.setFace(if id then "violet" else "grey")
					end
					button = Ui.button({ parent = card, face = "grey", text = "", size = props.Size, anchor = props.AnchorPoint, position = props.Position, textSize = pick(12, 16) }, function()
						choice(arg, function(option)
							values[i] = if option then option.id else nil
							show()
						end)
					end)
					button.root.Name = "Option_" .. arg.name
					button.label.TextTruncate = Enum.TextTruncate.AtEnd
					show()
				elseif arg.kind == "number" then
					local box
					if arg.picks and not compact and command.who ~= "account" then -- a ban has no room for them
						for p = #arg.picks, 1, -1 do
							local value = arg.picks[p]
							local props = place(50)
							Ui.button({ parent = card, face = "grey", text = short(value), size = props.Size, anchor = props.AnchorPoint, position = props.Position, textSize = 16 }, function()
								box.Text = tostring(value)
							end)
						end
					end
					local props = place(pick(84, 104))
					props.Name = "Number_" .. arg.name
					box = field(props, values[i] or "", if arg.default then `{arg.name} {arg.default}` else arg.name, function(text)
						values[i] = text
					end)
				else
					local props = place(pick(if command.who then 130 else 260, if command.who then 180 else 380))
					props.Name = "Text_" .. arg.name
					field(props, values[i] or "", arg.name, function(text)
						values[i] = text
					end)
				end
			end
			if command.who == "account" then
				-- somebody who is not here any more
				local props = place(pick(104, 150))
				props.Name = "Text_account"
				field(props, values[0] or "", "or a username", function(text)
					values[0] = text
				end)
			end
			local x = art + pick(16, 22)
			Ui.text({ Name = "Title", Position = UDim2.fromOffset(x, pick(5, 8)), Size = UDim2.new(1, -x - at, 0, pick(18, 24)), FontFace = Theme.Fonts.button, TextSize = pick(15, 22), TextColor3 = C.text, Text = command.title,
				TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = LEFT, Parent = card })
			Ui.text({ Name = "About", Position = UDim2.fromOffset(x, pick(23, 32)), Size = UDim2.new(1, -x - at, 0, pick(18, 24)), FontFace = Theme.Fonts.body, TextSize = pick(10, 13), TextColor3 = C.muted, Text = command.about,
				TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top, LineHeight = 0.9, Parent = card })
		end

		local tabs: { [string]: any } = {}
		local function show(id: string)
			calm()
			closePicker()
			tab = id
			table.clear(runs)
			kit.clear(list)
			list.CanvasPosition = Vector2.zero
			for name, button in tabs do
				button.setFace(if name == id then FACES[name] else "grey")
			end
			for i, command in Kit.commands do
				if command.group == id then
					row(i, command)
				end
			end
		end
		local each = (wide - 6 * (#Kit.groups - 1)) / math.max(1, #Kit.groups)
		for i, group in Kit.groups do
			tabs[group.id] = Ui.button({ parent = right, face = "grey", text = group.name, icon = if compact then nil else group.icon, together = true, size = UDim2.fromOffset(math.floor(each), tabsHigh),
				position = UDim2.fromOffset(math.floor((i - 1) * (each + 6)), 0), textSize = pick(15, 21) }, function()
				show(group.id)
			end)
			tabs[group.id].root.Name = "Tab_" .. group.id
		end

		-- typing one, and what the last one did
		local foot = Ui.clear({ Name = "Foot", Position = UDim2.fromOffset(0, tall - footHigh), Size = UDim2.fromOffset(wide, footHigh), Parent = right })
		local boxWide = math.floor(wide * 0.38)
		local command = field({ Name = "Line", Size = UDim2.fromOffset(boxWide, footHigh), Parent = foot }, "", if compact then "/ any command" else "Or type one: /coins all 5k", function() end)
		command.FocusLost:Connect(function(entered)
			if entered and string.find(command.Text, "%S") then
				Kit.send(command.Text)
				command.Text = ""
			end
		end)
		local plate = Pixel.box({ Position = UDim2.fromOffset(boxWide + gap, 0), Size = UDim2.fromOffset(wide - boxWide - gap, footHigh), Parent = foot }, C.dark, 3)
		local answer = kit.scroller({ Name = "Answer", Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -16, 1, -8), ZIndex = 3, Parent = plate })
		result = Ui.text({ Name = "Result", Size = UDim2.new(1, -8, 0, footHigh - 8), AutomaticSize = Enum.AutomaticSize.Y, FontFace = Theme.Fonts.body, TextSize = pick(12, 16), TextColor3 = C.muted, TextWrapped = true,
			TextXAlignment = LEFT, Text = "Pick who on the left, then press RUN.", ZIndex = 4, Parent = answer })

		local shown = Kit.last
		Kit.onChange = function()
			if not window.Parent then
				return
			end
			paintChat()
			local last = Kit.last
			if last == shown or not last then
				return
			end
			shown = last
			calm()
			tell(last.text, if last.confirm then C.gold elseif last.ok then C.green else C.red)
			if last.confirm then
				for name, button in runs do
					local found = nil
					for _, entry in Kit.commands do
						found = if entry.name == name then entry else found
					end
					if found and lineOf(found) == last.line then
						button.label.Text = "SURE?"
						button.setFace("red")
						local mine = { name = name, line = last.line }
						sure = mine
						task.delay(SURE, function()
							if sure == mine and window.Parent then
								calm()
							end
						end)
					end
				end
			end
		end

		drawPeople()
		show(tab)
		paintChat()
		local joins = {
			Players.PlayerAdded:Connect(function()
				drawPeople()
			end),
			Players.PlayerRemoving:Connect(function(player)
				drawPeople(player)
			end),
		}
		window.Destroying:Connect(function()
			for _, join in joins do
				join:Disconnect()
			end
		end)

		return {
			name = "admin",
			root = window,
			notices = kit.notices(compact, 0),
			draw = function(state: any)
				if state then
					Ui.setCoins(coins, state.coins)
				end
			end,
		}
	end
end
