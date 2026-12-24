-- lune run tools/weapons/stages <out.jsonl> [r6 | r15] [side | front | close] [tool,tool]
-- Every stage of a weapon in the hands of a player, six side by side, one picture for each weapon. Then:
--   NODE_MODULES=... SIZE=1800x620 node tools/weapons/render.mjs <out.jsonl> <out.jpg> 0,1,2
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")

local out, kind, view, only = table.unpack(process.args)
kind, view = kind or "r15", view or "side"
local V, CF = roblox.Vector3, roblox.CFrame
local server, client, shared = Mock.loadProject(".")
client.Parent = Mock.game:GetService("ReplicatedStorage")
local body = require("./body")(Mock, server)
local Tools = Mock.require(shared:FindFirstChild("Tools"))
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 9
player.Parent = Mock.game:GetService("Players")
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
Mock.workspace.CurrentCamera.CFrame = CF.new(0, 5, 14)
Mock.require(client:FindFirstChild("Attack")).init()

local function round(n: number): number
	return math.round(n * 1000) / 1000
end
local lines, names = {}, {}
for _, info in Tools.List do
	if only and not table.find(string.split(only, ","), info.id) then
		continue
	end
	local ones = {}
	for tier = 0, 5 do
		local turn = if view == "front" then 205 elseif view == "close" then 125 else 118
		local one = body(kind, info, tier, CF.new((tier - 2.5) * 4.6, 3, 0) * CF.Angles(0, math.rad(turn), 0))
		one.character.Parent = Mock.workspace
		table.insert(ones, one)
		-- each is somebody, so client/Attack poses them all
		local other = if tier == 0 then player else Mock.Instance.new("Player", Mock.game:GetService("Players"))
		other.Character = one.character
	end
	Mock.step(0.6, 1 / 60)
	local parts = {}
	for _, one in ones do
		one.settle()
		for _, p in one.character:GetDescendants() do
			if p:IsA("BasePart") and (p.Transparency or 0) < 0.99 then
				local c = { p.CFrame:GetComponents() }
				local matrix = {}
				for i = 4, 12 do
					matrix[i - 3] = round(c[i])
				end
				local shape = if p.Shape then p.Shape.Name else nil
				table.insert(parts, {
					pos = { round(c[1]), round(c[2]), round(c[3]) }, matrix = matrix, size = { round(p.Size.X), round(p.Size.Y), round(p.Size.Z) },
					color = { math.round(p.Color.R * 255), math.round(p.Color.G * 255), math.round(p.Color.B * 255) },
					shape = if shape == "Block" then nil else shape, material = if p.Material then p.Material.Name else nil,
					transparency = if (p.Transparency or 0) > 0 then round(p.Transparency) else nil,
				})
			end
		end
		one.character:Destroy()
	end
	table.insert(names, info.id)
	table.insert(lines, serde.encode("json", { parts = parts, cam = { at = { -0.8, 6, 44 }, look = { -0.8, 4.4, 0 }, fov = if view == "close" then 8.6 else 10.8 } }))
end
fs.writeFile(out, table.concat(lines, "\n"))
print(table.concat(names, ","))
process.exit(0)
