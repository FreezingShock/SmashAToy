-- The one reveal of the claw, the same for a first, an everyday and a rare win (Nate): the toy stays in the claw's hand, and
-- the prize chamber's show plays round it. The lamps climb to its rarity, everything goes dark for a beat, then it goes off,
-- the toy is whirled round once, its name and labels come in over it, and its worth, rarity and "1 in N" at its sides. The rarer it is, the longer the
-- climb and the bigger the bang.
--
-- ClawGame owns the claw and the camera; client/Reveal does the same for Toy Drop, the Toy Cannon and workers in the chamber.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Effects = require(Shared:WaitForChild("Effects"))
local Pool = require(Shared:WaitForChild("Pool"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Traits = require(Shared:WaitForChild("Traits"))

local Anim = require(script.Parent.Anim)
local ClawHud = require(script.Parent.ClawHud)
local Fx = require(script.Parent.Fx)
local Motion = require(script.Parent.Motion)
local Particles = require(script.Parent.Particles)
local RevealCards = require(script.Parent.RevealCards)
local Settings = require(script.Parent.Settings)
local Theme = require(script.Parent.Theme)

local ClawReveal = {}

local CLIMB, TOP, HUSH = 0.11, 0.24, 0.17 -- seconds: each rarity on the way, the toy's own, the dark
local WHIRL = 0.7
local QUICK, FULL = 2.4, 1.25 -- how fast the words of an everyday and of a rare win come
local NIGHT = Color3.fromRGB(4, 3, 10)

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- a win that gets a little more time: rarer than the machine, or a chance of 1 in 100 and more
function ClawReveal.special(result: any, machine: number): boolean
	return result.tier > machine or (result.chance ~= nil and Pool.rounded(result.chance) >= 100)
end

export type Setup = {
	held: any, -- ClawHeld
	stage: any?, -- ClawStage
	result: any,
	machine: number, -- its rarity
	hurry: number, -- times as fast
	middle: () -> Vector3, -- of the toy
	lens: (close: number) -> (), -- points the camera; 0 to 1 is nearer
	twist: (angle: number) -> (), -- turns the toy
	shake: (by: number) -> (),
}

-- Yields until every word stands. `s` is the state a press works on: `s.finish()` puts all the words there at once.
function ClawReveal.play(s: any, setup: Setup)
	local result, stage = setup.result, setup.stage
	local tier = result.tier
	local color = rgb(Rarity.Info[Rarity.All[tier]].trim)
	local special = Traits.color(result.trait, result.size)
	local accent = if special then rgb(special) else color:Lerp(Theme.Colors.text, 0.45)
	local rare = ClawReveal.special(result, setup.machine)
	s.color, s.accent, s.tier = color, accent, tier
	s.pace = (if rare then FULL else QUICK) * setup.hurry
	local toy = setup.held.toy
	local gentle, calm = Anim.reduced(), Settings.on("calm")

	local function rate(): number
		return if s.hurried then 4 else setup.hurry
	end

	-- the lamps climb, and the toy is a dark shape against them
	for step = 1, tier do
		local tint = rgb(Rarity.Info[Rarity.All[step]].trim)
		if stage then
			stage.climb(step, 1)
		end
		toy:paint(tint:Lerp(NIGHT, 0.45)) -- its shape in the light of the rarity, clearly on purpose
		Fx.play("reveal_step", 1.13 ^ (step - 1))
		setup.shake(0.05 + step * 0.02)
		Motion.over((if step == tier then TOP else CLIMB) / rate(), function(t)
			setup.lens((step - 1 + t) / tier)
		end)
	end
	-- the dark
	if stage then
		stage.hush()
	end
	toy:paint(color:Lerp(NIGHT, 0.75))
	Fx.play("reveal_dark")
	Motion.over(HUSH / rate(), function()
		setup.lens(1.15)
	end)

	-- and it goes off
	toy:paint(nil)
	if stage then
		stage.burst(color, accent)
	end
	local away = Workspace.CurrentCamera.CFrame.LookVector
	Particles.play(Effects.reveal(Rarity.All[tier]), setup.middle() + away * 1.6, { color = color, accent = accent, scale = 0.5 })
	Fx.play(if tier == 4 then "reveal_show" else `reveal_{math.min(tier, 7)}`)
	setup.shake(0.2 + tier * 0.06)
	s.spinning = task.spawn(function()
		Motion.over(WHIRL, function(t)
			if not calm then
				ClawHud.cover(Theme.Colors.text, 0.4 * (1 - math.min(1, t * 4)))
			end
			if not gentle then
				setup.twist(-math.pi * 2 * (1 - Motion.out(t)))
			end
			setup.lens(1.15 * (1 - Motion.back(t)))
		end)
	end)
	s.beat = function(step: number, last: boolean)
		if stage then
			stage.climb(step, 1)
		end
		if last then
			setup.shake(0.1 + step * 0.04)
		end
	end
	RevealCards.show(s, result, function(): boolean
		return not s.over
	end, true)
end

-- the words go, all together
function ClawReveal.close(s: any)
	s.over = true
	if s.seat then
		s.seat.destroy()
		s.seat = nil
	end
	if s.spinning then
		task.cancel(s.spinning)
		s.spinning = nil
	end
	local layer = s.layer
	s.layer = nil
	if layer then
		Anim.close(layer, function()
			layer:Destroy()
		end)
	end
end

return ClawReveal
