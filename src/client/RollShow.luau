-- The scene of a rare roll: the machine goes dark, the winning die flies up to the player, voxels, beams and
-- rings of light move round it as Shared/RollScenes says, and the words say what was won and how rare it was.
-- client/Drift starts one when a rare die's turn comes and steps it until it is over.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DiceKinds = require(Shared:WaitForChild("DiceKinds"))
local Economy = require(Shared:WaitForChild("Economy"))
local Effects = require(Shared:WaitForChild("Effects"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local RollScenes = require(Shared:WaitForChild("RollScenes"))
local Traits = require(Shared:WaitForChild("Traits"))

local Anim = require(script.Parent.Anim)
local ClawHud = require(script.Parent.ClawHud)
local Dice = require(script.Parent.Dice)
local Fx = require(script.Parent.Fx)
local Particles = require(script.Parent.Particles)
local Icons = require(script.Parent.Icons)
local OddsPlate = require(script.Parent.OddsPlate)
local StatRow = require(script.Parent.StatRow)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local RollShow = {}

local DEPTH = 3 -- studs ahead of the camera: nearer than the machine, so nothing of it stands in front
local IN, LEAVE = 0.45, 0.5 -- seconds the die takes to come up, and to go into the claw at the end
local CLIMB = 0.95 -- seconds the charging sound climbs before the burst
local FADE = 0.2 -- the words stay while it leaves, and are gone in this
local MIDDLE, RAISED = 0.04, 0.2 -- how far over the middle of the screen the die hangs, in half screen heights; higher over an odds plate
local WHITE = Color3.new(1, 1, 1)

export type Setup = {
	card: any, -- Shared/Drift's
	chance: number, -- of one die
	seconds: number,
	die: Dice.Die,
	from: CFrame, -- the die as it lies, in the world
	size: number, -- in studs
	turn: CFrame, -- the turn that shows its picture
	claw: () -> Vector3,
	layer: Frame, -- of the page
	folder: Instance,
	compact: boolean,
	crowded: boolean?, -- other dice may stand along the bottom, so all the words go to the top and the odds beside the die
}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- the colors of a scene: its own, the trait's or the new rarity's
local function colorsOf(scene: RollScenes.Scene, card: any): { Color3 }
	local out = {}
	for i, c in scene.colors do
		out[i] = rgb(c)
	end
	if #out == 0 then
		local trait = Traits.get(card.trait)
		if trait then
			out = { rgb(trait.color), rgb(trait.look.aura.cycle[2]), WHITE }
		else
			local color = if card.id == "rankup" and not card.tier then rgb((DiceKinds.roll("rankup") :: DiceKinds.Roll).ink) else rgb(Rarity.Info[Economy.toy(card.tier or 1).rarity].trim)
			out = { color, color:Lerp(WHITE, 0.5), color:Lerp(Color3.new(0, 0, 0), 0.25) }
		end
	end
	return out
end

type Reward = { icon: string, name: string, value: string, color: Color3 }

-- what the player got, a panel for each
local function rewards(card: any): { Reward }
	local rules = Economy.Drift
	local out: { Reward } = {}
	local function add(icon: string, name: string, value: string, color: Color3)
		table.insert(out, { icon = icon, name = name, value = value, color = color })
	end
	if card.id == "rankup" and not card.tier then
		-- at Toy Drop and the Toy Cannon every toy goes up from its own
		add("level", "RARITY", "+1 RARITY", rgb((DiceKinds.roll("rankup") :: DiceKinds.Roll).ink))
	elseif card.tier and not card.kept then
		local rarity = Economy.toy(card.tier).rarity
		add("egg_" .. string.lower(rarity), "RARITY", string.upper(rarity), rgb(Rarity.Info[rarity].trim))
	end
	if card.id == "bigbang" then
		add("size_colossal", "SIZE", "COLOSSAL", rgb((Traits.size("colossal") :: any).color))
	elseif card.id == "grow" or card.id == "divine" then
		add("size_huge", "SIZE", "+1 SIZE", C.green)
	end
	local trait = Traits.get(card.trait)
	if trait then
		add("trait_" .. trait.id, "TRAIT", string.upper(trait.name), rgb(trait.color))
	end
	local times = (if card.kept then rules.divineValue else 1) * (if card.id == "divine" then rules.divineValue else 1)
	times = if card.id == "jackpot" then 10 elseif card.id == "vault" then 100 else times
	if card.id == "sweet" then
		add("coin", "VALUE", `+{math.round(rules.sweetValue * 100)}%`, C.gold)
	elseif times > 1 then
		add("coin", "VALUE", `x{times}`, C.gold)
	end
	return out
end

-- the odds plate climbs through the rare rolls, each in its own color, the rarest dressed the richest
local function ladder(): { OddsPlate.Rung }
	local out = {}
	local last = #Economy.Drift.rare
	for _, rare in Economy.Drift.rare do
		local roll = DiceKinds.roll(rare.id) :: DiceKinds.Roll
		local rank = roll.rank :: number
		local color = if rank == last then rgb(Rarity.Info.Divine.trim) else rgb(roll.color):Lerp(rgb(roll.ink), 0.45)
		out[rank] = { tag = { text = roll.name, icon = roll.icon, color = color }, color = color, dress = math.ceil(rank * #Rarity.Order / last) }
	end
	return out
end

export type Show = { step: (t: number) -> (), stop: () -> () }

function RollShow.start(setup: Setup): Show
	local card = setup.card
	local roll = DiceKinds.roll(card.id) :: DiceKinds.Roll
	local scene = RollScenes.get(card.id, card.trait) :: RollScenes.Scene
	local colors = colorsOf(scene, card)
	local lite, still = Particles.phone(), Anim.reduced()
	local folder = Instance.new("Folder")
	folder.Name = "Show"
	folder.Parent = setup.folder

	local back = Dice.part("Dark", colors[1]:Lerp(Color3.new(0, 0, 0), 0.93), Enum.Material.SmoothPlastic, folder)
	back.Transparency = 1
	local count = if lite then math.ceil(scene.voxels / 2) else scene.voxels
	local voxels = {}
	for i = 1, count do
		local part = Dice.part("Voxel", WHITE, Enum.Material.Neon, folder)
		part.Transparency = 1
		voxels[i] = { part = part, color = 0, size = 0, tall = 0 }
	end
	local function lights(name: string, many: number): { Part }
		local list = {}
		for i = 1, many do
			list[i] = Dice.part(name, colors[(i - 1) % math.min(2, #colors) + 1], Enum.Material.Neon, folder)
			list[i].Transparency = 1
		end
		return list
	end
	local rays = lights("Ray", scene.rays or 0)
	local pillars = lights("Pillar", scene.pillars or 0)
	local rings = lights("Ring", (scene.rings or 0) * 4)

	-- the words: the roll's name slams in at the burst, then what it did and how rare it was. Under the name when
	-- other dice may stand along the bottom, else at the bottom
	local compact = setup.compact
	local group = Ui.clear({ Name = "Roll", Size = UDim2.fromScale(1, 1), ZIndex = 8, Parent = setup.layer })
	local function line(name: string, y: number, size: number, color: Color3, text: string, font: Font): TextLabel
		local label = Ui.text({ Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, y), Size = UDim2.new(0.94, 0, 0, size * 1.2),
			FontFace = font, TextScaled = true, TextWrapped = false, TextColor3 = color, Text = text, Visible = false, ZIndex = 8, Parent = group })
		Ui.make("UITextSizeConstraint", { MaxTextSize = size, Parent = label })
		Theme.outline(label, nil, 0.1)
		return label
	end
	local grand = (roll.rank or 1) >= 6
	local title = line("Title", if setup.crowded then 0.1 else 0.14, (if compact then 46 else 84) * (if grand then 1.25 else 1), colors[1]:Lerp(WHITE, if card.id == "divine" then 0.1 else 0.35), roll.title or string.upper(roll.name), Theme.Fonts.hit)
	-- how rare it was: the plate and the count-up of a won toy. It runs while the die charges and lands with the burst
	local odds = OddsPlate.new(group, compact, { chance = setup.chance, tier = roll.rank or 1, low = if compact then 8 else 16, ladder = ladder(), unit = "DICE" })
	local plate = Anim.scale(Ui.clear({ Name = "Odds", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Parent = group }))
	odds.root.Parent = plate.Parent
	local page = Workspace.CurrentCamera.ViewportSize / select(3, ClawHud.page())
	if setup.crowded then
		-- beside the die, as far from it as the screen's edge lets it
		odds.root.AnchorPoint = Vector2.new(0.5, 0.5)
		odds.root.Position = UDim2.fromOffset(math.min(page.X * 0.8, page.X - odds.root.Size.X.Offset / 2 - 24), page.Y * 0.47)
	end
	-- a panel for each thing it gives: a picture, what it is, and the value big in its own color
	local gifts, panels = rewards(card), {}
	local wide, high, apart = if compact then 142 else 250, if compact then 46 else 84, if compact then 8 else 16
	local fit = math.min(1, (page.X - 24) / math.max(1, #gifts * (wide + apart)))
	wide, apart = math.floor(wide * fit), math.floor(apart * fit)
	for i, gift in gifts do
		local panel, paint = StatRow.frame({ Name = "Reward" .. i, AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, Size = UDim2.fromOffset(wide, high),
			Position = UDim2.new(0.5, (i - (#gifts + 1) / 2) * (wide + apart), if setup.crowded then 0.225 else 1, if setup.crowded then 0 else -(odds.root.Size.Y.Offset + (if compact then 8 + 12 else 16 + 22) + high / 2)), Parent = group }, gift.color, if compact then 2 else 3)
		paint(gift.color)
		Theme.glow(panel, gift.color, if compact then 14 else 26, 0.35)
		local picture = math.floor(high * 0.7)
		local icon = Icons.new(gift.icon :: any, picture, panel)
		icon.AnchorPoint, icon.Position, icon.ZIndex = Vector2.new(0, 0.5), UDim2.new(0, math.floor(high * 0.14), 0.5, 0), 9
		local x = math.floor(high * 0.92)
		local function text(name: string, y: number, share: number, size: number, color: Color3, font: Font, said: string): TextLabel
			local label = Ui.text({ Name = name, Position = UDim2.new(0, x, y, 0), Size = UDim2.new(1, -x - (if compact then 6 else 12), share, 0), FontFace = font, TextScaled = true, TextWrapped = false,
				TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = color, Text = said, ZIndex = 9, Parent = panel })
			Ui.make("UITextSizeConstraint", { MaxTextSize = size, Parent = label })
			return label
		end
		text("Kind", 0.12, 0.26, if compact then 11 else 18, C.soft, Theme.Fonts.button, gift.name)
		local value = text("Value", 0.38, 0.5, if compact then 24 else 42, WHITE, Theme.Fonts.hit, gift.value)
		Theme.gradient(value, { gift.color:Lerp(WHITE, 0.65), gift.color:Lerp(WHITE, 0.1) }, 90)
		Theme.outline(value, nil, 0.1)
		panels[i] = panel
	end
	local counter = if scene.count then line("Count", 0.14, if compact then 60 else 110, C.gold, "x1", Theme.Fonts.hit) else nil

	-- sparks run into the die while it charges
	local charge: Particles.Handle? = Particles.attach("charge", setup.die.body, { color = colors[1], accent = colors[2], scale = 0.2 })
	setup.die.glow(colors[1], 3)
	local burst, seconds = scene.burst, setup.seconds
	if grand then
		Fx.play("reveal_dark")
	end
	local climbing = task.delay(math.max(0, burst - CLIMB), Fx.play, "roll_charge")
	local said, ticked, read = false, 0, 0
	local over = false
	local quick = math.max(0.5, burst - 0.12) -- the shortest scenes land it a moment after their burst
	task.delay(math.max(0, burst - quick), function()
		if not over then
			odds.count(function()
				return not over
			end, odds.seconds / quick)
		end
	end)

	local function middle(): (CFrame, number)
		local camera = Workspace.CurrentCamera
		local unit = DEPTH * math.tan(math.rad(camera.FieldOfView) / 2)
		return camera.CFrame * CFrame.new(0, (if setup.crowded then MIDDLE else RAISED) * unit, -DEPTH), unit
	end

	local function say(at: CFrame, unit: number)
		said = true
		if charge then
			charge:stop()
			charge = nil
		end
		setup.die.glow(colors[1], if grand then 8 else 5)
		if counter then
			counter.Visible = false
		end
		title.Visible = true
		Anim.stamp(title, 2.4, -6)
		-- one after another, each with its own stamp
		local gap = if grand then 0.32 else 0.2
		for i, panel in panels do
			panel.Visible = still
			Anim.stamp(panel, 1.9, if i % 2 == 0 then 5 else -5, 0.12 + i * gap)
			task.delay(if still then 0 else 0.12 + i * gap, function()
				if panel.Parent then
					Fx.play("card_stamp", 0.9 + i * 0.1)
					local at = panel.Position
					Particles.screen("good", group, at, { color = gifts[i].color, scale = if compact then 0.7 else 1.2 })
				end
			end)
		end
		local rarity = scene.reveal or (if card.id == "rankup" and card.tier then Economy.toy(card.tier).rarity else nil)
		if rarity then
			Particles.play(Effects.reveal(rarity), at.Position, { rarity = rarity, color = colors[1], accent = colors[2], scale = unit / 6 })
		else
			Particles.play("reveal", at.Position, { color = colors[1], accent = colors[2], trait = card.trait, tier = (roll.rank or 1) + 1, scale = unit / 8 })
		end
		Fx.play(if grand then "reveal_show" else "beat_perfect", 1)
		if not grand and (scene.count or card.id == "sweet") then
			Fx.play("coin_total")
		end
	end

	local function step(t: number)
		local at, unit = middle()
		if t >= burst and not said then
			say(at, unit)
		end
		local since = t - burst
		local gone = math.clamp((seconds - t) / LEAVE, 0, 1) -- 1 until the end, then to 0
		if since > 0 and scene.shake > 0 and not still then
			local hard = scene.shake * math.exp(-3.2 * since) * 0.12 * unit
			at *= CFrame.new(math.sin(t * 71) * hard, math.cos(t * 57) * hard, 0)
		end

		-- the dark: a wall behind everything the scene draws
		local far = 2.2
		local view = Workspace.CurrentCamera.ViewportSize
		local high = unit * 2 * (DEPTH + unit * far) / DEPTH * 1.3
		back.Size = Vector3.new(high * view.X / view.Y, high, 0.05)
		back.Transparency = 1 - scene.dim * math.min(1, t / 0.3) * gone
		Dice.move(back, at * CFrame.new(0, 0, -unit * far))
		-- a flash on the page that sinks away
		ClawHud.cover(colors[2] or WHITE, if since >= 0 and grand and gone >= 1 then 0.85 * math.max(0, 1 - since / 0.45) else 0)

		-- the die: up from its place, a hard spin that slows, a swell at the burst, then into the claw
		local big = scene.die * unit
		local f = math.clamp(t / IN, 0, 1)
		f = 1 - (1 - f) ^ 3
		local size = setup.size + (big - setup.size) * f
		if since < 0 then
			local wound = math.clamp(t / burst, 0, 1)
			size *= 1 - 0.12 * wound * wound + (if still then 0 else 0.035 * wound * math.sin(t * 60))
			if card.id == "grow" then
				size *= 0.7 + 0.3 * math.floor(wound * 3.99) / 3 + 0.12 * math.max(0, math.sin(wound * math.pi * 6)) -- three jumps
			end
		else
			size *= 1 + 0.4 * math.exp(-4 * since) * math.cos(since * 14)
		end
		local position = setup.from.Position:Lerp(at.Position, f)
		local spin = if still then 0 elseif since < 0 then t * t * 5 else 0
		local rest = setup.turn
		local rotation: CFrame
		if since < 0 then
			rotation = CFrame.Angles(spin * 0.7, spin * 1.6, 0) * rest
		else
			-- whips round once more and settles on its picture
			local w = if still then 0 else math.pi * 2 * math.exp(-5 * since)
			rotation = CFrame.Angles(math.sin(t * 1.9) * 0.1, w + math.sin(t * 1.4) * 0.22, 0) * rest
		end
		if gone < 1 then
			local g = 1 - gone
			g = g * g * (2.6 * g - 1.6)
			position = position:Lerp(setup.claw(), g)
			size *= 1 - 0.8 * (1 - gone)
			setup.die.glow(colors[1], 5 * gone) -- out by the time it is at the toy, or its light bleaches it
			rotation = CFrame.Angles(g * 6, g * 9, 0) * rotation
		end
		local words = math.clamp((seconds - t) / FADE, 0, 1)
		if words < 1 then
			title.TextTransparency = 1 - words
			plate.Scale = math.max(0.01, words)
			for _, panel in panels do
				Anim.scale(panel).Scale = math.max(0.01, words)
			end
			local stroke = title:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Transparency = 1 - words
			end
		end
		setup.die.set(CFrame.new(position) * at.Rotation * rotation, math.max(0.05, size))

		-- the swarm. With reduced motion it only shows how it ends up
		local clock = if still then burst + 1.1 else t
		for i, voxel in voxels do
			local spot = if still and since < 0 then nil else scene.place(i, count, clock, burst)
			local side = if spot then spot.size * unit * gone else 0
			if not spot or side < 0.004 then
				if voxel.size ~= 0 then
					voxel.size, voxel.part.Transparency = 0, 1
				end
				continue
			end
			local tall = spot.tall or 1
			if voxel.size == 0 then
				voxel.part.Transparency = 0
			end
			if math.abs(side - voxel.size) > voxel.size * 0.06 or math.abs(tall - voxel.tall) > 0.12 then
				voxel.size, voxel.tall = side, tall
				voxel.part.Size = Vector3.new(side, side * tall, side)
			end
			if voxel.color ~= spot.color then
				voxel.color = spot.color
				voxel.part.Color = colors[(spot.color - 1) % #colors + 1]
			end
			Dice.move(voxel.part, at * CFrame.new(spot.x * unit, spot.y * unit, spot.z * unit) * CFrame.Angles(0, 0, spot.turn or 0))
		end

		-- beams behind the die, turning; long ones and short ones
		local open = math.clamp(since / 0.35, 0, 1) * gone
		for i, ray in rays do
			if open > 0 then
				local long = unit * (if i % 2 == 0 then 2.6 else 1.7) * open
				local a = i / #rays * math.pi * 2 + (if still then 0 else t * 0.35)
				ray.Size = Vector3.new(unit * (if i % 2 == 0 then 0.05 else 0.09), long, 0.02)
				ray.Transparency = 0.62 + 0.14 * math.sin(t * 3 + i * 2)
				Dice.move(ray, at * CFrame.new(0, 0, -unit * 0.9) * CFrame.Angles(0, 0, a) * CFrame.new(0, long / 2 + big * 0.3, 0))
			elseif ray.Transparency < 1 then
				ray.Transparency = 1
			end
		end
		-- pillars: one thin line in the dark first, the others at the burst
		for i, pillar in pillars do
			local first = i == 1
			local wide = if first then 0.02 + 0.12 * math.clamp(t / burst, 0, 1) ^ 3 + 0.3 * math.exp(-3 * math.max(0, since)) * (if since > 0 then 1 else 0)
				else 0.16 * math.clamp((since - (i // 2) * 0.09) / 0.3, 0, 1)
			local x = if first then 0 else (if i % 2 == 0 then -1 else 1) * (0.35 + (i // 2) * 0.42)
			pillar.Transparency = if wide <= 0.001 then 1 else 1 - (if first then 0.5 else 0.3) * gone
			pillar.Size = Vector3.new(math.max(0.01, wide * unit), unit * 6, 0.02)
			Dice.move(pillar, at * CFrame.new(x * unit, 0, -unit * (if first then 1 else 1.3)))
		end
		-- square rings, one after another
		for i, bar in rings do
			local ring, side = (i - 1) // 4, (i - 1) % 4
			local r = (since - ring * 0.13) / 0.6
			if r <= 0 or r >= 1 then
				if bar.Transparency < 1 then
					bar.Transparency = 1
				end
				continue
			end
			local half = unit * (0.25 + 1.9 * (1 - (1 - r) ^ 2))
			local thick = unit * 0.07 * (1 - r)
			bar.Size = Vector3.new(half * 2 + thick, thick, thick)
			bar.Transparency = r * r
			Dice.move(bar, at * CFrame.new(0, 0, -unit * 0.3) * CFrame.Angles(0, 0, side * math.pi / 2 + (if ring % 2 == 0 then 0 else math.pi / 4)) * CFrame.new(0, half, 0))
		end

		-- the counter, and a tick for every step of it or of the charge
		if since < 0 then
			local value = RollScenes.count(scene, t)
			if counter and value and value ~= read then
				read = value
				counter.Visible, counter.Text = true, `x{value}`
				Anim.punch(counter, 1.35)
			end
			local beat = math.floor((t / burst) ^ 1.6 * (if grand then 12 else 6))
			if beat > ticked then
				ticked = beat
				Fx.play("reveal_step", 0.8 + beat * 0.09)
			end
		end
	end

	return {
		step = step,
		stop = function()
			over = true
			pcall(task.cancel, climbing)
			if charge then
				charge:stop()
				charge = nil
			end
			ClawHud.cover(WHITE, 0)
			folder:Destroy()
			group:Destroy()
		end,
	}
end

return RollShow
