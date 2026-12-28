-- lune run tests/weapon_stages
-- What a weapon's stage adds (client/StageIdle, Shared/MeleeEffects, client/Strike): Crystal glows and
-- Cosmic has streaks turning round it on every weapon, swings at nothing show something, nothing is left
-- behind when the weapon is put away, and a phone does less of it all.
local roblox = require("@lune/roblox")
local Mock = require("./mock")

local V, CF = roblox.Vector3, roblox.CFrame
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

local server, client, shared = Mock.loadProject(".")
client.Parent = Mock.game:GetService("ReplicatedStorage")
local function get(parent: any, name: string): any
	return Mock.require(parent:FindFirstChild(name))
end
local Tools, AttackPose, Effects, WeaponGlow = get(shared, "Tools"), get(shared, "AttackPose"), get(shared, "Effects"), get(shared, "WeaponGlow")
local Attack, Particles, Settings = get(client, "Attack"), get(client, "Particles"), get(client, "Settings")
local Avatar = require("../tools/weapons/avatar")(Mock)

-- the colors ---------------------------------------------------------------------------------
for _, tool in Tools.List do
	for tier = 0, 5 do
		local main, accent = WeaponGlow.of(tool.id, tier)
		check(main and accent, `{tool.id} glows at stage {tier}`)
	end
end

-- every close-up weapon has its own hit, finisher and swing at nothing, bigger with each stage -----
local function count(name: string, tier: number): number
	local total = 0
	for _, layer in Effects.List[name] do
		if layer.n and (not layer.tier or tier + 1 >= layer.tier) then
			total += layer.n * #Effects.spots(layer)
		end
	end
	return total
end
for _, name in { "hammer", "bat", "chuck", "punch", "drill", "saw" } do
	check(count(name .. "_hit", 5) >= count(name .. "_hit", 0), `{name} hits harder at the top`)
	check(count(name .. "_end", 0) > count(name .. "_hit", 0), `{name} ends a combo with more`)
	check(count(name .. "_end", 5) <= 130, `{name} ends with {count(name .. "_end", 5)} particles at most`)
end

-- held ---------------------------------------------------------------------------------------
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 9
player.Parent = Mock.game:GetService("Players")
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
Mock.workspace.CurrentCamera.CFrame = CF.new(0, 5, 14)
Attack.init()
local emitted = 0
Mock.onEmit = function(_, n)
	emitted += n
end
local function all(root: any, class: string): { any }
	local list = {}
	for _, d in root:GetDescendants() do
		if d.ClassName == class then
			table.insert(list, d)
		end
	end
	return list
end
local function wield(tool: any, tier: number): (any, () -> ())
	local character = Mock.Instance.new("Model", Mock.workspace)
	player.Character = character
	local made = Avatar.new(character, "r15")
	made.HumanoidRootPart.CFrame = CF.new(0, 3, 0)
	local item
	if tool.bare then
		get(server, "GloveView").wear(character, tier)
		Attack.play(character, tool, nil, 1, nil, 0) -- gloves show once they have been used
	else
		item = get(server, "ToolView").new(tool, tier)
		item.Parent = character
		Avatar.hold(made, item, "r15")
	end
	Mock.step(3, 1 / 30)
	return character, function()
		character.Parent = nil
		Mock.step(2.5, 1 / 30)
	end
end
local input = rawget(Mock.game:GetService("UserInputService"), "_props")
for _, phone in { false, true } do
	input.TouchEnabled, input.KeyboardEnabled = phone, not phone
	for _, tool in Tools.List do
		local hands = if tool.bare then 2 else 1
		for tier = 3, 5 do
			local character, away = wield(tool, tier)
			local beams = all(character, "Beam")
			local rings = if phone then 2 else 3 * 2 -- a soft and a sharp one each
			check(#beams == (if tier == 5 then rings * hands else 0), `{tool.id} has {#beams} streaks round it at stage {tier}`)
			if tier == 5 then
				local before = beams[1].Attachment1.CFrame
				Mock.step(0.2, 1 / 30)
				check((beams[1].Attachment1.CFrame.Position - before.Position).Magnitude > 0.1, `{tool.id}'s streaks turn`)
				for _, beam in beams do -- a curve that leaves its ring would look like a bent wire
					local a, b = beam.Attachment0.CFrame, beam.Attachment1.CFrame
					check(a.XVector:Dot((b.Position - a.Position).Unit) > 0 and b.XVector:Dot((b.Position - a.Position).Unit) > 0, `{tool.id}'s streaks follow the ring`)
				end
			end
			away()
			check(#all(character, "Beam") + #all(character, "Trail") == 0, `{tool.id} leaves no streaks behind`)
		end
		if tool.kind == "swing" then
			local character, away = wield(tool, 5)
			check(#all(character, "Trail") % 2 == 0 or not phone, `{tool.id} has no halo on a phone`)
			emitted = 0
			local data = AttackPose.get(tool.id)
			for strike = 0, data.combo.length - 1 do
				Attack.play(character, tool, nil, 1, nil, strike)
				Mock.step(math.max(tool.interval, data.hit + 0.02), 1 / 60)
			end
			check(emitted > 0, `{tool.id} shows something when it swings at nothing`)
			away()
		end
	end
end
input.TouchEnabled, input.KeyboardEnabled = false, true

Settings.set("particles", 0)
local character, away = wield(Tools.get("hammer"), 5)
for _, beam in all(character, "Beam") do
	check(beam.Enabled == false, "no streaks with particles off")
end
-- Low is clearly lighter, changed while the weapon is held, and full comes back as it was
local function lit(): number
	local n = 0
	for _, beam in all(character, "Beam") do
		n += if beam.Enabled then 1 else 0
	end
	return n
end
local function rates(): number
	local n = 0
	for _, emitter in all(character, "ParticleEmitter") do
		n += if emitter.Enabled then emitter.Rate else 0
	end
	return n
end
Settings.set("particles", 1)
Mock.step(0.2, 1 / 30)
local beams, held = lit(), rates()
Settings.set("particles", 0.4)
Mock.step(0.2, 1 / 30)
check(lit() == 2, `{lit()} of {beams} streaks at Low`)
check(rates() < held * 0.35, `Low sheds {rates()} a second instead of {held}`)
Settings.set("particles", 1)
Mock.step(0.2, 1 / 30)
check(lit() == beams and math.abs(rates() - held) < 0.01, "full is full again")
away()
local function played(name: string, setting: number): number
	Settings.set("particles", setting)
	emitted = 0
	Particles.play(name, V.new(0, 5, 0), { tier = 6 })
	Mock.step(3)
	return emitted
end
for name in Effects.Weapon do
	if Effects.List[name] and count(name, 5) >= 25 then
		local full, low = played(name, 1), played(name, 0.4)
		check(low > 0 and low <= full * 0.36, `{name} plays {low} of {full} at Low`)
	end
end
Settings.set("particles", 1)
check(#Mock.errors == 0, `no errors: {table.concat(Mock.errors, "; ")}`)
print(`weapon_stages: {passed} checks passed`)
