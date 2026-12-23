-- lune run tools/ui-preview/sale <out folder> [small|huge] [phone]     (from the game folder)
-- Films a sale at the counter in the real arcade, from the game's own code: the world with trail.mjs
-- (world.json, film.json), the play screen over it with popups.mjs (screen.json). Particles are drawn as
-- small solid shapes flying as Roblox would move them, so their look is only close.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Arcade = require("../../tests/arcade")
local Mock = require("../../tests/mock")
local write = require("./write")
local V, CF = roblox.Vector3, roblox.CFrame

local out = process.args[1]
local phone, huge = table.find(process.args, "phone") ~= nil, table.find(process.args, "huge") ~= nil
local FPS = 30
local size = if phone then { 844, 390 } else { 1280, 720 }
local function module(folder: any, name: string): any
	return Mock.require(folder:FindFirstChild(name))
end
Mock.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(size[1], size[2])
rawget(Mock.game:GetService("UserInputService"), "_props").TouchEnabled = phone
rawget(Mock.game:GetService("UserInputService"), "_props").KeyboardEnabled = not phone
local images = write.images(function(name)
	return module(Arcade.shared, name)
end, true)
for name, entry in module(Arcade.shared, "ParticleIds") do
	entry.id = "rbxassetid://picture_" .. name
	images[entry.id] = `art/particles/png/{name}.png`
end
local stepTweens = require("./tweens")(Mock)
local game = Arcade.start()
game.buttonNamed("^ PLAY$").Activated:Fire()
local stand = game.find("SellPoint")
local middle = stand.Position
local out3 = stand.CFrame.LookVector * -1
local spot = V.new(middle.X, 3, middle.Z) + out3 * 5
game.rootPart.CFrame = CF.lookAt(spot, V.new(middle.X, 3, middle.Z))
local camera = Mock.workspace.CurrentCamera
local view = CF.lookAt(spot + out3 * 13 + V.new(0, 7.5, 0), V.new(middle.X, 5, middle.Z))
for _ = 1, 40 do
	stepTweens()
	Mock.step(0.1)
end
for _ = 1, 40 do
	Mock.step(1 / 60, 1 / 60) -- a smooth frame rate, or the coins thin out
end

-- the world that stands still: only what is near, for speed
game.character.Parent = nil
local world = {}
for _, part in write.world(Mock.workspace) do
	if math.abs(part.cf[1] - middle.X) + math.abs(part.cf[3] - middle.Z) < 75 then
		table.insert(world, part)
	end
end
local person = module(Arcade.shared, "Cast").build("pip", Mock.Instance.new("Model", Mock.workspace), CF.new(0, 0, 0))
local joints = {}
for _, joint in person:GetDescendants() do
	if joint.ClassName == "Motor6D" then
		joints[joint.Part1] = { from = joint.Part0, at = joint.C0 * joint.C1:Inverse() }
	end
end
local function settle(part: any): any
	local link = joints[part]
	if link then
		part.CFrame = settle(link.from) * link.at
	end
	return part.CFrame
end
person:FindFirstChild("HumanoidRootPart").CFrame = game.rootPart.CFrame
for part in joints do
	settle(part)
end
person.Parent = nil
for _, d in person:GetDescendants() do
	if d:IsA("BasePart") and (d.Transparency or 0) < 0.9 then
		local c = d.Color
		table.insert(world, { cf = write.round({ d.CFrame:GetComponents() }), size = { d.Size.X, d.Size.Y, d.Size.Z }, color = { c.R * 255, c.G * 255, c.B * 255 },
			s = if rawget(d, "_props").Shape then d.Shape.Name else nil })
	end
end
game.character.Parent = Mock.workspace

-- particles, moved by hand
local bits: { any } = {}
local function key(sequence: any, t: number): number
	local keys = sequence.Keypoints
	for i = 2, #keys do
		if t <= keys[i].Time then
			local a, b = keys[i - 1], keys[i]
			return a.Value + (b.Value - a.Value) * (t - a.Time) / math.max(1e-6, b.Time - a.Time)
		end
	end
	return keys[#keys].Value
end
local function emit(e: any, count: number)
	local at = e.Parent
	local where, box = nil, nil
	if at.ClassName == "Attachment" then
		where = rawget(at, "_props").WorldPosition or at.Parent.Position
	else
		where, box = at.Position, at.Size
	end
	local sprite = string.match(e.Texture or "", "picture_(%w+)")
	if sprite == "glow" or sprite == "ring" then
		return -- soft light, which solid shapes cannot show
	end
	for _ = 1, count do
		local off = if box then V.new((math.random() - 0.5) * box.X, (math.random() - 0.5) * box.Y, (math.random() - 0.5) * box.Z) else V.zero
		local lean, round = math.rad(e.SpreadAngle.X) * math.random(), math.random() * math.pi * 2
		local way = V.new(math.sin(lean) * math.cos(round), math.cos(lean), math.sin(lean) * math.sin(round))
		table.insert(bits, { at = where + off, v = way * (e.Speed.Min + math.random() * (e.Speed.Max - e.Speed.Min)), e = e, pull = e.Acceleration, drag = e.Drag,
			size = e.Size, color = e.Color.Keypoints[1].Value, age = 0, life = e.Lifetime.Min + math.random() * (e.Lifetime.Max - e.Lifetime.Min), coin = sprite == "coin", turn = math.random() * 6 })
	end
end
Mock.onEmit = emit
local owed: { [any]: number } = {}
local function loops()
	for _, child in Mock.workspace:GetChildren() do
		if child.Name == "ParticleVolume" and (child.Position - game.rootPart.Position).Magnitude < 20 then
			for _, e in child:GetChildren() do
				if e.ClassName == "ParticleEmitter" and e.Enabled then
					owed[e] = (owed[e] or 0) + e.Rate / FPS
					emit(e, math.floor(owed[e]))
					owed[e] %= 1
				end
			end
		end
	end
end
local function shapes(): { any }
	local list = {}
	local function add(cf: any, x: number, y: number, z: number, c: any, neon: boolean, round: boolean)
		table.insert(list, { cf = write.round({ cf:GetComponents() }), size = { x, y, z }, color = { c.R * 255, c.G * 255, c.B * 255 },
			m = if neon then "Neon" else nil, s = if round then "Cylinder" else nil })
	end
	for i = #bits, 1, -1 do
		local bit = bits[i]
		bit.age += 1 / FPS
		if bit.age >= bit.life then
			table.remove(bits, i)
			continue
		end
		bit.v = (bit.v + bit.pull / FPS) * 2 ^ (-bit.drag / FPS)
		bit.at += bit.v / FPS
		local s = key(bit.size, bit.age / bit.life)
		if bit.coin then
			add(CF.new(bit.at) * CF.Angles(0, bit.turn + bit.age * 9, 0), 0.12, s * 0.8, s * 0.8, bit.color, false, true)
		else
			s *= 0.35
			add(CF.new(bit.at) * CF.Angles(bit.turn, bit.turn, 0), s, s, s, bit.color, true, false)
		end
	end
	local folder = Mock.workspace:FindFirstChild("SaleShow")
	for _, d in if folder then folder:GetChildren() else {} do
		if d.Position.Y > -50 then
			add(d.CFrame, d.Size.X, d.Size.Y, d.Size.Z, d.Color, false, d.Name == "SaleCoin")
		end
	end
	return list
end

-- the play screen: what moves during a sale is drawn again for every frame, the rest once
local root = game.gui:FindFirstChild("FactoryHud"):FindFirstChild("Root")
local MOVES = { Coinflight = true, Corner = true, Popups = true }
local function moving(child: any): boolean
	return MOVES[child.Name] or child.ClassName == "ImageLabel"
end
local page = root:FindFirstChild("Layer")
local still = write.gui(root)
for _, node in still.children do
	if node.Name == "Layer" then
		node.children = {}
		for _, child in page:GetChildren() do
			if not moving(child) then
				table.insert(node.children, write.gui(child))
			end
		end
	end
end

local film, screens, most = {}, {}, 0
local SaleShow, Coins = module(Arcade.client, "SaleShow"), module(Arcade.client, "CoinFly")
local palette = { { 235, 88, 88 }, { 255, 176, 60 }, { 96, 200, 120 }, { 90, 160, 240 }, { 240, 236, 220 } }
for i = 1, 24 do
	SaleShow.saw(roblox.Color3.fromRGB(table.unpack(palette[i % #palette + 1])))
end
local function shoot(seconds: number)
	for _ = 1, math.floor(seconds * FPS) do
		stepTweens()
		loops()
		local children = {}
		for _, child in page:GetChildren() do
			if moving(child) then
				table.insert(children, write.gui(child))
			end
		end
		table.insert(film, { camera = write.round({ view:GetComponents() }), parts = shapes() })
		table.insert(screens, { class = "Frame", BackgroundTransparency = 1, Size = { 1, 0, 1, 0 }, children = children })
		for _ = 1, 2 do
			Mock.step(1 / FPS / 2, 1 / FPS / 2)
		end
		most = math.max(most, Coins.visible())
	end
end
shoot(0.4)
local before = game.coins()
local earned = if huge then 48200 else 64
local total = before + earned
Mock.require(Arcade.client:FindFirstChild("Messages"):FindFirstChild("Money")).sold({ coins = earned, total = total, at = middle, full = if huge then 1 else 0.12 })
shoot(if huge then 5.6 else 2.8)
fs.writeDir(out)
fs.writeFile(out .. "/world.json", serde.encode("json", { parts = world, spots = {} }))
fs.writeFile(out .. "/film.json", serde.encode("json", { frames = film, fps = FPS, view = size }))
fs.writeFile(out .. "/screen.json", serde.encode("json", { images = images, still = still, frames = screens, marks = {}, size = size, fps = FPS }))
print(`{#film} frames, {#world} parts, at most {most} coins on screen`)
