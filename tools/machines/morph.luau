-- lune run tools/machines/morph <out.jsonl> <from> <to> [fps] [idle seconds]   e.g. rare2 rare3
-- An upgrade, frame by frame, from the same code the game plays; video.mjs films it. Each line is
-- one frame: { parts, cam }. The camera is ClawMorph.view.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")

local file, fromId, toId, fps, idle = table.unpack(process.args)
local perSecond, before = tonumber(fps) or 24, tonumber(idle) or 0.8
local _, _, shared = Mock.loadProject(".")
local models = shared:FindFirstChild("Models")
local function load(name, folder: any?)
	return Mock.require((folder or shared):FindFirstChild(name))
end
local Economy, Rarity, Rules = load("Economy"), load("Rarity"), load("Rules")
local ClawMorph, PartAnim, Machines = load("ClawMorph"), load("PartAnim", models), load("ClawMachines", models)
local Sign = load("Sign", models:FindFirstChild("Claws"))
local CF, V = roblox.CFrame, roblox.Vector3

local function read(id: string): (string, number, number)
	local name, stage = string.match(id, "^(%a+)(%d)$")
	for i, rarity in Rarity.Order do
		if string.lower(rarity) == name then
			return rarity, tonumber(stage) :: number, i
		end
	end
	error("unknown machine " .. id)
end
local fromRarity, fromStage, fromTier = read(fromId)
local toRarity, toStage, toTier = read(toId)

local function round(n: number): number
	return math.round(n * 1000) / 1000
end
local function list(v: any): { number }
	return { round(v.X), round(v.Y), round(v.Z) }
end
local function put(out: { any }, look: any, cf: any, size: any, color: any, transparency: number?)
	local c = { cf:GetComponents() }
	local matrix = {}
	for i = 4, 12 do
		matrix[i - 3] = round(c[i])
	end
	table.insert(out, {
		pos = { round(c[1]), round(c[2]), round(c[3]) }, matrix = matrix, size = size, color = color, shape = look.shape,
		material = look.material, transparency = transparency or look.transparency, text = look.text, textColor = look.textColor,
	})
end
local function rest(part): any
	local r = part.rot or { 0, 0, 0 }
	return CF.new(part.pos[1], part.pos[2], part.pos[3]) * CF.Angles(math.rad(r[1]), math.rad(r[2]), math.rad(r[3]))
end
local function stand(out: { any }, parts: { any }, t: number, at: any, shows: (number) -> boolean)
	for _, part in parts do
		if shows(part.pos[2]) then
			local cf, color = rest(part), part.color
			if part.anim then
				local a = PartAnim.fromSpec(part.anim)
				cf = PartAnim.frame(a, t, cf)
				if a.kind == "blink" then
					local dim = 0.3 + 0.7 * PartAnim.glow(a, t)
					color = { color[1] * dim, color[2] * dim, color[3] * dim }
				end
			end
			put(out, part, at * cf, part.size, color)
		end
	end
end
local function signOf(tier: number, stage: number): { any }
	local step = Rules.nextClawStep({ tier = tier, clawStage = stage }, Economy)
	return Sign.parts({ tier = tier, stage = stage, cost = step and step.cost,
		bonus = if not step then nil elseif step.stage > 1 then `NEXT: TOYS PAY +{(step.stage - 1) * 5}%` else `NEXT: {string.upper(Economy.ToyTiers[step.tier].rarity)} TOYS` })
end

local grand = ClawMorph.grand(toStage)
local trim = Rarity.Info[toRarity].trim
local old, new = Machines.parts(fromRarity, fromStage), Machines.parts(toRarity, toStage)
local plan = ClawMorph.plan(old, new, grand, if toStage == 1 then toRarity else `Stage {toStage}`,
	roblox.Color3.fromRGB(trim[1], trim[2], trim[3]), 420, math.random)
local total = plan.times.total
local here, signAt = CF.new(), CF.new(-14, 0, 0) -- where the room puts the sign beside the machine
local signs = { signOf(fromTier, fromStage), signOf(toTier, toStage) }
local lines = {}
for frame = 0, math.floor((before + total + 1.2) * perSecond) do
	local clock = frame / perSecond
	local t = clock - before
	local out = {}
	stand(out, old, clock, here, function(y)
		return t < ClawMorph.crumbleAt(plan, y)
	end)
	stand(out, new, clock, here, function(y)
		return t >= ClawMorph.landAt(plan, y)
	end)
	stand(out, signs[if t < plan.times.crumble then 1 else 2], clock, signAt, function()
		return true
	end)
	for _, cube in plan.cubes do
		local cf, size, color = ClawMorph.pose(plan, cube, t)
		if cf then
			put(out, { material = if cube.letter or cube.from.neon then "Neon" else nil }, cf, list(size), { color.R * 255, color.G * 255, color.B * 255 })
		end
	end
	for _, extra in ClawMorph.extras(plan, grand, t) do
		if extra.transparency < 0.98 then
			put(out, { material = "Neon" }, extra.cf, list(extra.size), trim, extra.transparency)
		end
	end
	local eye, look = ClawMorph.view(plan, grand, t)
	lines[frame + 1] = serde.encode("json", { parts = out, cam = { at = list(eye), look = list(look + V.new(-1.5, 0, 0)), fov = 46 } })
end
fs.writeFile(file, table.concat(lines, "\n"))
print(#lines, "frames")
