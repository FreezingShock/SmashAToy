--!strict
-- Pure: how every part of the Arcade looks at each of its five stages (shared/ArcadeStages), and in winter, which is
-- the first stage's look while the season's switch is on (shared/Winter). A look is two
-- things: how the parts that stand there are repainted (`paint`), and the pieces that are added (`pieces`).
-- client/ArcadeShow puts it into a room; tools/arcade draws it.
local Kit = require(script.Parent.ArcadePieces.Kit)
local Stages = require(script.Parent.ArcadeStages)
local Shell = require(script.Parent.ArcadePieces.Shell)
local Fixtures = require(script.Parent.ArcadePieces.Fixtures)
local Decor = require(script.Parent.ArcadePieces.Decor)
local Table = require(script.Parent.ArcadePieces.Table)
local Snow = require(script.Parent.ArcadePieces.Winter)
local Winter = require(script.Parent.Winter)

local Looks = {}

export type Piece = Kit.Piece
export type Paint = Kit.Paint
export type Source = Kit.Source

Looks.prism = Kit.prism

-- which part of the Arcade an object belongs to ----------------------------------------------------------

local FLOOR = { Floor = true, Border = true, Inlay = true, InlayHeart = true, FloorNeon = true }
local BEAM = { Beam = true, LanternWall = true, Mullion = true, Cornice = true }
local TOP = { Sell = "sell", Shelves = "collection", Stations = "workers", WallSigns = "signs", MachineSign = "signs", Bay = "smash", Gear = "bench", BlueprintTable = "table" }

-- `top` is the child of the room that holds it, `parent` its own parent
local function sort(top: string, parent: string, name: string): string?
	if top == "Shell" or top == "Roof" then
		if FLOOR[name] then
			return "floor"
		elseif BEAM[name] or string.match(name, "^Pilaster") or string.match(name, "^Column") then
			return "beams"
		end
		return if parent == "Roof" then "roof" else "walls"
	elseif top == "Decor" then
		return if name == "WallTrim" then "walls" else nil
	elseif top == "Bay" and string.match(name, "^Banner") or string.match(name, "^ShelfSign") then
		return "signs"
	end
	return TOP[top]
end

function Looks.areaOf(room: Instance, object: Instance): string?
	local top: Instance = object
	while top.Parent ~= room do
		local up = top.Parent
		if not up then
			return nil
		elseif up.Name == "RebirthStand" or up.Name == "Plain" or up.Name == "Look" then
			return nil -- the gate, and the gear on the stands, have looks of their own
		end
		top = up
	end
	return if top == object then nil else sort(top.Name, (object.Parent :: Instance).Name, object.Name)
end

-- Every part of a thing that stands in the room and is no area of its own, such as a toy machine; `still` are the
-- solid ones that keep their place (a claw machine's roof is a model of its own, Top). `back` is the room's frame, inverted.
function Looks.whole(thing: Instance?, back: CFrame): { Source }
	local list: { Source } = {}
	for _, part in if thing then thing:GetDescendants() else {} do
		if part:IsA("BasePart") and part.Transparency < 0.98 then
			local plain = (part.Parent == thing or (part.Parent :: Instance).Name == "Top") and part:IsA("Part") and part.Shape == Enum.PartType.Block
			table.insert(list, { name = part.Name, at = back * part.CFrame, size = part.Size, color = part.Color, material = part.Material.Name,
				still = plain and part.Transparency < 0.1 and part:GetAttribute("Anim") == nil })
		end
	end
	return list
end

-- repainting ----------------------------------------------------------------------------------------------

local PAINT = {} :: { [string]: { [number]: { [string]: any } } }
for _, from in { Shell.Paint, Fixtures.Paint, { table = Table.Paint } } do
	for area, stages in from do
		PAINT[area] = stages
	end
end

local function named(area: string, stage: number, part: Source, index: number): any
	local list = PAINT[area] and PAINT[area][stage]
	if not list then
		return nil
	end
	local name = part.name
	if area == "signs" and string.match(name, "Board$") then
		name = "Board"
	elseif name == "Hazard" or name == "Edge" then
		local lit = Kit.lum(part.color) > 0.4
		if stage == 4 then -- the stripes run through the rainbow
			return { Kit.prism(index / 26 + (if lit then 0 else 0.5)), "Gem" }
		end
		name = if lit then "Lit" else "Dark"
	elseif name == "Target" then
		name = if part.material == "Neon" then "Ring" else "Disc"
	end
	return list[name]
end

-- What becomes of a part, as it was built, at a stage. `index` is its place among its area's parts of that name.
function Looks.paint(area: string, stage: number, part: Source, index: number): Paint?
	local look = if stage > 1 then named(area, stage, part, index) elseif Winter.enabled and Snow.Paint[area] then Snow.Paint[area][part.name] else nil
	if look == nil then
		return nil
	elseif look == false then
		return { hide = true }
	end
	local finish = Kit.Finish[look[2]] or {} -- "" keeps the material too
	return { color = if look[1] == "" then nil elseif type(look[1]) == "string" then Kit.hex(look[1]) else look[1], material = finish[1], shine = finish[2] }
end

-- the sheet that slides over a slab while it changes: a piece in the look it will have
function Looks.sheet(area: string, stage: number, part: Source, index: number): { Piece }
	local look = Looks.paint(area, stage, part, index)
	if not look or look.hide then
		return {}
	end
	return { { size = Vector3.one, at = CFrame.identity, color = look.color or part.color, material = look.material or part.material, shine = look.shine } }
end

-- The pieces a stage adds. `find` gives the area's own parts by name, as they were built; `has` says which of
-- the Arcade's things stand (shared/Builds).
function Looks.pieces(area: string, stage: number, find: (name: string) -> { Source }, has: (id: string) -> boolean): { Piece }
	local pen = Kit.pen(#area * 97 + stage * 1013)
	if area == "decor" then
		if not has("plants") then -- they come with the plants and rugs, but snow on the machines does not
			if stage == 1 and Winter.enabled then
				Snow.draw(pen, area, find, has)
			end
			return pen.out
		end
		Decor.decor(pen, stage, has)
	elseif stage > 1 then
		local draw = (Shell :: any)[area] or (Fixtures :: any)[area]
		draw(pen, stage, find)
	end
	if stage == 1 and Winter.enabled then
		Snow.draw(pen, area, find, has)
	end
	return pen.out
end

-- The Blueprint Table goes with the room: the stage that half of its parts have reached.
function Looks.table(of: (id: string) -> number): number
	local list = {}
	for i, part in Stages.List do
		list[i] = of(part.id)
	end
	table.sort(list)
	return list[math.ceil(#list / 2)]
end

-- the small Arcade over it; `top` is the part of the table it stands on
function Looks.small(top: Source, of: (id: string) -> number): { Piece }
	local pen = Kit.pen(1)
	Table.small(pen, top.at * CFrame.new(0, top.size.Y / 2, 0), of)
	return pen.out
end

return Looks
