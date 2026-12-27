-- Records a claw game from the real server and client scripts, for a preview outside Roblox.
-- lune run tools/claw/film <out.json> [spot=8] [toy=id] [trait=id] [size=id] [phone] [tier=N] [select]
--   [kind=1..9] [dice=3..7] which dice, and how many
--   [cards=push_up,hold,gold,pull,star,twin,trait_golden,scramble,chip,sweet,grow,enchant_fiery,rankup,jackpot,
--   mythic,bigbang_galaxy,vault,divine_celestial] one for each die, the rare ones last [skip] [leave] [line] [again]
--   [cannon] a round of the Toy Cannon: a miss, then a hit; its marks are aim, fly, miss, aim2, fly2, land, reveal, shown
--   [drop] [stage=1..3] [cards=wind_left,cups_right,gold] [nudge=2:A,5:D] [skip]
-- drop: a round of Toy Drop instead, with those cards and nudges (which bounce, which key); its marks are
--   chute, cards, fall, land, reveal, shown. pad: with a gamepad's hints. skip: clicks through every part
-- [chute] a ride down the Worker Chute, the fan used on its second floor; its marks are floor1.., dive, reveal, shown.
--   Workers show without their clothes here, which come from Roblox: judge those in Studio
-- insert: at the machine, a second before PLAY is pressed: the ticket (coin: a coin), capsule or fuse going into the machine; its mark is insert.
--   only: stop a second into the game
-- veteran: every toy was won before. lit=N: the light stops on toy N, or lit=best: on the pick. quick [rush] [old] [to=N] [drag]: the player grabs at once, to spot, in the fewest keys
-- leave: also the claw taking the toy to the pad; line: to the ceiling line instead; again: not a first win
-- Then: node tools/claw/render.mjs <out.json> <folder> (see that file)
local fs = require("@lune/fs")
local net = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local ClawPlayer = require("../../tests/claw_player")
local Mock = require("../../tests/mock")
local saves = require("../../tests/saves")
local write = require("../ui-preview/write")

local out = process.args[1]
local args: { [string]: string } = {}
for i = 2, #process.args do
	local key, value = string.match(process.args[i], "^(%w+)=(.+)$")
	args[key or process.args[i]] = value or "yes"
end
local spot, tier = tonumber(args.spot or "8") :: number, tonumber(args.tier or "3") :: number
local phone = args.phone ~= nil

math.randomseed(tonumber(args.seed or "4") :: number)
local server, client, shared = Mock.loadProject(".")
local game_ = Mock.game
local images = write.images(function(name)
	return Mock.require(shared:FindFirstChild(name))
end, true)
if phone then
	Mock.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(844, 390)
	rawget(game_:GetService("UserInputService"), "_props").TouchEnabled = true
end

if args.pad then
	Mock.lastInput = { Name = "Gamepad1" }
end

-- tweens that really move, unlike the test engine's
local tweens: { [any]: any } = {}
local plainTween = rawget(game_:GetService("TweenService"), "_props").Create
rawget(game_:GetService("TweenService"), "_props").Create = function(_, object, info, goal)
	return {
		Cancel = function() end,
		Completed = plainTween(nil, object, info, goal).Completed,
		Play = function()
			local from = {}
			for key in goal do
				from[key] = object[key]
			end
			for tween in tweens do
				if tween.object == object then
					tweens[tween] = nil
				end
			end
			tweens[{ object = object, from = from, goal = goal, start = Mock.now, info = info }] = true
		end,
	}
end
local function stepTweens()
	for tween in tweens do
		local t = math.clamp((Mock.now - tween.start) / math.max(tween.info.Time, 1e-3), 0, 1)
		local style = tween.info.EasingStyle
		local u = t - 1
		local f = if style and style.Name == "Back" then 1 + 2.7 * u ^ 3 + 1.7 * u ^ 2 else 1 - u * u
		for key, goal in tween.goal do
			local from = tween.from[key]
			pcall(function()
				tween.object[key] = if type(goal) == "number" then from + (goal - from) * f else from:Lerp(goal, f)
			end)
		end
		if t >= 1 and tween.info.RepeatCount == -1 then
			tween.start, tween.from, tween.goal = Mock.now, tween.goal, tween.from
		elseif t >= 1 then
			tweens[tween] = nil
		end
	end
end

local events = {}
-- the particle pictures, as if uploaded
local sprites: { [string]: string } = {}
for name, entry in Mock.require(shared:FindFirstChild("ParticleIds")) do
	entry.id = "rbxassetid://picture_" .. name
	sprites[entry.id] = name
	images[entry.id] = `art/particles/png/{name}.png`
end
-- the dice's surfaces, as if uploaded
for name, entry in Mock.require(shared:FindFirstChild("DiceTextures")) do
	if entry.id == "" and not args.bare then
		entry.id = "rbxassetid://surface_" .. name
	end
end
local function rgb(c): { number }
	return { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) }
end
local function keys(sequence): { any }
	local list = {}
	for _, key in sequence.Keypoints do
		table.insert(list, { key.Time, key.Value })
	end
	return list
end
local function burst(emitter, count)
	local at = emitter.Parent
	local turned = if at.ClassName == "Attachment" then rawget(at, "_props").WorldCFrame else nil
	local where = if turned
		then turned.Position
		elseif at.ClassName == "Attachment" then rawget(at, "_props").WorldPosition or at.Parent.Position
		else at.Position
	local box = if at.ClassName == "Attachment" then nil else at.Size
	local one = roblox.NumberSequence.new(1, 0)
	table.insert(events, {
		n = count,
		at = { where.X, where.Y, where.Z },
		color = rgb(emitter.Color.Keypoints[1].Value),
		color2 = rgb(emitter.Color.Keypoints[#emitter.Color.Keypoints].Value),
		speed = { emitter.Speed.Min, emitter.Speed.Max },
		life = { emitter.Lifetime.Min, emitter.Lifetime.Max },
		pull = emitter.Acceleration and emitter.Acceleration.Y or 0,
		drag = emitter.Drag or 0,
		size = keys(emitter.Size or one),
		fade = keys(emitter.Transparency or roblox.NumberSequence.new(0)),
		spread = emitter.SpreadAngle and emitter.SpreadAngle.X or 0,
		sprite = sprites[emitter.Texture or ""] or "star",
		light = emitter.LightEmission or 0,
		z = emitter.ZOffset or 0,
		spin = emitter.RotSpeed and emitter.RotSpeed.Max or 0,
		along = emitter.Orientation == roblox.Enum.ParticleOrientation.VelocityParallel,
		flat = emitter.Orientation == roblox.Enum.ParticleOrientation.VelocityPerpendicular,
		up = turned and { turned.UpVector.X, turned.UpVector.Y, turned.UpVector.Z },
		box = box and { box.X, box.Y, box.Z },
		inward = emitter.ShapeInOut == roblox.Enum.ParticleEmitterShapeInOut.Inward,
	})
end
-- looping emitters, as a burst each frame
local owed: { [any]: number } = {}
local function loops(seconds: number)
	local function take(root)
		for _, e in root:GetDescendants() do
			if e.ClassName == "ParticleEmitter" and e.Enabled ~= false and (e.Rate or 20) > 0 then
				owed[e] = (owed[e] or math.random()) + (e.Rate or 20) * seconds
				if owed[e] >= 1 then
					burst(e, math.floor(owed[e]))
					owed[e] %= 1
				end
			end
		end
	end
	for _, child in Mock.workspace:GetChildren() do
		if
			child.Name == "ParticleVolume"
			or child.Name == "ClawToys"
			or child.Name == "ClawDice"
			or child.Name == "DropToys"
			or child.Name == "CannonToys"
			or child.Name == "ChuteRide"
			or child.Name == "PrizeChamber"
		then
			take(child)
		end
	end
end
Mock.onEmit = burst

local roll: { string? } = {}
Mock.require(shared:FindFirstChild("Traits")).roll = function()
	return roll[1], roll[2]
end
-- and the asked cards come up
local TOYS = if args.drop then 7 elseif args.cannon then 23 else nil -- on show there; the claw deals its own way
local function cardOf(word: string): any
	local Drift, K = Mock.require(shared:FindFirstChild("Drift")), Mock.require(shared:FindFirstChild("Config")).Claw
	local id, what = string.match(word, "^(%a+)_?(.*)$")
	-- a face of a die (push_left, hold, gold, pull, star; gust_left, pegs, bigball and the like at the other
	-- machines) or a star special (trait_golden, twin, scramble)
	local face = if id == "gust"
		then word
		elseif id == "push" then what
		elseif id == "trait" or id == "twin" or id == "scramble" then "star"
		else id
	local stars = if id == "trait" or id == "twin" then 3 elseif id == "scramble" then 4 else 1
	local at = K.Cells[spot]
	local card = Drift.card(K, face, TOYS or #K.Cells, math.random, stars, id, { x = at[1], z = at[2] })
	card.trait = if what ~= "" and id ~= "push" and id ~= "gust" then what else card.trait
	if not card.trait and (id == "enchant" or id == "bigbang" or id == "divine") then
		card.trait = "galaxy"
	end
	return card
end
if args.lit then
	Mock.require(shared:FindFirstChild("Claw")).lit = function(shares)
		return tonumber(args.lit) or table.find(shares, math.max(table.unpack(shares)))
	end
end
-- the asked toy stands on the asked spot from the start, as the server sees it
if args.toy or args.size or args.trait then
	local Claw = Mock.require(shared:FindFirstChild("Claw"))
	local stock = Claw.stock
	Claw.stock = function(...)
		local list = stock(...)
		list[spot].id = args.toy or list[spot].id
		list[spot].trait, list[spot].size = args.trait, args.size
		-- the toy's own rarity and the real chance of it from this machine
		local Pool = Mock.require(shared:FindFirstChild("Pool"))
		local Config, Economy =
			Mock.require(shared:FindFirstChild("Config")), Mock.require(shared:FindFirstChild("Economy"))
		local toys = shared:FindFirstChild("Toys")
		local rarity = Config.Rarity[Mock.run(toys:FindFirstChild(list[spot].id)).rarity].tier
		local of = 0
		for _, module in toys:GetChildren() do
			of += if Config.Rarity[Mock.run(module).rarity].tier == rarity then 1 else 0
		end
		list[spot].rarity, list[spot].new = rarity, nil
		list[spot].left = if rarity > tier then Economy.Pool.stay else nil
		list[spot].chance = Pool.chance(Pool.odds(Economy, tier, 3)[rarity] or 1e-4, of, args.trait, args.size)
		return list
	end
end
Mock.run(server)
local players = game_:GetService("Players")
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 9
player.Name, player.DisplayName = "Player", "Player"
Mock.Instance.new("PlayerGui", player)
Mock.Instance.new("Backpack", player)
Mock.localPlayer = player
rawget(players, "_props").LocalPlayer = player
Mock.mouse = { Hit = roblox.CFrame.new() }
local character = Mock.Instance.new("Model", Mock.workspace)
local rootPart = Mock.Instance.new("Part", character)
rootPart.Name = "HumanoidRootPart"
Mock.Instance.new("Attachment", rootPart).Name = "RootAttachment"
Mock.Instance.new("Humanoid", character)
player.Character = character
local won: { [string]: number } = if args.again and args.toy then { [args.toy] = 3 } else {}
if args.veteran then -- somebody who has won every toy
	for _, module in shared:FindFirstChild("Toys"):GetChildren() do
		won[module.Name] = 3
	end
end
saves.put(
	9,
	{
		Data = {
			version = Mock.require(shared:FindFirstChild("Rules")).VERSION,
			coins = 5000000,
			starter = true,
			grabs = if args.first then 0 else 1,
			diceKind = tonumber(args.kind or "1"),
			diceCount = math.max(tonumber(args.dice or "3") :: number, #string.split(args.cards or "", ",")),
			tier = if args.cannon then math.max(tier, 6) else tier,
			clawStage = 3,
			dropTier = tier,
			dropStage = tonumber(args.stage or "2"),
			capsules = 5,
			tickets = if args.coin then 0 else 5,
			workerTickets = 5,
			fuses = 5,
			cannonTier = if args.cannon then tier else nil,
			cannonStage = if args.cannon then tonumber(args.stage or "2") else nil,
			won = won,
			upgrades = if args.claw then { claw = tonumber(args.claw) } else {},
			pad = if args.line then { id = "burger_frog", mult = 1, removed = 0 } else nil,
			stash = if args.line
				then { { id = "ramen_panda", mult = 1, removed = 0 }, { id = "boba_axolotl", mult = 1, removed = 0 } }
				else {},
		},
		MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} },
		GlobalUpdates = { 0, {} },
	}
)
player.Parent = players
players.PlayerAdded:Fire(player)
Mock.run(client)
Mock.step(1)
local plot
for _, model in Mock.workspace.Factories:GetChildren() do
	plot = if model:GetAttribute("Owner") == 9 then model else plot
end
local claw = ClawPlayer.new(player, plot)
if args.cards then
	claw.cards = {}
	for word in string.gmatch(args.cards, "[%w_]+") do
		table.insert(claw.cards, cardOf(word))
	end
end

-- the asked toy and roll stand on the asked spot; a few others roll for real
local pit = claw.pit.toys
for i, prize in pit do
	pit[i] = table.clone(prize)
	pit[i].x += 0.001 -- so the client sees a new toy
end
pit[spot].trait, pit[spot].size = args.trait, args.size
if args.toy then
	pit[spot].id = args.toy
end
if not args.plain then
	pit[2].trait, pit[12].size, pit[10].trait = "frozen", "tiny", "emerald"
end
if args.old then
	for i, prize in pit do
		print("toy", i, prize.id, prize.trait, prize.size, prize.x, prize.z)
	end
end
claw.toServer:FireServer("ready")
Mock.step(1)

-- recording ------------------------------------------------------------------------
local machine = claw:find(
	if args.chute
		then "WorkerChute"
		elseif args.cannon then "CannonMachine"
		elseif args.drop then "DropMachine"
		else "ClawMachine"
)
local centre = machine:GetAttribute("Origin").Position
local ids: { [any]: number } = {}
local known: { [any]: string } = {}
local count = 0
local frames = {}
local lastGui = ""

local function r3(n: number): number
	return math.round(n * 1000) / 1000
end
local function collect(): { any }
	local parts = {}
	local function take(rootObject)
		for _, d in if rootObject then rootObject:GetDescendants() else {} do
			if d:IsA("BasePart") then
				table.insert(parts, d)
			end
		end
	end
	take(machine)
	take(
		Mock.workspace:FindFirstChild(
			if args.chute
				then "ChuteRide"
				elseif args.cannon then "CannonToys"
				elseif args.drop then "DropToys"
				else "ClawToys"
		)
	)
	take(Mock.workspace:FindFirstChild("PrizeChamber"))
	take(Mock.workspace:FindFirstChild("ClawDice"))
	-- what goes into the machine
	for _, child in Mock.workspace:GetChildren() do
		if child.Name == "Play" then
			take(child)
		end
	end
	take(Mock.workspace:FindFirstChild("Inserting"))
	local glow = Mock.workspace:FindFirstChild("IntakeGlow")
	if glow then
		table.insert(parts, glow)
	end
	if args.leave then
		take(Mock.workspace:FindFirstChild("LineClaws"))
		take(plot:FindFirstChild("Conveyor"))
		take(plot:FindFirstChild("Toy"))
	end
	return parts
end
local room = {}
local ownParts = {}
for _, moving in
	{
		machine,
		if args.leave then plot:FindFirstChild("Conveyor") else machine,
		if args.leave then plot:FindFirstChild("Toy") else machine,
	}
do
	for _, d in moving:GetDescendants() do
		ownParts[d] = true
	end
end
for _, d in plot:GetDescendants() do
	if d:IsA("BasePart") and not ownParts[d] and (d.Position - centre).Magnitude < (if args.leave then 120 else 60) then
		table.insert(room, d)
	end
end

local function describe(part): string?
	local cf, size = part.CFrame, part.Size
	local hidden = rawget(part, "_props").LocalTransparencyModifier == 1
	local clear = if hidden then 1 else part.Transparency
	local extra = nil
	if part.Name == "Reticle" or part.Name == "Picked" then
		local gui = part:FindFirstChildOfClass("SurfaceGui")
		clear = if gui and gui.Enabled == false then 1 else clear
		for _, d in part:GetDescendants() do
			if d.ClassName == "UIStroke" then
				extra = if not (gui and gui.Enabled == false) then { ring = rgb(d.Color) } else nil
			end
		end
	elseif part.Name == "Aura" then
		extra = { aura = true }
		for _, d in part:GetDescendants() do
			if d.ClassName == "BillboardGui" and d.Enabled then
				extra.label = d.TextLabel.Text
				extra.color = rgb(d.TextLabel.TextColor3)
				extra.sign = { r3(d.Size.X.Scale), r3(d.Size.Y.Scale), r3(d.StudsOffset.Y) } -- how wide, how tall, how high up
			end
		end
	elseif part.Name == "Body" or part.Name == "Plate" then
		local skin = part:FindFirstChildOfClass("Texture")
		if skin and skin.Transparency < 1 then
			extra = {
				skin = string.match(skin.Texture, "surface_(%w+)"),
				clear = skin.Transparency,
				tile = r3(skin.StudsPerTileU or 1),
				u = r3(skin.OffsetStudsU or 0),
				v = r3(skin.OffsetStudsV or 0),
			}
		end
	elseif part.Name == "Lamp" and part:FindFirstChildOfClass("PointLight") then
		local light = part:FindFirstChildOfClass("PointLight")
		extra = { light = { light.Brightness, light.Range }, color = rgb(light.Color or roblox.Color3.new(1, 1, 1)) }
	end
	local c = { cf:GetComponents() }
	for i, v in c do
		c[i] = r3(v)
	end
	return net.encode("json", {
		c = c,
		s = { r3(size.X), r3(size.Y), r3(size.Z) },
		k = rgb(part.Color or roblox.Color3.new(0.6, 0.6, 0.6)),
		t = r3(clear or 0),
		m = part.Material and part.Material.Name or "Plastic",
		h = part.Shape and part.Shape.Name or "Block",
		r = part.Reflectance or 0,
		x = extra,
		wedge = if part.ClassName == "WedgePart" then true else nil,
	})
end

-- an empty table would be written as an object
local function array(list: { any }): string
	return if #list == 0 then "[]" else net.encode("json", list)
end

-- every sound the game plays, for a film's sound track: frame, id, pitch, loudness
local heard: { any } = {}
do
	local Fx, Sounds = Mock.require(client:FindFirstChild("Fx")), Mock.require(shared:FindFirstChild("Sounds"))
	local plain = Fx.play
	Fx.play = function(name, pitch, step, loud)
		local played = plain(name, pitch, step, loud)
		local sound = Sounds.get(name)
		if played and sound then
			table.insert(heard, { #frames, name, pitch or 1, sound.volume * (loud or 1), sound.once == true })
		end
		return played
	end
end

local marks: { [string]: number } = {}
local phase: string? = nil
local function record()
	-- where each stage of a claw game starts: p_chase, p_drift
	local now = Mock.require(client:FindFirstChild("ClawGame")).phase()
	if now ~= phase then
		phase = now
		marks["p_" .. (now or "over")] = #frames
	end
	local frame: any = { t = r3(Mock.now) }
	local seen, changed = {}, {}
	for _, part in collect() do
		seen[part] = true
		if not ids[part] then
			count += 1
			ids[part] = count
		end
		local text = describe(part)
		if known[part] ~= text then
			known[part] = text
			table.insert(changed, `[{ids[part]},{text}]`)
		end
	end
	local gone = {}
	for part in known do
		if not seen[part] then
			known[part] = nil
			table.insert(gone, ids[part])
		end
	end
	local camera = Mock.workspace.CurrentCamera
	local c = { camera.CFrame:GetComponents() }
	for i, v in c do
		c[i] = r3(v)
	end
	local screens = {}
	for _, screen in player:FindFirstChild("PlayerGui"):GetChildren() do
		if screen.ClassName == "ScreenGui" and screen.Enabled ~= false then
			local node = write.gui(screen)
			node.BackgroundTransparency, node.ZIndex = 1, screen.DisplayOrder or 0
			table.insert(screens, node)
		end
	end
	local screenText = net.encode("json", screens)
	table.insert(
		frames,
		`\{"t":{r3(Mock.now)},"cam":{net.encode("json", c)},"fov":{r3(camera.FieldOfView)},"parts":[{table.concat(
			changed,
			","
		)}],"gone":{array(gone)},"emit":{array(events)}{if screenText ~= lastGui then `,"gui":{screenText}` else ""}}`
	)
	lastGui = screenText
	events = {}
end

-- the film: one recorded frame for every two of the game, so 30 a second
game_:GetService("RunService").RenderStepped:Connect(stepTweens)
local function mark(label: string)
	marks[label] = #frames
end
-- `burst` is the moment the prize goes off in its rarity's way
local Particles = Mock.require(client:FindFirstChild("Particles"))
local playEffect = Particles.play
function Particles.play(name: string, ...)
	if string.sub(name, 1, 7) == "reveal_" then
		mark("burst")
	end
	playEffect(name, ...)
end
local function press(key: string)
	Mock.bound.ToyDrop("ToyDrop", roblox.Enum.UserInputState.Begin, { KeyCode = roblox.Enum.KeyCode[key] })
end
local function start()
	if args.chute then
		player.Character:FindFirstChild("HumanoidRootPart").CFrame = machine:FindFirstChild("PromptPoint", true).CFrame
		Mock.step(0.2)
		claw.toServer:FireServer("ride")
		Mock.step(0.05)
	elseif args.cannon then
		claw:startCannon()
	elseif args.drop then
		claw:startDrop()
	else
		claw:start(tier)
	end
end
if args.veteran then
	Mock.step(8) -- its news and confetti are over
end
if args.quick then
	-- the toy that pays most, as the player would want it
	local Economy, Traits, most =
		Mock.require(shared:FindFirstChild("Economy")), Mock.require(shared:FindFirstChild("Traits")), 0
	for i, prize in pit do
		local pays = Economy.toy(prize.rarity).value * Traits.value(prize.trait, prize.size)
		if pays > most + 1 then
			spot, most = i, pays
		end
	end
end
if not args.insert then
	start()
end
local step, tick = Mock.step, 0
local eye: any = nil -- where the player looks from before the game takes the camera
Mock.step = function(seconds: number)
	local finish = Mock.now + seconds
	while Mock.now < finish - 1e-9 do
		step(1 / 60)
		if eye then
			Mock.workspace.CurrentCamera.CFrame = eye
		end
		tick += 1
		if tick % 2 == 0 then
			loops(1 / 30)
			record()
		end
	end
end
-- every word on a button
local function wordsOn(button: any): string
	local out = button.Text or ""
	for _, d in button:GetDescendants() do
		out ..= if d.ClassName == "TextLabel" then " " .. (d.Text or "") else ""
	end
	return out
end
if args.insert then
	-- past the title screen, to the machine, seen from behind: its card opens, PLAY is pressed, and the server
	-- answers a quarter of a second later, as in a real game
	for _, d in player:FindFirstChild("PlayerGui"):GetDescendants() do
		if d.ClassName == "TextButton" and d.Interactable ~= false and string.find(wordsOn(d), "^%s*PLAY%s*$") then
			d.Activated:Fire()
			break
		end
	end
	local at = machine:GetAttribute("Origin")
	local point = machine:FindFirstChild("PromptPoint", true)
	player.Character:FindFirstChild("HumanoidRootPart").CFrame =
		roblox.CFrame.new(point.Position + roblox.Vector3.new(0, 1, 0))
	Mock.step(1)
	eye = roblox.CFrame.lookAt(at * roblox.Vector3.new(-1, 8.5, 21), at * roblox.Vector3.new(1.5, 5, 0))
	local prompts = game_:GetService("ProximityPromptService")
	local base = string.sub(machine.Name, 1, -8)
	local play = point:FindFirstChild(base)
	for _, name in { base, base .. "Odds" } do
		prompts.PromptShown:Fire(point:FindFirstChild(name), roblox.Enum.ProximityPromptInputType.Keyboard)
	end
	table.clear(frames)
	table.clear(known)
	lastGui = ""
	Mock.step(1)
	mark("insert")
	prompts.PromptTriggered:Fire(play, player)
	Mock.step(0.25)
	eye = nil
	play.Triggered:Fire(player)
end
local function filmClaw()
	mark("aim")
	if args.quick then
		-- a second to look, the way to the wanted toy, GRAB, and a press for whatever asks for one
		local presses, plain = 0, claw.press
		claw.press = function(...) -- k1, k2: every press a player makes
			presses += 1
			mark("k" .. presses)
			plain(...)
		end
		Mock.step(1)
		if args.drag then
			-- a thumb on the empty left of the screen, pulled one way and then another
			local zone, input =
				claw:gui("Zone"),
				{ UserInputType = roblox.Enum.UserInputType.Touch, Position = roblox.Vector3.new(120, 250, 0) }
			local service = game_:GetService("UserInputService")
			mark("drag")
			zone.InputBegan:Fire(input)
			for _, way in { { -1, 0, 1 }, { 0, 1, 0.5 }, { 1, 0, 1.15 }, { 0, -1, 0.5 } } do
				for t = 1, math.round(way[3] * 30) do
					local far = math.min(1, t / 4)
					input.Position = roblox.Vector3.new(120 + way[1] * 40 * far, 250 + way[2] * 40 * far, 0)
					service.InputChanged:Fire(input)
					Mock.step(1 / 30)
				end
			end
			service.InputEnded:Fire(input)
			Mock.step(0.7)
		elseif args.old then
			claw:steer(pit[tonumber(args.to) or spot].x, pit[tonumber(args.to) or spot].z) -- the new one lights the best toy by itself
		end
		claw:ready()
		mark("grab")
		claw:press()
		local Reveal = Mock.require(client:FindFirstChild("Reveal"))
		local began, asked = Mock.now, nil
		while Mock.now - began < 30 and Mock.bound.Claw do
			Mock.step(1 / 30)
			if args.rush then
				-- somebody who has seen it a hundred times: a press the moment one does something, or once in all (rush=1)
				local Game = Mock.require(client:FindFirstChild("ClawGame"))
				if tonumber(args.rush) then
					if presses == 1 and #frames - marks.p_chase >= 9 then
						claw:press()
					end
					Mock.step(1 / 30)
					continue
				end
				do
					local before, done, at = Game.phase(), Reveal.finished(), #frames
					Game.press()
					Mock.step(1 / 60)
					if Game.phase() ~= before or Reveal.finished() ~= done then
						presses += 1
						marks["k" .. presses] = at
					end
				end
				Mock.step(1 / 20)
				continue
			end
			if Reveal.finished() then
				asked = asked or Mock.now
				if Mock.now - asked > 1 then
					claw:press()
					asked = math.huge
				end
			end
		end
		Mock.step(1)
		return
	end
	if args.select then -- the claw following the picked toy: slowly, then as fast as keys can go
		for i, at in { 1, 9, 13, 4, 3, 2, 1, 6, 11 } do
			claw:steer(pit[at].x, pit[at].z)
			Mock.step(if i <= 4 or i >= 8 then 0.85 else 0.14)
		end
	end
	claw:steer(pit[1].x + 0.6, pit[1].z + 1)
	claw:steer(pit[tonumber(args.to) or spot].x, pit[tonumber(args.to) or spot].z)
	Mock.step(0.5)
	mark("drop")
	claw:drop(if args.skip then "skip" else nil)
	mark("grab")
	Mock.step(1.1)
	mark("carry")
	Mock.step(tonumber(args.show or "13") :: number)
	mark("shown")
	if args.leave then
		mark("leave")
		claw:press()
		Mock.step(4.2)
	end
end
local function filmCannon()
	local Cannon, Economy =
		Mock.require(shared:FindFirstChild("Cannon")), Mock.require(shared:FindFirstChild("Economy"))
	local bound, Enum = Mock.bound, roblox.Enum
	local function key(name: string, down: boolean)
		bound.ToyCannon(
			"ToyCannon",
			if down then Enum.UserInputState.Begin else Enum.UserInputState.End,
			{ KeyCode = Enum.KeyCode[name] }
		)
	end
	local aim = claw.last.cannonAim
	mark("cards")
	local CannonGame = Mock.require(client:FindFirstChild("CannonGame"))
	while CannonGame.phase() == "dice" do
		Mock.step(1 / 30)
	end
	local rolled = claw.last.cannonRolls
	local rules = Cannon.rules(Economy, rolled.cards, rolled.hits[#rolled.hits] - aim.start)
	-- turns for a moment, then holds until letting go would hit, or miss
	local ball = 0
	local yaw = 0
	local real = Cannon.fly
	Cannon.fly = function(economy, toys, shot, wind)
		yaw = shot.yaw
		return real(economy, toys, shot, wind)
	end
	local function shoot(turn: string, seconds: number, wantRow: (number?) -> boolean)
		ball += 1
		key(turn, true)
		Mock.step(seconds)
		key(turn, false)
		Mock.step(0.5)
		-- the barrel's own turn, as keys make it
		yaw = yaw + (if turn == "D" then 1 else -1) * 0.8 * seconds
		key("Space", true)
		local began = Mock.now
		for _ = 1, 300 do
			Mock.step(1 / 30)
			local held = Mock.now - began
			local flight = real(
				rules,
				rolled.toys,
				{ yaw = yaw, power = Cannon.power(rules, held), at = Mock.now - aim.start },
				rolled.winds[ball]
			)
			if held > 0.9 and wantRow(flight.hit and rolled.toys[flight.hit].row) then
				break
			end
		end
		key("Space", false)
	end
	mark("aim")
	shoot("D", 0.25, function(row)
		return row == nil
	end)
	mark("fly")
	Mock.step(1.2)
	mark("miss")
	Mock.step(1.2)
	mark("aim2")
	shoot("A", 0.4, function(row)
		return row ~= nil and row >= 3
	end)
	mark("fly2")
	for _ = 1, 200 do
		Mock.step(1 / 30)
		if claw.last.result then
			break
		end
	end
	mark("result")
	Mock.step(tonumber(args.show or "9") :: number)
	mark("shown")
	if args.leave then
		key("Space", true)
		Mock.step(4.2)
	end
end
local function filmDrop()
	local K = Mock.require(shared:FindFirstChild("Config")).Drop
	mark("chute")
	Mock.step(if args.skip then 0.4 else 2.2)
	press("Space")
	mark("cards")
	if args.skip then
		for _, name in { "fall", "land", "reveal" } do
			Mock.step(0.25)
			press("Space")
			mark(name)
		end
		Mock.step(3)
		return
	end
	Mock.step(1 / 20)
	local DropGame = Mock.require(client:FindFirstChild("DropGame"))
	while DropGame.phase() == "cards" do
		Mock.step(1 / 30)
	end
	mark("fall")
	local begins = Mock.now
	for row, key in string.gmatch(args.nudge or "", "(%d):(%a)") do
		Mock.step(math.max(0, begins + K.First + (tonumber(row) :: number - 1) * K.Beat - 0.05 - Mock.now))
		press(string.upper(key))
	end
	Mock.step(begins + K.First + 7 * K.Beat + K.Last - Mock.now)
	mark("land")
	Mock.step(K.Open + K.Dive)
	mark("reveal")
	Mock.step(tonumber(args.show or "5") :: number)
	mark("shown")
	if args.leave then
		press("Space")
		Mock.step(4.2)
	end
end
local function filmChute()
	local fanned, floor = false, 0
	while not claw.last.rideDone do
		local now = claw.last.rideFloor.number
		if now ~= floor then
			floor = now
			mark("floor" .. now)
		end
		if now == 2 and not fanned then
			Mock.bound.WorkerChute("WorkerChute", roblox.Enum.UserInputState.Begin, { KeyCode = roblox.Enum.KeyCode.F })
			fanned = claw.last.rideFloor.again
		end
		Mock.step(1 / 30)
	end
	mark("dive")
	while not Mock.workspace:FindFirstChild("PrizeChamber") do
		Mock.step(1 / 30)
	end
	mark("reveal")
	Mock.step(tonumber(args.show or "6") :: number)
	mark("shown")
end
if args.only then
	Mock.step(2)
elseif args.chute then
	filmChute()
elseif args.cannon then
	filmCannon()
elseif args.drop then
	filmDrop()
else
	filmClaw()
end

local still = {}
for _, part in room do
	table.insert(still, describe(part))
end
fs.writeFile((string.gsub(out, "%.json$", ".sounds.json")), if #heard > 0 then net.encode("json", heard) else "[]")
fs.writeFile(
	out,
	`\{"size":[{if phone then "844,390" else "1280,720"}],"images":{net.encode("json", images)},"marks":{net.encode(
		"json",
		marks
	)},"room":[{table.concat(still, ",")}],"frames":[{table.concat(frames, ",")}]}`
)
print(`{#frames} frames, {count} parts`, net.encode("json", marks), net.encode("json", claw.last.result))
process.exit(0)
