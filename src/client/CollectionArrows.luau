-- The two page buttons in front of a collection cabinet (client/Collection puts them up): a glowing
-- chunky button each side, with neon pixel chevrons, that sinks and flashes when pressed. A click or tap
-- anywhere near one works, and in your own room a prompt on each answers a key or a pad button.
-- Clicks and taps are read here: a ClickDetector hears nothing while a tool is held, which is
-- nearly always. client/Weapons asks `taken` so that a press on a button does not also swing.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PromptStyles = require(Shared:WaitForChild("PromptStyles"))

local Anim = require(script.Parent.Anim)
local Fx = require(script.Parent.Fx)
local Particles = require(script.Parent.Particles)
local Settings = require(script.Parent.Settings)

local CollectionArrows = {}

CollectionArrows.X = 11 -- studs each side of the cabinet's middle
local Y, Z = 0.92, 3.15 -- low enough to leave the bottom shelf's prices clear
local CLICK = 160 -- studs from the camera that a click or a tap still reaches
local TAP_SLIDE = 20 -- pixels a finger may move and still be a tap, not a camera drag
local TAP_TIME = 0.6
local CLAIM = 0.4 -- seconds after a press on a button that the tool still leaves it alone
local REACH = 14 -- both buttons answer from the middle of the cabinet
local PRESS = 0.3 -- seconds down and back up
local DEPTH = 0.42 -- studs the cap goes in

local GOLD = Color3.fromRGB(255, 196, 61)
local HOT = Color3.fromRGB(255, 240, 190)
local DARK = Color3.fromRGB(34, 22, 60)

type Button = {
	way: number,
	hit: BasePart,
	turn: (way: number) -> (),
	cap: { BasePart },
	rest: { CFrame },
	chevrons: { BasePart },
	rim: { BasePart },
	halo: BasePart,
	light: PointLight,
	prompt: ProximityPrompt?,
	pressed: number?, -- seconds since the last press
}

export type Controls = { model: Model, buttons: { Button }, middle: CFrame, age: number }

local live: { [Controls]: true } = {}
local claimed = -math.huge
local finger: { input: InputObject, at: Vector3, when: number, button: Button }? = nil

-- how far along the ray the box of `part` is first met, nil if it is missed
local function meets(part: BasePart, ray: Ray): number?
	local o, d = part.CFrame:PointToObjectSpace(ray.Origin), part.CFrame:VectorToObjectSpace(ray.Direction.Unit)
	local half = part.Size / 2
	local enter, leave = 0, CLICK
	for _, axis in { "X", "Y", "Z" } do
		local from, along, edge = (o :: any)[axis], (d :: any)[axis], (half :: any)[axis]
		if math.abs(along) < 1e-6 then
			if math.abs(from) > edge then
				return nil
			end
		else
			local a, b = (-edge - from) / along, (edge - from) / along
			enter, leave = math.max(enter, math.min(a, b)), math.min(leave, math.max(a, b))
		end
	end
	return if enter <= leave then enter else nil
end

-- something you can see stands between the eye and the button: a big toy on the pad, say
local function covered(ray: Ray, far: number, arrows: Model): boolean
	local skip: { Instance } = { arrows }
	local character = Players.LocalPlayer.Character
	if character then
		table.insert(skip, character)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	for _ = 1, 8 do
		params.FilterDescendantsInstances = skip
		local found = Workspace:Raycast(ray.Origin, ray.Direction.Unit * far, params)
		if not found then
			return false
		end
		local part = found.Instance :: BasePart
		if part.Transparency < 0.9 then
			return true
		end
		table.insert(skip, part) -- unseen parts are no cover
	end
	return false
end

local function under(ray: Ray): Button?
	local best: Button?, near = nil, math.huge
	for controls in live do
		if not controls.model.Parent then
			live[controls] = nil
			continue
		end
		-- only from in front of the cabinet
		if controls.middle:PointToObjectSpace(ray.Origin).Z <= Z then
			continue
		end
		for _, b in controls.buttons do
			local far = meets(b.hit, ray)
			if far and far < near and not covered(ray, far, controls.model) then
				best, near = b, far
			end
		end
	end
	return best
end

local function onScreen(at: Vector3): Button?
	local camera = Workspace.CurrentCamera
	return camera and under(camera:ScreenPointToRay(at.X, at.Y)) or nil
end

local function pointed(): Button?
	local kind = UserInputService:GetLastInputType()
	local camera = Workspace.CurrentCamera
	if not camera or (kind ~= Enum.UserInputType.MouseMovement and kind ~= Enum.UserInputType.MouseButton1) then
		return nil
	end
	local at = UserInputService:GetMouseLocation()
	return under(camera:ViewportPointToRay(at.X, at.Y))
end

-- true when the click or tap going on now is for a page button, so a held tool stays still
function CollectionArrows.taken(): boolean
	return finger ~= nil or os.clock() - claimed < CLAIM or pointed() ~= nil
end

local listening = false
local function listen()
	if listening then
		return
	end
	listening = true
	UserInputService.InputBegan:Connect(function(input: InputObject, used: boolean)
		local kind = input.UserInputType
		if used or (kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch) then
			return
		end
		local b = onScreen(input.Position)
		if not b then
			return
		end
		claimed = os.clock()
		if kind == Enum.UserInputType.Touch then
			finger = { input = input, at = input.Position, when = os.clock(), button = b }
		else
			b.turn(b.way)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		local tap = finger
		if not tap or tap.input ~= input then
			return
		end
		finger = nil
		claimed = os.clock()
		if os.clock() - tap.when <= TAP_TIME and (input.Position - tap.at).Magnitude <= TAP_SLIDE
			and onScreen(input.Position) == tap.button then
			tap.button.turn(tap.button.way)
		end
	end)
end

local function block(parent: Instance, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Part
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.Size, part.CFrame, part.Color = size, cframe, color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Parent = parent
	return part
end

local function button(model: Model, middle: CFrame, way: number, mine: boolean, turn: (way: number) -> ()): Button
	local at = middle * CFrame.new(way * CollectionArrows.X, Y, Z)
	local name = if way < 0 then "Back" else "Next"
	-- two soft sheets of light behind, the outer one fainter
	local halo = block(model, Vector3.new(7.4, 2.2, 0.08), at * CFrame.new(0, 0, -0.45), GOLD, Enum.Material.Neon)
	halo.Transparency = 0.6
	local outer = block(model, Vector3.new(8.4, 2.5, 0.06), at * CFrame.new(0, 0, -0.55), GOLD, Enum.Material.Neon)
	outer.Name, outer.Transparency = "Glow", 0.86
	block(model, Vector3.new(6.6, 1.82, 0.6), at * CFrame.new(0, 0, -0.1), DARK)
	local rim = {}
	for _, side in { -1, 1 } do
		table.insert(rim, block(model, Vector3.new(6.8, 0.2, 0.2), at * CFrame.new(0, side * 0.92, 0.24), GOLD, Enum.Material.Neon))
		table.insert(rim, block(model, Vector3.new(0.2, 1.64, 0.2), at * CFrame.new(side * 3.3, 0, 0.24), GOLD, Enum.Material.Neon))
	end
	local cap = { block(model, Vector3.new(6, 1.5, 0.5), at * CFrame.new(0, 0, 0.4), DARK) }
	cap[1].Name = name .. "Cap"
	local chevrons = {}
	for _, shift in { -1, 0.9 } do -- two, pointing the way
		for step = -2, 2 do
			local cube = block(model, Vector3.new(0.62, 0.26, 0.14),
				at * CFrame.new(shift + way * (0.5 - math.abs(step) * 0.42), step * 0.25, 0.71), GOLD, Enum.Material.Neon)
			table.insert(cap, cube)
			table.insert(chevrons, cube)
		end
	end
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = GOLD, 9, 1
	light.Parent = cap[1]

	-- a tap target well past the edges of the button
	local hit = block(model, Vector3.new(8.6, 3.6, 1.3), at * CFrame.new(0, 0.4, 0.35), GOLD)
	hit.Name, hit.Transparency, hit.CanQuery = name, 1, true
	local prompt: ProximityPrompt? = nil
	if mine then
		local made = Instance.new("ProximityPrompt")
		made.Name = "CollectionPage"
		made.ActionText = if way < 0 then "Back a page" else "Next page"
		made.ObjectText = "Collection"
		made.HoldDuration = 0
		made.MaxActivationDistance = REACH
		made.RequiresLineOfSight = false
		made.Style = Enum.ProximityPromptStyle.Custom
		-- the toys keep E, and the hotbar has Q, the bumpers and the d-pad's sides
		made.KeyboardKeyCode = if way < 0 then Enum.KeyCode.T else Enum.KeyCode.R
		made.GamepadKeyCode = if way < 0 then Enum.KeyCode.DPadUp else Enum.KeyCode.ButtonY
		made.Enabled = false
		made:SetAttribute("PromptStyle", "collection")
		made.Triggered:Connect(function()
			turn(way)
		end)
		made.Parent = hit
		made:AddTag(PromptStyles.Tag)
		prompt = made
	end

	local rest = {}
	for i, part in cap do
		rest[i] = part.CFrame
	end
	local out: Button = { way = way, hit = hit, turn = turn, cap = cap, rest = rest, chevrons = chevrons, rim = rim, halo = halo,
		light = light, prompt = prompt, pressed = nil }
	return out
end

function CollectionArrows.new(parent: Instance, middle: CFrame, mine: boolean, turn: (way: number) -> ()): Controls
	local model = Instance.new("Model")
	model.Name = "Arrows"
	local controls: Controls = { model = model, buttons = {}, middle = middle, age = 0 }
	for _, way in { -1, 1 } do
		table.insert(controls.buttons, button(model, middle, way, mine, turn))
	end
	model.Parent = parent
	live[controls] = true
	listen()
	return controls
end

-- the button for `way` goes down, clicks and throws sparks
function CollectionArrows.press(controls: Controls, way: number)
	for _, b in controls.buttons do
		if b.way == way then
			b.pressed = 0
			Fx.play("button")
			Fx.play("card_in")
			Particles.play("grab", b.cap[1].Position, { color = GOLD, scale = 1.3 })
		end
	end
end

-- `at` is the player in the cabinet's frame, nil when they are not in front of it
function CollectionArrows.update(controls: Controls, dt: number, at: Vector3?)
	controls.age += dt
	local still, calm = Anim.reduced(), Settings.on("calm")
	local hovered = pointed()
	for _, b in controls.buttons do
		if b.prompt then
			b.prompt.Enabled = at ~= nil and math.abs(at.X - b.way * CollectionArrows.X) < 13
		end
		local down, flash = 0, 0
		if b.pressed then
			b.pressed += dt
			local t = b.pressed / PRESS
			if t >= 1 then
				b.pressed = nil
			else
				down = if t < 0.3 then t / 0.3 else 1 - (t - 0.3) / 0.7
				flash = if calm then 0 else 1 - t
			end
		end
		-- at rest the chevrons lean the way they point, again and again, and the glow breathes
		local beat = if still or calm then 0 else (math.sin(controls.age * 4) + 1) / 2
		local lean = controls.middle:VectorToWorldSpace(Vector3.new(b.way * beat * 0.22, 0, 0))
		local back = controls.middle:VectorToWorldSpace(Vector3.new(0, 0, -down * DEPTH))
		for i, part in b.cap do
			part.CFrame = b.rest[i] + back + (if i > 1 then lean else Vector3.zero)
		end
		local lit = math.max(flash, if hovered == b then 0.7 else 0)
		b.cap[1].Color = DARK:Lerp(GOLD, lit * 0.8) -- the face fills with gold under a press
		for _, cube in b.chevrons do
			cube.Color = GOLD:Lerp(HOT, math.max(lit, beat * 0.5))
		end
		for _, bar in b.rim do
			bar.Color = GOLD:Lerp(HOT, flash)
		end
		b.halo.Transparency = 0.66 - 0.18 * beat - 0.25 * flash - (if hovered == b then 0.15 else 0)
		b.light.Brightness = 1 + 0.6 * beat + 2 * flash
	end
end

return CollectionArrows
