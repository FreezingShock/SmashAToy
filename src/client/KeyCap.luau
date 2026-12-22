-- The one key on screen: a raised cap on a colored base that clicks down while its key is held
-- and springs back on release. Prompts, dialogue choices and the hotbar all use it.
--
--   local cap = KeyCap.new({ parent = row, text = "1", size = 30, accent = Theme.Faces.pink[3] })
--   cap.bind({ Enum.KeyCode.One })      -- follows the real key until the cap is destroyed
--   cap.press("mouse"); cap.release("mouse")   -- or drive it yourself
--   cap.tap()                           -- one quick click
local UserInputService = game:GetService("UserInputService")

local Anim = require(script.Parent.Anim)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local KeyCap = {}

local MIN_DOWN = 0.09 -- seconds, so even the quickest press is seen

-- "key" is a keyboard key, "pad" a round controller button, "touch" a wide tap button
export type Kind = "key" | "pad" | "touch"

export type KeyCap = {
	root: Frame,
	set: (text: string, kind: Kind?, accent: Color3?) -> (),
	press: (source: string?) -> (),
	release: (source: string?) -> (),
	tap: () -> (),
	isDown: () -> boolean,
	bind: (codes: { Enum.KeyCode }) -> (),
}

local PAD_COLORS: { [string]: Color3 } = {
	A = Color3.fromRGB(63, 185, 80),
	B = Color3.fromRGB(226, 59, 74),
	X = Color3.fromRGB(36, 133, 230),
	Y = Color3.fromRGB(226, 160, 20),
}

function KeyCap.new(
	props: {
		parent: Instance?,
		text: string,
		kind: Kind?,
		size: number?, -- height of the whole cap in pixels; wide names stretch the width
		position: UDim2?,
		anchor: Vector2?,
		order: number?,
		zIndex: number?,
		accent: Color3?, -- color of the sides, usually the dark shade of the button it belongs to
		onDown: ((down: boolean) -> ())?, -- for a button that presses in along with its key
	}
): KeyCap
	local height = props.size or 40
	local width = math.floor(height * 1.05)
	local depth = math.max(3, math.floor(height * 0.2)) -- how far it travels
	local z = props.zIndex or 1

	local root = Ui.clear({
		Name = "KeyCap",
		Size = UDim2.fromOffset(width, height),
		Position = props.position or UDim2.new(),
		AnchorPoint = props.anchor or Vector2.zero,
		LayoutOrder = props.order or 0,
		ZIndex = z,
		Parent = props.parent,
	})
	-- the sides: a darker block the top sits on
	local sides = Ui.box({
		Name = "Sides",
		Position = UDim2.fromOffset(0, depth),
		Size = UDim2.new(1, 0, 1, -depth),
		BackgroundColor3 = C.edge,
		ZIndex = z,
		Parent = root,
	}, math.floor(height / 4))
	Ui.border(sides, math.max(2, math.floor(height / 14)))
	local sidesCorner = sides:FindFirstChildOfClass("UICorner") :: UICorner

	-- the top, narrower than the sides so they show all round
	local top = Ui.box({
		Name = "Top",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 0),
		Size = UDim2.new(1, -4, 1, -depth - 2),
		BackgroundColor3 = C.text,
		ZIndex = z + 1,
		Parent = root,
	}, math.floor(height / 5))
	local topCorner = top:FindFirstChildOfClass("UICorner") :: UICorner
	local rim = Ui.border(top, 1, C.text) -- the lit edge of the cap
	local gradient = Theme.gradient(top, { C.text, C.text })
	local legend = Ui.text({
		Name = "Key",
		Size = UDim2.fromScale(1, 1),
		FontFace = Theme.Fonts.button,
		TextColor3 = C.ink,
		TextWrapped = false,
		ZIndex = z + 2,
		Parent = top,
	})

	local kind: Kind, text = "key", ""
	local accent: Color3? = nil
	local sources: { [string]: boolean } = {}
	local downAt = 0
	local shownDown = false

	local function show(down: boolean)
		if down == shownDown then
			return
		end
		shownDown = down
		if props.onDown then
			props.onDown(down)
		end
		local goal = { Position = UDim2.new(0.5, 0, 0, if down then depth - 1 else 0) }
		if Anim.reduced() then
			-- still shows that the key is down, without the travel
			top.Position = goal.Position
		elseif down then
			Anim.tween(top, Anim.Time.press, goal)
		else
			Anim.tween(top, Anim.Time.release, goal, Enum.EasingStyle.Back)
		end
	end

	local function set(newText: string, newKind: Kind?, newAccent: Color3?)
		local wanted: Kind = newKind or "key"
		sides.BackgroundColor3 = newAccent or accent or C.edge
		accent = newAccent or accent
		if newText == text and wanted == kind then
			return
		end
		text, kind = newText, wanted
		legend.Text = newText
		local long = #newText > 1
		legend.TextSize = math.max(8, math.floor(height * (if long then 0.34 else 0.58)))
		local wide = if wanted == "pad" then height else math.floor(height * 1.05)
		if long then
			wide = math.max(wide, math.floor(#newText * legend.TextSize * 0.6 + height * 0.45))
		end
		root.Size = UDim2.fromOffset(wide, height)
		local round = wanted == "pad"
		sidesCorner.CornerRadius = if round then UDim.new(0.5, 0) else UDim.new(0, math.floor(height / 4))
		topCorner.CornerRadius = if round then UDim.new(0.5, 0) else UDim.new(0, math.floor(height / 5))
		local color = if wanted == "pad" then PAD_COLORS[newText] else nil
		legend.TextColor3 = if color then C.text else C.ink
		gradient.Color = if color then ColorSequence.new(color, color) else ColorSequence.new(C.neon, C.soft)
		rim.Color = if color then color else C.text
	end

	local function press(source: string?)
		if not next(sources) then
			downAt = os.clock()
		end
		sources[source or "call"] = true
		show(true)
	end

	local function release(source: string?)
		sources[source or "call"] = nil
		if next(sources) then
			return
		end
		local left = MIN_DOWN - (os.clock() - downAt)
		if left <= 0 then
			show(false)
		else
			task.delay(left, function()
				if not next(sources) then
					show(false)
				end
			end)
		end
	end

	local function bind(codes: { Enum.KeyCode })
		local began = UserInputService.InputBegan:Connect(function(input)
			-- not while typing in chat or a name box
			if table.find(codes, input.KeyCode) and not UserInputService:GetFocusedTextBox() then
				press(input.KeyCode.Name)
			end
		end)
		local ended = UserInputService.InputEnded:Connect(function(input)
			if table.find(codes, input.KeyCode) then
				release(input.KeyCode.Name)
			end
		end)
		root.Destroying:Connect(function()
			began:Disconnect()
			ended:Disconnect()
		end)
	end

	set(props.text, props.kind, props.accent)
	return {
		root = root,
		set = set,
		press = press,
		release = release,
		tap = function()
			-- a key already held stays down
			if not next(sources) then
				press("tap")
				release("tap")
			end
		end,
		isDown = function()
			return shownDown
		end,
		bind = bind,
	}
end

return KeyCap
