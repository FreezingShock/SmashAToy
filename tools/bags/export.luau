-- lune run tools/bags/export <out.json> [bag ids, or all] [r15 | r6 | alone] [share, or a list like 0,0.5,1] [run]
-- The bags as the server puts them on a player (BagView), drawn by tools/bags/render.mjs. `run` swings the arms back,
-- to look for clipping. `film` in place of the share writes 5 seconds of the bar filling, 30 pictures a second.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")

local out, ids, body, shares, way = table.unpack(process.args)
body, shares = body or "r15", shares or "0.62"
local V, CF, Color3 = roblox.Vector3, roblox.CFrame, roblox.Color3
local server, client, shared = Mock.loadProject(".")
client.Parent = Mock.game:GetService("ReplicatedStorage")
local function get(parent: any, name: string): any
	return Mock.require(parent:FindFirstChild(name))
end
local Bags, BagView = get(shared, "Bags"), get(server, "BagView")
local BagFills = get(client, "BagFills")

local function character(): any
	local model = Mock.Instance.new("Model", Mock.workspace)
	local function limb(name: string, x: number, y: number, z: number, at: any, color: any)
		local part = Mock.Instance.new("Part", model)
		part.Name, part.Size, part.CFrame, part.Color, part.Material = name, V.new(x, y, z), at, Color3.fromRGB(table.unpack(color)), roblox.Enum.Material.SmoothPlastic
	end
	local SKIN, SHIRT, PANTS, SHOE = { 255, 204, 153 }, { 61, 150, 235 }, { 52, 56, 90 }, { 240, 240, 250 }
	local swing = if way == "run" then 50 else 0
	if body == "r6" then
		limb("Torso", 2, 2, 1, CF.new(0, 3, 0), SHIRT)
		limb("Head", 1.2, 1.2, 1.2, CF.new(0, 4.6, 0), SKIN)
		for _, s in { -1, 1 } do
			limb("Arm", 1, 2, 1, CF.new(s * 1.5, 3.5, 0) * CF.Angles(math.rad(s * swing), 0, 0) * CF.new(0, -0.5, 0), SKIN)
			limb("Leg", 0.98, 2, 0.98, CF.new(s * 0.5, 2, 0) * CF.Angles(math.rad(-s * swing * 0.7), 0, 0) * CF.new(0, -1, 0), PANTS)
		end
	elseif body == "r15" then
		limb("LowerTorso", 1.9, 0.45, 0.98, CF.new(0, 2.1, 0), PANTS)
		limb("UpperTorso", 1.95, 1.55, 0.98, CF.new(0, 3.08, 0), SHIRT)
		limb("Head", 1.2, 1.2, 1.2, CF.new(0, 4.48, 0), SKIN)
		for _, s in { -1, 1 } do
			local shoulder = CF.new(s * 1.46, 3.6, 0) * CF.Angles(math.rad(s * swing), 0, 0)
			limb("UpperArm", 0.94, 1.1, 0.94, shoulder * CF.new(0, -0.4, 0), SHIRT)
			limb("LowerArm", 0.9, 0.95, 0.9, shoulder * CF.new(0, -1.2, 0), SKIN)
			limb("Hand", 0.92, 0.32, 0.92, shoulder * CF.new(0, -1.76, 0), SKIN)
			local hip = CF.new(s * 0.5, 1.95, 0) * CF.Angles(math.rad(-s * swing * 0.7), 0, 0)
			limb("Leg", 0.92, 1.7, 0.92, hip * CF.new(0, -0.8, 0), PANTS)
			limb("Foot", 0.94, 0.32, 1.05, hip * CF.new(0, -1.78, -0.05), SHOE)
		end
	else
		limb("Torso", 2, 2, 1, CF.new(0, 3, 0), SHIRT)
		model.Torso.Transparency = 1
	end
	return model
end

local function dump(model: any): any
	local parts, panes = {}, {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local cf, size, color = part.CFrame, part.Size, part.Color
			local x, y, z = cf.XVector, cf.YVector, cf.ZVector
			local gui = part:FindFirstChildOfClass("SurfaceGui")
			if gui then
				table.insert(panes, { pos = { cf.X, cf.Y, cf.Z }, matrix = { x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z }, size = { size.X, size.Y, size.Z },
					text = gui:FindFirstChild("Words", true).Text })
			elseif part.Transparency < 0.99 and size.X > 0.003 then
				table.insert(parts, { pos = { cf.X, cf.Y, cf.Z }, matrix = { x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z }, size = { size.X, size.Y, size.Z },
					color = { color.R, color.G, color.B }, material = part.Material.Name, shape = part.Shape and part.Shape.Name, clear = part.Transparency })
			end
		end
	end
	return { parts = parts, panes = panes }
end

local scenes = {}
for _, bag in Bags.All do
	if ids and ids ~= "all" and not table.find(string.split(ids, ","), bag.id) then
		continue
	end
	local model = character()
	BagView.wear(model, bag)
	local worn = model:FindFirstChild("BagOnBack")
	local room = if bag.from then 24000 else bag.capacity
	local function scene(share: number, t: number, words: string?)
		local count = if bag.endless then math.floor(share * 12480) else math.floor(share * room)
		BagView.fill(model, count, room, bag.endless)
		BagFills.pose(worn, share, t)
		for _, joint in worn:GetDescendants() do -- what the engine does with a Motor6D
			if joint:IsA("Motor6D") then
				joint.Part1.CFrame = joint.Part0.CFrame * joint.C0 * (joint.Transform or CF.identity)
			end
		end
		local made = dump(model)
		made.id, made.name, made.share, made.count = bag.id, bag.name, share, #worn:GetDescendants()
		table.insert(scenes, made)
	end
	if shares == "film" then
		for i = 0, 149 do
			local t = i / 30
			-- it fills in steps, as toys are broken
			local k = math.clamp(t / 3.9, 0, 1) * 9
			local step = math.floor(k)
			local part = math.clamp((k - step) * 2.2, 0, 1)
			scene(math.min(1, (step + 1 - (1 - part) ^ 3) / 9), t)
		end
	else
		for _, share in string.split(shares, ",") do
			scene(tonumber(share) :: number, 0.35)
		end
	end
	model:Destroy()
end
fs.writeFile(out, serde.encode("json", scenes))
print(#scenes, "scenes")
