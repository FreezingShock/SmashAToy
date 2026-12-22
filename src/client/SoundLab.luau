-- TEMPORARY, Studio only: the sound picker. L or the SOUNDS tab opens and shuts it. It lists every sound
-- in Shared/Sounds.luau; pressing a version plays it and the game uses it from then on.
-- The choices are saved with the Studio player and printed to Output, and the box at the bottom holds
-- them as text to copy or paste. Taking it out: docs/reference/sounds.md.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Sounds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sounds"))

local Anim = require(script.Parent.Anim)
local Fx = require(script.Parent.Fx)
local Panels = require(script.Parent.Panels)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local SoundLab = {}

local VERSIONS = { "old", "A", "B", "C", "D" }
local FACES = { old = "grey", A = "cyan", B = "yellow", C = "orange", D = "pink" }
local GAP = 0.45 -- seconds of quiet between sounds in PLAY ALL

local picks: { [string]: string } = {}
local loaded = false
local tab = 1
local gui: ScreenGui? = nil
local window: Frame? = nil
local send: (string, any?) -> () = function() end
local playing = 0 -- goes up to stop a PLAY ALL that is running
local refresh: () -> () = function() end

local function choose(chosen: { [string]: string })
	for id, version in chosen do
		picks[id] = version
		Fx.pick(id, version)
	end
	send("soundPicks", chosen)
	refresh()
end

-- waits a moment for a file that is still loading; false if it never came
local function hear(sound: Sounds.Sound): boolean
	local deadline = os.clock() + 1.5
	while not Fx.ready(sound.id) and os.clock() < deadline do
		task.wait(0.05)
	end
	Fx.play(sound.id)
	return Fx.ready(sound.id)
end

local function count(): (number, number)
	local done, all = 0, 0
	for _, group in Sounds.Groups do
		for _, sound in group.list do
			all += 1
			done += if picks[sound.id] then 1 else 0
		end
	end
	return done, all
end

local function build(parent: Instance, compact: boolean)
	local root, header = Panels.frame(parent, compact, C.blue, "SOUNDS", if compact then 180 else 300)
	root.Name = "SoundLab"
	window = root
	local pad, top = if compact then 16 else 28, if compact then 62 else 96
	local cell, gap = if compact then 62 else 92, if compact then 5 else 8
	local across = #VERSIONS * (cell + gap)
	local rowHeight = if compact then 40 else 56
	local close = if compact then 44 else 58
	Ui.button({ parent = header, face = "red", text = "X", size = UDim2.fromOffset(close, close), anchor = Vector2.new(1, 0),
		position = UDim2.fromScale(1, 0), textSize = if compact then 24 else 32 }, SoundLab.toggle)
	local status = Ui.text({ Name = "Status", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -close - 18, 0, 0),
		Size = UDim2.new(0, if compact then 420 else 560, 1, 0), FontFace = Theme.Fonts.name, TextSize = if compact then 15 else 22,
		TextColor3 = C.soft, TextXAlignment = Enum.TextXAlignment.Right, Parent = header })

	-- groups down the left
	local side = if compact then 150 else 210
	local tabHeight = if compact then 28 else 48
	local tabs: { Ui.Button } = {}
	local draw: () -> ()
	for i, group in Sounds.Groups do
		tabs[i] = Ui.button({ parent = root, face = "grey", text = group.name, glow = false, size = UDim2.fromOffset(side, tabHeight),
			position = UDim2.fromOffset(pad, top + (i - 1) * (tabHeight + (if compact then 3 else 8))), textSize = if compact then 13 else 19 }, function()
			tab = i
			playing += 1
			draw()
		end)
		tabs[i].root.Name = "Tab_" .. group.id
	end

	-- the column heads choose that version for the whole group
	local left = pad + side + 14
	local foot = if compact then 36 else 48
	Ui.text({ Position = UDim2.fromOffset(left + 12, top), Size = UDim2.new(1, -left - pad - across - 24, 0, foot), FontFace = Theme.Fonts.body,
		TextSize = if compact then 12 else 17, TextColor3 = C.soft, Text = "Top buttons set the whole group",
		TextXAlignment = Enum.TextXAlignment.Left, Parent = root })
	for i, version in VERSIONS do
		local name = if version == "old" then "NOW" else Sounds.StyleNames[version]
		local head = Ui.button({ parent = root, face = FACES[version], text = name, glow = false, size = UDim2.fromOffset(cell, foot - 6),
			position = UDim2.new(1, -pad - 18 - across + (i - 1) * (cell + gap), 0, top), textSize = if compact then 12 else 18 }, function()
			local chosen = {}
			for _, sound in Sounds.Groups[tab].list do
				chosen[sound.id] = version
			end
			choose(chosen)
		end)
		head.root.Name = "All_" .. version
	end

	local list = Panels.scroller({ Name = "List", Position = UDim2.fromOffset(left, top + foot),
		Size = UDim2.new(1, -left - pad, 1, -top - foot * 2 - pad), Parent = root })
	Ui.make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })

	-- the choices as text
	local code = Ui.make("TextBox", { Name = "Code", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, left + 8, 1, -pad),
		Size = UDim2.new(1, -left - pad - (if compact then 150 else 210), 0, foot - 8), BackgroundColor3 = C.well, BorderSizePixel = 0,
		FontFace = Theme.Fonts.body, TextSize = if compact then 11 else 15, TextColor3 = C.cream, PlaceholderText = "Your picks show here. Copy them, or paste some in.",
		PlaceholderColor3 = C.muted, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, ClipsDescendants = true, Text = "", Parent = root })
	Ui.make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = code })
	code.Focused:Connect(function()
		code.SelectionStart, code.CursorPosition = 1, #code.Text + 1
	end)
	code.FocusLost:Connect(function()
		local pasted = Sounds.decode(code.Text)
		if next(pasted) and Sounds.encode(pasted) ~= Sounds.encode(picks) then
			choose(pasted)
		else
			refresh()
		end
	end)

	type Row = { sound: Sounds.Sound, rim: (Color3) -> (), buttons: { [string]: Ui.Button }, frame: Frame }
	local rows: { Row } = {}
	local all: Ui.Button

	local function listen(row: Row)
		row.rim(C.gold)
		if not hear(row.sound) and status.Parent then
			status.TextColor3 = C.red
			status.Text = "New files not found. Run tools/studio/sounds.sh, then restart Studio"
		end
	end

	refresh = function()
		local done, total = count()
		status.TextColor3 = C.soft
		status.Text = `{done} of {total} picked`
		code.Text = Sounds.encode(picks)
		for _, row in rows do
			local chosen = picks[row.sound.id]
			row.rim(if chosen then C.green else C.edge)
			for version, button in row.buttons do
				button.setFace(if chosen == version then "lime" else "grey")
			end
		end
	end

	draw = function()
		for i, button in tabs do
			button.setFace(if i == tab then "cyan" else "grey")
		end
		Panels.clear(list)
		table.clear(rows)
		list.CanvasPosition = Vector2.zero
		all.label.Text = "PLAY ALL"
		for i, sound in Sounds.Groups[tab].list do
			local frame, rim = Ui.card({ Name = "Sound_" .. sound.id, Size = UDim2.new(1, -4, 0, rowHeight), LayoutOrder = i, Parent = list }, C.edge)
			local about = if #sound.old == 0 then `{sound.about}. Silent now` else sound.about
			local room = UDim2.new(1, -across - 22, 0, if compact then 18 else 26)
			Ui.text({ Position = UDim2.fromOffset(12, if about == "" then (if compact then 10 else 14) else (if compact then 3 else 5)), Size = room, FontFace = Theme.Fonts.name,
				TextSize = if compact then 14 else 21, TextColor3 = C.cream, Text = sound.name, TextWrapped = false,
				TextXAlignment = Enum.TextXAlignment.Left, Parent = frame })
			Ui.text({ Position = UDim2.fromOffset(12, if compact then 20 else 29), Size = room, FontFace = Theme.Fonts.body,
				TextSize = if compact then 10 else 14, TextColor3 = C.soft, Text = about, TextWrapped = false,
				TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left, Parent = frame })
			local row: Row = { sound = sound, rim = rim, buttons = {}, frame = frame }
			for j, version in VERSIONS do
				local button = Ui.button({ parent = frame, face = "grey", text = if version == "old" then "NOW" else version, glow = false,
					size = UDim2.fromOffset(cell, rowHeight - 16), anchor = Vector2.new(0, 0.5),
					position = UDim2.new(1, -across + (j - 1) * (cell + gap), 0.5, 0), textSize = if compact then 14 else 20 }, function()
					playing += 1
					all.label.Text = "PLAY ALL"
					choose({ [sound.id] = version })
					Anim.punch(row.buttons[version].body, 1.15)
					listen(row)
				end)
				button.root.Name = `Pick_{sound.id}_{version}`
				row.buttons[version] = button
			end
			table.insert(rows, row)
		end
		refresh()
	end

	-- the whole group in order, each as it is picked now
	all = Ui.button({ parent = root, face = "lime", text = "PLAY ALL", glow = false, size = UDim2.fromOffset(if compact then 126 else 180, foot - 6),
		anchor = Vector2.new(1, 1), position = UDim2.new(1, -pad, 1, -pad), textSize = if compact then 16 else 23 }, function()
		playing += 1
		if all.label.Text == "STOP" then
			all.label.Text = "PLAY ALL"
			return
		end
		all.label.Text = "STOP"
		local run = playing
		task.spawn(function()
			for i, row in table.clone(rows) do
				if run ~= playing or window ~= root then
					return
				end
				list.CanvasPosition = Vector2.new(0, math.max(0, (i - 3) * (rowHeight + 6)))
				refresh()
				listen(row)
				task.wait(GAP + (if row.sound.once or string.find(row.sound.id, "boom") then 1 else 0.3))
			end
			if run == playing and window == root then
				all.label.Text = "PLAY ALL"
				refresh()
			end
		end)
	end)
	all.root.Name = "PlayAll"
	draw()
end

function SoundLab.showing(): boolean
	return window ~= nil
end

function SoundLab.toggle()
	if not gui then
		return
	end
	playing += 1
	if window then
		window:Destroy()
		window = nil
		refresh = function() end
		if next(picks) then
			print("[Sounds] " .. Sounds.encode(picks))
		end
		return
	end
	local size = Workspace.CurrentCamera.ViewportSize
	local compact = size.Y < 500
	local factor = if compact then math.min(size.X / 844, size.Y / 390) else math.min(size.X / 1280, size.Y / 720)
	factor = math.clamp(factor, 0.5, 1.6);
	(gui :: any).Page.Scale.Scale = factor;
	(gui :: any).Page.Size = UDim2.fromScale(1 / factor, 1 / factor)
	build((gui :: any).Page, compact)
end

-- the choices saved with the player, from the first state the server sends
function SoundLab.load(settings: { [string]: number }?)
	if loaded or not gui or not settings then
		return
	end
	loaded = true
	for _, group in Sounds.Groups do
		for _, sound in group.list do
			local saved = settings["snd_" .. sound.id]
			local version = if saved == 0 then "old" else Sounds.Styles[saved]
			if version and not picks[sound.id] then
				picks[sound.id] = version
				Fx.pick(sound.id, version)
			end
		end
	end
	refresh()
end

function SoundLab.init(sender: (string, any?) -> ())
	if not RunService:IsStudio() then
		return
	end
	send = sender
	picks = table.clone(Sounds.Picks)
	local screen = Ui.make("ScreenGui", { Name = "SoundLab", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 50,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = Players.LocalPlayer:WaitForChild("PlayerGui") })
	local page = Ui.clear({ Name = "Page", Size = UDim2.fromScale(1, 1), Parent = screen })
	Ui.make("UIScale", { Name = "Scale", Parent = page })
	gui = screen
	local open = Ui.button({ parent = screen, face = "cyan", text = "SOUNDS (L)", glow = false, size = UDim2.fromOffset(120, 30),
		anchor = Vector2.new(0, 1), position = UDim2.new(0, 8, 1, -8), textSize = 15 }, SoundLab.toggle)
	open.root.Name = "OpenSounds"
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.L then
			SoundLab.toggle()
		end
	end)
end

return SoundLab
