-- The highlight on loose parts. There can be hundreds, so each only gets one glowing slab under it, and
-- the nearest also wear a voxel outline. The colors run across the whole pile, red when the bag is full
-- and gold on Cores. client/Voxels hands it the pieces.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local D = require(Shared:WaitForChild("Config")).Debris
local VoxelShell = require(Shared:WaitForChild("VoxelShell"))

local GlowBars = require(script.Parent.GlowBars)

local PileGlow = {}

local hex = Color3.fromHex
local OWN = { hex("#E9F6FF"), hex("#7FE3FF"), hex("#9A8CFF"), hex("#FFA6F2") }
local GOLD = { hex("#FFD64A"), hex("#FFF3B0"), hex("#FFB21A"), hex("#FFE27A") }
local RED = { hex("#FF3B3B"), hex("#FF7A4A"), hex("#FF2B5E"), hex("#FF5C5C") }

type Lit = { slab: Part?, cage: GlowBars.Cage?, size: Vector3, at: Vector3, frame: CFrame, shade: number, seen: number }

local lit: { [any]: Lit } = {}
local goal: { Color3 }? = nil
local full = false
local ticked, round = 0, 0
local SLAB, LIP = 0.16, 0.34 -- studs: how thick the slab is, and how far it shows round the piece

function PileGlow.colors(colors: { Color3 }?)
	goal = colors
end

function PileGlow.setFull(now: boolean)
	full = now
end

local function strip(one: Lit)
	if one.cage then
		GlowBars.clear(one.cage)
		one.cage = nil
	end
end

function PileGlow.forget(piece: any)
	local one = lit[piece]
	if one then
		strip(one)
		if one.slab then
			GlowBars.give(one.slab)
		end
		lit[piece] = nil
	end
end

local near: { any } = {}

-- `pile` is this player's pieces by id. Runs a few times a second; a piece lying still costs nothing between.
function PileGlow.update(pile: { [number]: any }?, eye: Vector3, now: number)
	if now - ticked < 1 / 12 then
		return
	end
	ticked = now
	round += 1
	table.clear(near)
	for _, piece in pile or {} do
		local one = lit[piece]
		if piece.path then
			if one then
				PileGlow.forget(piece) -- tossed again
			end
			continue
		end
		if not one or one.size ~= piece.size or one.at ~= piece.at then
			if one then
				strip(one)
			end
			local slab = if one and one.slab then one.slab else GlowBars.take(0)
			local size: Vector3 = piece.size
			local frame = piece.part.CFrame.Rotation + piece.at
			slab.Size = Vector3.new(size.X + LIP, SLAB, size.Z + LIP)
			-- sunk a little into the floor, and no two at quite the same height
			GlowBars.move(slab, frame * CFrame.new(0, -size.Y / 2 + 0.03 + (piece.id % 7) * 0.004, 0))
			one = { slab = slab, cage = nil, size = size, at = piece.at, frame = frame, shade = -1, seen = round }
			lit[piece] = one
		end
		local colors = if piece.core then GOLD elseif full then RED else goal or OWN
		local place = (piece.at.X + piece.at.Z) * 0.045 % 1
		local shade, color = GlowBars.shade(colors, place, 0.3, now)
		if colors ~= OWN then
			shade += if colors == GOLD then 1000 elseif colors == RED then 2000 else 3000
		end
		local known = one :: Lit
		if shade ~= known.shade then
			known.shade = shade;
			(known.slab :: Part).Color = color
		end
		table.insert(near, { piece = piece, one = known, colors = colors, far = if piece.core then 0 else (piece.at - eye).Magnitude })
	end

	table.sort(near, function(a, b)
		return a.far < b.far
	end)
	local most = if GlowBars.phone() then D.PhoneOutlines else D.Outlines
	for i, entry in near do
		local one: Lit = entry.one
		-- the last few places are sticky, so two pieces equally far do not swap every tick
		if i <= most or one.cage and i <= most + 6 then
			if not one.cage then
				local shell = VoxelShell.build({ { cframe = CFrame.identity, size = one.size } }, 4, { bars = 40, planes = 8 })
				one.cage = shell and GlowBars.cage(shell)
			end
			if one.cage then
				GlowBars.draw(one.cage, one.frame, eye, 1, 0.8, entry.colors, 0.3, now, true, false)
			end
		else
			strip(one)
		end
	end
end

function PileGlow.stats(): { [string]: number }
	local slabs, cages = 0, 0
	for _, one in lit do
		slabs += 1
		cages += if one.cage then 1 else 0
	end
	return { slabs = slabs, cages = cages }
end

return PileGlow
