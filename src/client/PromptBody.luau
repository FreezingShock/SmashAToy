-- How a card at a thing in the world lives: it arrives, sways while it waits, jumps when used and leaves,
-- with a burst of blocks and a pointer under it. Prompts and UpgradeCard both move through here, so the
-- card that plays a machine and the card that upgrades it feel the same. The curves are in PromptAnim.
--
--   local body = PromptBody.new(card, color)       `card` is centered on its anchor
--   PromptBody.step(body, dt, wantOpen)            every frame; body.open runs from 0 (gone) to 1
--   PromptBody.punch(body)                         it was used
local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Theme)
local PromptAnim = require(script.Parent.PromptAnim)
local Ui = require(script.Parent.Ui)
local UiAnim = require(script.Parent.Anim)
local C = Theme.Colors

local PromptBody = {}

local OPEN_TIME, CLOSE_TIME = 0.42, 0.24
-- The most one frame moves a card that is arriving or leaving. The frame that builds a card is a long one, and
-- without this its length was taken out of the animation: the card jumped a third of the way in.
local MAX_STEP = 1 / 30
-- Growing and shrinking goes through this many sizes. Roblox draws a card's letters again for every new size, so
-- a card that grows smoothly paid for all its words on every frame.
local SIZES = 16
local SETTLE = 0.6 -- seconds the waiting sway takes to come in, so a card that lands does not twitch
local SPARKS = 10
local TAIL = { 28, 18, 8 } -- the pointer's blocks, from the card out
local SMALL = 330 -- a card wider than this sways less, so its edges travel as far as a small one's

-- Every prompt moves the same (Nate): on a computer or console it spins in and bobs; on a phone or tablet, where a
-- turning card would cover the screen, it drops in and swings.
type Motion = { enter: string, idle: string }
local BIG: Motion, TOUCH: Motion = { enter = "spin", idle = "bob" }, { enter = "drop", idle = "swing" }

function PromptBody.motion(): Motion
	return if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then TOUCH else BIG
end

export type Body = {
	motion: Motion, -- picked anew each time it opens
	card: Frame,
	scale: UIScale,
	sparks: { { part: Frame, dx: number, dy: number } },
	open: number, -- 0 to 1
	base: number, -- the size it opens to: under 1 for a smaller screen
	pose: PromptAnim.Pose,
	bursting: boolean, -- its sparks are out
	punched: number, -- the age at the last use
	age: number,
	rested: number, -- seconds since it landed
}

local calm: () -> boolean = function()
	return false
end

-- the settings screen's "calm" switch turns the confetti off
function PromptBody.init()
	local settings = script.Parent:FindFirstChild("Settings")
	if settings then
		local Settings = require(settings) :: any
		calm = function()
			return Settings.on("calm")
		end
	end
end

-- the little pointer of a card, three blocks getting narrower; returns the colored ones. It is under the
-- card until `point` says otherwise.
function PromptBody.tail(card: Instance, color: Color3): { Frame }
	local tail = {}
	for i = 1, #TAIL do
		Ui.box({ Name = "TailEdge", BackgroundColor3 = C.ink, Parent = card })
		tail[i] = Ui.box({ Name = "Tail", BackgroundColor3 = color, ZIndex = 2, Parent = card })
	end
	PromptBody.point(card, "down")
	return tail
end

-- turns the pointer to a side of its card, "down", "up", "left" or "right"; `along` is how far from the middle
-- of that side it sits, in pixels
function PromptBody.point(card: Instance, side: string, along: number?)
	local off = along or 0
	local edges, blocks = 0, 0
	for _, part in card:GetChildren() do
		local edge = part.Name == "TailEdge"
		if edge then
			edges += 1
		elseif part.Name == "Tail" then
			blocks += 1
		else
			continue
		end
		local block = part :: Frame
		local i = if edge then edges else blocks
		local out, wide, deep = (i - 1) * 5, TAIL[i] + (if edge then 8 else 0), if edge then 8 else 5
		if side == "left" or side == "right" then
			local x = if side == "left" then 0 else 1
			block.AnchorPoint, block.Size = Vector2.new(1 - x, 0.5), UDim2.fromOffset(deep, wide)
			block.Position = UDim2.new(x, if x == 0 then -out else out, 0.5, off)
		else
			local y = if side == "up" then 0 else 1
			block.AnchorPoint, block.Size = Vector2.new(0.5, 1 - y), UDim2.fromOffset(wide, deep)
			block.Position = UDim2.new(0.5, off, y, if y == 0 then -out else out)
		end
	end
end

function PromptBody.new(card: Frame, color: Color3): Body
	local sparks = {}
	local colors = { C.pink, C.gold, C.blue, C.green, color }
	for i = 1, SPARKS do
		local angle = i / SPARKS * math.pi * 2
		local part = Ui.box({ Name = "Spark", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(10, 10),
			BackgroundColor3 = colors[i % #colors + 1], Visible = false, ZIndex = 8, Parent = card }, 2)
		sparks[i] = { part = part, dx = math.cos(angle), dy = math.sin(angle) }
	end
	card.Visible = false
	local motion = PromptBody.motion()
	return { motion = motion, card = card, scale = Ui.make("UIScale", { Parent = card }), sparks = sparks, open = 0, base = 1, pose = PromptAnim.enter(motion.enter, 0), bursting = false, punched = -10, age = 0, rested = 0 }
end

function PromptBody.punch(body: Body)
	body.punched = body.age
end

-- how far through the jump after a use it is, 0 to 1
function PromptBody.jump(body: Body): number
	return math.min(1, (body.age - body.punched) / 0.3)
end

-- `x`, `y` move its resting place; `held` presses it in a little
function PromptBody.step(body: Body, dt: number, wantOpen: boolean, x: number?, y: number?, held: boolean?)
	local before = body.open
	body.age += dt
	if not (wantOpen and before >= 1) then
		dt = math.min(dt, MAX_STEP)
	end
	body.open = math.clamp(before + if wantOpen then dt / OPEN_TIME else -dt / CLOSE_TIME, 0, 1)
	local card = body.card
	card.Visible = body.open > 0
	if body.open <= 0 then
		return
	end

	if before <= 0 then
		body.motion = PromptBody.motion()
	end
	local target
	local style = body.motion
	if wantOpen then
		target = PromptAnim.enter(style.enter, body.open)
		if body.open >= 1 then
			target = PromptAnim.idle(style.idle, body.age)
			body.rested += dt
			local ease = math.min(1, body.rested / SETTLE)
			local less = math.min(1, SMALL / math.max(1, card.Size.X.Offset))
			target.x, target.y, target.rot = target.x * ease, target.y * ease, target.rot * ease * less
		end
	else
		target = PromptAnim.exit(style.enter, body.open)
	end
	if body.open < 1 then
		body.rested = 0
	end
	local still = UiAnim.reduced()
	if still then
		target = { x = 0, y = 0, rot = 0, scale = body.open }
	end
	-- turning back half way through an animation glides instead of jumping
	local follow = if before <= 0 then 1 else math.min(1, dt * 22)
	local pose: any = body.pose
	for _, field in { "x", "y", "scale", "rot" } do
		pose[field] += ((target :: any)[field] - pose[field]) * follow
	end

	local since = body.age - body.punched
	local punch = if since < 0.3 then math.sin(since / 0.3 * math.pi) else 0
	card.Position = UDim2.new(0.5, pose.x + (x or 0), 0.5, pose.y + (y or 0))
	card.Rotation = pose.rot
	local size = math.round(pose.scale * SIZES) / SIZES
	body.scale.Scale = body.base * size * (1 - 0.12 * punch) * (if held then 0.95 else 1)

	-- a burst when it opens, and another when it is used
	local burst = math.min(if wantOpen then (body.open * OPEN_TIME) / 0.4 else 1, 1)
	if since < 0.4 then
		burst = since / 0.4
	end
	local out = burst < 1 and not still and not calm()
	if not out and not body.bursting then
		return -- a card that only waits moves one frame, not eleven
	end
	body.bursting = out
	local wide, tall = card.Size.X.Offset / 2 + 5, card.Size.Y.Offset / 2 + 43
	for _, spark in body.sparks do
		spark.part.Visible = out
		spark.part.Position = UDim2.new(0.5, spark.dx * wide * (0.35 + 0.65 * burst), 0.5, spark.dy * tall * (0.22 + 0.78 * burst))
		spark.part.Size = UDim2.fromOffset(12 * (1 - burst), 12 * (1 - burst))
		spark.part.Rotation = burst * 180
	end
end

return PromptBody
