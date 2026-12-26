-- Which key or button does what, the same everywhere, and how the screen says so. A new screen takes its
-- key from `Controls.Actions` and never writes "Click to skip" in loose words:
--
--   Controls.badge(button, "back", { press = close })          -- a key cap on a button, and the key works it
--   local hint = Controls.hint(layer, { position = ... })      -- the plate of help along the bottom
--   hint.set({ { "skip", "skip to the prize" } })              -- [F] skip to the prize
--   hint.set(function(device) return if device == "touch" then "Tap to let go" else { { "action", "let go" } } end)
--
-- The device follows whatever was used last: keys and mouse, a gamepad (round colored caps) or touch
-- (no caps on buttons; a hint's cap says TAP).
local UserInputService = game:GetService("UserInputService")

local KeyCap = require(script.Parent.KeyCap)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Controls = {}

export type Device = "key" | "pad" | "touch"
export type Action = { key: string?, pad: string?, codes: { Enum.KeyCode } }

Controls.Actions = {
	-- the one main thing: grab, drop, fire, hurry a scene on, continue, collect
	action = { key = "SPACE", pad = "A", codes = { Enum.KeyCode.Space, Enum.KeyCode.ButtonA } },
	-- all the way to the prize
	skip = { key = "F", pad = "B", codes = { Enum.KeyCode.F, Enum.KeyCode.ButtonB } },
	-- shut a window, leave a machine
	back = { key = "X", pad = "B", codes = { Enum.KeyCode.X, Enum.KeyCode.ButtonB } },
	-- the second thing: the worker chute's fan
	use = { key = "E", pad = "X", codes = { Enum.KeyCode.E, Enum.KeyCode.ButtonX } },
	left = { key = "A", pad = "LB", codes = { Enum.KeyCode.A, Enum.KeyCode.Left, Enum.KeyCode.ButtonL1 } },
	right = { key = "D", pad = "RB", codes = { Enum.KeyCode.D, Enum.KeyCode.Right, Enum.KeyCode.ButtonR1 } },
} :: { [string]: Action }

-- the menu tray's letters (Windows.Buttons). ODDS is not F: a late press to skip would open it
Controls.Menu = { shop = "P", upgrades = "U", odds = "C", book = "K", workers = "J", items = "B", rewards = "G", home = "H" }

-- every keyboard key worth knowing, as HOW TO PLAY lists them. A new shortcut gets its row here.
Controls.Shortcuts = {
	{ "WASD", "Walk" }, { "SHIFT", "Sprint" }, { "CLICK", "Swing" }, { "1-0", "Weapons" },
	{ "SPACE", "Go" }, { "F", "Skip" }, { "E", "Use" }, { "X", "Close" }, { "/", "Chat" }, { "N", "News" },
	{ Controls.Menu.shop, "Shop" }, { Controls.Menu.upgrades, "Upgrades" }, { Controls.Menu.odds, "Odds" },
	{ Controls.Menu.book, "Book" }, { Controls.Menu.workers, "Workers" }, { Controls.Menu.items, "Items" },
	{ Controls.Menu.rewards, "Rewards" }, { Controls.Menu.home, "Home" }, { "V", "Road" },
}

local function deviceOf(input: any): Device?
	if not input then
		return nil
	end
	local name: string = input.Name
	if string.find(name, "Gamepad") then
		return "pad"
	elseif name == "Touch" then
		return "touch"
	elseif name == "Keyboard" or string.find(name, "Mouse") then
		return "key"
	end
	return nil
end

function Controls.device(): Device
	local ok, last = pcall(function()
		return UserInputService:GetLastInputType()
	end)
	return deviceOf(if ok then last else nil)
		or (if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "touch" else "key")
end

-- calls `changed` now and each time the player takes up another device, until `root` is destroyed
function Controls.watch(root: Instance, changed: (Device) -> ())
	local device = Controls.device()
	changed(device)
	local link = UserInputService.LastInputTypeChanged:Connect(function(input)
		local now = deviceOf(input)
		if now and now ~= device then
			device = now
			changed(now)
		end
	end)
	root.Destroying:Connect(function()
		link:Disconnect()
	end)
end

-- badges -----------------------------------------------------------------------------------------------

type Listener = { codes: { Enum.KeyCode }, button: GuiObject, press: () -> () }
local listening: { Listener } = {}
local hearing = false

local function shown(object: Instance): boolean
	local at: Instance? = object
	while at and at ~= game do
		if at:IsA("GuiObject") and not at.Visible then
			return false
		elseif at:IsA("ScreenGui") and at.Enabled == false then
			return false
		end
		at = at.Parent
	end
	return at == game
end

-- a key goes to the newest button on screen that wants it, so the box on top answers, not the one under it
local function hear()
	if hearing then
		return
	end
	hearing = true
	UserInputService.InputBegan:Connect(function(input)
		if UserInputService:GetFocusedTextBox() then
			return
		end
		for i = #listening, 1, -1 do
			local one = listening[i]
			-- a gamepad presses the selected button by itself, and its B shuts windows in Hud
			if table.find(one.codes, input.KeyCode) and not string.find(input.KeyCode.Name, "Button") and shown(one.button)
				and (one.button :: any).Interactable ~= false then
				Ui.onPress()
				one.press()
				return
			end
		end
	end)
end

local CORNERS = {
	topLeft = Vector2.new(0, 0),
	topRight = Vector2.new(1, 0),
	bottomLeft = Vector2.new(0, 1),
}

-- A key cap hanging on a corner of a button. It shows for keys and, where there is a controller button, for
-- a gamepad. With `press`, the keyboard key works the button too; without it the screen already listens.
function Controls.badge(button: Ui.Button, what: string | Action,
	opts: { press: (() -> ())?, corner: string?, inset: Vector2?, scale: number?, size: number? }?)
	local action: Action = if type(what) == "string" then Controls.Actions[what] else what
	local options = opts or {}
	local corner = CORNERS[options.corner or "topLeft"]
	local inset = options.inset or Vector2.new(6, 3) -- the cap's middle, in from that corner
	local holder = Ui.clear({ Name = "Badge_Key", AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(corner.X, if corner.X == 0 then inset.X else -inset.X, corner.Y, if corner.Y == 0 then inset.Y else -inset.Y),
		Size = UDim2.fromOffset(0, 0), ZIndex = 20, Parent = button.body })
	local cap = KeyCap.new({ parent = holder, text = action.key or action.pad or "", size = options.size or 34,
		anchor = Vector2.new(0.5, 0.5), zIndex = 20, accent = Theme.Faces.violet[3], plain = true })
	if options.scale then
		Ui.make("UIScale", { Scale = options.scale, Parent = cap.root })
	end
	cap.bind(action.codes)
	Controls.watch(holder, function(device)
		local text = if device == "pad" then action.pad elseif device == "key" then action.key else nil
		holder.Visible = text ~= nil
		if text then
			cap.set(text, device)
		end
	end)
	if options.press then
		hear()
		local one = { codes = action.codes, button = button.root :: GuiObject, press = options.press }
		table.insert(listening, one)
		button.root.Destroying:Connect(function()
			local at = table.find(listening, one)
			if at then
				table.remove(listening, at)
			end
		end)
	end
end

-- the plate of help -------------------------------------------------------------------------------------

-- one piece: words alone, or an action's cap and what it does
export type Part = string | { string }
export type Parts = string | { Part } | ((Device) -> (string | { Part }))

export type Hint = { root: Frame, set: (Parts?) -> () }

function Controls.hint(parent: Instance, props: { compact: boolean?, position: UDim2?, anchor: Vector2?, zIndex: number? }): Hint
	local compact = props.compact == true
	local height, size = if compact then 40 else 54, if compact then 16 else 24
	local z = props.zIndex or 4
	local root = Ui.clear({ Name = "Tip", AnchorPoint = props.anchor or Vector2.new(0.5, 1),
		Position = props.position or UDim2.new(0.5, 0, 1, if compact then -10 else -24),
		Size = UDim2.fromOffset(0, height), ZIndex = z, Visible = false, Parent = parent })
	local plate = Ui.card({ Name = "Plate", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.window, Parent = root }, C.violet)
	plate.ZIndex = 1
	local current: Parts? = nil
	local row: Frame? = nil

	local function draw(device: Device)
		if row then
			row:Destroy()
			row = nil
		end
		local parts: any = current
		if type(parts) == "function" then
			parts = parts(device)
		end
		if type(parts) == "string" then
			parts = { parts }
		end
		root.Visible = parts ~= nil and parts[1] ~= nil and parts[1] ~= ""
		if not root.Visible then
			return
		end
		local line = Ui.clear({ Name = "Hug", Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 2, Parent = root })
		row = line
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, if compact then 6 else 10), Parent = line })
		Ui.make("UIPadding", { PaddingLeft = UDim.new(0, if compact then 12 else 20), PaddingRight = UDim.new(0, if compact then 12 else 20), Parent = line })
		local order = 0
		local function words(text: string)
			order += 1
			local label = Ui.text({ Name = "Text", Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X,
				FontFace = Theme.Fonts.button, TextSize = size, TextWrapped = false, TextColor3 = C.cream, Text = text,
				LayoutOrder = order, ZIndex = 2, Parent = line })
			Theme.outline(label, nil, 0.12)
		end
		for i, part in parts do
			if type(part) == "string" then
				words(part)
				continue
			end
			local action = Controls.Actions[part[1]]
			local text = if device == "pad" then action.pad elseif device == "touch" then "TAP" else action.key
			if i > 1 then
				-- a little more air between one key's words and the next key
				order += 1
				Ui.clear({ Size = UDim2.fromOffset(if compact then 4 else 10, 1), LayoutOrder = order, Parent = line })
			end
			order += 1
			local cap = KeyCap.new({ parent = line, text = text or "", kind = device, size = 34, order = order, zIndex = 2,
				accent = Theme.Faces.lime[1] })
			cap.bind(action.codes)
			words(part[2])
		end
		Ui.hug(root, line, height)
	end

	Controls.watch(root, draw)
	return {
		root = root,
		set = function(parts: Parts?)
			current = parts
			draw(Controls.device())
		end,
	}
end

return Controls
