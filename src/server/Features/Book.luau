-- The collection book: machines found by walking up to them, and set rewards.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Catalog = require(Shared.Models.Catalog)
local Codex = require(Shared.Codex)
local Config = require(Shared.Config)

local Server = script.Parent.Parent
local Sessions = require(Server.Sessions)
local ToyList = require(Server.ToyList)

type Session = Sessions.Session

local send, toast = Sessions.send, Sessions.toast
local book = ToyList.book

local Book = {}

local machines: { { id: string, model: Model } } = {} -- rooms can grow, so positions are read live

-- every machine standing in the world, for the collection book
function Book.init()
	for _, object in Workspace:GetDescendants() do
		local id = object:GetAttribute("ModelId")
		if id then
			-- the book lists one machine per rarity, whatever stage is standing there
			id = string.gsub(id, "^(claw_%a+)_%d$", "%1_1")
			table.insert(machines, { id = id, model = object :: Model })
		end
	end
end

-- marks the machines the player is standing near as found
function Book.look(session: Session, root: BasePart)
	local player = session.player
	for _, machine in machines do
		local away = root.Position - machine.model:GetPivot().Position
		if
			not session.data.seen[machine.id]
			and Vector3.new(away.X, 0, away.Z).Magnitude <= Config.Codex.SeeRange
		then
			session.data.seen[machine.id] = true
			session.dirty = true
			local entry = Catalog.get(machine.id)
			toast(player, `{if entry then (string.gsub(entry.name, " I$", "")) else machine.id}`, "good", { kind = "found", machine = machine.id })
		end
	end
end

local handlers: { [string]: (Session, any) -> () } = {}

handlers.claim = function(session, id)
	if type(id) ~= "string" then
		return
	end
	local coins = Codex.claim(session.data, book, id)
	if coins then
		session.data.coins += coins
		send(session.player, "bought", { key = "codex" })
		toast(session.player, "Coins from your book", "good", { kind = "prize", amount = coins })
		session.dirty = true
	end
end

Book.handlers = handlers

return Book
