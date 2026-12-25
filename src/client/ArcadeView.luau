-- The picture in the ARCADE part of UPGRADES: a part of the player's own Arcade at a stage, seen from inside the
-- room, with the floor and the walls around it as they are now. A new stage spreads over it the way it will over
-- the room itself. It stands in for the podium (UpgradeStage) and is told the same things.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Motion = require(Shared:WaitForChild("ArcadeMotion"))
local Stages = require(Shared:WaitForChild("ArcadeStages"))

local Anim = require(script.Parent.Anim)
local ArcadeShow = require(script.Parent.ArcadeShow)
local Fx = require(script.Parent.Fx)
local Particles = require(script.Parent.Particles)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

local ArcadeView = {}

export type Picture = { area: string, stage: number }

local V = Vector3.new
-- where the camera stands and looks, how wide it sees, the two corners of what is in the picture, and which parts
-- of the Arcade are drawn around it
type View = { from: Vector3, to: Vector3, wide: number, low: Vector3, high: Vector3, with: { string }? }
local ROOM = { "floor", "walls" }
local VIEWS: { [string]: View } = {
	floor = { from = V(-4, 17, 44), to = V(-14, 0, 12), wide = 62, low = V(-46, -1, -30), high = V(24, 0.7, 47) },
	walls = { from = V(-6, 12, -14), to = V(-32, 11, -48), wide = 62, low = V(-50, 0, -50), high = V(6, 25, 8), with = { "floor" } },
	roof = { from = V(4, 5, 30), to = V(-3, 24, 0), wide = 64, low = V(-46, 16, -40), high = V(46, 27, 44) },
	beams = { from = V(-14, 9, -14), to = V(-44, 12.5, -44), wide = 60, low = V(-50, 0, -50), high = V(-8, 26, -8), with = ROOM },
	signs = { from = V(-24, 12, 21), to = V(-24, 16, 47), wide = 52, low = V(-48, 5, 38), high = V(-1, 25, 50), with = { "walls" } },
	decor = { from = V(-13, 14, 22), to = V(-32, 0.5, 9), wide = 58, low = V(-46, -1, -8), high = V(-10, 1.4, 31), with = { "floor" } },
	sell = { from = V(16, 10, 16), to = V(38, 8.5, 38), wide = 56, low = V(18, -1, 18), high = V(50, 25, 50), with = ROOM },
	smash = { from = V(19, 17, 29), to = V(0, 1.5, 0), wide = 58, low = V(-24, -1, -24), high = V(24, 14, 24), with = { "floor" } },
	bench = { from = V(-22, 10, 23), to = V(-29, 5, 46), wide = 54, low = V(-48, -1, 32), high = V(-10, 25, 50), with = ROOM },
	collection = { from = V(12, 13, 20), to = V(47, 9, -1), wide = 66, low = V(28, -1, -30), high = V(50, 25, 30), with = { "floor" } },
	workers = { from = V(-4, 11, -19), to = V(-14, 5, -46), wide = 62, low = V(-46, -1, -50), high = V(24, 25, -28), with = ROOM },
}
local WORDS = { signs = "WORKBENCH" } -- a picture cannot show what is written on a sign, so it is laid over it
local GROW, ACROSS = 0.36, 0.75 -- seconds a part takes to turn, and the light to cross the picture

-- everything in a picture; `kept` is how much of it is not the part itself
function ArcadeView.bits(picture: Picture): ({ ArcadeShow.Bit }, number)
	local view = VIEWS[picture.area]
	local all = {}
	for _, area in view.with or {} do
		for _, bit in ArcadeShow.bits(area, nil, view.low, view.high) do
			table.insert(all, bit)
		end
	end
	local kept = #all
	for _, bit in ArcadeShow.bits(picture.area, picture.stage, view.low, view.high) do
		table.insert(all, bit)
	end
	return all, kept
end

local function build(bit: ArcadeShow.Bit): BasePart
	local part: BasePart
	if bit.shape == "Wedge" then
		part = Instance.new("WedgePart")
	elseif bit.shape == "CornerWedge" then
		part = Instance.new("CornerWedgePart")
	else
		local plain = Instance.new("Part")
		if bit.shape then
			plain.Shape = (Enum.PartType :: any)[bit.shape]
		end
		part = plain
	end
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Color, part.Material, part.Transparency, part.Reflectance = bit.color, (Enum.Material :: any)[bit.material], bit.clear, bit.shine
	part.Size, part.CFrame = bit.size, bit.at
	return part
end

function ArcadeView.new(parent: Instance, props: { position: UDim2, size: UDim2 }): any
	local root = Ui.make("TextButton", { Name = "Stage", Position = props.position, Size = props.size, BackgroundColor3 = Theme.Colors.dark,
		AutoButtonColor = false, Text = "", ClipsDescendants = true, Parent = parent })
	Ui.round(9, root)
	local inset, filled = UDim2.fromOffset(4, 4), UDim2.new(1, -8, 1, -8)
	local view = Ui.make("ViewportFrame", { Name = "View", Position = inset, Size = filled, BackgroundColor3 = Color3.fromRGB(16, 12, 36), BackgroundTransparency = 0,
		Ambient = Color3.fromRGB(176, 170, 200), LightColor = Color3.fromRGB(255, 246, 232), LightDirection = V(-0.4, -1, -0.5), Parent = root })
	local camera = Ui.make("Camera", { Parent = view })
	view.CurrentCamera = camera
	local plate = Ui.make("Frame", { Name = "Plate", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.755, 0.14), BackgroundColor3 = Theme.Colors.dark, BorderSizePixel = 0, Visible = false, ZIndex = 2, Parent = root })
	local words = Ui.text({ Name = "Words", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.479), Size = UDim2.fromScale(0.62, 0.08), FontFace = Theme.Fonts.sign,
		TextScaled = true, TextWrapped = false, Text = "", ZIndex = 3, Parent = root })
	-- dark behind the name above and the ladder below
	for _, one in { { 0, 0.24, 90 }, { 1, 0.18, 270 } } do
		local shade = Ui.box({ Name = "Shade", AnchorPoint = Vector2.new(0, one[1]), Position = if one[1] == 0 then inset else UDim2.new(0, 4, 1, -4), Size = UDim2.new(1, -8, one[2], 0),
			BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 4, Parent = root })
		local fade = Theme.gradient(shade, { Theme.Colors.dark, Theme.Colors.dark }, one[3])
		fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	end

	local world: Folder? = nil
	local spec = VIEWS.floor
	-- a new stage on its way over the picture
	type Turn = { old: Folder?, start: number, list: { { part: BasePart, size: Vector3, at: number, going: boolean, step: number } } }
	local turning: Turn? = nil
	local shown = 0

	local function aim(now: number)
		local size = view.AbsoluteSize
		local aspect = if size.Y > 0 then size.X / size.Y else 0.7
		local half = math.tan(math.rad(spec.wide / 2))
		camera.FieldOfView = math.clamp(math.deg(2 * math.atan(half / math.min(aspect, 1.4))), 30, 84)
		-- the picture is as wide as its frame, so the sign in it is a share of the width
		local wide = math.min(aspect, 1.4)
		local tall, middle = 0.2 * wide, UDim2.fromScale(0.5, 0.5 - 0.03 * wide)
		plate.Size, plate.Position = UDim2.fromScale(0.72 * wide / aspect, tall), middle
		words.Size, words.Position = UDim2.fromScale(0.62 * wide / aspect, tall * 0.6), middle
		local turn = if Anim.reduced() then 0 else math.sin(now * 0.5) * (if words.Text ~= "" then 0 else 0.05)
		local away = CFrame.new(spec.to) * CFrame.Angles(0, turn, 0) * (spec.from - spec.to)
		camera.CFrame = CFrame.lookAt(away, spec.to)
	end

	local function finish()
		local turn = turning
		if turn then
			turning = nil
			for _, one in turn.list do
				if one.going then
					one.part:Destroy()
				else
					one.part.Size = one.size
				end
			end
			if turn.old then
				turn.old:Destroy()
			end
		end
	end

	local function fill(picture: Picture): (Folder, { BasePart })
		local folder = Ui.make("Folder", { Name = "Picture" })
		local bits, kept = ArcadeView.bits(picture)
		local own = {}
		for i, bit in bits do
			local part = build(bit)
			part.Name = if i > kept then "Own" else "Around"
			part.Parent = folder
			if i > kept then
				table.insert(own, part)
			end
		end
		spec = VIEWS[picture.area]
		words.Text = WORDS[picture.area] or ""
		plate.Visible = words.Text ~= ""
		words.TextColor3 = Color3.new(1, 1, 1)
		shown = picture.stage
		return folder, own
	end

	local function show(picture: Picture)
		finish()
		if world then
			world:Destroy()
		end
		world = fill(picture)
		aim(os.clock());
		(world :: Folder).Parent = view
	end

	local function evolve(picture: Picture)
		finish()
		local color = Color3.fromHex(Stages.Glow[picture.stage])
		local old = world
		if Anim.reduced() or not old then
			show(picture)
		else
			local folder, own = fill(picture)
			local list = {}
			-- from the bottom of the picture up and out
			local from, far = Vector3.new(spec.to.X, spec.low.Y, spec.to.Z), 1
			local function add(part: BasePart, going: boolean)
				local reach = Motion.reach(from, part.Position, part.Size)
				far = math.max(far, reach)
				table.insert(list, { part = part, size = part.Size, at = reach, going = going, step = -1 })
				if not going then
					part.Size = part.Size * 0.04
				end
			end
			for _, part in (old :: Folder):GetChildren() do
				if part.Name == "Own" then
					add(part :: BasePart, true)
				else
					part:Destroy() -- the new picture has the same around it
				end
			end
			for _, part in own do
				add(part, false)
			end
			for _, one in list do
				one.at = one.at / far * ACROSS
			end
			folder.Parent = view
			world = folder
			turning = { old = old, start = os.clock(), list = list }
			Fx.play("up_swirl", 1.15)
		end
		Fx.play("up_built", 0.9 + 0.06 * picture.stage)
		Particles.screen("tierup", root, UDim2.fromScale(0.5, 0.5), { color = color, scale = 0.8 + 0.12 * picture.stage } :: any)
		if picture.stage >= 3 then
			Particles.screen("confetti", root, UDim2.fromScale(0.5, 0.35), { color = color } :: any)
		end
	end

	local stepping = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		aim(now)
		local turn = turning
		if not turn then
			return
		end
		local left = false
		for _, one in turn.list do
			local u = (now - turn.start - one.at) / GROW
			local step = math.clamp(math.floor(u * 7), -1, 7)
			if step ~= one.step then
				one.step = step
				one.part.Size = one.size * (if one.going then math.max(0.02, 1 - step / 4) else Motion.grow(step / 7))
			end
			left = left or step < 7
		end
		if not left then
			finish()
		end
	end)
	root.Destroying:Connect(function()
		stepping:Disconnect()
	end)
	root.Activated:Connect(finish)
	aim(os.clock())
	return {
		root = root,
		show = show,
		evolve = evolve,
		level = function(picture: Picture?)
			if picture and picture.stage ~= shown then
				evolve(picture)
			end
		end,
		turn = show,
		celebrate = evolve,
		playing = function()
			return turning ~= nil
		end,
		skip = finish,
	}
end

return ArcadeView
