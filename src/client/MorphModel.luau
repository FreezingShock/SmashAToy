-- An upgradeable thing standing somewhere: on the podium of UPGRADES and ITEMS, or in an Arcade.
-- It stands in the very cubes the upgrade animation is made of (Shared/MorphLod), so nothing changes
-- shape when an animation starts or ends: the last cubes of the change are the thing itself.
-- It owns its MorphShow. The parts are those of UpgradeShow.fit.
--
-- The cubes are kept and used again for the next thing. `detail` nil stands it up in its plain parts,
-- which are far fewer: for something far away.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Flush = require(Shared:WaitForChild("Flush"))
local Morph = require(Shared:WaitForChild("Morph"))
local MorphLod = require(Shared:WaitForChild("MorphLod"))
local UpgradeShow = require(Shared:WaitForChild("UpgradeShow"))

local MorphShow = require(script.Parent.MorphShow)
local Podium = require(script.Parent.Podium)

local MorphModel = {}

type Parts = { UpgradeShow.Part }
type Plain = { model: Model, pieces: { Podium.Piece } }
export type Change = {
	word: string, grand: number, glow: Color3, style: string?, quick: boolean?, pace: number?,
	sound: ((name: string, pitch: number) -> ())?,
	sparks: ((name: string, at: Vector3, scale: number) -> ())?,
	ended: (() -> ())?,
}
export type Level = { word: string, glow: Color3, style: string?, sparks: ((name: string, at: Vector3, scale: number) -> ())? }
export type Standing = {
	parts: () -> Parts,
	detail: () -> number?, -- the most cubes it may stand in, or nil while it is in plain parts
	show: (parts: Parts, detail: number?) -> (), -- swaps what stands there, at once
	change: (parts: Parts, detail: number, how: Change) -> any, -- takes it apart and builds the new one; returns Morph's plan
	level: (how: Level) -> (), -- one new level: cubes leap off it and go back
	place: (CFrame) -> (),
	update: () -> (),
	finish: () -> (),
	playing: () -> string?,
	time: () -> number,
	destroy: () -> (),
}

-- `mover` is Workspace or a WorldModel, as in MorphShow. `origin` places machine space, `scale` is studs for each stud of it.
function MorphModel.new(props: { name: string, parent: Instance, mover: any, origin: CFrame, scale: number }): Standing
	local parent, origin, scale = props.parent, props.origin, props.scale
	local show = MorphShow.new({ name = props.name, mover = props.mover, origin = origin, scale = scale })
	local body = Instance.new("Model")
	body.Name = "Body"
	local cubes: { Part } = {} -- all there ever were; the first `used` are in the body
	local used = 0
	local plain: Plain? = nil -- its glass and its face, or all of it
	local current: Parts, detail: number? = {}, nil

	-- lays out the cubes, unseen or not
	local function lay(lod: MorphLod.Lod)
		local side = Vector3.one * lod.cell * Morph.Tight * scale
		for i, voxel in lod.voxels do
			local part = cubes[i]
			if not part then
				part = Podium.piece(nil, "SmoothPlastic")
				cubes[i] = part
			end
			part.Material = if voxel.neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
			part.Size, part.Color = side, voxel.color
			part.CFrame = origin * CFrame.new(voxel.at * scale) * lod.turn
			if i > used then
				part.Parent = body
			end
		end
		for i = #lod.voxels + 1, used do
			cubes[i].Parent = nil
		end
		used = #lod.voxels
		body.WorldPivot = origin
	end

	-- the new parts, not in the world yet; the old plain pieces are returned, still standing
	local function load(parts: Parts, most: number?): Plain?
		local old = plain
		local lod = if most then MorphLod.of(parts, most) else nil
		if lod and #lod.voxels == 0 then
			lod = nil -- nothing in it is solid
		end
		current, detail = parts, if lod then most else nil
		body.Parent = nil
		if lod then
			lay(lod)
		end
		local rest = if lod then MorphLod.drawn(parts, lod) else parts
		plain = nil
		if #rest > 0 then
			local model = Instance.new("Model")
			model.Name = "Plain"
			-- built straight, so faces in one plane are found, then carried there
			local pieces = Podium.stand(model, rest, CFrame.identity, scale)
			local list = {}
			for i, piece in pieces do
				list[i] = piece.part
			end
			Flush.separate(list)
			model.WorldPivot = CFrame.identity
			model:PivotTo(origin)
			model.Parent = parent
			plain = { model = model, pieces = pieces }
		end
		return old
	end
	local function reveal()
		if detail then
			body.Parent = parent
		end
	end
	local function discard(old: Plain?)
		if old then
			old.model:Destroy()
		end
	end

	local standing = {}
	function standing.parts(): Parts
		return current
	end
	function standing.detail(): number?
		return detail
	end

	function standing.show(parts: Parts, most: number?)
		show.finish()
		discard(load(parts, most))
		reveal()
	end

	function standing.change(parts: Parts, most: number, how: Change): any
		show.finish()
		local from, was = current, detail
		local old = load(parts, most)
		if old then
			for _, piece in old.pieces do
				show.track(piece.part, piece.y, false, true)
			end
		end
		if plain then
			for _, piece in plain.pieces do
				show.track(piece.part, piece.y, true, true)
			end
		end
		return show.change({
			from = from, to = parts, limit = most, was = was, stays = detail ~= nil,
			word = how.word, grand = how.grand, glow = how.glow, style = how.style, quick = how.quick, pace = how.pace,
			sound = how.sound, sparks = how.sparks, ended = function()
				discard(old)
				reveal()
				if how.ended then
					how.ended()
				end
			end,
		})
	end

	function standing.level(how: Level)
		show.level({ parts = current, limit = detail or MorphShow.budget("far"), word = how.word, glow = how.glow, style = how.style, sparks = how.sparks })
	end

	function standing.place(at: CFrame)
		origin = at
		body:PivotTo(at)
		if plain then
			plain.model:PivotTo(at)
		end
		show.place(at)
	end

	standing.update, standing.finish, standing.playing, standing.time = show.update, show.finish, show.playing, show.time
	function standing.destroy()
		show.destroy()
		discard(plain)
		for _, part in cubes do
			part:Destroy()
		end
		body:Destroy()
	end
	return standing :: any
end

return MorphModel
