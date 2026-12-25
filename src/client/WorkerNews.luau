-- What your own workers bring you, shown on the screen instead of as a pop-up: coins for a sold bag, or
-- the picture of a toy they won, appear where that worker is (at the edge of the screen, with an arrow
-- towards them, when they are out of sight), then fly into the coin counter or the ITEMS button. The same
-- news floats over the worker in the world (client/WorkerView), which also draws its pictures with this.
--
-- The server counts them on the worker's state (server/Crew): SaleSeq with Sold, PrizeSeq with PrizeToy.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local Anim = require(script.Parent.Anim)
local Fx = require(script.Parent.Fx)
local Hud = require(script.Parent.Hud)
local Icons = require(script.Parent.Icons)
local Pixel = require(script.Parent.Pixel)
local Theme = require(script.Parent.Theme)
local ToyPreview = require(script.Parent.ToyPreview)
local Ui = require(script.Parent.Ui)

local C = Theme.Colors

local WorkerNews = {}

local SHOW, FAR_SHOW, FLY = 0.9, 1.6, 0.6 -- seconds it waits on screen (longer at the edge), and flies
local WAITING = 3 -- toys that wait their turn; older ones are only in ITEMS

type News = { coins: number?, toy: string?, trait: string?, rarity: string?, state: Instance }
type Courier = {
	news: News, root: Frame, body: Frame, arrow: GuiObject, words: TextLabel?,
	born: number, hold: number?, left: Vector2?, -- where it took off from
}

local seen: { [Instance]: { sale: number, prize: number } } = {}
local queues: { coins: { News }, toys: { News } } = { coins = {}, toys = {} }
local flying: { [string]: Courier } = {}

-- a toy in a box of its own, seen from the front and a little to the side
function WorkerNews.picture(parent: Instance, toyId: string?, trait: string?): ViewportFrame?
	local template = toyId and ToyPreview.template(toyId, trait)
	if not template then
		return nil
	end
	local view = Instance.new("ViewportFrame")
	view.Name = "Toy"
	view.BackgroundTransparency = 1
	view.Size = UDim2.fromScale(1, 1)
	view.ZIndex = 3
	view.Ambient = Color3.fromRGB(190, 190, 205)
	view.LightColor = Color3.new(1, 1, 1)
	view.LightDirection = Vector3.new(-0.5, -1, 0.8)
	local model = template:Clone()
	model.Parent = view
	local box, size = model:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	local far = size.Magnitude / 2 / math.tan(math.rad(15))
	camera.CFrame = CFrame.lookAt(box.Position + Vector3.new(0.45, 0.35, -1).Unit * far, box.Position)
	camera.Parent = view
	view.CurrentCamera = camera
	view.Parent = parent
	return view
end

function WorkerNews.rarityColor(name: any): Color3
	local info = Config.Rarity[name]
	return if info then info.color else Color3.new(1, 1, 1)
end

local function words(parent: Instance, text: string, size: number, color: Color3, at: UDim2, box: UDim2): TextLabel
	local out = Ui.text({ Name = "Words", Position = at, Size = box, FontFace = Theme.Fonts.value, TextSize = size,
		TextColor3 = color, TextWrapped = false, ZIndex = 4, Text = text, Parent = parent })
	Theme.outline(out, nil, 0.18)
	return out
end

local function sum(n: number): string
	return "+" .. Ui.number(n)
end

local function make(layer: GuiObject, compact: boolean, news: News): Courier
	local high = if news.toy then (if compact then 64 else 84) else (if compact then 34 else 44)
	local wide = if news.toy then high else (if compact then 110 else 144)
	local root = Ui.clear({ Name = "WorkerNews", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(wide, high),
		ZIndex = 30, Parent = layer })
	local body = Ui.clear({ Name = "Body", Size = UDim2.fromScale(1, 1), Parent = root })
	Pixel.box({ Size = UDim2.fromScale(1, 1), Parent = body }, C.ink, 3)
	local text: TextLabel? = nil
	if news.toy then
		Pixel.box({ Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6), Parent = body },
			WorkerNews.rarityColor(news.rarity), 3, { 1 })
		Pixel.box({ Position = UDim2.fromOffset(7, 7), Size = UDim2.new(1, -14, 1, -14), Parent = body }, C.ink, 3, { 1 })
		WorkerNews.picture(body, news.toy, news.trait)
	else
		Pixel.box({ Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6), Parent = body }, Theme.Faces.yellow[3], 3, { 1 })
		local coin = Icons.new("coin", high - 6, body)
		coin.Position = UDim2.fromOffset(4, 3)
		coin.ZIndex = 3
		text = words(body, sum(news.coins or 0), if compact then 17 else 23, C.text,
			UDim2.fromOffset(high - 2, 0), UDim2.new(1, -high - 2, 1, 0))
	end
	-- who it is from: the workers' own picture on the corner
	local from = Icons.new("friends", math.floor(high * (if news.toy then 0.42 else 0.6)), body)
	from.AnchorPoint = Vector2.new(0.5, 0.5)
	from.Position = UDim2.fromOffset(2, 2)
	from.ZIndex = 5
	-- towards a worker who is out of sight
	local arrow = words(root, "▲", if compact then 20 else 28, C.gold, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(32, 32))
	arrow.Name = "Arrow"
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Visible = false
	return { news = news, root = root, body = body, arrow = arrow, words = text, born = os.clock() }
end

-- where the worker is on the layer; out of sight, a spot near the edge and the way to them
-- a spot that the chat or the menu tray would cover moves into the free space beside it; `reach` is how
-- far the tile and its arrow go to each side
local function beside(spot: Vector2, reach: Vector2, layer: GuiObject, scale: number, over: { GuiObject }): Vector2
	for _ = 1, #over do
		for _, thing in over do
			local from = (thing.AbsolutePosition - layer.AbsolutePosition) / scale
			local to = from + thing.AbsoluteSize / scale
			if spot.X - reach.X < to.X and spot.X + reach.X > from.X and spot.Y - reach.Y < to.Y and spot.Y + reach.Y > from.Y then
				spot = Vector2.new(to.X + reach.X, spot.Y)
			end
		end
	end
	return spot
end

local function source(state: Instance, layer: GuiObject, scale: number, compact: boolean): (Vector2, Vector2?)
	local camera = Workspace.CurrentCamera
	local at = (state:GetAttribute("To") or Vector3.zero) + Vector3.new(0, 4, 0)
	local size = if layer.AbsoluteSize.X > 0 then layer.AbsoluteSize / scale else camera.ViewportSize / scale
	local point = camera:WorldToScreenPoint(at)
	local spot = (Vector2.new(point.X, point.Y) - layer.AbsolutePosition) / scale
	-- a phone's dice bar and guide card reach higher up its short screen
	local low, high = Vector2.new(120, 130), size - Vector2.new(120, if compact then 240 else 170)
	if point.Z > 0 and spot.X > 0 and spot.X < size.X and spot.Y > 0 and spot.Y < size.Y then
		return Vector2.new(math.clamp(spot.X, low.X, high.X), math.clamp(spot.Y, low.Y, high.Y)), nil
	end
	local rel = camera.CFrame:PointToObjectSpace(at)
	local way = Vector2.new(rel.X, -rel.Y)
	if rel.Z > 0 then
		way = Vector2.new(rel.X, math.abs(rel.X) * 0.3) -- behind: off to the side it is on
	end
	way = if way.Magnitude > 0.01 then way.Unit else Vector2.new(1, 0)
	local half = (high - low) / 2
	local reach = math.min(half.X / math.max(0.001, math.abs(way.X)), half.Y / math.max(0.001, math.abs(way.Y)))
	return (low + high) / 2 + way * reach, way
end

local function arrive(courier: Courier, target: GuiObject)
	Anim.punch(target, 1.2)
	Fx.play(if courier.news.toy then "news_good" else "coin_total", 1.1, nil, 0.6)
	courier.root:Destroy()
end

-- false once it is done with
local function move(courier: Courier): boolean
	local layer, scale, compact, target, over = Hud.newsSpot(if courier.news.toy then "items" else "coins")
	if not layer or not target or courier.root.Parent ~= layer then
		return false
	end
	local from, way = source(courier.news.state, layer, scale, compact)
	local tile = courier.root.Size
	from = beside(from, Vector2.new(tile.X.Offset, tile.Y.Offset) / 2 + Vector2.new(36, 12), layer, scale, over)
	local age = os.clock() - courier.born
	courier.hold = courier.hold or (if way then FAR_SHOW else SHOW)
	local goal = (target.AbsolutePosition + target.AbsoluteSize / 2 - layer.AbsolutePosition) / scale
	if Anim.reduced() then
		-- no flight: it sits beside where it goes
		local beside = goal + Vector2.new(if courier.news.toy then 90 else -90, if courier.news.toy then 0 else 80)
		courier.root.Position = UDim2.fromOffset(beside.X, beside.Y)
		if age >= (courier.hold :: number) + FLY then
			arrive(courier, target)
			return false
		end
		return true
	end
	if age < (courier.hold :: number) then
		local popped = math.min(1, age / 0.25)
		local grow = math.max(0.3, 1 + 2.70158 * (popped - 1) ^ 3 + 1.70158 * (popped - 1) ^ 2) -- out, a little past, and back
		local bob = math.sin(age * 6) * 3
		courier.root.Position = UDim2.fromOffset(from.X, from.Y + bob)
		courier.body.Size = UDim2.fromScale(grow, grow)
		courier.body.Position = UDim2.fromScale((1 - grow) / 2, (1 - grow) / 2)
		courier.arrow.Visible = way ~= nil
		if way then
			local out = Vector2.new(courier.root.Size.X.Offset, courier.root.Size.Y.Offset) / 2 + Vector2.new(20, 20)
			courier.arrow.Position = UDim2.new(0.5, way.X * out.X, 0.5, way.Y * out.Y)
			courier.arrow.Rotation = math.deg(math.atan2(way.X, -way.Y))
		end
		return true
	end
	courier.left = courier.left or from
	courier.arrow.Visible = false
	local t = (age - (courier.hold :: number)) / FLY
	if t >= 1 then
		arrive(courier, target)
		return false
	end
	local start = courier.left :: Vector2
	local bend = start:Lerp(goal, 0.3) - Vector2.new(0, 140) -- up and over
	local eased = t * t * (3 - 2 * t)
	local spot = start:Lerp(bend, eased):Lerp(bend:Lerp(goal, eased), eased)
	courier.root.Position = UDim2.fromOffset(spot.X, spot.Y)
	local small = 1 - 0.55 * eased
	courier.body.Size = UDim2.fromScale(small, small)
	courier.body.Position = UDim2.fromScale((1 - small) / 2, (1 - small) / 2)
	return true
end

local function bring(news: News)
	if news.toy then
		table.insert(queues.toys, news)
		while #queues.toys > WAITING do
			table.remove(queues.toys, 1)
		end
		return
	end
	-- sales add up, on the one already on screen too until it takes off
	local courier = flying.coins
	if courier and not courier.left then
		courier.news.coins = (courier.news.coins or 0) + (news.coins or 0)
		if courier.words then
			courier.words.Text = sum(courier.news.coins or 0)
		end
		courier.born = os.clock() - 0.25
		Anim.punch(courier.root, 1.15)
	elseif queues.coins[1] then
		queues.coins[1].coins = (queues.coins[1].coins or 0) + (news.coins or 0)
	else
		table.insert(queues.coins, news)
	end
end

local function listen()
	local states = ReplicatedStorage:FindFirstChild("WorkerState")
	local room = states and states:FindFirstChild("Plot" .. tostring(Hud.plot()))
	for _, state in if room then room:GetChildren() else {} do
		local sale, prize = state:GetAttribute("SaleSeq") or 0, state:GetAttribute("PrizeSeq") or 0
		local last = seen[state]
		if not last then
			seen[state] = { sale = sale, prize = prize } -- what happened before we looked is not news
			continue
		end
		if sale ~= last.sale then
			last.sale = sale
			bring({ coins = state:GetAttribute("Sold"), state = state })
		end
		if prize ~= last.prize then
			last.prize = prize
			bring({ toy = state:GetAttribute("PrizeToy"), trait = state:GetAttribute("PrizeTrait"),
				rarity = state:GetAttribute("PrizeRarity"), state = state })
		end
	end
	for state in seen do
		if state.Parent == nil then
			seen[state] = nil
		end
	end
end

function WorkerNews.update()
	listen()
	for _, lane in { "coins", "toys" } do
		local courier = flying[lane]
		if courier and not move(courier) then
			courier.root:Destroy()
			flying[lane] = nil
			courier = nil
		end
		local queue = (queues :: any)[lane] :: { News }
		-- while a window or a machine has the screen, news waits
		if not courier and queue[1] then
			local layer, _, compact, target = Hud.newsSpot(if lane == "toys" then "items" else "coins")
			if layer and target then
				local made = make(layer, compact, table.remove(queue, 1) :: News)
				flying[lane] = made
				Fx.play(if lane == "toys" then "news_good" else "news_coins", 1, nil, 0.7)
				move(made)
			end
		end
	end
end

return WorkerNews
