-- Writes screens of the test engine down for preview.js, for dump.luau and the claw film.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Write = {}

-- Gives every picture without an id a made-up one and says which file each id is. `art` false
-- leaves the frame art out, as before it is uploaded. `load` requires a shared module.
function Write.images(load: (string) -> any, art: boolean): { [string]: string }
	local images = {}
	local icons = load("IconIds")
	for i, id in icons do
		local sheet = if id == 0 then 800000 + i else id
		icons[i] = sheet
		images[`rbxassetid://{sheet}`] = `art/icons/sheets/icons_{i}.png`
	end
	local ids, next = load("ArtIds"), 900000
	for name in ids do
		next += 1
		ids[name] = if art then next else 0
		images[`rbxassetid://{next}`] = `art/ui/out/{name}.png`
	end
	for i, id in load("StoreIds").sheets do
		images[`rbxassetid://{id}`] = `art/shop/sheets/shop_{i}.png`
	end
	for i, id in load("CardIds") do
		images[`rbxassetid://{id}`] = `art/traits/sheets/cards_{i}.png`
	end
	for name, picture in load("ParticleIds") do
		images[picture.id] = `art/particles/png/{name}.png`
	end
	return images
end

-- `name` picks a font set in fonts.json, to compare fonts before changing Theme.luau
function Write.fonts(Theme: any, name: string?)
	if not name or name == "" then
		return
	end
	local set = serde.decode("json", fs.readFile("tools/ui-preview/fonts.json")).sets[name]
	assert(set, "no font set " .. name)
	for role, font in set do
		assert(Theme.Fonts[role], "no font role " .. role)
		Theme.Fonts[role] = roblox.Font.new(font[1], roblox.Enum.FontWeight[font[2]])
	end
end

local PROPS = { "Name", "Size", "Position", "AnchorPoint", "LayoutOrder", "ZIndex", "Visible", "Rotation", "ClipsDescendants",
	"BackgroundColor3", "BackgroundTransparency", "Text", "TextSize", "TextColor3", "TextTransparency", "TextXAlignment",
	"TextYAlignment", "TextWrapped", "TextScaled", "TextTruncate", "FontFace", "AutomaticSize", "Image", "ImageColor3",
	"ImageTransparency", "ImageRectOffset", "ImageRectSize", "ScaleType", "SliceCenter", "SliceScale", "TileSize",
	"CornerRadius", "Thickness", "Color", "ApplyStrokeMode", "StrokeSizingMode", "Transparency", "Enabled", "Mode",
	"BlurRadius", "Offset", "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight", "Padding", "FillDirection",
	"HorizontalAlignment", "VerticalAlignment", "CellSize", "CellPadding", "Scale", "CanvasPosition", "CanvasSize", "ScrollBarThickness", "ScrollBarImageColor3", "MaxTextSize",
	"RichText", "PlaceholderText", "PlaceholderColor3" }
local function plainValue(value: any): any
	local kind = typeof(value)
	if kind == "UDim2" then
		return { value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset }
	elseif kind == "UDim" then
		return { value.Scale, value.Offset }
	elseif kind == "Vector2" then
		return { value.X, value.Y }
	elseif kind == "Color3" then
		return { math.round(value.R * 255), math.round(value.G * 255), math.round(value.B * 255) }
	elseif kind == "Rect" then
		return { value.Min.X, value.Min.Y, value.Max.X, value.Max.Y }
	elseif kind == "EnumItem" then
		return value.Name
	elseif kind == "Font" then
		return `{value.Family}|{value.Weight.Value}`
	elseif kind == "ColorSequence" then
		local stops = {}
		for _, key in value.Keypoints do
			table.insert(stops, { key.Time, plainValue(key.Value) })
		end
		return stops
	elseif kind == "NumberSequence" then
		local stops = {}
		for _, key in value.Keypoints do
			table.insert(stops, { key.Time, key.Value })
		end
		return stops
	end
	return value
end
function Write.gui(object: any): any
	local props = rawget(object, "_props")
	local node: any = { class = object.ClassName, children = {} }
	for _, key in PROPS do
		if props[key] ~= nil then
			node[key] = plainValue(props[key])
		end
	end
	-- Roblox names this family for Enum.Font.Arcade; only the loading screen sets the older Font
	if props.Font and not props.FontFace and props.Font.Name == "Arcade" then
		node.FontFace = "rbxasset://fonts/families/PressStart2P.json|400"
	end
	if object.ClassName == "ViewportFrame" then
		local camera = props.CurrentCamera
		if camera then
			node.camera = { camera.CFrame:GetComponents() }
			node.fov = camera.FieldOfView
		end
		node.parts = {}
		for _, d in object:GetDescendants() do
			if d:IsA("BasePart") and d.Color and (d.Transparency or 0) < 0.98 then
				local c = d.Color
				table.insert(node.parts, { cf = { d.CFrame:GetComponents() }, size = { d.Size.X, d.Size.Y, d.Size.Z },
					color = { c.R * 255, c.G * 255, c.B * 255 }, t = d.Transparency,
					s = if d.ClassName == "WedgePart" or d.ClassName == "CornerWedgePart" then "Wedge" elseif rawget(d, "_props").Shape then d.Shape.Name else nil, lit = if d.Material and d.Material.Name == "Neon" then true else nil })
			end
		end
		return node
	end
	for _, child in object:GetChildren() do
		if child.ClassName ~= "ParticleEmitter2D" then -- the previewer draws none
			table.insert(node.children, Write.gui(child))
		end
	end
	return node
end

function Write.round(list: { number }): { number }
	for i, v in list do
		list[i] = math.round(v * 1000) / 1000
	end
	return list
end
local function words(part: any): any
	for _, gui in part:GetChildren() do
		if gui.ClassName == "SurfaceGui" then
			for _, label in gui:GetDescendants() do
				if label.ClassName == "TextLabel" and label.Text and label.Text ~= "" then
					local c = label.TextColor3
					local face = rawget(gui, "_props").Face
					return { text = label.Text, color = { c.R * 255, c.G * 255, c.B * 255 }, face = if face then face.Name else "Front" }
				end
			end
		end
	end
	return nil
end
-- a round head or an oval is a part with a mesh in it
local function shapeOf(d: any, props: any): string?
	for _, child in d:GetChildren() do
		if child.ClassName == "SpecialMesh" then
			return child.MeshType.Name
		end
	end
	return if props.Shape then props.Shape.Name else nil
end

-- every visible part and sign, for world.js. `near` keeps what is within so many studs of a place and leaves
-- out what this screen hides, such as the things an Arcade does not have yet
function Write.world(workspace: any, near: { at: any, far: number }?): { any }
	local parts = {}
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") and (d.Transparency or 0) < 0.98
			and (not near or ((d.LocalTransparencyModifier or 0) < 0.98 and (d.Position - near.at).Magnitude < near.far)) then
			local props = rawget(d, "_props")
			local c = d.Color
			if c then
				local glow = nil
				for _, light in d:GetChildren() do
					if light.ClassName == "PointLight" or light.ClassName == "SpotLight" then
						glow = { light.Range, light.Brightness }
					end
				end
				table.insert(parts, { cf = Write.round({ d.CFrame:GetComponents() }), size = Write.round({ d.Size.X, d.Size.Y, d.Size.Z }),
					color = Write.round({ c.R * 255, c.G * 255, c.B * 255 }), t = d.Transparency, m = if props.Material then props.Material.Name else nil,
					s = shapeOf(d, props), light = glow, sign = words(d), class = d.ClassName })
			end
		end
	end
	return parts
end

-- the plain Beams that shine now, for `beams` beside `parts` in world.json. One with a picture on it is left out.
function Write.beams(workspace: any): { any }
	local out = {}
	for _, d in workspace:GetDescendants() do
		if d.ClassName == "Beam" and d.Enabled ~= false and (d.Texture or "") == "" and d.Attachment0 and d.Attachment1 then
			local from, to = d.Attachment0.Parent.CFrame * d.Attachment0.CFrame, d.Attachment1.Parent.CFrame * d.Attachment1.CFrame
			local fade = {}
			for _, key in d.Transparency.Keypoints do
				local c = d.Color.Keypoints[1].Value:Lerp(d.Color.Keypoints[#d.Color.Keypoints].Value, key.Time)
				table.insert(fade, Write.round({ key.Time, key.Value, c.R * 255, c.G * 255, c.B * 255 }))
			end
			table.insert(out, { from = Write.round({ from.X, from.Y, from.Z }), to = Write.round({ to.X, to.Y, to.Z }), w0 = d.Width0, w1 = d.Width1,
				side = if d.FaceCamera then nil else Write.round({ from.YVector.X, from.YVector.Y, from.YVector.Z }), fade = fade })
		end
	end
	return out
end

-- Signs with their real fonts: a screen for render.mjs for every SurfaceGui of `inside`, and the
-- parts that put the drawn pictures on their boards in `world` (from Write.world, whose own rough
-- lettering of the same signs is taken off).
function Write.signs(inside: { any }, world: { any }): { [string]: any }
	local screens, count = {}, 0
	for _, p in world do
		p.sign = nil
	end
	for _, root in inside do
		for _, gui in root:GetDescendants() do
			if gui.ClassName == "SurfaceGui" then
				local part = gui.Parent
				local face = (gui.Face or roblox.Enum.NormalId.Front).Name
				local wide = if face == "Left" or face == "Right" then part.Size.Z else part.Size.X
				local screen = Write.gui(gui)
				screen.BackgroundTransparency = 1
				screen.view = { math.round(wide * gui.PixelsPerStud), math.round(part.Size.Y * gui.PixelsPerStud) }
				count += 1
				local name = `sign_{count}`
				screens[name] = screen
				table.insert(world, { cf = Write.round({ part.CFrame:GetComponents() }), size = { part.Size.X, part.Size.Y, part.Size.Z }, color = { 0, 0, 0 }, t = 1,
					sign = { text = "", color = { 0, 0, 0 }, face = face, picture = name } })
			end
		end
	end
	return screens
end

return Write
