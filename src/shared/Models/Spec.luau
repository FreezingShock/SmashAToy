-- A model spec is plain data: a list of parts, positioned from the model's floor centre.
-- Front faces +Z, Y is up, units are studs. Plain data lets the game, the tests and the
-- preview renderer all read the same file.
--
-- kind: "spin" turns about an upright line through `at`, "roll" about a line facing the front,
-- "sway" rocks `amp` degrees about that same line, "bob" only drifts, "blink" dims in turn.
-- `lift` adds an up and down drift of that many studs to spin, roll and sway.
export type Anim = { kind: string, at: { number }?, speed: number?, amp: number?, lift: number?, phase: number? }

export type Part = {
	name: string,
	size: { number },
	pos: { number },
	rot: { number }?, -- degrees, applied X then Y then Z (CFrame.Angles)
	color: { number },
	material: string?, -- Enum.Material name, default SmoothPlastic
	transparency: number?,
	shape: string?, -- "Ball", "Cylinder" (length along its own X) or "Wedge" (slopes down to -Z)
	text: string?, -- painted on the +Z face
	textColor: { number }?,
	font: string?, -- a key of Shared/Fonts for the text, which then gets a dark outline
	light: number?, -- PointLight range
	collide: boolean?, -- false for trim that players should pass through
	group: string?, -- child Model to put the part in
	anim: Anim?, -- how the part moves by itself (see client/ClawIdle)
	role: string?, -- what the part is for, so the game can recolor it ("body", "trim", "glow", "floor")
}

local Spec = {}

function Spec.new()
	local parts: { Part } = {}
	local spec = { parts = parts }

	local function push(name: string, size: { number }, pos: { number }, color: { number }, extra: { [string]: any }?): Part
		local part: any = { name = name, size = size, pos = pos, color = color }
		for key, value in extra or {} do
			part[key] = value
		end
		table.insert(parts, part)
		return part
	end

	function spec.box(name: string, x: number, y: number, z: number, w: number, h: number, d: number, color: { number }, extra: { [string]: any }?)
		return push(name, { w, h, d }, { x, y, z }, color, extra)
	end

	function spec.ball(name: string, x: number, y: number, z: number, diameter: number, color: { number }, extra: { [string]: any }?)
		local part = push(name, { diameter, diameter, diameter }, { x, y, z }, color, extra)
		part.shape = "Ball"
		return part
	end

	-- a cylinder lying along the world axis "x", "y" or "z"
	function spec.cyl(name: string, axis: string, x: number, y: number, z: number, length: number, diameter: number, color: { number }, extra: { [string]: any }?)
		local part = push(name, { length, diameter, diameter }, { x, y, z }, color, extra)
		part.shape = "Cylinder"
		if axis == "y" then
			part.rot = { 0, 0, 90 }
		elseif axis == "z" then
			part.rot = { 0, 90, 0 }
		end
		return part
	end

	-- a straight bar between two points in the X/Y plane at depth z
	function spec.bar(name: string, x1: number, y1: number, x2: number, y2: number, z: number, thickness: number, color: { number }, extra: { [string]: any }?)
		local dx, dy = x2 - x1, y2 - y1
		local part = push(name, { math.sqrt(dx * dx + dy * dy), thickness, thickness }, { (x1 + x2) / 2, (y1 + y2) / 2, z }, color, extra)
		part.rot = { 0, 0, math.deg(math.atan2(dy, dx)) }
		return part
	end

	return spec
end

return Spec
