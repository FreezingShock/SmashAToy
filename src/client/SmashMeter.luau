-- The smash meter: a plate hung on the bottom rim of the toy's health bar (ToyHud.luau), over the labels.
-- It is cut like a label (Pixel.luau) and filled like the health bar. Hits fill it; near full it runs hot;
-- a full one starts a frenzy, and then it drains as the frenzy's clock.
-- The meter is the only thing that says so (no pop-up): FRENZY! slams in with sparks, then says what it
-- does, the last seconds blink, and FRENZY OVER closes it.
-- Everything mirrors around the middle: a socket at each end is the same width, so the word stays centered.
local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local Particles = require(script.Parent.Particles)
local Pixel = require(script.Parent.Pixel)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local SmashMeter = {}

local BLOCKS = 10 -- like the health bar
local HOT = 0.75 -- nearly full: the next good hits start a frenzy
local HURRY = 3 -- seconds left that make the clock throb and the plate blink
local INTRO, OVER = 1.2, 1.3 -- seconds FRENZY! shows before what it does, and FRENZY OVER after it
local BEAT = 0.12 -- seconds a color of the frenzy's rim stays
local RIMS = { Theme.Faces.yellow[1], Theme.Faces.orange[1], Theme.Faces.pink[1], Theme.Faces.orange[1] }

type Look = { word: string, fill: { Color3 }, icon: string }
local LOOKS: { [string]: Look } = {
	filling = { word = "SMASH METER", fill = Theme.Faces.orange, icon = "hammer" },
	hot = { word = "ALMOST FRENZY!", fill = Theme.Faces.red, icon = "hammer" },
	frenzy = { word = "FRENZY!", fill = Theme.Faces.yellow, icon = "speed" },
}

export type SmashMeter = {
	root: Frame,
	parts: { Frame },
	-- the health bar's color, a face as in Theme.Faces
	color: (face: { Color3 }) -> (),
	-- `share` 0 to 1; `left` is the seconds left of a frenzy, which `team` shares. Cheap to call every frame.
	set: (share: number, left: number?, calm: boolean?, team: boolean?) -> (),
}

-- `middle` is where its center goes in `parent`
function SmashMeter.new(parent: Instance, middle: UDim2, width: number, tall: number, phone: boolean): SmashMeter
	local block = if phone then 2 else 3
	local cap = if phone then 32 else 58
	local face = Theme.Faces.cyan

	local root = Ui.clear({ Name = "Meter", AnchorPoint = Vector2.new(0.5, 0.5), Position = middle, Size = UDim2.fromOffset(width, tall),
		ZIndex = 5, Visible = false, Parent = parent })
	Pixel.box({ Size = UDim2.fromScale(1, 1), Parent = root }, C.ink, block)
	local _, setRim = Pixel.box({ Position = UDim2.fromOffset(block, block), Size = UDim2.new(1, -block * 2, 1, -block * 2), Parent = root },
		C.text, block, { 1 })
	local plate = Ui.box({ Name = "Plate", Position = UDim2.fromOffset(block * 2, block * 2), Size = UDim2.new(1, -block * 4, 1, -block * 4),
		BackgroundColor3 = C.text, Parent = root }, 0)
	local plateColor = Theme.gradient(plate, { C.text, C.text })

	-- the well, with the same blocks as the health bar over it
	local well = Ui.box({ Name = "Well", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(1, -cap * 2, 1, 0),
		BackgroundColor3 = C.well, Parent = plate }, 0)
	local wellWidth = width - block * 4 - cap * 2
	local fill = Ui.box({ Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.text, ClipsDescendants = true, ZIndex = 2, Parent = well }, 0)
	local fillColor = Theme.gradient(fill, { C.text, C.text })
	local stripes: ImageLabel? = nil
	if Art.ready("stripes") then
		stripes = Art.tile("stripes", { Size = UDim2.fromOffset(wellWidth + 128, 64), Position = UDim2.fromOffset(-128, 0), Visible = false, Parent = fill })
	end
	for i = 1, BLOCKS - 1 do
		Ui.box({ Name = "Mark", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(i / BLOCKS, 0), Size = UDim2.new(0, block, 1, 0),
			BackgroundColor3 = C.edge, BackgroundTransparency = 0.2, ZIndex = 3, Parent = well }, 0)
	end
	for side = 0, 1 do
		Ui.box({ Name = "Side", AnchorPoint = Vector2.new(1 - side, 0), Position = UDim2.fromScale(side, 0), Size = UDim2.new(0, block, 1, 0),
			BackgroundColor3 = C.ink, ZIndex = 4, Parent = well }, 0)
	end
	local wordSize, loudSize = if phone then 13 else 21, if phone then 23 else 38
	-- a little taller than the well, so FRENZY! can stand out over the plate
	local word = Ui.text({ Name = "Word", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 0, 1, if phone then 10 else 16),
		FontFace = Theme.Fonts.button, TextScaled = true, TextWrapped = false, Text = "", ZIndex = 5, Parent = well })
	local wordLimit = Ui.make("UITextSizeConstraint", { MaxTextSize = wordSize, Parent = word })
	Theme.outline(word, nil, 0.16)

	-- left end: a picture a little taller than the plate; right end: how full, or the seconds left
	local left = Ui.clear({ Name = "Picture", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, cap / 2, 0.5, 0),
		Size = UDim2.fromOffset(tall + block, tall + block), ZIndex = 6, Parent = plate })
	local count = Ui.text({ Name = "Count", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -cap / 2, 0.5, 0), Size = UDim2.new(0, cap, 1, 0),
		FontFace = Theme.Fonts.value, TextSize = if phone then 13 else 22, TextWrapped = false, Text = "", ZIndex = 5, Parent = plate })
	Theme.outline(count, nil, 0.16)

	-- the three things on the plate arrive on their own, so each sits in a cell that can move and grow
	-- without touching its own bumps and throbbing
	local parts = {
		Anim.cell(left, cap / 2 / (width - block * 4), 0.5),
		Anim.cell(word, 0.5, 0.5),
		Anim.cell(count, 1 - cap / 2 / (width - block * 4), 0.5),
	}

	local state = ""
	local shown = -1
	local second = -1
	local beat = -1
	local since = 0 -- when the frenzy that runs began
	local told = false -- its word has changed to what it does
	local overUntil: number? = nil -- FRENZY OVER is up

	local function rest()
		setRim(face[2])
		plateColor.Color = ColorSequence.new(face[1]:Lerp(face[3], 0.35), face[3])
	end

	-- square sparks thrown up and out from both ends as the frenzy starts
	local function sparks()
		for i = 1, 14 do
			local side = if i % 2 == 0 then 1 else -1
			local size = block * math.random(3, 5)
			local spark = Ui.box({ Name = "Spark", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + side * 0.48, 0.5),
				Size = UDim2.fromOffset(size, size), BackgroundColor3 = RIMS[i % #RIMS + 1], ZIndex = 7, Parent = root }, 0)
			Ui.border(spark, block - 1)
			local seconds = 0.45 + math.random() * 0.3
			Anim.tween(spark, seconds, { Position = spark.Position + UDim2.fromOffset(side * tall * (0.4 + math.random() * 2), (math.random() - 0.5) * tall * 2.2),
				Size = UDim2.new(), Rotation = side * 180 }, Enum.EasingStyle.Quad)
			task.delay(seconds, function()
				spark:Destroy()
			end)
		end
	end

	-- what the start throws out, besides the sparks
	local function party()
		local amount = if phone then 0.5 else 0.75
		Particles.screen("zap", root, UDim2.new(0, cap / 2, 0.5, 0), { color = Theme.Faces.yellow[1], accent = Theme.Faces.orange[1], scale = amount })
		for _, x in { 0.05, 0.95 } do
			Particles.screen("confetti", root, UDim2.fromScale(x, 0.5), { color = Theme.Faces.orange[1], accent = Theme.Faces.pink[1], scale = amount, amount = 0.4 })
		end
	end

	local function enter(new: string, calm: boolean?)
		local before = state
		state = new
		local look = LOOKS[new]
		word.Text = look.word
		wordLimit.MaxTextSize = if new == "frenzy" then loudSize else wordSize
		since, told, overUntil = os.clock(), false, nil
		word.TextColor3 = if new == "hot" then Theme.Faces.yellow[2] else C.text
		count.TextColor3 = Theme.Faces.yellow[2]
		fillColor.Color = ColorSequence.new(look.fill[2], look.fill[1])
		if before == "" or LOOKS[before].icon ~= look.icon then
			left:ClearAllChildren()
			if Icons.ready(look.icon) then
				Icons.new(look.icon, tall + block, left)
			end
		end
		if stripes then
			stripes.Visible = new == "frenzy"
		end
		Anim.stop(word)
		Anim.stop(left)
		Anim.stop(count)
		rest()
		if new == "hot" then
			if before == "filling" then
				Fx.play("meter_hot")
			end
			setRim(Theme.Faces.yellow[1])
			Anim.breathe(word, 1.08, 0.5)
			Anim.breathe(left, 1.2, 0.5)
		elseif new == "frenzy" then
			setRim(Theme.Faces.yellow[1])
			plateColor.Color = ColorSequence.new(Theme.Faces.orange[1], Theme.Faces.red[3])
			Anim.breathe(left, 1.22, 0.35)
			if before ~= "" and not Anim.reduced() then
				Anim.punch(root, 1.35)
				Anim.stamp(word, 3, -12, 0.05)
				sparks()
				party()
				if not calm then
					local flash = Ui.box({ Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, ZIndex = 8, Parent = plate }, 0)
					Anim.tween(flash, 0.3, { BackgroundTransparency = 1 })
					task.delay(0.3, function()
						flash:Destroy()
					end)
				end
			end
		end
		if before == "frenzy" and new ~= "frenzy" then
			if new == "filling" then
				overUntil = os.clock() + OVER
				Fx.play("frenzy_over")
				word.Text = "FRENZY OVER"
				word.TextColor3 = Theme.Faces.yellow[2]
				setRim(Theme.Faces.grey[1])
			end
			Anim.punch(root, 1.12)
			Anim.stamp(word, 1.8, 6)
		end
	end

	return {
		root = root,
		-- the picture, the word and the number, for the ticket's entrance and exit
		parts = parts,
		color = function(new)
			face = new
			if state ~= "" then
				if state ~= "frenzy" then
					rest()
				end
				if state == "hot" then
					setRim(Theme.Faces.yellow[1])
				end
			end
		end,
		set = function(share, seconds, calm, team)
			share = math.clamp(share, 0, 1)
			local new = if seconds then "frenzy" elseif share >= HOT then "hot" else "filling"
			local changed = new ~= state
			local first = shown < 0
			if changed then
				enter(new, calm)
				second, beat = -1, -1
			end
			local now = os.clock()
			if overUntil and now >= overUntil then
				overUntil = nil
				word.Text, word.TextColor3 = LOOKS[state].word, C.text
				rest()
				Anim.punch(word, 1.3)
			end
			if seconds then
				if not told and now - since >= INTRO then
					told = true
					wordLimit.MaxTextSize = wordSize
					word.Text = if team then "EVERYONE FASTER!" else "SMASH FASTER!"
					Anim.punch(word, 1.4)
					Anim.breathe(word, 1.06, 0.5)
				end
				-- the clock: it drains without steps
				shown = share
				fill.Size = UDim2.fromScale(share, 1)
				local whole = math.ceil(seconds)
				if whole ~= second then
					second = whole
					count.Text = if whole >= 60 then string.format("%d:%02d", whole // 60, whole % 60) else `{whole}s`
					if whole <= HURRY then
						if whole > 0 then
							Fx.play("frenzy_tick", 1 + 0.06 * (HURRY - whole))
						end
						Anim.punch(count, 1.6)
						Anim.punch(root, 1.08)
						if not calm and not Anim.reduced() then
							plateColor.Color = ColorSequence.new(C.text, Theme.Faces.red[1])
							task.delay(0.18, function()
								if state == "frenzy" then
									plateColor.Color = ColorSequence.new(Theme.Faces.orange[1], Theme.Faces.red[3])
								end
							end)
						end
					end
				end
				if stripes and not Anim.reduced() then
					stripes.Position = UDim2.fromOffset(-128 + (now * 90) % 64, 0)
				end
				local step = math.floor(now / BEAT) % #RIMS + 1
				if step ~= beat and not calm and not Anim.reduced() then
					beat = step
					setRim(RIMS[step])
				end
			elseif changed or math.abs(share - shown) > 1e-4 then
				local grew = share > shown and not first
				shown = share
				count.Text = `{math.floor(share * 100 + 1e-6)}%`
				local goal = { Size = UDim2.fromScale(share, 1) }
				if first or Anim.reduced() then
					fill.Size = goal.Size
				else
					Anim.tween(fill, 0.16, goal)
				end
				if grew then
					Anim.punch(count, 1.2)
					if not changed and new == "filling" then
						Anim.punch(left, 1.18)
					end
				end
			end
		end,
	}
end

return SmashMeter
