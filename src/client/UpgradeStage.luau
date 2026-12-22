-- The podium in the middle of UPGRADES: the chosen thing in 3D, and what happens to it when it is
-- upgraded. A new level sends a ripple of cubes up it. A new tier takes it apart, spells the tier
-- and builds it again in its new look, with the claw machine's own animation (Shared/ClawMorph).
-- A click ends either one early. The server has already done the upgrade.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClawMorph = require(Shared:WaitForChild("ClawMorph"))
local Tiers = require(Shared:WaitForChild("Tiers"))
local UpgradeShow = require(Shared:WaitForChild("UpgradeShow"))

local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local Fx = require(script.Parent.Fx)
local Pace = require(script.Parent.Pace)
local Particles = require(script.Parent.Particles)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

local UpgradeStage = {}

local CUBES, PHONE_CUBES, LIGHT_CUBES = 220, 130, 90
local LIGHT_STEP = 1 / 30 -- seconds between drawings on a slow device
local TICK_GAP = 0.07 -- seconds between the clicks of cubes landing
local INK = Color3.fromRGB(14, 10, 34)

type Parts = { UpgradeShow.Part }
type Playing = {
	kind: "ripple" | "shift", started: number, seconds: number, tier: number, glow: Color3,
	chunks: { ClawMorph.Chunk }?, plan: ClawMorph.Plan?, grand: number,
	landed: { [number]: boolean }, fresh: number, lastTick: number, cues: { { at: number, run: () -> () } }, lastDraw: number,
}
export type Stage = {
	root: GuiObject,
	show: (parts: Parts, tier: number) -> (), -- swaps what stands there, at once
	level: (parts: Parts, tier: number) -> (),
	evolve: (parts: Parts, tier: number, word: string, grand: number) -> (),
	playing: () -> boolean,
	skip: () -> (),
}

local function rgb(color: { number }): Color3
	return Color3.fromRGB(color[1], color[2], color[3])
end

function UpgradeStage.new(parent: Instance, props: { position: UDim2, size: UDim2 }): Stage
	local root = Ui.make("TextButton", { Name = "Stage", Position = props.position, Size = props.size, BackgroundColor3 = Theme.Colors.dark,
		AutoButtonColor = false, Text = "", ClipsDescendants = true, Parent = parent })
	Ui.round(9, root)
	local backdrop: GuiObject? = nil
	if Art.ready("stage") then
		backdrop = Art.new("stage", { Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Crop, ImageTransparency = 0.35, Parent = root })
	end
	-- light in the tier's color, from the podium up
	local wash = Ui.box({ Name = "Wash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), Parent = root })
	local washColor = Theme.gradient(wash, { Color3.new(), Color3.new() }, 90)
	washColor.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.6) })

	local view = Ui.make("ViewportFrame", { Name = "View", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(150, 145, 175), LightColor = Color3.fromRGB(255, 248, 236), LightDirection = Vector3.new(-0.5, -1, -0.8),
		Parent = root })
	local world = Ui.make("WorldModel", { Parent = view })
	local camera = Ui.make("Camera", { FieldOfView = UpgradeShow.Fov, Parent = view })
	view.CurrentCamera = camera

	local function piece(folder: Instance, neon: boolean): Part
		local part = Instance.new("Part")
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Parent = folder
		return part
	end

	-- the podium
	local function disc(wide: number, tall: number, top: number, color: Color3, neon: boolean): Part
		local part = piece(world, neon)
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(tall, wide, wide)
		part.Color = color
		part.CFrame = CFrame.new(0, top - tall / 2, UpgradeShow.Middle.Z) * CFrame.Angles(0, 0, math.rad(90))
		return part
	end
	disc(15, 0.8, UpgradeShow.Floor, Color3.fromRGB(66, 54, 118), false)
	local ring = disc(15.6, 0.3, UpgradeShow.Floor - 0.35, Color3.new(1, 1, 1), true)
	disc(16.8, 1, UpgradeShow.Floor - 0.8, Color3.fromRGB(38, 30, 78), false)

	local modelFolder = Ui.make("Model", { Name = "Thing", Parent = world })
	local cubeFolder = Ui.make("Model", { Name = "Cubes" }) -- in the world only while something plays
	local cubes: { Part } = {}
	local extras: { Part } = {}
	local current: Parts = {}
	local playing: Playing? = nil
	local began = os.clock()

	local function light(tier: number)
		local glow = rgb(Tiers.get(tier).glow)
		ring.Color = glow
		washColor.Color = ColorSequence.new(glow)
	end

	local function stand(parts: Parts)
		current = parts
		modelFolder:ClearAllChildren()
		for _, spec in parts do
			if (spec.transparency or 0) >= 1 then
				continue
			end
			local part = piece(modelFolder, spec.material == "Neon")
			if spec.material ~= "Neon" then
				part.Material = (Enum.Material :: any)[spec.material]
			end
			if spec.shape then
				part.Shape = (Enum.PartType :: any)[spec.shape]
			end
			part.Transparency = spec.transparency or 0
			part.Size = Vector3.new(spec.size[1], spec.size[2], spec.size[3])
			part.Color = rgb(spec.color)
			part.CFrame = spec.cf
		end
	end

	local function finish()
		if playing then
			playing = nil
			modelFolder.Parent = world
			cubeFolder.Parent = nil
		end
	end

	local function limit(): number
		return if Pace.light() then LIGHT_CUBES elseif UserInputService.TouchEnabled then PHONE_CUBES else CUBES
	end

	local function begin(new: Playing)
		playing = new
		modelFolder.Parent = nil
		cubeFolder.Parent = world
		for _, list in { cubes, extras } do
			for _, part in list do
				part.Transparency = 1
			end
		end
	end

	local function sparks(name: string, x: number, y: number, tier: number, scale: number)
		local look = Tiers.get(tier)
		Particles.screen(name, root, UDim2.fromScale(x, y), { color = rgb(look.glow), accent = rgb(look.trim), scale = scale } :: any)
	end

	local function draw(p: Playing, seconds: number)
		local parts, frames = {}, {}
		local function put(list: { Part }, i: number, cf: CFrame?, size: Vector3?, color: Color3?, transparency: number, neon: boolean)
			local part = list[i]
			if not part then
				part = piece(cubeFolder, neon)
				list[i] = part
			end
			if not cf then
				part.Transparency = 1
				return
			end
			local material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
			if part.Material ~= material then
				part.Material = material
			end
			part.Transparency = transparency
			part.Size, part.Color = size :: Vector3, color :: Color3
			table.insert(parts, part)
			table.insert(frames, cf)
		end
		if p.chunks then
			for i, chunk in p.chunks do
				local cf, size, color = UpgradeShow.ripple(chunk, seconds, p.glow)
				put(cubes, i, cf, size, color, 0, false)
			end
		elseif p.plan then
			local t = UpgradeShow.warp(p.plan.times, p.grand, seconds)
			for i, cube in p.plan.cubes do
				local cf, size, color = ClawMorph.pose(p.plan, cube, t)
				if not cf and cube.to and t >= cube.lands then -- there is no real machine under these: they stay
					cf, size, color = cube.to.cf, cube.to.size, cube.to.color
					if not p.landed[i] then
						p.landed[i] = true
						p.fresh += 1
					end
				elseif not cf and t < cube.appears then
					cf, size, color = cube.from.cf, cube.from.size, cube.from.color
				end
				put(cubes, i, cf, size, color, 0, cube.letter ~= nil)
			end
			for i, extra in ClawMorph.extras(p.plan, p.grand, t) do
				put(extras, i, if extra.transparency < 1 then extra.cf else nil, extra.size, if extra.dark then INK else p.glow, extra.transparency, not extra.dark)
			end
		end
		if #parts > 0 then
			world:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end

	local function aim(now: number)
		local size = view.AbsoluteSize
		local aspect = if size.Y > 0 then size.X / size.Y else 0.7
		local eye, look = UpgradeShow.view(now - began, aspect, Anim.reduced())
		local shot, fov = CFrame.lookAt(eye, look), UpgradeShow.Fov
		local p = playing
		if p and p.plan and not Anim.reduced() then
			local seconds = now - p.started
			local far, at = ClawMorph.view(p.plan, p.grand, UpgradeShow.warp(p.plan.times, p.grand, seconds), aspect)
			local f = math.clamp(math.min(seconds, p.seconds - seconds) / 0.45, 0, 1)
			f = f * f * (3 - 2 * f)
			shot = shot:Lerp(CFrame.lookAt(far, at), f)
			fov += (ClawMorph.Fov - fov) * f
		end
		camera.CFrame, camera.FieldOfView = shot, fov
	end

	local function update()
		local now = os.clock()
		local p = playing
		if p then
			local seconds = now - p.started
			while p.cues[1] and seconds >= p.cues[1].at do
				table.remove(p.cues, 1).run()
			end
			if seconds >= p.seconds then
				finish()
			elseif not Pace.light() or now - p.lastDraw >= LIGHT_STEP then
				p.lastDraw = now
				draw(p, seconds)
				if p.fresh > 0 and now - p.lastTick > TICK_GAP then
					p.lastTick, p.fresh = now, 0
					Fx.play("up_cubes", 1 + seconds / p.seconds)
				end
			end
		end
		aim(now)
	end
	local stepping = RunService.RenderStepped:Connect(update)
	root.Destroying:Connect(function()
		stepping:Disconnect()
		cubeFolder:Destroy()
		modelFolder:Destroy()
	end)

	local function playFrom(kind: any, seconds: number, tier: number): Playing
		return { kind = kind, started = os.clock(), seconds = seconds, tier = tier, glow = rgb(Tiers.get(tier).glow), grand = 1,
			landed = {}, fresh = 0, lastTick = 0, cues = {}, lastDraw = 0 }
	end

	local function show(parts: Parts, tier: number)
		finish()
		light(tier)
		stand(parts)
	end

	local function level(parts: Parts, tier: number)
		finish()
		light(tier)
		stand(parts)
		sparks("upgrade", 0.5, 0.5, tier, 1)
		if Anim.reduced() then
			return
		end
		local new = playFrom("ripple", UpgradeShow.Ripple, tier)
		new.chunks = ClawMorph.chunks(parts, limit())
		begin(new)
		draw(new, 0)
	end

	local function evolve(parts: Parts, tier: number, word: string, grand: number)
		local from = current
		finish()
		light(tier)
		stand(parts)
		local function cheer()
			sparks("tierup", 0.5, 0.45, tier, 0.8 + 0.25 * grand)
			for i = 1, grand do
				sparks("confetti", if i % 2 == 0 then 0.2 else 0.8, 0.3, tier, 1)
			end
		end
		if Anim.reduced() or #from == 0 then
			Fx.play("up_built", 1)
			cheer()
			return
		end
		local look = Tiers.get(tier)
		local plan = ClawMorph.plan(from, parts, grand, word, rgb(look.glow), limit(), math.random)
		local times = plan.times
		local new = playFrom("shift", UpgradeShow.seconds(times, grand), tier)
		new.plan, new.grand = plan, grand
		local function cue(at: number, run: () -> ())
			-- `at` is in the shift's own time
			local low, high = 0, new.seconds
			for _ = 1, 20 do
				local middle = (low + high) / 2
				if UpgradeShow.warp(times, grand, middle) < at then
					low = middle
				else
					high = middle
				end
			end
			table.insert(new.cues, { at = high, run = run })
		end
		for i = 0, 2 do
			cue(times.crumble * (0.1 + 0.3 * i), function()
				Fx.play("up_crumble", 1 + 0.2 * i)
			end)
		end
		for i = 1, 2 + grand do
			cue(times.crumble + times.swirl * i / (3 + grand), function()
				Fx.play("up_swirl", 1 + 0.2 * i)
			end)
		end
		cue(times.crumble + times.swirl, function()
			Fx.play("up_word", 1)
			sparks("upgrade", 0.5, 0.45, tier, 1.3)
		end)
		cue(times.crumble + times.swirl + times.hold + times.build, function()
			Fx.play("up_built", 1)
			cheer()
			if grand >= 2 then
				Fx.play("up_cheer", 1)
			end
		end)
		begin(new)
		draw(new, 0)
	end

	root.Activated:Connect(finish)
	aim(began)
	return {
		root = root,
		show = show,
		level = level,
		evolve = evolve,
		playing = function()
			return playing ~= nil
		end,
		skip = finish,
	}
end

return UpgradeStage
