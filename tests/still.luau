-- Fast casts for the sun rays, which ask thousands of times about a map that hardly moves. Files every
-- part under the squares of floor it covers, so a cast looks at a few parts instead of all of them.
-- Answers like the mock's own Raycast: boxes only, and a ray that starts inside a part misses it.
local SQUARE = 16

return function(workspace: any, skip: any): (any, any) -> any
	local squares: { [string]: { any } } = {}
	local function each(x0: number, x1: number, z0: number, z1: number, visit: (string) -> ())
		for x = math.floor(x0 / SQUARE), math.floor(x1 / SQUARE) do
			for z = math.floor(z0 / SQUARE), math.floor(z1 / SQUARE) do
				visit(x .. "," .. z)
			end
		end
	end
	for _, part in workspace:GetDescendants() do
		if part:IsA("BasePart") and part.CanQuery ~= false and part.Size and part ~= skip then
			local at, size = part.Position, part.Size
			local reach = size.Magnitude / 2
			local entry = { part = part, frame = part.CFrame, half = { size.X / 2, size.Y / 2, size.Z / 2 } }
			each(at.X - reach, at.X + reach, at.Z - reach, at.Z + reach, function(key)
				squares[key] = squares[key] or {}
				table.insert(squares[key], entry)
			end)
		end
	end
	-- the same few hundred rays are asked over and over, so each is worked out once per copy
	local answers: { [string]: any } = {}
	return function(from, along)
		local asked = `{from} {along}`
		local answer = answers[asked]
		if answer ~= nil then
			return answer or nil
		end
		local best, found, to = 1, nil, from + along
		each(math.min(from.X, to.X), math.max(from.X, to.X), math.min(from.Z, to.Z), math.max(from.Z, to.Z), function(key)
			for _, entry in squares[key] or {} do
				local a, d = entry.frame:PointToObjectSpace(from), entry.frame:VectorToObjectSpace(along)
				local at, way = { a.X, a.Y, a.Z }, { d.X, d.Y, d.Z }
				local near, far = 0, best
				for i, half in entry.half do
					if math.abs(way[i]) < 1e-9 then
						if math.abs(at[i]) > half then
							near, far = 1, 0
						end
					else
						local one, two = (-half - at[i]) / way[i], (half - at[i]) / way[i]
						near, far = math.max(near, math.min(one, two)), math.min(far, math.max(one, two))
					end
				end
				if near > 0 and near <= far then
					best, found = near, entry.part
				end
			end
		end)
		answer = if found then { Instance = found, Position = from + along * best, Distance = along.Magnitude * best } else false
		answers[asked] = answer
		return answer or nil
	end
end
