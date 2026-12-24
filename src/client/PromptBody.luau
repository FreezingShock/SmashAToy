-- How a card at a thing in the world lives: it arrives, sways while it waits, jumps when used and leaves,
-- with a burst of blocks and a pointer under it. Prompts and UpgradeCard both move through here, so the
-- card that plays a machine and the card that upgrades it feel the same. The curves are in PromptAnim.
--
--   local body = PromptBody.new(card, color)       `card` is centered on its anchor
--   PromptBody.step(body, dt, wantOpen, style)     every frame; body.open runs from 0 (gone) to 1
--   PromptBody.punch(body)                         it was used
local Theme = require(script.Parent.Theme)
local PromptAnim = require(script.Parent.PromptAnim)
local Ui = require(script.Parent.Ui)
local UiAnim = require(script.Parent.Anim)
local C = Theme.Colors

local PromptBody = {}

local OPEN_TIME, CLOSE_TIME = 0.42, 0.24
local SPARKS = 10
local SMALL = 330 -- a card wider than this sways less, so its edges travel as far as a small one's

export type Body = {
	card: Frame,
	scale: UIScale,
	sparks: { { part: Frame, dx: number, dy: number } },
	open: number, -- 0 to 1
	pose: PromptAnim.Pose,
	punched: number, -- the age at the last use
	age: number,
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

-- the little pointer under a card, three blocks getting narrower; returns the colored ones
function PromptBody.tail(card: Instance, color: Color3): { Frame }
	local tail = {}
	for i, width in { 28, 18, 8 } do
		local y = (i - 1) * 5
		Ui.box({ Name = "TailEdge", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, y), Size = UDim2.fromOffset(width + 8, 8),
			BackgroundColor3 = C.ink, Parent = card })
		tail[i] = Ui.box({ Name = "Tail", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, y), Size = UDim2.fromOffset(width, 5),
			BackgroundColor3 = color, ZIndex = 2, Parent = card })
	end
	return tail
end

function PromptBody.new(card: Frame, color: Color3, enter: string): Body
	local sparks = {}
	local colors = { C.pink, C.gold, C.blue, C.green, color }
	for i = 1, SPARKS do
		local angle = i / SPARKS * math.pi * 2
		local part = Ui.box({ Name = "Spark", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(10, 10),
			BackgroundColor3 = colors[i % #colors + 1], Visible = false, ZIndex = 8, Parent = card }, 2)
		sparks[i] = { part = part, dx = math.cos(angle), dy = math.sin(angle) }
	end
	card.Visible = false
	return { card = card, scale = Ui.make("UIScale", { Parent = card }), sparks = sparks, open = 0, pose = PromptAnim.enter(enter, 0), punched = -10, age = 0 }
end

function PromptBody.punch(body: Body)
	body.punched = body.age
end

-- how far through the jump after a use it is, 0 to 1
function PromptBody.jump(body: Body): number
	return math.min(1, (body.age - body.punched) / 0.3)
end

-- `style` is a PromptStyles style; `x`, `y` move its resting place; `held` presses it in a little
function PromptBody.step(body: Body, dt: number, wantOpen: boolean, style: { enter: string, idle: string }, x: number?, y: number?, held: boolean?)
	local before = body.open
	body.age += dt
	body.open = math.clamp(before + if wantOpen then dt / OPEN_TIME else -dt / CLOSE_TIME, 0, 1)
	local card = body.card
	card.Visible = body.open > 0
	if body.open <= 0 then
		return
	end

	local target
	if wantOpen then
		target = PromptAnim.enter(style.enter, body.open)
		if body.open >= 1 then
			target = PromptAnim.idle(style.idle, body.age)
			local less = math.min(1, SMALL / math.max(1, card.Size.X.Offset))
			target.rot *= less
			target.scale = 1 + (target.scale - 1) * less
		end
	else
		target = PromptAnim.exit(style.enter, body.open)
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
	body.scale.Scale = pose.scale * (1 - 0.12 * punch) * (if held then 0.95 else 1)

	-- a burst when it opens, and another when it is used
	local burst = math.min(if wantOpen then (body.open * OPEN_TIME) / 0.4 else 1, 1)
	if since < 0.4 then
		burst = since / 0.4
	end
	local wide, tall = card.Size.X.Offset / 2 + 5, card.Size.Y.Offset / 2 + 43
	for _, spark in body.sparks do
		spark.part.Visible = burst < 1 and not still and not calm()
		spark.part.Position = UDim2.new(0.5, spark.dx * wide * (0.35 + 0.65 * burst), 0.5, spark.dy * tall * (0.22 + 0.78 * burst))
		spark.part.Size = UDim2.fromOffset(12 * (1 - burst), 12 * (1 - burst))
		spark.part.Rotation = burst * 180
	end
end

return PromptBody
