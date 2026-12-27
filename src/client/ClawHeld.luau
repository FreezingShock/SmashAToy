-- The toy in the claw's hand, for whoever plays (ClawGame) and for the others who watch (Shows/Claw): the prongs close on
-- its real shape, a size counts for much more than on the crowded floor, and whatever a die changes about it is seen
-- happening. A new trait or another toy runs up it from the feet behind a line of light; a new size makes it grow or
-- shrink with a bounce, always hanging from the palm, with the prongs giving way.
--
-- It hands itself to ClawRig as `g.held` ({ toy, offset }) and `g.fit` (what each prong closes to).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Drift = require(Shared:WaitForChild("Drift"))

local Anim = require(script.Parent.Anim)
local Motion = require(script.Parent.Motion)
local ToyModel = require(script.Parent.ToyModel)

local K = Config.Claw

local ClawHeld = {}
ClawHeld.__index = ClawHeld

-- times the plain toy's size. The floor holds a big one to its spot (Traits' `shelf`); here it has the room.
local SIZE = { tiny = 0.62, small = 0.8, large = 1.2, huge = 1.36, colossal = 1.5 }
local TURN = 0.55 -- seconds a change takes
local SWEEP = 0.62 -- the share of it in which the new look runs up the toy
local FIT_LEAST, FIT_MOST = -0.36, 0.72 -- radians a prong may close or open to
local GRIP = 0.2 -- half the width of a prong that touches the toy
-- held out to the player (`front`): the toy's floor from the hub, how far the claw stands behind it, and how the prongs
-- spread there, so that their tips show under the toy
local SHOWN, BEHIND, SPREAD = -1.95, 1.25, 0.16
-- a prong's inner side when it hangs straight: { studs under the hub, studs out from the middle } (Slots/Grabbers)
local PRONG = { { 0.62, 0.72 }, { 0.95, 1.1 }, { 1.35, 1.12 }, { 1.75, 1.1 }, { 2.0, 0.92 }, { 2.3, 0.66 } }

export type Look = { id: string, trait: string?, size: string?, rarity: number? }

-- what the toy is once the first `count` dice have hit it. `into` is what the server says it ends as.
function ClawHeld.after(cards: { Drift.Card }, count: number, toys: { any }, index: number, into: any?, tier: number): Look
	local toy = Drift.play(cards, count, toys).toys[index]
	local from = toy.rarity or tier
	local out = Drift.become(table.move(cards, 1, count, 1, {}), toy, from, function(to)
		-- half way up, only the last toy is known
		return if into and to == into.tier then into.id else toy.id
	end)
	return { id = out.id, trait = out.trait, size = out.size, rarity = out.tier }
end

local function scaleOf(look: Look): number
	local grid = ToyModel.data(look.id).grid
	return K.ToySize / math.max(grid[1], grid[2], grid[3]) * (look.size and SIZE[look.size] or 1)
end

-- how far the toy's floor hangs under the hub: from the palm, or for a small one down between the tips
local function drop(height: number): number
	return math.max(K.PalmBelow + height, K.TipBelow)
end

-- `toy` is the model the claw takes, as it stands; `look` what it is; `hub` the claw's hand on it
function ClawHeld.new(g: any, toy: any, look: Look, hub: CFrame): any
	local offset = hub:ToObjectSpace(toy.cframe)
	local self = setmetatable({
		g = g,
		toy = toy,
		offset = offset, -- where ClawRig keeps the toy's floor, from the hub
		yaw = offset.Rotation,
		taken = offset,
		look = look,
		grown = scaleOf(look) / toy.scale, -- times the size its model was built in
		size = 1, -- and now
		front = 0, -- 0 hanging in the claw, 1 held out to the player with the claw behind it
		spin = 0, -- radians it is turned round by itself
		change = nil :: any,
	}, ClawHeld)
	self:grip(1)
	g.fit = table.clone(self.fits)
	return self
end

-- the prongs' angles that just touch the toy, were it `size` times its model
function ClawHeld.grip(self: any, size: number)
	local toy = self.toy
	local fits = {}
	local under = drop(toy.tall * size)
	for i, degrees in K.Prongs do
		local way = self.yaw:VectorToObjectSpace(CFrame.Angles(0, math.rad(degrees), 0).RightVector)
		local side = Vector3.new(-way.Z, 0, way.X)
		local fit = -math.huge
		for k = 1, toy.solid do
			local at, half = toy.plain[k] * size, toy.sizes[k] * (size / 2)
			-- parts of a toy turn by half circles only, so a box's own width and depth will do
			if math.abs(at:Dot(side)) - math.abs(side.X) * half.X - math.abs(side.Z) * half.Z < GRIP then
				local out = at:Dot(way) + math.abs(way.X) * half.X + math.abs(way.Z) * half.Z
				for _, spot in PRONG do
					local up = under - spot[1]
					if up >= at.Y - half.Y - 0.1 and up <= at.Y + half.Y + 0.1 then
						fit = math.max(fit, (out - spot[2]) / (spot[1] + K.Hinge.y))
					end
				end
			end
		end
		fits[i] = math.clamp(fit, FIT_LEAST, FIT_MOST)
	end
	self.fits = fits
end

function ClawHeld.place(self: any)
	local front = self.front
	local out = BEHIND + math.min(self.toy.wide * self.size / 2, 1.2)
	self.offset = CFrame.new(0, Motion.lerp(-drop(self.toy.height), SHOWN, front), out * front) * CFrame.Angles(0, self.spin, 0) * self.yaw
end

-- how far in front of the claw the toy is, in studs
function ClawHeld.out(self: any): number
	return self.offset.Z
end

-- brings the toy in front of the claw, `front` of the way. ClawHeld.step keeps it there
function ClawHeld.present(self: any, front: number)
	self.front = front
	self:place()
	self:spread()
end

-- the hand opens behind the toy it holds out
function ClawHeld.spread(self: any)
	for i, fit in self.fits do
		self.g.fit[i] = Motion.lerp(self.g.fit[i], SPREAD, self.front)
	end
end

-- on the way up it comes to hang straight, in the size it has in the hand; `f` of the way
function ClawHeld.settle(self: any, f: number)
	if not self.settling then
		self.settling = true
		self.from = table.clone(self.g.fit)
		self:grip(self.grown)
	end
	self.size = Motion.lerp(1, self.grown, f)
	self.toy:stretch(self.size)
	self:place()
	self.offset = self.taken:Lerp(self.offset, f)
	for i, fit in self.fits do
		self.g.fit[i] = Motion.lerp(self.from[i], fit, f)
	end
	self:spread()
end

local function same(a: Look, b: Look): boolean
	return a.id == b.id and a.trait == b.trait
end

-- the change that is under way is done
local function finish(self: any)
	local change = self.change
	if not change then
		return
	end
	self.change = nil
	if change.old then
		change.old:destroy()
		change.line:Destroy()
		self.toy:cut(nil)
	end
	self.size = self.grown
	self.toy:stretch(self.size)
	self:place()
	table.move(self.fits, 1, #self.fits, 1, self.g.fit)
	self:spread()
end
ClawHeld.finish = finish

-- The toy becomes `look`, in front of everyone. Returns what changed: "size", "trait" or "toy", nil for nothing.
function ClawHeld.turn(self: any, look: Look, parent: Instance, color: Color3): string?
	local was = self.look
	if same(was, look) and was.size == look.size then
		return nil
	end
	finish(self)
	local change = { at = os.clock(), from = self.size, fit = table.clone(self.g.fit), color = color } :: any
	self.look = look
	if same(was, look) then
		self.grown = self.size * scaleOf(look) / scaleOf(was)
	else
		local old = self.toy
		local toy = ToyModel.new(parent, look.id, scaleOf(look), old.cframe, look.trait, look.size, "glow", nil, true)
		toy:cut(0, false)
		-- another toy starts out as big as the old one
		change.old, change.oldSize = old, old.height / old.tall
		change.from = if was.id == look.id then scaleOf(was) / scaleOf(look) else 1
		self.toy, self.grown, self.size = toy, 1, change.from
		local line = Instance.new("Part")
		line.Name = "TurnLine"
		line.Shape = Enum.PartType.Cylinder
		line.Anchored = true
		line.CanCollide, line.CanTouch, line.CanQuery, line.CastShadow = false, false, false, false
		line.Material, line.Color, line.Transparency = Enum.Material.Neon, color:Lerp(Color3.new(1, 1, 1), 0.4), 0.15
		line.Parent = parent
		change.line = line
		change.wide = math.max(toy.wide * self.grown, old.wide * change.oldSize)
	end
	self:grip(self.grown)
	self.change = change
	self:step()
	return if was.id ~= look.id then "toy" elseif was.trait ~= look.trait then "trait" else "size"
end

-- once a frame, before ClawRig.pose
function ClawHeld.step(self: any)
	local change = self.change
	if not change then
		if self.front > 0 then
			table.move(self.fits, 1, #self.fits, 1, self.g.fit)
			self:present(self.front)
		end
		return
	end
	local t = (os.clock() - change.at) / TURN
	if t >= 1 then
		finish(self)
		return
	end
	-- the size waits for the first of the light
	local f = math.clamp((t - 0.12) / 0.88, 0, 1)
	f = if Anim.reduced() then Motion.smooth(f) else Motion.back(f)
	self.size = math.max(0.1, Motion.lerp(change.from, self.grown, f))
	self.toy:stretch(self.size)
	self:place()
	for i, fit in self.fits do
		self.g.fit[i] = Motion.lerp(change.fit[i], fit, math.min(1, t * 1.6)) -- the hand opens ahead of the toy
	end
	self:spread()
	if change.old then
		local up = math.clamp(t / SWEEP, 0, 1)
		self.toy:cut(up, false)
		change.old:cut(up, true)
		-- both stand on the same floor
		change.old:stretch(change.oldSize * self.size / change.from)
		change.old:move(self.toy.cframe)
		change.line.Size = Vector3.new(0.07, change.wide * 1.25, change.wide * 1.25)
		change.line.Transparency = if up >= 1 then 1 else 0.15
		change.line.CFrame = self.toy.cframe * CFrame.new(0, self.toy.height * up, 0) * CFrame.Angles(0, 0, math.pi / 2)
	end
end

-- times its size: a big one draws in a little to go down the hole
function ClawHeld.narrow(self: any): number
	finish(self)
	return math.min(1, (math.min(K.Hole.w, K.Hole.d) - 0.2) / math.max(self.toy.wide * self.size, 0.1))
end

return ClawHeld
