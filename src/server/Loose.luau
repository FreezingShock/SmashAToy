-- Loose pieces knocked off toys. Each player has their own budget, and nothing is ever
-- thrown away: past the budget, voxels and value are folded into an existing piece.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Build = require(script.Parent.Build)

local D = Config.Debris

local Loose = {}

export type Piece = {
	part: Part,
	voxels: number,
	value: number,
	core: boolean,
	born: number,
	rest: number,
	home: Vector3,
}

local pieces: { [Player]: { Piece } } = {}
local rng = Random.new()

function Loose.count(player: Player): number
	return pieces[player] and #pieces[player] or 0
end

function Loose.add(player: Player, folder: Instance, spec: {
	cframe: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	reflectance: number?,
	velocity: Vector3,
	voxels: number,
	value: number,
	core: boolean,
	home: Vector3,
})
	local list = pieces[player]
	if not list then
		list = {}
		pieces[player] = list
	end
	if #list >= D.MaxPerPlayer and not spec.core then
		for i = #list, 1, -1 do
			local piece = list[i]
			if not piece.core then
				piece.voxels += spec.voxels
				piece.value += spec.value
				local s = piece.part.Size
				local grow = 1.04
				piece.part.Size = Vector3.new(math.min(s.X * grow, 2.6), math.min(s.Y * grow, 2.6), math.min(s.Z * grow, 2.6))
				return
			end
		end
	end
	local part = Build.part(folder, {
		Name = if spec.core then "Core" else "Loose",
		Size = spec.size,
		CFrame = spec.cframe,
		Color = spec.color,
		Material = spec.material,
		Reflectance = spec.reflectance or 0,
		CollisionGroup = "Debris",
		CastShadow = false,
		CanQuery = false,
		Anchored = false,
	})
	if spec.core then
		local light = Instance.new("PointLight")
		light.Color = spec.color
		light.Range = 12
		light.Brightness = 3
		light.Parent = part
	end
	part.AssemblyLinearVelocity = spec.velocity
	part.AssemblyAngularVelocity = rng:NextUnitVector() * 6
	part:SetNetworkOwner(nil)
	table.insert(list, {
		part = part,
		voxels = spec.voxels,
		value = spec.value,
		core = spec.core,
		born = os.clock(),
		rest = 0,
		home = spec.home,
	})
end

-- the velocity that lobs a piece from `from` so it lands on `to`
function Loose.lob(from: Vector3, to: Vector3): Vector3
	local up, gravity = D.LobSpeed, D.Gravity
	local height = math.max(0, from.Y - to.Y)
	local seconds = (up + math.sqrt(up * up + 2 * gravity * height)) / gravity
	return Vector3.new((to.X - from.X) / seconds, up, (to.Z - from.Z) / seconds)
end

-- tosses every ordinary piece on the floor to one spot
function Loose.gather(player: Player, to: Vector3)
	for _, piece in pieces[player] or {} do
		local part = piece.part
		if not piece.core and part.Parent then
			part.Anchored = false
			part:SetNetworkOwner(nil)
			part.AssemblyLinearVelocity = Loose.lob(part.Position, to)
			piece.rest = 0
		end
	end
end

-- Settles resting pieces and offers pieces near the character to `take`,
-- which returns how many voxels and how much value the bag accepted.
function Loose.step(player: Player, dt: number, position: Vector3?, take: (number, number) -> (number, number), reach: number?): { Vector3 }
	local list = pieces[player]
	local picked = {}
	if not list then
		return picked
	end
	local now = os.clock()
	for i = #list, 1, -1 do
		local piece = list[i]
		local part = piece.part
		if not part.Parent or part.Position.Y < -20 then
			-- never lose money to a physics glitch: put it back by the pad
			if part.Parent then
				part.CFrame = CFrame.new(piece.home + Vector3.new(0, 6, 5))
				part.AssemblyLinearVelocity = Vector3.zero
				part.Anchored = false
				piece.rest = 0
			else
				table.remove(list, i)
			end
			continue
		end
		if position and now - piece.born > D.PickupDelay and (part.Position - position).Magnitude < (reach or D.CollectRadius) then
			local voxels, value = take(piece.voxels, piece.value)
			if voxels > 0 then
				table.insert(picked, part.Position)
				piece.voxels -= voxels
				piece.value -= value
				if piece.voxels <= 1e-6 then
					part:Destroy()
					table.remove(list, i)
					continue
				end
			end
		end
		if not part.Anchored then
			if part.AssemblyLinearVelocity.Magnitude < D.SettleSpeed then
				piece.rest += dt
				if piece.rest > D.SettleTime then
					part.Anchored = true
				end
			else
				piece.rest = 0
			end
		end
	end
	return picked
end

-- moves a player's pieces along with their smash pad
function Loose.shift(player: Player, delta: Vector3)
	for _, piece in pieces[player] or {} do
		piece.part.CFrame += delta
		piece.home += delta
	end
end

-- a player's pieces, for the Sweeper to choose from. Do not change the list.
function Loose.list(player: Player): { Piece }
	return pieces[player] or {}
end

-- Offers one piece to `take` and removes it once it is empty. Returns true if any was taken.
function Loose.take(player: Player, piece: Piece, take: (number, number) -> (number, number)): boolean
	local list = pieces[player]
	local index = list and table.find(list, piece)
	if not list or not index or not piece.part.Parent then
		return false
	end
	local voxels, value = take(piece.voxels, piece.value)
	if voxels <= 0 then
		return false
	end
	piece.voxels -= voxels
	piece.value -= value
	if piece.voxels <= 1e-6 then
		piece.part:Destroy()
		table.remove(list, index)
	end
	return true
end

-- Removes all of a player's pieces and returns their total voxels and value.
function Loose.drain(player: Player): (number, number)
	local voxels, value = 0, 0
	for _, piece in pieces[player] or {} do
		voxels += piece.voxels
		value += piece.value
		piece.part:Destroy()
	end
	pieces[player] = nil
	return voxels, value
end

return Loose
