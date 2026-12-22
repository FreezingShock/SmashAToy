-- Records a claw game from the real server and client scripts, for a preview outside Roblox.
-- lune run tools/claw/film <out.json> [spot=8] [toy id] [trait] [size] [phone] [tier=N]
-- Then: node tools/claw/render.mjs <out.json> <folder> (see that file)
local fs = require("@lune/fs")
local net = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local ClawPlayer = require("../../tests/claw_player")
local Mock = require("../../tests/mock")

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
if phone then
	Mock.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(844, 390)
	rawget(game_:GetService("UserInputService"), "_props").TouchEnabled = true
end

-- tweens that really move, unlike the test engine's
local tweens: { [any]: any } = {}
rawget(game_:GetService("TweenService"), "_props").Create = function(_, object, info, goal)
	return {
		Cancel = function() end,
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
		if t >= 1 then
			tweens[tween] = nil
		end
	end
end

local events = {}
local function rgb(c): { number }
	return { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) }
end
local function burst(emitter, count)
	local at = emitter.Parent
	local where = if at.ClassName == "Attachment" then rawget(at, "_props").WorldPosition else at.Position
	local size = emitter.Size and emitter.Size.Keypoints[1].Value or 0.5
	table.insert(events, {
		n = count, at = { where.X, where.Y, where.Z }, color = rgb(emitter.Color.Keypoints[1].Value),
		speed = { emitter.Speed.Min, emitter.Speed.Max }, life = { emitter.Lifetime.Min, emitter.Lifetime.Max },
		pull = emitter.Acceleration and emitter.Acceleration.Y or 0, drag = emitter.Drag or 0, size = size,
		spread = emitter.SpreadAngle.X,
	})
end
Mock.onEmit = burst

local roll: { string? } = {}
Mock.require(shared:FindFirstChild("Traits")).roll = function()
	return roll[1], roll[2]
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
Mock.saved.player_9 = { version = Mock.require(shared:FindFirstChild("Rules")).VERSION, coins = 5000, starter = true,
	tier = tier, won = {}, upgrades = {} }
player.Parent = players
players.PlayerAdded:Fire(player)
Mock.run(client)
Mock.step(1)
local plot
for _, model in Mock.workspace.Factories:GetChildren() do
	plot = if model:GetAttribute("Owner") == 9 then model else plot
end
local claw = ClawPlayer.new(player, plot)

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
claw.toServer:FireServer("ready")
Mock.step(1)

-- recording ------------------------------------------------------------------------
local machine = claw:find("ClawMachine")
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
	take(Mock.workspace:FindFirstChild("ClawToys"))
	take(Mock.workspace:FindFirstChild("PrizeChamber"))
	return parts
end
local room = {}
local ownParts = {}
for _, d in machine:GetDescendants() do
	ownParts[d] = true
end
for _, d in plot:GetDescendants() do
	if d:IsA("BasePart") and not ownParts[d] and (d.Position - centre).Magnitude < 60 then
		table.insert(room, d)
	end
end

local function describe(part): string?
	local cf, size = part.CFrame, part.Size
	local hidden = rawget(part, "_props").LocalTransparencyModifier == 1
	local clear = if hidden then 1 else part.Transparency
	local extra = nil
	if part.Name == "Reticle" then
		for _, d in part:GetDescendants() do
			if d.ClassName == "UIStroke" then
				extra = { ring = rgb(d.Color) }
			end
		end
	elseif part.Name == "Aura" then
		extra = { aura = true }
		for _, d in part:GetDescendants() do
			if d.ClassName == "BillboardGui" and d.Enabled then
				extra.label = d.TextLabel.Text
				extra.color = rgb(d.TextLabel.TextColor3)
			elseif d.ClassName == "Highlight" and d.Enabled then
				extra.glow = rgb(d.FillColor)
			end
		end
	elseif part.Name == "Lamp" and part:FindFirstChildOfClass("PointLight") then
		local light = part:FindFirstChildOfClass("PointLight")
		extra = { light = { light.Brightness, light.Range }, color = rgb(light.Color or roblox.Color3.new(1, 1, 1)) }
	elseif part.Name == "Emitter" and part:FindFirstChildOfClass("ParticleEmitter") then
		local e = part:FindFirstChildOfClass("ParticleEmitter")
		if (e.Rate or 0) > 0 and e.Enabled then
			extra = { rate = e.Rate, color = rgb(e.Color.Keypoints[1].Value), color2 = rgb(e.Color.Keypoints[#e.Color.Keypoints].Value) }
		end
	end
	local c = { cf:GetComponents() }
	for i, v in c do
		c[i] = r3(v)
	end
	return net.encode("json", {
		c = c, s = { r3(size.X), r3(size.Y), r3(size.Z) }, k = rgb(part.Color or roblox.Color3.new(0.6, 0.6, 0.6)), t = r3(clear or 0),
		m = part.Material and part.Material.Name or "Plastic", h = part.Shape and part.Shape.Name or "Block",
		r = part.Reflectance or 0, x = extra, wedge = if part.ClassName == "WedgePart" then true else nil,
	})
end

local function udim2(v): { number }?
	return if v then { v.X.Scale, v.X.Offset, v.Y.Scale, v.Y.Offset } else nil
end
local function name(enum): string?
	return if enum then enum.Name else nil
end
local sheets = Mock.require(shared:FindFirstChild("IconIds"))
local function gui(object): any
	local node: any = { class = object.ClassName, name = object.Name, kids = {} }
	node.pos, node.size = udim2(object.Position), udim2(object.Size)
	node.anchor = object.AnchorPoint and { object.AnchorPoint.X, object.AnchorPoint.Y }
	node.bg, node.bgT = object.BackgroundColor3 and rgb(object.BackgroundColor3), object.BackgroundTransparency
	node.z, node.order, node.auto = object.ZIndex, object.LayoutOrder, name(object.AutomaticSize)
	node.rot, node.clip = object.Rotation, object.ClipsDescendants
	if object.ClassName == "TextLabel" or object.ClassName == "TextButton" then
		node.text, node.color, node.textSize = object.Text, object.TextColor3 and rgb(object.TextColor3), object.TextSize
		node.scaled, node.wrap, node.textT = object.TextScaled, object.TextWrapped, object.TextTransparency
		node.xa, node.ya = name(object.TextXAlignment), name(object.TextYAlignment)
		node.font, node.weight = object.FontFace and object.FontFace.Family, object.FontFace and name(object.FontFace.Weight)
	end
	local sheet = object.ClassName == "ImageLabel" and table.find(sheets, tonumber(string.match(object.Image or "", "%d+")) or -1)
	if sheet then
		node.image = { sheet, object.ImageRectOffset.X, object.ImageRectOffset.Y, object.ImageRectSize.X }
	end
	if object.ClassName == "ViewportFrame" then
		node.pixels = {}
		for _, d in object:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(node.pixels, { r3(d.Position.X), r3(d.Position.Y), r3(d.Size.X), r3(d.Size.Y), rgb(d.Color) })
			end
		end
		return node
	end
	for _, child in object:GetChildren() do
		local class = child.ClassName
		if class == "UICorner" then
			node.corner = { child.CornerRadius.Scale, child.CornerRadius.Offset }
		elseif class == "UIStroke" then
			local stroke = { w = child.Thickness, color = child.Color and rgb(child.Color), t = child.Transparency or 0,
				text = name(child.ApplyStrokeMode) ~= "Border", scaled = name(child.StrokeSizingMode) == "ScaledSize" }
			node.strokes = node.strokes or {}
			table.insert(node.strokes, stroke)
		elseif class == "UIShadow" then
			node.shadows = node.shadows or {}
			table.insert(node.shadows, { text = name(child.Mode) == "Text", color = rgb(child.Color), blur = child.BlurRadius.Offset,
				y = child.Offset and child.Offset.Y.Offset or 0, t = child.Transparency or 0 })
		elseif class == "UIGradient" then
			local keys = {}
			for _, key in child.Color.Keypoints do
				table.insert(keys, { key.Time, rgb(key.Value) })
			end
			node.gradient = { keys = keys, rot = child.Rotation or 0 }
		elseif class == "UIPadding" then
			local function o(v)
				return v and v.Offset or 0
			end
			node.pad = { o(child.PaddingTop), o(child.PaddingRight), o(child.PaddingBottom), o(child.PaddingLeft) }
		elseif class == "UIListLayout" then
			node.list = { dir = name(child.FillDirection), ha = name(child.HorizontalAlignment), va = name(child.VerticalAlignment),
				gap = child.Padding and child.Padding.Offset or 0 }
		elseif class == "UIScale" then
			node.scale = child.Scale
		elseif class == "UITextSizeConstraint" then
			node.maxText = child.MaxTextSize
		elseif child:IsA("GuiObject") and child.Visible ~= false then
			table.insert(node.kids, gui(child))
		end
	end
	return node
end

-- an empty table would be written as an object
local function array(list: { any }): string
	return if #list == 0 then "[]" else net.encode("json", list)
end

local function record()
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
			local kids = {}
			for _, child in screen:GetChildren() do
				if child:IsA("GuiObject") and child.Visible ~= false then
					table.insert(kids, gui(child))
				end
			end
			table.insert(screens, { class = "ScreenGui", name = screen.Name, kids = kids, z = screen.DisplayOrder or 0 })
		end
	end
	local screenText = net.encode("json", screens)
	table.insert(frames, `\{"t":{r3(Mock.now)},"cam":{net.encode("json", c)},"fov":{r3(camera.FieldOfView)},"parts":[{table.concat(changed, ",")}],"gone":{array(gone)},"emit":{array(events)}{if screenText ~= lastGui then `,"gui":{screenText}` else ""}}`)
	lastGui = screenText
	events = {}
end

-- the film: one recorded frame for every two of the game, so 30 a second
game_:GetService("RunService").RenderStepped:Connect(stepTweens)
local marks = {}
local function mark(label: string)
	marks[label] = #frames
end
claw:start(tier)
local step, tick = Mock.step, 0
Mock.step = function(seconds: number)
	local finish = Mock.now + seconds
	while Mock.now < finish - 1e-9 do
		step(1 / 60)
		tick += 1
		if tick % 2 == 0 then
			record()
		end
	end
end
mark("aim")
claw:steer(pit[1].x + 0.6, pit[1].z + 1)
claw:steer(pit[spot].x + (tonumber(args.off or "0") :: number), pit[spot].z)
Mock.step(0.5)
mark("drop")
claw:press()
Mock.step(0.25)
mark("squeeze")
claw:squeeze(args.miss == nil)
mark("carry")
Mock.step(tonumber(args.show or "13") :: number)
mark("end")
if args.leave then
	claw:press()
	Mock.step(1)
end

local still = {}
for _, part in room do
	table.insert(still, describe(part))
end
fs.writeFile(out, `\{"size":[{if phone then "844,390" else "1280,720"}],"marks":{net.encode("json", marks)},"room":[{table.concat(still, ",")}],"frames":[{table.concat(frames, ",")}]}`)
print(`{#frames} frames, {count} parts`, net.encode("json", marks), net.encode("json", claw.last.result))
process.exit(0)
