-- The two page buttons in front of a collection cabinet (client/Collection puts them up): a glowing
-- chunky button each side, with neon pixel chevrons, that sinks and flashes when pressed. A click or tap
-- anywhere near one works, and in your own room a prompt on each answers R or a gamepad's Y.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PromptStyles = require(Shared:WaitForChild("PromptStyles"))

local Anim = require(script.Parent.Anim)
local Fx = require(script.Parent.Fx)
local Particles = require(script.Parent.Particles)
local Settings = require(script.Parent.Settings)

local CollectionArrows = {}

CollectionArrows.X = 11 -- studs each side of the cabinet's middle
local Y, Z = 0.92, 3.15 -- low enough to leave the bottom shelf's prices clear
local CLICK = 90 -- a click or a tap answers from across the room
local REACH = 14 -- both buttons answer from the middle of the cabinet
local PRESS = 0.3 -- seconds down and back up
local DEPTH = 0.42 -- studs the cap goes in

local GOLD = Color3.fromRGB(255, 196, 61)
local HOT = Color3.fromRGB(255, 240, 190)
local DARK = Color3.fromRGB(34, 22, 60)

type Button = {
	way: number,
	cap: { BasePart },
	rest: { CFrame },
	chevrons: { BasePart },
	rim: { BasePart },
	halo: BasePart,
	light: PointLight,
	prompt: ProximityPrompt?,
	pressed: number?, -- seconds since the last press
	hover: boolean,
}

export type Controls = { model: Model, buttons: { Button }, middle: CFrame, age: number }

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
	local click = Instance.new("ClickDetector")
	click.MaxActivationDistance = CLICK
	click.MouseClick:Connect(function()
		turn(way)
	end)
	click.Parent = hit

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
	local out: Button = { way = way, cap = cap, rest = rest, chevrons = chevrons, rim = rim, halo = halo,
		light = light, prompt = prompt, pressed = nil, hover = false }
	click.MouseHoverEnter:Connect(function()
		out.hover = true
	end)
	click.MouseHoverLeave:Connect(function()
		out.hover = false
	end)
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
		local lit = math.max(flash, if b.hover then 0.7 else 0)
		b.cap[1].Color = DARK:Lerp(GOLD, lit * 0.8) -- the face fills with gold under a press
		for _, cube in b.chevrons do
			cube.Color = GOLD:Lerp(HOT, math.max(lit, beat * 0.5))
		end
		for _, bar in b.rim do
			bar.Color = GOLD:Lerp(HOT, flash)
		end
		b.halo.Transparency = 0.66 - 0.18 * beat - 0.25 * flash - (if b.hover then 0.15 else 0)
		b.light.Brightness = 1 + 0.6 * beat + 2 * flash
	end
end

return CollectionArrows
