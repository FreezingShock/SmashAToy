-- The collection book: machines found by walking up to them, and set rewards.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Builds = require(Shared.Builds)
local Catalog = require(Shared.Models.Catalog)
local Codex = require(Shared.Codex)
local Config = require(Shared.Config)
local Rarity = require(Shared.Rarity)
local Rules = require(Shared.Rules)

local Server = script.Parent.Parent
local Sessions = require(Server.Sessions)
local ToyList = require(Server.ToyList)
local World = require(Server.World)

type Session = Sessions.Session

local send, toast = Sessions.send, Sessions.toast
local book = ToyList.book

local Book = {}

local machines: { { id: string, model: Model, plot: Instance? } } = {} -- rooms can grow, so positions are read live

local function add(root: Instance)
	for _, object in root:GetDescendants() do
		local id = object:GetAttribute("ModelId")
		if id then
			-- the book lists one machine per rarity, whatever stage is standing there
			id = string.gsub(id, "^(claw_%a+)_%d$", "%1_1")
			local plot = object.Parent
			while plot and not string.match(plot.Name, "^Plot%d+$") do
				plot = plot.Parent
			end
			table.insert(machines, { id = id, model = object :: Model, plot = plot })
		end
	end
end

-- every machine standing in the world, for the collection book; a room's come and go with its owner
function Book.init()
	add(Workspace)
	World.whenFurnished(function(plot)
		add(plot.model)
	end)
end

local function found(session: Session, id: string)
	session.data.seen[id] = true
	session.dirty = true
	local entry = Catalog.get(id)
	toast(session.player, `{if entry then (string.gsub(entry.name, " I$", "")) else id}`, "good", { kind = "found", machine = id })
end

-- marks the machines the player is standing near as found
function Book.look(session: Session, root: BasePart)
	for i = #machines, 1, -1 do
		local machine = machines[i]
		if not machine.model.Parent then -- its room was emptied
			table.remove(machines, i)
			continue
		end
		local away = root.Position - machine.model:GetPivot().Position
		if Vector3.new(away.X, 0, away.Z).Magnitude > Config.Codex.SeeRange then
			continue
		elseif machine.plot and not Builds.standsIn(machine.plot, machine.model) then
			continue -- its owner has not built it: nobody sees it
		end
		if not session.data.seen[machine.id] then
			found(session, machine.id)
		end
		-- a claw machine changes its look as it is upgraded, through the rarities in order,
		-- so standing at one finds its rarity and the ones below
		local rarity = machine.model:GetAttribute("Rarity")
		if rarity and not session.data.seen[`claw_{string.lower(rarity)}_1`] then
			for _, step in Rarity.Order do
				local id = `claw_{string.lower(step)}_1`
				if step == rarity then
					found(session, id)
					break
				end
				session.data.seen[id] = true
			end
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
		Rules.earn(session.data, coins)
		send(session.player, "bought", { key = "codex" })
		toast(session.player, "Coins from your book", "good", { kind = "prize", amount = coins })
		session.dirty = true
	end
end

Book.handlers = handlers

return Book
