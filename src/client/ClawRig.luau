-- The moving parts of a claw machine, for whoever plays it (ClawGame) and for the others who watch (Shows/Claw).
-- `g` says where the claw is: `x`, `z`, `lower`, `prong` (and `fit`), the swing `ax` and `az`, the `twist` of its cable, the `stick` and the pressed button.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Anim = require(script.Parent.Anim)
local PlayStage = require(script.Parent.PlayStage)

local K = Config.Claw

local ClawRig = {}

ClawRig.Open, ClawRig.Shut = 0.36, 0.05 -- prong angles, in radians

function ClawRig.new(machine: Model, origin: CFrame): any
	local out = { swing = {}, prongs = {}, stick = {}, button = {}, rest = {}, parts = {}, frames = {} }
	local hub = CFrame.new(0, K.Hub, 0)
	for _, part in PlayStage.partsOf(machine, "Claw") do
		local offset = origin:ToObjectSpace(part.CFrame)
		out.rest[part] = part.CFrame
		local prong = tonumber(string.match(part.Name, "^Prong(%d)$"))
		if part.Name == "Bridge" then
			out.bridge, out.bridgeOffset = part, offset
		elseif part.Name == "Trolley" then
			out.trolley, out.trolleyOffset = part, offset
		elseif part.Name == "Cable" then
			out.cable, out.cableSize = part, part.Size
		elseif prong then
			local hinge = CFrame.Angles(0, math.rad(K.Prongs[prong]), 0) * CFrame.new(K.Hinge.r, K.Hinge.y, 0)
			table.insert(out.prongs, { part = part, index = prong, hinge = hinge, offset = (hub * hinge):ToObjectSpace(offset) })
		else
			table.insert(out.swing, { part = part, offset = hub:ToObjectSpace(offset) })
		end
	end
	for _, name in { "Stick", "Button" } do
		for _, part in PlayStage.partsOf(machine, name) do
			out.rest[part] = part.CFrame
			table.insert(out[string.lower(name)], { part = part, offset = origin:ToObjectSpace(part.CFrame) })
		end
	end
	return out
end

-- the hub's place in the world
function ClawRig.hub(g: any): CFrame
	return g.origin * CFrame.new(g.x, K.Pivot, g.z) * CFrame.Angles(g.ax, 0, g.az)
		* CFrame.new(0, K.Hub - K.Pivot - g.lower, 0) * CFrame.Angles(0, g.twist or 0, 0)
end

-- How far prong `index` is open. `g.fit` is what each one closes to on the toy in the hand (client/ClawHeld): a small toy
-- lets them in further than an empty hand goes, a big one keeps them out, and to let go of it they open wider.
function ClawRig.angle(g: any, index: number): number
	local fit = g.fit and g.fit[index]
	if not fit then
		return g.prong
	end
	local open = math.max(ClawRig.Open, fit + 0.16)
	return open + (fit - open) * (ClawRig.Open - g.prong) / (ClawRig.Open - ClawRig.Shut)
end

-- puts every part, and what hangs from it, where `g` says they are
function ClawRig.pose(g: any)
	local r = g.rig
	local n = 0
	local function put(part: BasePart, cframe: CFrame)
		n += 1
		r.parts[n], r.frames[n] = part, cframe
	end
	local hub = ClawRig.hub(g)
	put(r.bridge, g.origin * CFrame.new(g.x, 0, 0) * r.bridgeOffset)
	put(r.trolley, g.origin * CFrame.new(g.x, 0, g.z) * r.trolleyOffset)
	local length = K.Pivot - K.Hub + g.lower
	r.cable.Size = Vector3.new(r.cableSize.X, length, r.cableSize.Z)
	put(r.cable, hub * CFrame.new(0, length / 2, 0))
	for _, item in r.swing do
		put(item.part, hub * item.offset)
	end
	for _, item in r.prongs do
		put(item.part, hub * item.hinge * CFrame.Angles(0, 0, ClawRig.angle(g, item.index)) * item.offset)
	end
	local base = CFrame.new(K.Stick.x, K.Floor, K.Stick.z)
	local tilt = base * CFrame.Angles(g.stick.Y * 0.42, 0, -g.stick.X * 0.42) * base:Inverse()
	for _, item in r.stick do
		put(item.part, g.origin * tilt * item.offset)
	end
	for _, item in r.button do
		put(item.part, g.origin * CFrame.new(0, -0.22 * g.pressed, 0) * item.offset)
	end
	Workspace:BulkMoveTo(r.parts, r.frames, Enum.BulkMoveMode.FireCFrameChanged)
	for _, held in { g.held or false, g.second or false } :: { any } do
		if held then
			-- the toy hangs from the palm, tipped toward its heavy side
			local palm = CFrame.new(0, -K.PalmBelow, 0)
			held.toy:move(hub * palm * CFrame.Angles(g.tipX * g.sag, 0, g.tipZ * g.sag) * palm:Inverse() * held.offset)
		end
	end
end

-- One step of the trolley on its spring to x, z: quick, a touch past it, then still.
function ClawRig.glide(g: any, toX: number, toZ: number, dt: number)
	local spring = K.Glide
	local calm = if Anim.reduced() then 2 * math.sqrt(spring.Pull) else spring.Calm -- no overshoot with reduced motion
	local steps = math.ceil(dt * 120)
	for _ = 1, steps do -- small steps: the same motion at 20 frames a second as at 144
		local h = dt / steps
		g.goX += (spring.Pull * (toX - g.x) - calm * g.goX) * h
		g.goZ += (spring.Pull * (toZ - g.z) - calm * g.goZ) * h
		local speed = math.sqrt(g.goX * g.goX + g.goZ * g.goZ)
		if speed > spring.Speed then
			g.goX, g.goZ = g.goX * spring.Speed / speed, g.goZ * spring.Speed / speed
		end
		g.x += g.goX * h
		g.z += g.goZ * h
	end
end

-- the claw hangs from a cable: it lags behind the trolley and swings when it stops
function ClawRig.swing(g: any, dt: number)
	local vx, vz = (g.x - g.lastX) / dt, (g.z - g.lastZ) / dt
	local ax, az = (vx - g.lastVx) / dt, (vz - g.lastVz) / dt
	g.lastX, g.lastZ, g.lastVx, g.lastVz = g.x, g.z, vx, vz
	local calm = if g.phase == "drop" then 14 else 2.4
	local push = 0.05
	g.sx += (-24 * g.ax - calm * g.sx + push * math.clamp(az, -60, 60)) * dt
	g.sz += (-24 * g.az - calm * g.sz - push * math.clamp(ax, -60, 60)) * dt
	g.ax = math.clamp(g.ax + g.sx * dt, -0.3, 0.3)
	g.az = math.clamp(g.az + g.sz * dt, -0.3, 0.3)
end

-- the machine as it stands when nobody plays
function ClawRig.rest(g: any)
	for part, cframe in g.rig.rest do
		part.CFrame = cframe
	end
	g.rig.cable.Size = g.rig.cableSize
end

return ClawRig
