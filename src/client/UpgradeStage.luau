-- The podium in the middle of UPGRADES: the chosen thing in 3D, and what happens to it when it is
-- upgraded. A new level sends voxels jumping up it. A new tier takes it apart, spells the tier and
-- builds it again in its new look. Both are Shared/Morph, drawn by MorphShow, the same as the claw
-- machine's and the gear's in an Arcade. A click ends either one early: the server is done already.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Morph = require(Shared:WaitForChild("Morph"))
local Tiers = require(Shared:WaitForChild("Tiers"))
local UpgradeShow = require(Shared:WaitForChild("UpgradeShow"))

local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local Fx = require(script.Parent.Fx)
local MorphShow = require(script.Parent.MorphShow)
local Particles = require(script.Parent.Particles)
local Podium = require(script.Parent.Podium)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

local UpgradeStage = {}

local HERE = CFrame.identity
-- the names of the show's sparks on a flat screen; the others stay in the world
local SPARKS = { reveal = "upgrade", levelup = "tierup", confetti = "confetti" }

type Parts = { UpgradeShow.Part }
export type Stage = {
	root: GuiObject,
	show: (parts: Parts, tier: number) -> (), -- swaps what stands there, at once
	level: (parts: Parts, tier: number, style: string) -> (),
	evolve: (parts: Parts, tier: number, word: string, grand: number, style: string) -> (),
	playing: () -> boolean,
	skip: () -> (),
}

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

	local ring = Podium.build(world, HERE, 1)
	local thing = Ui.make("Model", { Name = "Thing", Parent = world })
	local pieces: { Podium.Piece } = {}
	local show = MorphShow.new({ name = "Cubes", mover = world, origin = HERE })
	local current: Parts = {}
	local began = os.clock()
	-- the big change's camera move: the plan, how big it is, when it began and how long it takes
	local shot: { plan: any, grand: number, started: number, seconds: number }? = nil

	local function light(tier: number)
		local glow = Podium.glow(tier)
		ring.Color = glow
		washColor.Color = ColorSequence.new(glow)
	end

	-- puts the new parts there and returns the old ones, still standing
	local function stand(parts: Parts): { Podium.Piece }
		local old = pieces
		current = parts
		pieces = Podium.stand(thing, parts, HERE, 1)
		return old
	end
	local function discard(old: { Podium.Piece })
		for _, piece in old do
			piece.part:Destroy()
		end
	end

	local function sparks(name: string, x: number, y: number, tier: number, scale: number)
		local look = Tiers.get(tier)
		Particles.screen(name, root, UDim2.fromScale(x, y), { color = Podium.rgb(look.glow), accent = Podium.rgb(look.trim), scale = scale } :: any)
	end
	local function sparksOf(tier: number): (string, Vector3, number) -> ()
		return function(name, at, scale)
			local flat = (SPARKS :: any)[name]
			if flat then
				sparks(flat, 0.5 + at.X / 26, math.clamp(0.5 - (at.Y - UpgradeShow.Middle.Y) / 30, 0.25, 0.55), tier, scale)
			end
		end
	end

	local function aim(now: number)
		local size = view.AbsoluteSize
		local aspect = if size.Y > 0 then size.X / size.Y else 0.7
		local eye, look = UpgradeShow.view(now - began, aspect, Anim.reduced())
		local at, fov = CFrame.lookAt(eye, look), UpgradeShow.Fov
		if shot and not Anim.reduced() then
			local seconds = now - shot.started
			local far, middle = Morph.view(shot.plan, shot.grand, show.time(), aspect)
			local f = math.clamp(math.min(seconds, shot.seconds - seconds) / 0.45, 0, 1)
			f = f * f * (3 - 2 * f)
			at = at:Lerp(CFrame.lookAt(far, middle), f)
			fov += (Morph.Fov - fov) * f
		end
		camera.CFrame, camera.FieldOfView = at, fov
	end

	local stepping = RunService.RenderStepped:Connect(function()
		show.update()
		aim(os.clock())
	end)
	root.Destroying:Connect(function()
		stepping:Disconnect()
		show.destroy()
	end)

	local function swap(parts: Parts, tier: number)
		show.finish()
		light(tier)
		discard(stand(parts))
	end

	local function level(parts: Parts, tier: number, style: string)
		swap(parts, tier)
		sparks("upgrade", 0.5, 0.5, tier, 1)
		if not Anim.reduced() then
			show.level({ parts = parts, word = "", glow = Podium.glow(tier), limit = MorphShow.budget("podium"), style = style })
		end
	end

	local function evolve(parts: Parts, tier: number, word: string, grand: number, style: string)
		local from = current
		show.finish()
		light(tier)
		if Anim.reduced() or #from == 0 then
			discard(stand(parts))
			Fx.play("up_built", 1)
			sparks("tierup", 0.5, 0.45, tier, 0.8 + 0.25 * grand)
			return
		end
		local old = stand(parts)
		for _, piece in old do
			show.track(piece.part, piece.y, false, true)
		end
		for _, piece in pieces do
			show.track(piece.part, piece.y, true, true)
		end
		local plan = show.change({ from = from, to = parts, word = word, grand = grand, glow = Podium.glow(tier), limit = MorphShow.budget("podium"),
			style = style, quick = true, sound = Fx.play, sparks = sparksOf(tier), ended = function()
				shot = nil
				discard(old)
			end })
		shot = { plan = plan, grand = grand, started = os.clock(), seconds = Morph.when(plan.times, grand, true, plan.times.total) }
	end

	root.Activated:Connect(show.finish)
	aim(began)
	return {
		root = root,
		show = swap,
		level = level,
		evolve = evolve,
		playing = function()
			return show.playing() ~= nil
		end,
		skip = show.finish,
	}
end

return UpgradeStage
