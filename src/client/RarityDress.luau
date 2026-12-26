-- What a plate wears for its rarity. Every rarity keeps what the one below it had and adds something of its own,
-- so a rarer reveal is a richer one:
--   Common nothing · Uncommon corner studs · Rare a glow and a glint · Epic a second frame and sparkles
--   Legendary stepped wings and motes · Mythic lights running round it · Divine every rarity's color in its frame
--
-- Past Divine a plate keeps Divine's, in its own color; a card with `scene` goes on climbing to Singularity.
--
--   local dress = RarityDress.new(host, width, height, compact, { wings = true })
--   dress(5, color)      -- again for another rarity: the odds plate climbs through them
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rarity = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rarity"))

local RarityScene = require(script.Parent.RarityScene)
local Shine = require(script.Parent.Shine)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local RarityDress = {}

export type Look = {
	wings: boolean?, -- the steps at its sides, for a plate with room beside it
	front: number?, -- the ZIndex of what lies on the plate (5): the plate's words stand over it
	scene: { band: Frame, face: Frame, top: number, middle: Vector2 }?, -- a tall card's: a crest and a moving scene of its own (RarityScene),
	-- and a fuller dress for every rarity past Divine
	delay: number?, -- seconds, so that plates side by side do not glint together
}

local function trim(name: string): Color3
	local value = Rarity.Info[name].trim
	return Color3.fromRGB(value[1], value[2], value[3])
end

function RarityDress.color(tier: number): Color3
	return trim(Rarity.All[math.clamp(tier, 1, #Rarity.All)])
end

-- the same color for words: Rare and Epic are too dark to read as they are
function RarityDress.ink(tier: number): Color3
	return RarityDress.color(tier):Lerp(C.text, 0.5)
end

-- colors in a ring, so that they can go round without a seam
local function round(colors: { Color3 }): ColorSequence
	local keys = {}
	for i = 0, #colors do
		table.insert(keys, ColorSequenceKeypoint.new(i / #colors, colors[i % #colors + 1]))
	end
	return ColorSequence.new(keys)
end

-- all seven of the machines' rarities
local function spectrum(): ColorSequence
	local colors = {}
	for i, name in Rarity.Order do
		colors[i] = trim(name):Lerp(C.text, 0.25)
	end
	return round(colors)
end

-- `host` is a clear frame of `width` by `height` with the plate in it; the dress goes behind and on top of the plate
function RarityDress.new(host: GuiObject, width: number, height: number, compact: boolean, look: Look?): (number, Color3?) -> ()
	local options: Look = look or {}
	local block = if compact then 3 else 5
	local worn: { Instance } = {}

	return function(tier: number, own: Color3?)
		for _, layer in worn do
			layer:Destroy()
		end
		table.clear(worn)
		local color = own or RarityDress.color(tier)
		local full, scene = tier, options.scene
		tier = math.min(tier, #Rarity.Order + 1) -- past Divine: its dress, a touch fuller, in their own color
		local light = color:Lerp(C.text, 0.45)
		local back = Ui.clear({ Name = "DressBack", Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = host })
		local front = Ui.clear({ Name = "Dress", Size = UDim2.fromScale(1, 1), ZIndex = options.front or 5, Parent = host })
		worn = { back, front }
		local shine = Shine.group(front)
		local function move(step: (number) -> ()) -- still with "Reduce flashing"
			if Shine.on() then
				shine.run(step)
			end
		end

		if scene then
			RarityScene.new({ back = back, band = scene.band, face = scene.face, front = front, width = width, height = height, top = scene.top, middle = scene.middle,
				compact = compact, color = color, move = function(step)
					step(2.4) -- how it stands when it may not move
					move(step)
				end }, full)
		end

		if tier >= 2 then
			-- two blocks at each corner, larger ones on a scene's card past Divine
			local big = if scene and full > #Rarity.Order then block * 3 else block * 2
			for _, corner in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
				local out = Vector2.new(corner.X * 2 - 1, corner.Y * 2 - 1)
				Ui.box({ Name = "Stud", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(big, big), BackgroundColor3 = light,
					Position = UDim2.new(corner.X, -out.X * block * 0.4, corner.Y, -out.Y * block * 0.4), Parent = front }, 0)
				Ui.box({ Name = "Stud", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(block, block), BackgroundColor3 = C.text,
					Position = UDim2.new(corner.X, out.X * block * 1.1, corner.Y, out.Y * block * 1.1), Parent = front }, 0)
			end
		end
		if tier >= 3 then
			local glow = Ui.box({ Name = "Glow", Size = UDim2.fromScale(1, 1), BackgroundColor3 = color:Lerp(C.ink, 0.6), Parent = back }, 9)
			Theme.glow(glow, color, (if compact then 10 else 16) + tier * 3, 0.55 - tier * 0.05)
			shine.glint(front, { every = 4.4 - tier * 0.35, delay = options.delay or 0, strength = if scene then 0.45 else 0.35 + tier * 0.05 })
		end
		if tier >= 4 then
			local own = if scene then RarityScene.palette(full) else nil
			-- a scene's card gets a second frame from Abyssal on and a third from Cosmic, which turn against each other
			local rings = if not scene or full < 10 then 1 elseif full < 14 then 2 else 3
			for ring = rings, 1, -1 do
				local out = (block + (if ring == 1 then 2 else 1)) * ring
				local frame = Ui.box({ Name = "Frame", Position = UDim2.fromOffset(-out, -out), Size = UDim2.new(1, out * 2, 1, out * 2),
					BackgroundColor3 = if tier >= #Rarity.Order then C.text else color:Lerp(C.ink, 0.25), ZIndex = 4 - ring, Parent = back }, 9 + out)
				Ui.border(frame, 2)
				if tier >= #Rarity.Order then
					local paint = Ui.make("UIGradient", { Color = if own then round(own) else spectrum(), Parent = frame })
					move(function(now)
						paint.Rotation = now * (80 + ring * 25) * (if ring == 2 then -1 else 1) % 360
					end)
				end
			end
			shine.sparkles(front, { count = tier - 2, color = light, size = if compact then 10 else 16 })
		end
		if tier >= 5 then
			if options.wings then
				local bars = math.min(tier - 3, 3) -- a fourth would reach the reveal's side cards
				for _, side in { -1, 1 } do
					for i = 1, bars do
						local bar = Ui.box({ Name = "Wing", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(block * 2, height * (0.78 - i * 0.14)),
							Position = UDim2.new((side + 1) / 2, side * (block + 2 + i * block * 2.5 - block), 0.5, 0),
							BackgroundColor3 = color:Lerp(C.text, 0.1 + i * 0.14), Parent = back }, 0)
						Ui.border(bar, 2)
						-- they light up one after another, outward
						move(function(now)
							local beat = (now * 1.6 - i * 0.16) % 1
							bar.BackgroundTransparency = if beat < 0.3 then 0 else 0.35
						end)
					end
				end
			end
			shine.motes(front, { count = 2 + (tier - 4) * 2, color = light, size = if compact then 4 else 6 })
		end
		if tier >= 6 then
			shine.chase(front, width, height, { count = if scene then math.min(full - 4, if compact then 5 else 9) else tier - 4, color = light, block = block })
		end
	end
end

return RarityDress
