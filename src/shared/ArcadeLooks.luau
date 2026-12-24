--!strict
-- Pure: how every part of the Arcade looks at each of its five stages (shared/ArcadeStages). A look is two
-- things: how the parts that stand there are repainted (`paint`), and the pieces that are added (`pieces`).
-- client/ArcadeShow puts it into a room; tools/arcade draws it.
local Kit = require(script.Parent.ArcadePieces.Kit)
local Shell = require(script.Parent.ArcadePieces.Shell)
local Fixtures = require(script.Parent.ArcadePieces.Fixtures)
local Decor = require(script.Parent.ArcadePieces.Decor)

local Looks = {}

export type Piece = Kit.Piece
export type Paint = Kit.Paint
export type Source = Kit.Source

Looks.prism = Kit.prism

-- which part of the Arcade an object belongs to ----------------------------------------------------------

local FLOOR = { Floor = true, Border = true, Inlay = true, InlayHeart = true, FloorNeon = true }
local BEAM = { Beam = true, LanternWall = true, Mullion = true, Cornice = true }
local TOP = { Sell = "sell", Shelves = "collection", Stations = "workers", WallSigns = "signs", MachineSign = "signs", Bay = "smash", Gear = "bench" }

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

-- repainting ----------------------------------------------------------------------------------------------

local PAINT = {} :: { [string]: { [number]: { [string]: any } } }
for _, from in { Shell.Paint, Fixtures.Paint } do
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
	local look = if stage > 1 then named(area, stage, part, index) else nil
	if look == nil then
		return nil
	elseif look == false then
		return { hide = true }
	end
	local finish = Kit.Finish[look[2]]
	return { color = if look[1] == "" then nil elseif type(look[1]) == "string" then Kit.hex(look[1]) else look[1], material = finish[1], shine = finish[2] }
end

-- The pieces a stage adds. `find` gives the area's own parts by name, as they were built; `has` says which of
-- the Arcade's things stand (shared/Builds).
function Looks.pieces(area: string, stage: number, find: (name: string) -> { Source }, has: (id: string) -> boolean): { Piece }
	local pen = Kit.pen(#area * 97 + stage * 1013)
	if area == "decor" then
		Decor.decor(pen, stage, has)
	elseif stage > 1 then
		local draw = (Shell :: any)[area] or (Fixtures :: any)[area]
		draw(pen, stage, find)
	end
	return pen.out
end

return Looks
