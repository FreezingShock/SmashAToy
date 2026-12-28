-- The book's showcase: one thing standing on a lit pedestal, turning slowly. Drag it to spin it,
-- tap it for a hop, and the arrows step through the set. Made once for each book window and told
-- what to show, so its buttons are never replaced.
local RunService = game:GetService("RunService")

local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local Icons = require(script.Parent.Icons)
local Pixel = require(script.Parent.Pixel)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local BookStage = {}

export type Show = {
	template: Model?, -- the thing's blocks, centred on the origin
	icon: string?, -- drawn flat when there is no model
	front: number, -- which way its face looks: -1 is -Z
	found: boolean,
	color: Color3,
	dark: Color3?, -- what it is tinted while not found
	scale: number?, -- how big it is beside a plain one, for the size cards
	room: number?, -- leaves space for this much bigger, so sizes can be compared
}

export type Stage = {
	root: Frame,
	show: (key: string, what: Show) -> (),
	steady: (color: Color3) -> (), -- the same thing as before, in a new color of pedestal
}

-- radians a second when nobody is touching it, and how long after a drag before it starts again
local SPIN, REST = 0.6, 2
local UNFOUND = Color3.fromRGB(92, 84, 134)
local START = math.rad(24)

function BookStage.new(parent: Instance, position: UDim2, width: number, height: number, onStep: ((number) -> ())?): Stage
	local root = Ui.clear({ Name = "Stage", Position = position, Size = UDim2.fromOffset(width, height), Parent = parent })
	-- a little under the stage's height, so a tall thing stops short of the frame above
	local side = math.min(height - 12, width - (if onStep then 56 else 8))
	local rays: any = nil
	if Art.ready("burst") then
		rays = Art.new("burst", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.45, 0),
			Size = UDim2.fromOffset(height + 20, height + 20), ImageTransparency = 0.55, ZIndex = 1, Parent = root })
	end
	-- two stepped plates under its feet
	local block = if height > 150 then 4 else 3
	local tall = block * 3
	local _, top = Pixel.box({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -tall),
		Size = UDim2.fromOffset(side * 0.66, tall), ZIndex = 2, Parent = root }, C.edge, block, Pixel.Corner)
	local _, base = Pixel.box({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromOffset(side * 0.84, tall), ZIndex = 2, Parent = root }, C.well, block, Pixel.Corner)
	local holder = Ui.clear({ Name = "Holder", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -block * 2),
		Size = UDim2.fromOffset(side, side), ZIndex = 3, Parent = root })
	local unknown = Ui.text({ Name = "Unknown", Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.heading,
		TextSize = math.floor(side * 0.4), TextColor3 = C.soft, Text = "?", Visible = false, ZIndex = 5, Parent = root })
	Theme.outline(unknown, nil, 0.08)

	local key: string? = nil
	local camera: Camera? = nil
	local distance, front = 10, 1
	local angle, restUntil = START, 0
	local dragFrom: number? = nil
	local moved = 0

	local function aim()
		if camera then
			local eye = Vector3.new(math.sin(angle), 0.36, front * math.cos(angle)).Unit * distance
			camera.CFrame = CFrame.lookAt(eye, Vector3.zero)
		end
	end

	local touch = Ui.make("TextButton", { Name = "Spin", Text = "", BackgroundTransparency = 1, AutoButtonColor = false,
		Selectable = false, Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = holder })
	local function pointer(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	touch.InputBegan:Connect(function(input: InputObject)
		if pointer(input) then
			dragFrom, moved = input.Position.X, 0
		end
	end)
	touch.InputChanged:Connect(function(input: InputObject)
		if dragFrom and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local step = input.Position.X - dragFrom
			dragFrom = input.Position.X
			moved += math.abs(step)
			angle -= step * 0.012 * front
			aim()
		end
	end)
	local function release()
		if dragFrom then
			dragFrom = nil
			restUntil = os.clock() + REST
		end
	end
	touch.InputEnded:Connect(function(input: InputObject)
		if pointer(input) then
			release()
		end
	end)
	touch.MouseLeave:Connect(release)
	touch.Activated:Connect(function()
		if moved < 8 then
			Ui.onPress()
			Anim.punch(holder, 1.22)
		end
	end)

	-- nothing to step through: no arrows
	for _, way in if onStep then { -1, 1 } else {} do
		local size = if height > 150 then 38 else 30
		local arrow = Ui.button({ parent = root, face = "violet", text = if way < 0 then "<" else ">", glow = false,
			size = UDim2.fromOffset(size, size), anchor = Vector2.new(if way < 0 then 0 else 1, 0.5),
			position = UDim2.new(if way < 0 then 0 else 1, 0, 0.5, 0), textSize = size - 12 }, function()
			(onStep :: (number) -> ())(way)
		end)
		arrow.root.Name = if way < 0 then "Before" else "After"
		arrow.root.ZIndex = 7
	end

	local spinning: RBXScriptConnection
	spinning = RunService.RenderStepped:Connect(function(dt: number)
		if not root.Parent then
			spinning:Disconnect()
			return
		end
		if not dragFrom and not Anim.reduced() and os.clock() >= restUntil then
			angle = (angle + dt * SPIN) % (math.pi * 2)
			aim()
		end
	end)
	root.Destroying:Connect(function()
		spinning:Disconnect()
	end)

	local function paint(color: Color3)
		top(color)
		base(color:Lerp(C.ink, 0.6))
		if rays then
			rays.ImageColor3 = color
		end
	end

	local function show(newKey: string, what: Show)
		paint(what.color)
		unknown.Visible = not what.found
		if newKey == key then
			return
		end
		key = newKey
		for _, child in holder:GetChildren() do
			if child ~= touch then
				child:Destroy()
			end
		end
		camera = nil
		angle, restUntil, front = START, 0, what.front
		if what.template then
			local frame = Instance.new("ViewportFrame")
			frame.Name = "Turning"
			frame.BackgroundTransparency = 1
			frame.Size = UDim2.fromScale(1, 1)
			frame.Ambient = Color3.fromRGB(175, 175, 190)
			frame.LightColor = Color3.fromRGB(255, 250, 240)
			frame.LightDirection = Vector3.new(-0.3, -1, -0.6 * front)
			frame.ImageColor3 = if what.found then Color3.new(1, 1, 1) else what.dark or UNFOUND
			local model = (what.template :: Model):Clone()
			model.Parent = frame
			-- far enough that the whole thing stays in the picture however it is turned, so a tall
			-- tool does not lose its top
			local reach = 1
			for _, child in model:GetChildren() do
				local piece = child :: BasePart
				reach = math.max(reach, piece.Position.Magnitude + piece.Size.Magnitude / 3)
			end
			distance = reach / math.sin(math.rad(10)) * (what.room or 1) / (what.scale or 1)
			local made = Instance.new("Camera")
			made.FieldOfView = 20
			made.Parent = frame
			frame.CurrentCamera = made
			camera = made
			aim()
			frame.Parent = holder
		elseif what.icon then
			local size = math.floor(side * 0.72)
			local picture = Icons.new(what.icon, size, holder)
			picture.Position = UDim2.new(0.5, -size / 2, 0.5, -size / 2)
			picture.ImageColor3 = if what.found then Color3.new(1, 1, 1) else what.dark or UNFOUND
		end
		Anim.punch(holder, 1.16)
	end

	return { root = root, show = show, steady = paint }
end

return BookStage
