-- What each gear upgrade looks like on the workshop's stage, in the pieces of ToolModels.
-- The front is towards -Z and the pieces stand on nothing: the stage puts them on its podium.
local STEEL, DARK, INK = { 186, 196, 220 }, { 92, 98, 124 }, { 40, 36, 66 }
local PINK, GOLD, RED, WHITE = { 255, 92, 190 }, { 255, 200, 56 }, { 235, 64, 84 }, { 255, 255, 255 }
local GREEN, CYAN, VIOLET, ORANGE = { 86, 214, 98 }, { 80, 232, 255 }, { 142, 96, 240 }, { 255, 150, 50 }

local GearModels = {}

local function claw(): { any }
	local out = {
		{ { 1.8, 0.5, 1.8 }, { 0, 4.1, 0 }, DARK, "SmoothPlastic" },
		{ { 1.2, 0.35, 1.2 }, { 0, 4.5, 0 }, INK, "SmoothPlastic" },
		{ { 0.34, 1, 0.34 }, { 0, 5.1, 0 }, STEEL, "SmoothPlastic" },
		{ { 1.5, 1, 1.5 }, { 0, 3.4, 0 }, PINK, "SmoothPlastic" },
		{ { 1.6, 0.18, 1.6 }, { 0, 3.45, 0 }, CYAN, "Neon" },
		{ { 1, 0.4, 1 }, { 0, 2.8, 0 }, DARK, "SmoothPlastic" },
	}
	-- four fingers: out from the hub, down, then in to a tip
	for i = 0, 3 do
		local turn = i * 90 + 45
		local x, z = math.sin(math.rad(turn)), math.cos(math.rad(turn))
		local function finger(size: { number }, reach: number, y: number, tilt: number, color: { number })
			-- turned about Y first, then tilted: written out as X, Y, Z angles
			local cf = CFrame.Angles(0, math.rad(turn), 0) * CFrame.Angles(math.rad(tilt), 0, 0)
			local rx, ry, rz = cf:ToEulerAnglesXYZ()
			table.insert(out, { size, { x * reach, y, z * reach }, color, "SmoothPlastic", rot = { math.deg(rx), math.deg(ry), math.deg(rz) } })
		end
		finger({ 0.36, 0.36, 1.3 }, 0.95, 2.75, 25, STEEL)
		finger({ 0.42, 0.42, 0.42 }, 1.5, 2.45, 0, GOLD)
		finger({ 0.36, 1.5, 0.3 }, 1.5, 1.7, 0, STEEL)
		finger({ 0.36, 1, 0.3 }, 1.2, 0.7, 40, STEEL)
		finger({ 0.42, 0.34, 0.36 }, 0.85, 0.3, 40, PINK)
	end
	return out
end

local function buyer(): { any }
	local out = {
		{ { 4, 1.2, 3 }, { 0, 0.6, 0 }, VIOLET, "SmoothPlastic" },
		{ { 3.2, 0.7, 0.16 }, { 0, 0.6, -1.55 }, INK, "SmoothPlastic" },
		{ { 0.9, 0.18, 0.2 }, { 0, 0.62, -1.7 }, GOLD, "SmoothPlastic" },
		{ { 3.6, 1.1, 1.7 }, { 0, 1.7, 0.5 }, VIOLET, "SmoothPlastic", rot = { 12, 0, 0 } },
		{ { 2.4, 1.3, 0.5 }, { 0, 3.1, 0.9 }, INK, "SmoothPlastic" },
		{ { 2, 0.9, 0.12 }, { 0, 3.1, 0.62 }, GREEN, "Neon" },
		{ { 0.3, 0.8, 0.3 }, { 0, 2.4, 1 }, DARK, "SmoothPlastic" },
	}
	for i, color in { GOLD, CYAN, PINK, GREEN, ORANGE, WHITE } do
		table.insert(out, { { 0.44, 0.24, 0.4 }, { -1.05 + 0.7 * ((i - 1) % 3) + 0.35, 2.15 + 0.13 * math.floor((i - 1) / 3), -0.35 + 0.6 * math.floor((i - 1) / 3) },
			color, "SmoothPlastic", rot = { 12, 0, 0 } })
	end
	for i = 0, 3 do -- a stack of coins beside it
		table.insert(out, { { 0.26, 1.1, 1.1 }, { 2.7 + 0.08 * (i % 2), 0.14 + 0.27 * i, -0.7 }, GOLD, "SmoothPlastic", "Cylinder", rot = { 0, 0, 90 } })
	end
	return out
end

local function magnet(): { any }
	local out = {
		{ { 3.8, 1.1, 1.2 }, { 0, 3.6, 0 }, RED, "SmoothPlastic" },
		{ { 2.6, 0.5, 1.2 }, { 0, 4.35, 0 }, RED, "SmoothPlastic" },
	}
	for _, side in { -1, 1 } do
		table.insert(out, { { 1.2, 2, 1.2 }, { 1.3 * side, 2.1, 0 }, RED, "SmoothPlastic" })
		table.insert(out, { { 1.3, 0.8, 1.3 }, { 1.3 * side, 0.8, 0 }, STEEL, "SmoothPlastic" })
		table.insert(out, { { 0.24, 1.6, 0.06 }, { 1.05 * side, 2.4, -0.62 }, WHITE, "SmoothPlastic" })
		-- cubes on their way in
		table.insert(out, { { 0.42, 0.42, 0.42 }, { 1.5 * side, 0, -0.1 }, CYAN, "Neon", rot = { 20, 30 * side, 15 } })
		table.insert(out, { { 0.3, 0.3, 0.3 }, { 0.8 * side, -0.35, 0.3 }, GOLD, "SmoothPlastic", rot = { 40, 10, 25 * side } })
	end
	return out
end

local function core(): { any }
	local out = {
		{ { 4.4, 0.7, 2 }, { 0, 0.35, 0 }, DARK, "SmoothPlastic" },
		{ { 3.8, 0.3, 1.5 }, { 0, 0.8, 0 }, STEEL, "SmoothPlastic" },
		-- the core, half out of its shell
		{ { 1.3, 1.3, 1.3 }, { 0, 2.1, 0 }, CYAN, "Neon", rot = { 35, 45, 0 } },
		{ { 1.5, 0.6, 1.5 }, { 0, 1.3, 0 }, ORANGE, "SmoothPlastic" },
	}
	for _, side in { -1, 1 } do
		table.insert(out, { { 0.7, 2.7, 1.7 }, { 1.65 * side, 2.1, 0 }, GOLD, "SmoothPlastic" })
		table.insert(out, { { 0.4, 0.9, 1.2 }, { 1.2 * side, 2.1, 0 }, STEEL, "SmoothPlastic" })
		table.insert(out, { { 0.9, 0.44, 0.44 }, { 2.4 * side, 2.1, 0 }, STEEL, "SmoothPlastic" })
		table.insert(out, { { 0.26, 1.6, 0.34 }, { 2.9 * side, 2.1, 0 }, RED, "SmoothPlastic" })
		table.insert(out, { { 0.3, 0.3, 0.3 }, { 0.6 * side, 3.35 + 0.2 * side, -0.2 }, ORANGE, "SmoothPlastic", rot = { 30, 20, 40 * side } })
	end
	return out
end

local function frenzy(): { any }
	local out = {
		{ { 2.6, 3.8, 2.6 }, { 0, 2.2, 0 }, INK, "SmoothPlastic" },
		{ { 2.9, 0.5, 2.9 }, { 0, 0.25, 0 }, ORANGE, "SmoothPlastic" },
		{ { 2.9, 0.5, 2.9 }, { 0, 4.1, 0 }, ORANGE, "SmoothPlastic" },
		{ { 1.2, 0.5, 1.2 }, { 0, 4.6, 0 }, STEEL, "SmoothPlastic" },
		-- the bolt on the front
		{ { 0.5, 1.2, 0.2 }, { 0.3, 2.9, -1.36 }, GOLD, "Neon", rot = { 0, 0, -20 } },
		{ { 1.2, 0.36, 0.2 }, { 0, 2.25, -1.36 }, GOLD, "Neon" },
		{ { 0.5, 1.2, 0.2 }, { -0.3, 1.6, -1.36 }, GOLD, "Neon", rot = { 0, 0, -20 } },
	}
	for i = 0, 3 do -- its charge, on the sides
		for _, side in { -1, 1 } do
			table.insert(out, { { 0.16, 0.5, 1.7 }, { 1.34 * side, 1.05 + 0.75 * i, 0 }, ({ RED, ORANGE, GOLD, GREEN })[i + 1], "Neon" })
		end
	end
	return out
end

local BUILT = { claw = claw(), buyer = buyer(), magnet = magnet(), core = core(), frenzy = frenzy() }

-- a backpack in the colors of the bag it is (shared/Bags)
local function bag(info: any): { any }
	local color, trim = info.color, info.trim
	local out = {
		{ { 3, 3.2, 1.7 }, { 0, 1.9, 0 }, color, "SmoothPlastic" },
		{ { 3.1, 0.9, 1.9 }, { 0, 3.5, -0.05 }, trim, "SmoothPlastic" },
		{ { 2.4, 0.3, 1.4 }, { 0, 4.05, 0 }, color, "SmoothPlastic" },
		{ { 2, 1.3, 0.5 }, { 0, 1.25, -1 }, color, "SmoothPlastic" },
		{ { 2.1, 0.36, 0.6 }, { 0, 1.9, -1 }, trim, "SmoothPlastic" },
		{ { 0.4, 0.5, 0.16 }, { 0, 1.7, -1.34 }, GOLD, "SmoothPlastic" },
		{ { 1, 0.24, 0.24 }, { 0, 4.55, 0 }, trim, "SmoothPlastic" },
	}
	for _, side in { -1, 1 } do
		table.insert(out, { { 0.24, 0.5, 0.24 }, { 0.42 * side, 4.35, 0 }, trim, "SmoothPlastic" })
		table.insert(out, { { 0.44, 2.6, 0.3 }, { 0.9 * side, 2, 1 }, trim, "SmoothPlastic" })
		table.insert(out, { { 0.5, 1.4, 1.1 }, { 1.7 * side, 1.2, 0 }, trim, "SmoothPlastic" })
	end
	return out
end

-- `bagInfo` is the bag to show, for the bag upgrade only
function GearModels.get(id: string, bagInfo: any?): { any }
	return if id == "bag" then bag(bagInfo) else (BUILT :: any)[id]
end

return GearModels
