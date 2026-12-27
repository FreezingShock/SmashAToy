-- Players arriving and leaving: their save, their room, their session.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)
local Frenzy = require(Shared.Frenzy)
local Rules = require(Shared.Rules)

local Server = script.Parent
local Away = require(Server.Away)
local Checkout = require(Server.Checkout)
local ClawGame = require(Server.ClawGame)
local ClawUpgrade = require(Server.ClawUpgrade)
local CannonGame = require(Server.CannonGame)
local CannonUpgrade = require(Server.CannonUpgrade)
local DropGame = require(Server.DropGame)
local DropUpgrade = require(Server.DropUpgrade)
local Funnels = require(Server.Funnels)
local Conveyor = require(Server.Conveyor)
local Crew = require(Server.Crew)
local Gear = require(Server.Gear)
local GearStands = require(Server.GearStands)
local KeeperShelf = require(Server.KeeperShelf)
local Npcs = require(Server.Npcs)
local Pickup = require(Server.Pickup)
local RebirthStand = require(Server.RebirthStand)
local Refit = require(Server.Refit)
local Room = require(Server.Room)
local Save = require(Server.Save)
local Sessions = require(Server.Sessions)
local Spectate = require(Server.Spectate)
local Statues = require(Server.Statues)
local Teleport = require(Server.Teleport)
local ToyList = require(Server.ToyList)
local ToyPad = require(Server.ToyPad)
local World = require(Server.World)

type Session = Sessions.Session

local sessions, send, toast = Sessions.all, Sessions.send, Sessions.toast
local toys, toysByTier = ToyList.byId, ToyList.byTier

local Join = {}

local ProfileStore = require(Server.Vendor.ProfileStore)
local saves = Save.new(ProfileStore)
Join.testName = saves.test -- the throwaway save this server is on, if any
-- tells the client to label the screen; always nil outside Studio
ReplicatedStorage:SetAttribute("TestSave", saves.test)

local plots: { World.Plot } = {}

local STREAM_WAIT = 3 -- seconds a new body waits for its room to arrive

-- everyone starts in their own room, and comes back to it after dying, centred and looking straight in;
-- a new player starts further in, by their first toy
local function arrival(session: Session): CFrame
	local plot = session.plot
	return if session.firstVisit and session.pad then plot.starterCFrame else plot.spawnCFrame
end

-- a free first toy, once, so a new player can smash before learning the claw
local function giveStarter(session: Session)
	if Config.StarterToy and Rules.neverPlayed(session.data) then
		session.data.starter = true
		local first = toysByTier[1][1]
		for _, toy in toysByTier[1] do
			if toy.id == Economy.Start.toy then
				first = toy
			end
		end
		ToyPad.set(session, first, 1, 0)
	end
end

local function onCharacter(session: Session, model: Model)
	session.below = false -- a new body stands in the room
	local root = model:WaitForChild("HumanoidRootPart", 10)
	if not root then
		return
	end
	local function group(part: Instance)
		if part:IsA("BasePart") then
			part.CollisionGroup = "Players"
		end
	end
	for _, part in model:GetDescendants() do
		group(part)
	end
	model.DescendantAdded:Connect(group)
	-- a short delay, so the engine's own spawn placement does not override ours
	task.delay(0.1, function()
		if model.Parent then
			local at = arrival(session)
			-- sent before the move, so the character never stands in a room that is not there yet (that
			-- is Roblox's pause); it waits at the spawn pad, and moves anyway if this takes too long
			pcall(function()
				session.player:RequestStreamAroundAsync(at.Position, STREAM_WAIT)
			end)
			if not model.Parent then
				return
			end
			session.firstVisit = false
			model:PivotTo(at)
			-- turning the character does not turn the camera, so the client does that
			send(session.player, "face", at)
			Refit.settle(session)
			Gear.giveTools(session)
			Gear.wearBag(session)
			Teleport.stand(session.player, at)
		end
	end)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Died:Connect(function()
			DropGame.leave(session)
			send(session.player, "cancel")
			if sessions[session.player] == session then -- not while leaving
				Teleport.died(session.player)
			end
		end)
	end
end

-- one step of a player leaving: a step that fails is reported, and the save and the room still get their turn
local function leaveStep(name: string, run: () -> ())
	local ok, problem = pcall(run)
	if not ok then
		warn(`[Leave] {name}: {problem}`)
	end
end

local function removePlayer(player: Player)
	local session = sessions[player]
	if not session then
		return
	end
	sessions[player] = nil
	local plot = session.plot
	Teleport.forget(player)
	leaveStep("conversation", function()
		Npcs.forget(player)
	end)
	leaveStep("game", function()
		DropGame.leave(session)
	end)
	leaveStep("watchers", function()
		Spectate.leave(session)
	end)
	leaveStep("loose parts", function()
		Pickup.bank(player, session.data)
	end)
	leaveStep("away pay", function()
		Away.settle(session)
	end)
	leaveStep("save", session.save.close)
	leaveStep("workers", function()
		Crew.clear(session)
	end)
	leaveStep("toy", function()
		if session.pad then
			session.pad:destroy()
		end
	end)
	leaveStep("ceiling line", function()
		Conveyor.clear(plot)
	end)
	leaveStep("trophies", function()
		Room.clearTrophies(plot)
	end)
	leaveStep("room size", function()
		World.setSize(plot, 0)
		World.movePad(plot)
	end)
	leaveStep("room stage", function()
		World.setStage(plot, 0)
	end)
	leaveStep("gear", function()
		GearStands.refresh(plot.model)
	end)
	leaveStep("keepers", function()
		KeeperShelf.show(plot.model, nil)
	end)
	leaveStep("claw machine", function()
		ClawUpgrade.reset(plot)
	end)
	leaveStep("toy drop", function()
		DropUpgrade.reset(plot)
	end)
	leaveStep("toy cannon", function()
		CannonUpgrade.reset(plot)
	end)
	leaveStep("streaming", function()
		-- Roblox forgets a player who has left, and errors when asked to; one whose save moved away is still here
		if player:IsDescendantOf(game) then
			plot.machine:RemovePersistentPlayer(player)
			plot.drop:RemovePersistentPlayer(player)
			plot.cannon:RemovePersistentPlayer(player)
			plot.chute:RemovePersistentPlayer(player)
		end
	end)
	leaveStep("statue", function()
		Statues.clear(plot.index)
	end)
	leaveStep("sign", function()
		Room.clearSign(plot)
		RebirthStand.reset(plot)
	end)
	leaveStep("furnishings", function()
		World.strip(plot)
	end)
	plot.owner = nil -- last, so nobody moves into a room that is still being cleared
end

local joining: { [Player]: boolean } = {}

local function addPlayer(player: Player)
	if sessions[player] or joining[player] then
		return
	end
	joining[player] = true
	local function giveUp()
		joining[player] = nil
	end
	local save, problem = saves.open(player, {
		onClosing = function(data)
			local session = sessions[player]
			if session then
				session.closing = true -- the write is on its way: whatever changed now would be half saved
				leaveStep("game", function()
					DropGame.leave(session) -- what was already won is saved, the rest costs nothing
				end)
			end
			leaveStep("loose parts", function()
				Pickup.bank(player, data)
			end)
			if session then
				leaveStep("away pay", function()
					Away.settle(session)
				end)
			end
		end,
		onLost = function()
			if sessions[player] then
				removePlayer(player)
				player:Kick("Your save was opened on another server. Please join again.")
			end
		end,
	})
	if not save then
		giveUp()
		if player.Parent then
			player:Kick(problem)
		end
		return
	end
	if not player.Parent then
		giveUp()
		save.close()
		return
	end
	local plot: World.Plot? = nil
	for _, candidate in plots do
		if not candidate.owner then
			plot = candidate
			break
		end
	end
	if not plot then
		giveUp()
		save.close()
		player:Kick("Every Arcade on this server is taken. Please join again.")
		return
	end
	plot.owner = player
	-- what stands is said first, so no screen shows an unbought thing while the room goes in, a step a frame
	plot.model:SetAttribute("Owner", player.UserId)
	Room.tellBuilt({ plot = plot, data = save.data })
	World.furnish(plot, task.wait)
	giveUp()
	if not player.Parent then -- left while the room went in
		save.close()
		World.strip(plot)
		plot.model:SetAttribute("Owner", nil)
		plot.model:SetAttribute("Stages", nil)
		plot.model:SetAttribute("Built", nil)
		plot.owner = nil
		return
	end
	plot.machine:AddPersistentPlayer(player) -- always loaded for its owner, however far away they are
	plot.drop:AddPersistentPlayer(player)
	plot.cannon:AddPersistentPlayer(player)
	plot.chute:AddPersistentPlayer(player)
	local session: Session = {
		player = player,
		plot = plot,
		data = save.data,
		save = save,
		canSave = save.persists(),
		game = nil,
		below = false,
		morphing = false,
		pit = {},
		pitTier = 0,
		pits = {},
		pad = nil,
		padInfo = nil,
		mood = nil,
		frenzy = Frenzy.new(),
		busyUntil = 0,
		landsAt = 0,
		freeAt = 0,
		risingUntil = 0,
		feedAt = nil,
		crew = {},
		stations = {},
		readyAt = {},
		lastAction = 0,
		dirty = true,
		sent = {},
		hinted = 0,
		premium = false,
		waiting = 0,
		passes = {},
		trials = {},
		restricted = true,
		awayIn = Config.Workers.Away.Wait,
		firstVisit = Rules.neverPlayed(save.data), -- read before the free toy marks the save as played
	}
	sessions[player] = session
	Room.paintSign(session)
	Statues.show(plot.index, player)
	task.spawn(Checkout.join, session)
	Rules.restorePad(session.data, function(id)
		return toys[id] ~= nil
	end)
	local pad = session.data.pad
	if pad then
		ToyPad.set(session, toys[pad.id], pad.mult, pad.removed, pad.trait, pad.size)
	end
	Funnels.join(session) -- before the free toy marks the save as played
	giveStarter(session)
	Room.refresh(session) -- first, because a bigger room moves the machine
	ClawGame.stock(session)
	DropGame.stock(session)
	CannonGame.stock(session)
	Room.refreshTrophies(session)

	player.CharacterAdded:Connect(function(model)
		onCharacter(session, model)
	end)
	if player.Character then
		task.spawn(onCharacter, session, player.Character)
	end
	if saves.test then
		toast(player, `Test save "{saves.test}". Your Studio save is untouched.`, "warn", { kind = "save" })
	end
	if session.data.gearBack > 0 then
		toast(player, "Dice polish is gone and your dice hold all the luck. Its coins are back:", "good", { kind = "prize", amount = session.data.gearBack })
		session.data.gearBack = 0
	end
	if not session.canSave then
		toast(player, "Saving is off here, so progress will reset when you leave.", "warn", { kind = "save" })
	end
end

function Join.start(rooms: { World.Plot })
	plots = rooms
	Players.PlayerAdded:Connect(addPlayer)
	Players.PlayerRemoving:Connect(removePlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(addPlayer, player)
	end
end

return Join
