-- Moves a player to a place the server picked, behind the voxel cover their client draws.
-- The client is told first ("warp"), the move happens once the cover has closed and the place has
-- loaded for them, and "warped" lets the cover open again. Asking again before the move only changes
-- where it goes; asking after it starts a new one. A refused move still sends "warped", with ok = false.
-- Dying uses the same two messages: "warp" at the death, "warped" once the new body stands in its place.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DevFlags = require(ReplicatedStorage.Shared.DevFlags)
local Warp = require(ReplicatedStorage.Shared.Warp)

local Teleport = {}

type Host = {
	send: (Player, string, any?) -> (),
	body: (Player) -> Model?, -- the living character
	allowed: (Player) -> boolean, -- checked again at the moment of the move
}
type Trip = { to: CFrame, model: Model, loading: number }

local host: Host
local trips: { [Player]: Trip } = {}

function Teleport.init(options: Host)
	host = options
	Players.RespawnTime = Warp.Respawn
end

-- everyone sees it, wherever they stand: each client draws only what is near its camera
local function tell(kind: string, payload: any)
	for _, player in Players:GetPlayers() do
		host.send(player, kind, payload)
	end
end

local function load(player: Player, trip: Trip)
	trip.loading += 1
	task.spawn(function()
		pcall(function()
			player:RequestStreamAroundAsync(trip.to.Position, Warp.StreamMax)
		end)
		trip.loading -= 1
	end)
end

function Teleport.go(player: Player, to: CFrame)
	local current = trips[player]
	if current then
		if current.to ~= to then
			current.to = to
			load(player, current)
		end
		return
	end
	local model = host.body(player)
	if not model or not host.allowed(player) then
		return
	end
	if DevFlags.skip("cutscenes") then
		model:PivotTo(to)
		host.send(player, "face", to)
		return
	end
	local trip: Trip = { to = to, model = model, loading = 0 }
	trips[player] = trip
	tell("warp", { who = player })
	load(player, trip)
	task.spawn(function()
		task.wait(Warp.Cover)
		local started = os.clock()
		while trip.loading > 0 and os.clock() - started < Warp.StreamMax do
			task.wait()
		end
		if trips[player] ~= trip then
			return -- they left
		end
		trips[player] = nil
		-- someone who died, respawned or started a claw game meanwhile stays where they are
		local ok = host.body(player) == model and host.allowed(player)
		if ok then
			model:PivotTo(trip.to)
			host.send(player, "face", trip.to)
		end
		tell("warped", { who = player, at = trip.to, ok = ok })
	end)
end

-- the player died: the cover closes, and `stand` opens it again
function Teleport.died(player: Player)
	trips[player] = nil
	tell("warp", { who = player, died = true })
end

-- a new body has just been stood at its starting place
function Teleport.stand(player: Player, at: CFrame)
	trips[player] = nil
	tell("warped", { who = player, at = at, ok = true })
end

function Teleport.forget(player: Player)
	trips[player] = nil
end

return Teleport
