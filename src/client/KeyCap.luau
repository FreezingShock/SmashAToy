-- The one key on screen: a blocky keycap (dark dished top with a lit colored rim, standing on a colored skirt) that
-- clicks down while its key is held and springs back on release. Prompts, dialogue choices and the hotbar all use it.
--
--   local cap = KeyCap.new({ parent = row, text = "1", size = 30, accent = Theme.Faces.pink[3] })
--   cap.bind({ Enum.KeyCode.One })      -- follows the real key until the cap is destroyed
--   cap.press("mouse"); cap.release("mouse")   -- or drive it yourself
--   cap.tap()                           -- one quick click
local UserInputService = game:GetService("UserInputService")

local Device = require(script.Parent.Device)
local Anim = require(script.Parent.Anim)
local Pixel = require(script.Parent.Pixel)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local KeyCap = {}

local MIN_DOWN = 0.09 -- seconds, so even the quickest press is seen
local MIN_HEIGHT = 34 -- pixels; any smaller and the legend cannot be read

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
		plain: boolean?, -- no outline round the letter: many caps at once would pass Roblox's limit on strokes
		onDown: ((down: boolean) -> ())?, -- for a button that presses in along with its key
	}
): KeyCap
	local height = math.max(props.size or 40, MIN_HEIGHT)
	local width = height
	local depth = math.max(3, math.floor(height * 0.18)) -- how far it travels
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
	local block = math.max(2, math.floor(height / 16)) -- one "pixel" of the drawing

	-- the sides: the skirt the top sits on, in the accent color with a darker foot
	local sides = Ui.clear({
		Name = "Sides",
		Position = UDim2.fromOffset(0, depth),
		Size = UDim2.new(1, 0, 1, -depth),
		ZIndex = z,
		Parent = root,
	})
	Pixel.box({ Size = UDim2.fromScale(1, 1), ZIndex = z, Parent = sides }, C.ink, block)
	local _, footColor = Pixel.box({
		Position = UDim2.fromOffset(block, block),
		Size = UDim2.new(1, -2 * block, 1, -2 * block),
		ZIndex = z,
		Parent = sides,
	}, C.edge, block)
	local _, skirtColor = Pixel.box({
		Position = UDim2.fromOffset(block, block),
		Size = UDim2.new(1, -2 * block, 1, -3 * block),
		ZIndex = z,
		Parent = sides,
	}, C.edge, block)

	-- the top: outline, rim, a shine along the back edge and the dished middle
	local top = Ui.clear({
		Name = "Top",
		Size = UDim2.new(1, 0, 1, -depth),
		ZIndex = z + 1,
		Parent = root,
	})
	Pixel.box({ Size = UDim2.fromScale(1, 1), ZIndex = z + 1, Parent = top }, C.ink, block)
	local _, rimColor = Pixel.box({
		Position = UDim2.fromOffset(block, block),
		Size = UDim2.new(1, -2 * block, 1, -2 * block),
		ZIndex = z + 1,
		Parent = top,
	}, C.edge, block)
	local shine = Ui.box({
		Position = UDim2.fromOffset(block * 3, block),
		Size = UDim2.new(1, -6 * block, 0, block),
		BackgroundColor3 = C.text,
		BackgroundTransparency = 0.35,
		ZIndex = z + 1,
		Parent = top,
	})
	local _, dishColor = Pixel.box({
		Position = UDim2.fromOffset(block * 2, block * 2),
		Size = UDim2.new(1, -4 * block, 1, -4 * block),
		ZIndex = z + 1,
		Parent = top,
	}, C.card, block)
	local legend = Ui.text({
		Name = "Key",
		Size = UDim2.fromScale(1, 1),
		FontFace = Theme.Fonts.name, -- round and plain: the button font turns to mush this small
		TextColor3 = C.text,
		TextWrapped = false,
		ZIndex = z + 2,
		Parent = top,
	})
	if not props.plain then
		Theme.outline(legend, nil, 0.08)
	end

	local round = false -- a controller button keeps its own color
	local function paint(color: Color3)
		skirtColor(color:Lerp(C.ink, 0.3))
		footColor(color:Lerp(C.ink, 0.6))
		if not round then
			rimColor(color:Lerp(C.text, 0.15))
		end
	end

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
		local goal = { Position = UDim2.fromOffset(0, if down then depth - 1 else 0) }
		if Anim.reduced() then
			-- still shows that the key is down, without the travel
			top.Position = goal.Position
		elseif down then
			Anim.tween(top, Anim.Time.press, goal)
		else
			Anim.tween(top, Anim.Time.release, goal, Enum.EasingStyle.Back)
		end
	end

	-- a keyboard key is never drawn for somebody playing by touch, whoever made the cap
	local function dress()
		local on = kind ~= "key" or Device.current() ~= "touch"
		sides.Visible, top.Visible = on, on
	end

	local function set(newText: string, newKind: Kind?, newAccent: Color3?)
		local wanted: Kind = newKind or "key"
		accent = newAccent or accent
		paint(accent or C.edge)
		if newText == text and wanted == kind then
			dress()
			return
		end
		text, kind = newText, wanted
		legend.Text = newText
		local long = #newText > 1
		legend.TextSize = math.floor(height * (if long then 0.48 else 0.62))
		local wide = if wanted == "pad" then height else math.floor(height * 1.05)
		if long then
			wide = math.max(wide, math.floor(#newText * legend.TextSize * 0.55 + height * 0.45))
		end
		root.Size = UDim2.fromOffset(wide, height)
		-- controller buttons are round and colored like the pad's own
		local color = if wanted == "pad" then PAD_COLORS[newText] else nil
		round = color ~= nil
		if color then
			rimColor(color:Lerp(C.text, 0.35))
		else
			paint(accent or C.edge)
		end
		dishColor(color or C.card)
		dress()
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
	Device.watch(root, dress)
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
