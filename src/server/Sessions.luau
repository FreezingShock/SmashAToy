-- Everyone playing: their session, the remotes, and sending to their screen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Frenzy = require(Shared.Frenzy)
local Rules = require(Shared.Rules)

local Server = script.Parent
local Save = require(Server.Save)
local World = require(Server.World)

local Sessions = {}

local function remote(name: string): RemoteEvent
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = ReplicatedStorage
	return event
end
local toClient = remote("ToClient")
local toServer = remote("ToServer")

export type Session = {
	player: Player,
	plot: World.Plot,
	data: Rules.Data,
	save: Save.Session,
	canSave: boolean,
	game: any, -- while playing: a ClawGame.Round, Toy Drop's (DropGame) or the Toy Cannon's (CannonGame)
	below: boolean, -- down in the rebirth area: the body waits under the pad (Features/Rebirth)
	refit: number?, -- after a rebirth: the first part of the room that does not match the save yet (Refit.later)
	rebirthAsked: number?, -- when the player first pressed REBIRTH at the console; a second press does it
	morphing: boolean, -- while the claw machine, Toy Drop or Toy Cannon turns into its next stage
	pit: { any }, -- the toys in the claw machine
	pitTier: number,
	pits: { [number]: { any } }, -- one pit per rarity, so switching never rerolls one
	board: any, -- Toy Drop's cups and gold pegs (DropGame)
	range: any, -- the Toy Cannon's toys, nil until it is built (CannonGame)
	pad: any, -- ToyView of the toy being smashed
	padInfo: { tier: number, power: number, mult: number, trait: string?, size: string?, perVoxel: number, core: number, unit: number, number: number, first: boolean?, keeper: boolean? }?,
	keeperCut: number?, -- voxels off the Keeper that is out, while it waits beside the pad
	keeperAt: number?, -- when it may take the empty pad
	firstVisit: boolean, -- a new player who has not arrived yet: they start by their first toy
	mood: any, -- the face of the toy on the pad
	frenzy: Frenzy.State,
	crew: { [string]: any }, -- the equipped workers on the floor, by id (see Crew)
	stations: { [number]: any }, -- the toys in the workers' smash zones (see StationWork)
	busyUntil: number, -- no tool can be used before this
	freeAt: number, -- no tool can be used away from the toy before this
	risingUntil: number, -- the toy on its way to the pad cannot be hit yet
	unseen: boolean?, -- the toy on the pad was just won and its owner still watches the reveal
	feedAt: number?, -- when the next queued toy is brought to the pad
	from: string?,
	fromRecord: any?, -- the toy in the line that came from it: the only one that flies up a chute -- the machine that won the last toy: its chute brings it to the line
	lineHold: number?, -- a toy just won waits on the line until its owner has seen it arrive
	landsAt: number, -- when the last thrown tool has hit
	readyAt: { [string]: number }, -- per-tool cooldowns
	lastAction: number,
	closing: boolean?, -- the server is shutting down and this save is being written: nothing changes now
	dirty: boolean,
	sent: { [string]: any }, -- what the screen has been told so far (shared/StateDelta)
	hinted: number,
	hitAt: number?, -- os.clock() of their last hit on any toy (Features/Smash)
	coming: number?, -- how many smashed toys' parts are on their way to the bag (Pickup.all)
	resting: { [string]: boolean }?, -- the weapons too weak for the hotbar, as last worked out (Snapshot)
	strongest: string?, -- what to hold in place of one of them
	lent: { [number]: boolean }?, -- the bags that come with a pass or a membership, by number (Gear.lendBags)
	lentAll: boolean?, -- their passes were known when that was last looked at
	premium: boolean, -- Roblox Plus or Premium when last looked, for the ticket timer
	waiting: number, -- codex rewards ready, to announce new ones
	passes: { [string]: boolean }, -- owned game passes, by Store id
	trials: { [string]: boolean }, -- those of them that are only a free trial (Checkout)
	passesRead: boolean?, -- Roblox has said which passes they own
	unsure: { [string]: boolean }?, -- the passes it gave no answer about
	soldAt: Vector3?, -- the stand that sold to them by itself on this visit (server/InstantSell)
	instantAt: number?, -- os.clock() of that sale
	filming: boolean?, -- Studio is recording them (server/Film)
	focus: BasePart?, -- the far machine whose room is streamed in for them (Reach)
	focusUntil: number?,
	awayIn: number?, -- seconds the pay for the time away still waits at most (server/Away)
	owed: { coins: number, left: number }?, -- coins behind the WELCOME BACK card's COLLECT (server/Away)
	restricted: boolean, -- Roblox does not allow this player paid random items
}

-- by player
Sessions.all = {} :: { [Player]: Session }
Sessions.toServer = toServer

function Sessions.send(player: Player, kind: string, payload: any?)
	toClient:FireClient(player, kind, payload)
end

-- `info` says what it is about, for its picture and color: src/shared/Notices.luau
function Sessions.toast(player: Player, text: string, tone: string?, info: { [string]: any }?)
	Sessions.send(player, "toast", { text = text, tone = tone, info = info })
end

function Sessions.character(player: Player): (Model?, BasePart?)
	local model = player.Character
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	if not model or not humanoid or humanoid.Health <= 0 then
		return nil, nil
	end
	return model, model:FindFirstChild("HumanoidRootPart") :: BasePart?
end

function Sessions.near(player: Player, position: Vector3, distance: number): boolean
	local _, root = Sessions.character(player)
	return root ~= nil and (root.Position - position).Magnitude <= distance
end

-- the time a client says it pressed something, if that is close to the server's clock
function Sessions.pressTime(stamp: any): number?
	local now = Workspace:GetServerTimeNow()
	if type(stamp) ~= "number" or stamp ~= stamp or stamp > now + 0.15 or stamp < now - Config.Claw.Latency then
		return nil
	end
	return stamp
end

return Sessions
