-- What is seen of a won toy's trip through a chute, on this screen only: the capsule and its trail, the
-- station charging and bursting, the floor doors, the gear and the rings that light as it passes.
-- shared/Chute has the times and the way; client/BeltQueue moves the toy and its claw.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Chute = require(Shared:WaitForChild("Chute"))

local Particles = require(script.Parent.Particles)

local ChutePod = {}

local DARK = Color3.fromRGB(34, 36, 52)
local YELLOW = Color3.fromRGB(255, 196, 61)
local CYAN = Color3.fromRGB(90, 235, 255)
local WHITE = Color3.fromRGB(255, 255, 255)
local END = Chute.Held + 1.3 -- seconds after which nothing is left to draw

local Neon, Metal = Enum.Material.Neon, Enum.Material.Metal

export type Pod = {
	chute: Chute.Chute,
	color: Color3,
	folder: Folder,
	pool: { Part },
	used: number,
	share: number, -- of the particles this device draws
	model: Instance?, -- the chute standing in the room
	homes: { [BasePart]: { at: CFrame, color: Color3, material: Enum.Material } },
}

function ChutePod.new(parent: Instance, chute: Chute.Chute, color: Color3, model: Instance?): Pod
	local folder = Instance.new("Folder")
	folder.Name = "ChutePod"
	folder.Parent = parent
	return { chute = chute, color = color, folder = folder, pool = {}, used = 0,
		share = if Particles.phone() then 0.5 else 1, model = model, homes = {} }
end

local function add(pod: Pod, at: CFrame, size: Vector3, color: Color3, material: Enum.Material?, clear: number?)
	pod.used += 1
	local part = pod.pool[pod.used]
	if not part then
		local new = Instance.new("Part")
		new.Name = "Spark"
		new.Anchored, new.CanCollide, new.CanQuery, new.CanTouch, new.CastShadow = true, false, false, false, false
		new.Parent = pod.folder
		pod.pool[pod.used] = new
		part = new
	end
	part.Size, part.CFrame, part.Color = size, at, color
	part.Material = material or Neon
	part.Transparency = clear or 0
end

local function noise(n: number, k: number): number
	local v = math.sin(n * 12.9898 + k * 78.233) * 43758.5453
	return v - math.floor(v)
end

-- a way out in any direction, the same one for a number every time
function ChutePod.way(n: number): Vector3
	local a, h = noise(n, 1) * math.pi * 2, noise(n, 2) * 2 - 1
	local r = math.sqrt(1 - h * h)
	return Vector3.new(math.cos(a) * r, h, math.sin(a) * r)
end
ChutePod.noise = noise
local way = ChutePod.way

local function back(t: number): number
	t = math.clamp(t, 0, 1) - 1
	return 1 + t * t * (2.7 * t + 1.7)
end

-- a bright core in a cage, eight shell corners and two rings of motes turning round it
local function capsule(pod: Pod, at: CFrame, t: number, size: number, gap: number, spin: number)
	local turn = at * CFrame.Angles(t * spin * 0.7, t * spin, t * spin * 0.4)
	local pulse = 1 + 0.1 * math.sin(t * 24)
	add(pod, turn, Vector3.one * 2.1 * size * pulse, pod.color, Neon, 0.72)
	add(pod, turn * CFrame.Angles(0.6, 0.6, 0), Vector3.one * 0.75 * size * pulse, WHITE)
	add(pod, turn, Vector3.one * 0.62 * size * pulse, pod.color)
	for x = -1, 1, 2 do
		for y = -1, 1, 2 do
			for z = -1, 1, 2 do
				local corner = turn * CFrame.new(Vector3.new(x, y, z) * (0.55 + gap) * size)
				add(pod, corner, Vector3.one * 0.5 * size, DARK, Metal)
				add(pod, corner * CFrame.new(Vector3.new(x, y, z) * 0.2 * size), Vector3.one * 0.24 * size, YELLOW)
			end
		end
	end
	local motes = math.ceil(10 * pod.share)
	for ring = 0, 1 do
		local plane = at * CFrame.Angles(if ring == 0 then 0.5 else -0.9, t * 2, ring * 1.3)
		for n = 0, motes - 1 do
			local a = n * math.pi * 2 / motes + t * (if ring == 0 then 9 else -7)
			add(pod, plane * CFrame.new(math.cos(a) * (1.25 + gap) * size, 0, math.sin(a) * (1.25 + gap) * size),
				Vector3.one * (if n % 3 == 0 then 0.26 else 0.15) * size, if ring == 0 then CYAN else WHITE)
		end
	end
end

local function circle(pod: Pod, centre: CFrame, radius: number, count: number, size: number, color: Color3, turn: number)
	count = math.ceil(count * pod.share)
	for n = 0, count - 1 do
		local a = n * math.pi * 2 / count + turn
		add(pod, centre * CFrame.new(math.cos(a) * radius, 0, math.sin(a) * radius) * CFrame.Angles(0, -a, 0), Vector3.new(size, size * 0.5, size), color)
	end
end

-- the rings, doors and gear of the chute in the room; `t` nil puts them back as they stand
local function dress(pod: Pod, t: number?)
	local model = pod.model
	if not model then
		return
	end
	local travelled = t and t > 0.15 and t < Chute.Out and Chute.travel(pod.chute, t)
	local open = if t then Chute.doors(t) else 0
	for _, part in model:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		local along, side, spins = part:GetAttribute("Along"), part:GetAttribute("Side"), part:GetAttribute("Spin")
		if not (along or side or spins) then
			continue
		end
		local home = pod.homes[part]
		if not home then
			home = { at = part.CFrame, color = part.Color, material = part.Material }
			pod.homes[part] = home
		end
		if along then
			local lit = travelled and math.abs(along - travelled) < 2.2
			part.Color, part.Material = if lit then pod.color else home.color, if lit then Neon else home.material
		elseif side then
			local hinge = part:GetAttribute("Hinge") :: CFrame
			local swung = hinge * CFrame.Angles(0, 0, side * open * math.rad(105)) * hinge:ToObjectSpace(home.at)
			part.CFrame = if t then swung else home.at
		else
			-- the lid's middle, turned about
			local lid = CFrame.new(home.at.Position)
			part.CFrame = if t then lid * CFrame.Angles(0, t * 9, 0) * lid:ToObjectSpace(home.at) else home.at
		end
	end
end

-- Draws the trip `t` seconds in. `frame` is the middle of the pad; `tall` the toy's height on the line.
-- `flown`: it came up the chute (a toy from anywhere else only appears at the station). False once over.
function ChutePod.draw(pod: Pod, frame: CFrame, t: number, tall: number, flown: boolean): boolean
	if t >= END then
		ChutePod.destroy(pod)
		return false
	end
	pod.used = 0
	local chute, color, share = pod.chute, pod.color, pod.share
	local station = frame * CFrame.new(chute.station)
	local rest = Chute.Rail - Chute.Hang
	local spot = frame * CFrame.new(chute.station.X, rest + tall / 2 + 0.2, chute.station.Z) -- the toy's middle, hung
	local function point(local_: Vector3): Vector3
		return frame * local_
	end
	dress(pod, t)
	if flown and t < 0.55 then -- leaving the port: a puff of sparks
		local k = math.clamp((t - 0.05) / 0.5, 0, 1)
		for n = 1, math.ceil(22 * share) do
			local d = way(n)
			add(pod, CFrame.new(point(chute.route[1] + Vector3.new(-math.abs(d.X) * 0.5, d.Y * 3.2 * k, d.Z * 3.2 * k))),
				Vector3.one * 0.4 * (1 - k) + Vector3.one * 0.02, if n % 2 == 0 then color else WHITE)
		end
	end
	if flown and t > 0.1 and t < Chute.Out then
		local s = Chute.travel(chute, t)
		capsule(pod, CFrame.new(point(Chute.along(chute, s))), t, 1.2, 0, 6)
		for n = 1, math.ceil(26 * share) do -- the trail
			local behind = s - n * 0.55 / share
			if behind > 0 then
				local shake = way(n + math.floor(t * 20)) * 0.55
				add(pod, CFrame.new(point(Chute.along(chute, behind)) + shake) * CFrame.Angles(n, n * 2 + t * 8, 0),
					Vector3.one * 0.55 * (1 - n / 28), if n % 3 == 0 then CYAN elseif n % 3 == 1 then WHITE else color)
			end
		end
	end
	-- out of the mouth, down under the station, and charging up
	if t >= Chute.Out and t < Chute.Burst then
		local down = back((t - Chute.Out) / 0.45)
		local mouth = station * CFrame.new(0, -0.3, 0)
		local centre = mouth.Position:Lerp(spot.Position, down)
		local charge = Chute.smooth((t - Chute.Drop) / (Chute.Burst - Chute.Drop))
		local shake = way(math.floor(t * 40)) * 0.22 * charge
		capsule(pod, CFrame.new(centre + shake), t, 1.1 + 0.8 * charge, 0.45 * charge * (0.5 + 0.5 * math.sin(t * 30)), 6 + 14 * charge)
		for n = 1, math.ceil(44 * share) do -- sparks drawn in
			local k = (t * 2.6 + noise(n, 5)) % 1
			add(pod, CFrame.new(centre + way(n) * (5.5 * (1 - k) + 0.9)), Vector3.one * (0.3 * k * charge + 0.06),
				if n % 3 == 0 then CYAN elseif n % 3 == 1 then WHITE else color)
		end
		circle(pod, CFrame.new(centre), 4.6 - 3.2 * ((t * 2.2) % 1), 22, 0.3 * charge + 0.08, color, t * 3)
		circle(pod, frame * CFrame.new(chute.station.X, 0.25, chute.station.Z), 3.4, 28, 0.55, color, -t * 2)
	end
	-- the burst: the shell flies off, rings run out, sparks
	local after = t - Chute.Burst
	if after >= 0 and after < 0.12 then
		add(pod, spot * CFrame.Angles(t * 9, t * 7, 0), Vector3.one * (2 + after * 45), WHITE, Neon, 0.72)
	end
	if after >= 0 and after < 0.7 then
		local k = after / 0.7
		local out = 1 - (1 - k) ^ 3
		for n = 1, math.ceil(90 * share) do
			local d = way(n + 7)
			local at = spot.Position + d * out * (4 + 6 * noise(n, 6)) - Vector3.new(0, 7 * k * k, 0)
			add(pod, CFrame.new(at) * CFrame.Angles(n + t * 9, n, t * 6), Vector3.one * ((0.25 + 0.4 * noise(n, 8)) * (1 - k) + 0.02),
				if n % 4 == 0 then color elseif n % 4 == 1 then WHITE elseif n % 4 == 2 then CYAN else YELLOW)
		end
		for x = -1, 1, 2 do
			for y = -1, 1, 2 do
				for z = -1, 1, 2 do
					local at = spot.Position + Vector3.new(x, y * 0.8, z) * (1 + out * 5) - Vector3.new(0, 9 * k * k, 0)
					add(pod, CFrame.new(at) * CFrame.Angles(t * 8 * x, t * 6 * y, 0), Vector3.one * (0.7 * (1 - k) + 0.02), DARK, Metal)
				end
			end
		end
		circle(pod, spot, 1 + out * 7.5, 36, 0.5 * (1 - k) + 0.02, color, t)
		circle(pod, spot * CFrame.new(0, 1.4, 0), 0.5 + out * 5.5, 26, 0.35 * (1 - k) + 0.02, WHITE, -t)
	end
	if t > Chute.Held and t < Chute.Held + 0.9 then -- glints round the finished toy
		local ride = math.min(3, (t - Chute.Held) * 4)
		for n = 1, math.ceil(24 * share) do
			local k = (t * 1.6 + noise(n, 9)) % 1
			add(pod, CFrame.new(spot.Position + way(n) * 3.2 + Vector3.new(0, k * 1.6, -ride)) * CFrame.Angles(0.8, t * 5, 0.8),
				Vector3.one * (0.28 * math.sin(k * math.pi) + 0.02), if n % 2 == 0 then WHITE else YELLOW)
		end
	end
	for i = pod.used + 1, #pod.pool do
		pod.pool[i].Transparency = 1
	end
	return true
end

function ChutePod.destroy(pod: Pod)
	dress(pod, nil)
	pod.folder:Destroy()
	table.clear(pod.pool)
	pod.used = 0
end

return ChutePod
