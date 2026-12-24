-- The moment a weapon meets the toy, all of it from one spot: the blocks it struck light up, a ring
-- of blocks and the weapon's burst go off round them, bits of the toy fly out, and the share of the
-- toy that came off jumps out with what those voxels will sell for.
-- Each weapon's colors and the motion are Shared/Impacts; particles are Effects "impact...".
-- Blocks and numbers are made once and used again, and nothing runs while no hit is showing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FrameCost = require(Shared:WaitForChild("FrameCost"))
local Impacts = require(Shared:WaitForChild("Impacts"))
local WeaponGlow = require(Shared:WaitForChild("WeaponGlow"))

local Anim = require(script.Parent.Anim)
local Icons = require(script.Parent.Icons)
local Particles = require(script.Parent.Particles)
local Popups = require(script.Parent.Popups)
local PriceTag = require(script.Parent.PriceTag)
local Quest = require(script.Parent.Quest)
local React = require(script.Parent.React)
local Settings = require(script.Parent.Settings)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local Voxels = require(script.Parent.Voxels)

local Impact = {}

local NUMBERS, PHONE_NUMBERS = 5, 3 -- on screen at once; the oldest makes room
local CREW_NUMBERS, PHONE_CREW = 4, 2 -- the same for workers' hits, which never push a player's aside
local CREW_SIZE = 0.6 -- and are this big
local LIT, PHONE_LIT = 12, 6 -- struck blocks that light up in one hit
local RING, PHONE_RING = 14, 8 -- blocks in the ring
local BLOCKS = 80 -- of both together
local BOX = 420 -- pixels of the board a number is drawn on, with room for it to jump
local REACH = 14 -- studs a number hangs in front of its hit, further if the toy is still in the way
local EDGE = 12 -- pixels a number keeps from the top of the screen and the guide card
local JOIN, NEAR = 0.45, 7 -- a held weapon adds to its number within this many seconds and studs
local FAR = CFrame.new(0, 3000, 0)

type Box = { low: Vector3, high: Vector3 }
type Number = {
	gui: BillboardGui, at: Attachment, spot: Vector3, box: Box?, body: Frame, scale: UIScale, percent: TextLabel, heat: UIGradient,
	extra: TextLabel, worth: Frame, coins: TextLabel, icon: GuiObject, strokes: { UIStroke }, pictures: { ImageLabel },
	busy: boolean, tool: string, began: number, hit: number, hold: number, force: number, side: number, share: number, coinsWorth: number,
	lift: number, rise: number, dodge: number, tall: number, small: number, crew: boolean,
}
type Block = { part: Part, began: number, on: BasePart?, from: Vector3, way: Vector3, reach: number, size: number, turn: CFrame, glare: number }

local holder: Part? = nil
local numbers: { Number } = {}
local blocks: { Block } = {}
local spare: { Part } = {}
local made = 0
local side = 1
local stepping: RBXScriptConnection? = nil

local function phone(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

-- everything drawn here hangs on one part
local function home(): Part
	local part = holder
	if not part or not part.Parent then
		part = Instance.new("Part")
		local new = part :: Part
		new.Name = "Impacts"
		new.Anchored, new.CanCollide, new.CanTouch, new.CanQuery, new.CastShadow = true, false, false, false, false
		new.Transparency, new.Size = 1, Vector3.one
		new.Parent = Workspace
		holder = new
		table.clear(numbers)
		table.clear(blocks)
		table.clear(spare)
		made = 0
	end
	return part :: Part
end

-- Where a number hangs: nearer the camera on the line to the hit, so it looks the same but the toy and its
-- pieces are behind it. It is not drawn over everything: a wall nearer than this still covers it.
-- `box` is the toy's: after a hit the camera can swing round to its other side, and a Colossal one is
-- deeper than REACH, so the number comes all the way out of it.
local function inFront(spot: Vector3, box: Box?): Vector3
	local way = Workspace.CurrentCamera.CFrame.Position - spot
	local far = math.max(way.Magnitude, 1)
	local reach = math.min(0.45 * far, REACH)
	if box then
		reach = math.max(reach, Impacts.wayOut(spot, way / far, box.low, box.high) + 1.5)
	end
	return spot + way / far * math.min(reach, far * 0.8)
end

-- the room the toy takes up; nil with no toy
local function boxOf(toy: Instance?): Box?
	local body = toy and toy:FindFirstChild("Body")
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, part in if body then body:GetChildren() else {} do
		if part:IsA("BasePart") then
			-- a toy only ever stands in quarter turns
			local across = part.CFrame:VectorToWorldSpace(part.Size)
			local half = Vector3.new(math.abs(across.X), math.abs(across.Y), math.abs(across.Z)) / 2
			low, high = low:Min(part.Position - half), high:Max(part.Position + half)
		end
	end
	return if low.X < high.X then { low = low, high = high } else nil
end

-- the number ------------------------------------------------------------------------------------

local function label(name: string, font: Font, parent: Instance): TextLabel
	local text = Ui.text({ Name = name, AnchorPoint = Vector2.new(0.5, 0.5), FontFace = font, TextWrapped = false, Text = "", Parent = parent })
	Theme.outline(text, nil, 0.14)
	return text
end

local function build(): Number
	local part = home()
	local at = Instance.new("Attachment")
	at.Parent = part
	local gui = Ui.make("BillboardGui", { Name = "HitNumber", LightInfluence = 0, Active = false, ClipsDescendants = false,
		Size = UDim2.fromOffset(BOX, BOX), Adornee = at, Enabled = false, ResetOnSpawn = false, Parent = part }) :: BillboardGui
	local body = Ui.clear({ Name = "Body", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Parent = gui })
	local scale = Ui.make("UIScale", { Parent = body })
	local percent = label("Percent", Theme.Fonts.hit, body)
	percent.TextColor3 = Color3.new(1, 1, 1)
	local heat = Theme.gradient(percent, { Color3.new(1, 1, 1), Color3.new(1, 1, 1) })
	local extra = label("Extra", Theme.Fonts.hit, body)
	extra.TextColor3, extra.Text = Theme.Colors.blue, "DOUBLE HIT!"
	local worth = Ui.clear({ Name = "Worth", AnchorPoint = Vector2.new(0.5, 0.5), Parent = body })
	local icon = Icons.new("coin", 30, worth)
	icon.AnchorPoint = Vector2.new(1, 0.5)
	local coins = label("Coins", Theme.Fonts.value, worth)
	coins.AnchorPoint, coins.TextXAlignment, coins.TextColor3 = Vector2.new(0, 0.5), Enum.TextXAlignment.Left, Theme.Colors.gold
	local strokes, pictures = {}, {}
	for _, d in gui:GetDescendants() do
		if d:IsA("UIStroke") then
			table.insert(strokes, d)
		elseif d:IsA("ImageLabel") then
			table.insert(pictures, d)
		end
	end
	return { gui = gui, at = at, spot = Vector3.zero, box = nil, body = body, scale = scale, percent = percent, heat = heat, extra = extra, worth = worth, coins = coins, icon = icon,
		strokes = strokes, pictures = pictures, busy = false, tool = "", began = 0, hit = 0, hold = 0, force = 0, side = 1, share = 0, coinsWorth = 0,
		lift = 0, rise = 0, dodge = 0, tall = 0, small = 1, crew = false }
end

local function free(number: Number)
	number.busy = false
	number.gui.Enabled = false
end

local function write(number: Number, big: boolean, team: boolean)
	local force, compact = number.force, phone()
	local tall = math.floor(Impacts.textSize(force, compact) * (if number.crew then CREW_SIZE else 1) + 0.5)
	local coin = math.floor(tall * 0.56 + 0.5)
	local top, bottom = Impacts.heat(force)
	number.tall = tall
	number.percent.Text, number.percent.TextSize = Impacts.percent(number.share), tall
	number.percent.Size, number.percent.Position = UDim2.fromOffset(BOX, tall), UDim2.fromScale(0.5, 0.5)
	number.heat.Color = ColorSequence.new(top, bottom)
	number.extra.Visible = big or team
	number.extra.Text = if team then "TEAM HIT!" else "DOUBLE HIT!"
	number.extra.TextColor3 = if team then Theme.Colors.green else Theme.Colors.blue
	number.extra.TextSize, number.extra.Size = coin, UDim2.fromOffset(BOX, coin)
	number.extra.Position = UDim2.new(0.5, 0, 0.5, -math.floor(tall * 0.72))
	-- the coin and its amount, centered together under the percentage
	local text = PriceTag.short(number.coinsWorth)
	local wide = #text * coin * 0.46
	Ui.value(number.coins, coin)
	number.coins.Text = text
	number.worth.Visible = number.coinsWorth > 0
	number.worth.Size, number.worth.Position = UDim2.fromOffset(BOX, coin), UDim2.new(0.5, 0, 0.5, math.floor(tall * 0.76))
	number.icon.Size = UDim2.fromOffset(coin, coin)
	number.icon.Position = UDim2.new(0.5, math.floor((coin - wide) / 2), 0.5, 0)
	number.coins.Size = UDim2.new(0.5, 0, 1, 0)
	number.coins.Position = UDim2.new(0.5, math.floor((coin - wide) / 2) + 4, 0.5, 0)
end

local function show(tool: string, look: Impacts.Look, position: Vector3, share: number, worth: number, force: number, big: boolean, team: boolean, crew: boolean, toy: Instance?)
	local now = os.clock()
	position += Vector3.yAxis * (look.over or 0)
	home()
	local number: Number? = nil
	if look.joins then
		for _, one in numbers do
			if one.busy and one.crew == crew and one.tool == tool and now - one.hit < JOIN and (one.spot - position).Magnitude < NEAR then
				number = one
			end
		end
	end
	if number then
		-- still boring in: the same number counts up and goes along
		number.share += share
		number.coinsWorth += worth
		number.force = math.max(number.force, force, Impacts.force(number.share, 0))
	else
		local oldest: Number?, idle: Number? = nil, nil
		local busy = 0
		for _, one in numbers do
			if not one.busy then
				idle = one
			elseif one.crew == crew then
				busy += 1
				if not oldest or one.hit < oldest.hit then
					oldest = one
				end
			end
		end
		local most = if crew then (if phone() then PHONE_CREW else CREW_NUMBERS) else (if phone() then PHONE_NUMBERS else NUMBERS)
		if busy >= most then
			number = oldest
		elseif idle then
			number = idle
		else
			number = build()
			table.insert(numbers, number :: Number)
		end
		local new = number :: Number
		side = -side
		new.share, new.coinsWorth, new.force, new.side, new.began = share, worth, force, side, now
		new.box, new.crew = nil, crew
		new.lift, new.rise, new.dodge, new.small = 0, 0, 0, 1
		-- earlier ones make room, so the newest is always the one on the hit
		local room = Impacts.textSize(force, phone()) * (if crew then CREW_SIZE else 1) * 1.35
		for _, one in numbers do
			if one ~= new and one.busy and one.crew == crew and (not crew or (one.spot - position).Magnitude < NEAR) then
				one.lift += room
				one.small = 0.62
			end
		end
	end
	local new = number :: Number
	new.busy, new.tool, new.hit, new.hold = true, tool, now, look.hold
	new.spot, new.box = position, boxOf(toy or React.toy()) or new.box
	new.at.WorldPosition = inFront(position, new.box)
	new.gui.Enabled = true
	write(new, big, team)
end

local function stepNumber(number: Number, now: number, dt: number)
	local t = now - number.hit
	if t >= number.hold + Impacts.Out then
		free(number)
		return
	end
	local still = Anim.reduced()
	local scale, lean, risen, clear = Impacts.pose(t, number.hold, number.force, number.side, still)
	number.rise = if still then number.lift else number.rise + (number.lift - number.rise) * math.min(1, dt * 16)
	local settled = if number.lift > 0 then 1 + (number.small - 1) * math.min(1, number.rise / number.lift) else 1
	number.scale.Scale = scale * settled
	number.body.Rotation = lean
	-- sits just over the spot, so the burst shows under it
	local up = number.tall * (1.4 + risen)
	-- a hit near the top of the view keeps its number on the screen
	number.at.WorldPosition = inFront(number.spot, number.box)
	local seen = Workspace.CurrentCamera:WorldToViewportPoint(number.spot)
	if seen.Z > 0 then
		up = math.min(up, math.max(-number.tall * 1.4, seen.Y - number.tall * 1.1 - EDGE))
		local half = number.tall * 1.6
		-- a low one stays above the guide card, which would cover it in a small window
		local from, to, top = Quest.spot()
		if from and seen.X > from - half and seen.X < to + half then
			up = math.max(up, seen.Y + number.tall * 1.1 + EDGE - top)
		end
		-- and out from under the SMASHED banner, which comes up with a toy's last hit
		local left, right, bottom = Popups.bannerSpot()
		local over = if left and seen.X > left - half and seen.X < right + half
			then up - (seen.Y - bottom - number.tall * (if number.extra.Visible then 1.3 else 0.8) - EDGE) else 0
		number.dodge += (math.clamp(over, 0, BOX) - number.dodge) * (if still then 1 else math.min(1, dt * 14))
		up -= number.dodge
	end
	number.body.Position = UDim2.new(0.5, 0, 0.5, -math.floor(up + number.rise))
	for _, text in { number.percent, number.extra, number.coins } do
		text.TextTransparency = clear
	end
	for _, stroke in number.strokes do
		stroke.Transparency = clear
	end
	for _, picture in number.pictures do
		picture.ImageTransparency = clear
	end
end

-- the blocks --------------------------------------------------------------------------------------

local function takeBlock(color: Color3): Part?
	home()
	local part = table.remove(spare)
	if not part then
		if made >= BLOCKS then
			return nil
		end
		made += 1
		local new = Instance.new("Part")
		new.Name = "Struck"
		new.Anchored, new.CanCollide, new.CanTouch, new.CanQuery, new.CastShadow = true, false, false, false, false
		new.Material = Enum.Material.Neon
		new.Parent = holder
		part = new
	end
	local one = part :: Part
	one.Color = color
	return one
end

local function putAway(block: Block)
	block.part.CFrame = FAR
	table.insert(spare, block.part)
end

-- how far a point is from a part's box
local function gapTo(part: BasePart, position: Vector3): number
	local p, half = part.CFrame:PointToObjectSpace(position), part.Size / 2
	return Vector3.new(math.max(0, math.abs(p.X) - half.X), math.max(0, math.abs(p.Y) - half.Y), math.max(0, math.abs(p.Z) - half.Z)).Magnitude
end

-- lights up what is left of the toy round the hit
local function light(toy: Instance?, position: Vector3, color: Color3, radius: number, most: number, glare: number)
	local body = toy and toy:FindFirstChild("Body")
	if not body then
		return
	end
	local near = {}
	for _, part in body:GetChildren() do
		if part:IsA("BasePart") and part.Transparency < 0.9 then
			local gap = gapTo(part, position)
			if gap <= radius then
				table.insert(near, { part = part, gap = gap })
			end
		end
	end
	table.sort(near, function(a, b)
		return a.gap < b.gap
	end)
	for i = 1, math.min(most, #near) do
		local part = takeBlock(color)
		if not part then
			return
		end
		local on = near[i].part
		part.Size = on.Size + Vector3.one * 0.08
		table.insert(blocks, { part = part, began = os.clock(), on = on, from = on.Position, way = Vector3.zero, reach = 0, size = 0, turn = CFrame.identity, glare = glare })
	end
end

-- a ring of blocks bursting out round the hit, facing the camera
local function ring(position: Vector3, color: Color3, reach: number, count: number, glare: number)
	local view = Workspace.CurrentCamera.CFrame.Rotation
	for i = 1, count do
		local part = takeBlock(color)
		if not part then
			return
		end
		local angle = i / count * math.pi * 2
		local way = view * Vector3.new(math.cos(angle), math.sin(angle), 0)
		table.insert(blocks, { part = part, began = os.clock(), on = nil, from = position, way = way,
			reach = reach * (if i % 2 == 0 then 1 else 0.78), size = 0.28 + reach * 0.06, turn = view * CFrame.Angles(0, 0, angle), glare = glare })
	end
end

local parts: { BasePart } = {}
local frames: { CFrame } = {}
local function stepBlocks(now: number)
	for i = #blocks, 1, -1 do
		local block = blocks[i]
		local t = now - block.began
		local on = block.on
		if t >= (if on then Impacts.Glow else Impacts.Ring) or (on and not on.Parent) then
			putAway(block)
			blocks[i] = blocks[#blocks]
			blocks[#blocks] = nil
			continue
		end
		table.insert(parts, block.part)
		if on then
			block.part.Transparency = Impacts.glow(t, block.glare)
			table.insert(frames, on.CFrame) -- the toy wobbles, and the glow with it
		else
			local along, size = Impacts.ring(t)
			block.part.Transparency = 1 - 0.9 * math.sqrt(block.glare)
			-- long way out, so each block reads as a spike
			block.part.Size = Vector3.new(block.size * 2.4, block.size, block.size) * math.max(0.05, size)
			table.insert(frames, block.turn + block.from + block.way * (block.reach * (0.25 + 0.75 * along)))
		end
	end
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(parts)
		table.clear(frames)
	end
end

function Impact.update(dt: number)
	local now = os.clock()
	local busy = false
	for _, number in numbers do
		if number.busy then
			stepNumber(number, now, dt)
			busy = busy or number.busy
		end
	end
	stepBlocks(now)
	if not busy and #blocks == 0 and stepping then
		stepping:Disconnect()
		stepping = nil
	end
end

-- a hit -----------------------------------------------------------------------------------------

export type Hit = {
	position: Vector3, color: Color3, count: number, -- voxels
	share: number?, worth: number?, big: boolean?, -- of the toy, 0 to 1; raw coins; a double hit
	who: Player?, -- somebody else's hit: a smaller burst and no number
	crew: string?, -- a worker's hit, "shown" with a small number or "far" without; its `worth` is the coins to show
	tint: Color3?, second: Color3?, stage: number?, -- the colors of the weapon's stage instead of its own, and which it is
	toy: Instance?, -- what was hit, if not the toy this player smashes
	team: boolean?, -- two players' hits landed together; the partner's screen shows the number too
}

function Impact.hit(info: any, hit: Hit)
	local look = Impacts.look(info.id)
	local team = hit.team == true
	local own = (hit.who == nil and hit.crew == nil) or team
	local share = hit.share or 0
	local force = Impacts.force(share, info.shake, hit.big)
	local color = hit.tint or Color3.fromRGB(look.color[1], look.color[2], look.color[3])
	-- a little toward the camera, so the burst is on the toy's face and not inside it
	local toEye = Workspace.CurrentCamera.CFrame.Position - hit.position
	local spot = if toEye.Magnitude > 4 then hit.position + toEye.Unit * 0.9 else hit.position
	local size = look.size * (0.75 + 0.5 * force)
	local white = WeaponGlow.glint(hit.stage or 0)

	local glare = Impacts.glare(toEye.Magnitude, hit.count)
	Particles.play(look.effect, spot, { glow = glare, color = hit.color, accent = color, white = white, scale = size, amount = (0.7 + 0.5 * force) * (if own then 1 else 0.5) })

	-- the top two stages add a burst of their own to every weapon
	local grand = if hit.stage == 5 then "cosmic_hit" elseif hit.stage == 4 then "crystal_hit" else nil
	if grand then
		local quick = look.effect == "impact_quick" -- it lands many times a second
		Particles.play(grand, spot, { glow = glare, color = color, accent = hit.second or color, white = white, scale = size * (if quick then 0.75 else 1), amount = (if quick then 0.45 else 1) * (if own then 1 else 0.5) })
	end

	local detail = Settings.get("particles")
	if detail > 0 and hit.count > 0 then
		local calm, still = Settings.on("calm"), Anim.reduced()
		local small = phone() or detail < 1
		local push = if toEye.Magnitude > 0.1 then toEye.Unit * (5 + 7 * force) else Vector3.zero
		Voxels.shards(hit.position, hit.color, math.ceil(look.shards * (0.7 + 0.6 * force) * (if own then 1 else 0.4) * (if detail < 1 then 0.5 else 1)), push, 0.5 + 0.5 * look.size)
		if own and not calm then
			light(React.toy(), hit.position, color, 0.9 + 1.6 * size, if small then PHONE_LIT else LIT, glare)
		end
		if own and not still then
			local count = if small then PHONE_RING else RING
			ring(spot, color, 1.5 + 2 * size, if look.joins then math.ceil(count / 2) else count, glare)
		end
	end
	if own and hit.count > 0 then
		show(info.id, look, hit.position, share, if hit.who then 0 else (hit.worth or 0) * PriceTag.rate(), force, hit.big == true, team, false, nil)
	elseif hit.crew == "shown" and hit.count > 0 then
		show(info.id, look, hit.position, share, hit.worth or 0, force, hit.big == true, false, true, hit.toy)
	end
	if not stepping and (#blocks > 0 or own or hit.crew == "shown") then
		stepping = RunService.RenderStepped:Connect(FrameCost.wrap("impact", Impact.update))
	end
end

-- what is showing, for the tests and the films
function Impact.shown(): { any }
	local list = {}
	for _, number in numbers do
		if number.busy then
			table.insert(list, number)
		end
	end
	return list
end

function Impact.stats(): { [string]: number }
	return { numbers = #numbers, showing = #Impact.shown(), blocks = #blocks, made = made, running = if stepping then 1 else 0 }
end

return Impact
