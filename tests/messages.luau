-- Every message the server can send has something on the client that handles it. The client drops a
-- message it does not know without a word, so a missing line only shows in Studio.
local fs = require("@lune/fs")
local Arcade = require("./arcade")
local Mock = require("./mock")

local check = Arcade.check

-- the server makes this, and some message modules reach for it as they load
Mock.Instance.new("RemoteEvent", Mock.game:GetService("ReplicatedStorage")).Name = "ToServer"
local handled: { [string]: boolean } = {}
for _, module in Arcade.client:FindFirstChild("Messages"):GetChildren() do
	for kind in Mock.require(module) do
		handled[kind] = true
	end
end

-- calls whose message is a variable: what it can be, or none where the callers name it themselves
local VARIABLE: { [string]: { string } } = {
	["Loose.luau send(viewer, kind"] = {}, -- tell(player, pile, "...")
	["Teleport.luau send(player, kind"] = {}, -- tell("...")
	["Coop.luau send(player, kind, payload"] = {}, -- tellNearby(session, "...")
	["Coop.luau send(session.player, kind"] = {}, -- Team.tell(session, "...")
	["Coop.luau tell(session, kind"] = {},
	["Checkout.luau tell(session, asking"] = {}, -- not a message: it shows the news that waited
	["WorkerFight.luau send(player, kind, payload"] = { "workerSwing", "workerLaunch", "workerHit" },
	["Features/Talk.luau send(player, kind)"] = {}, -- screen("...")
	["Features/Rebirth.luau send(other, kind"] = {}, -- tellOthers(player, "...")
	["Doors.luau send(player, if offer.kind"] = { "openBags", "openTools" },
	["Doors.luau send(player, message"] = { "openBags", "openTools" },
}

local sent: { [string]: string } = {} -- kind, and one place that sends it
local seen: { [string]: boolean } = {}
local function scan(folder: string, under: string)
	for _, name in fs.readDir(folder) do
		local path, short = `{folder}/{name}`, under .. name
		if fs.isDir(path) then
			if name ~= "OwnerKit" then -- the owner's panel has a line of its own
				scan(path, short .. "/")
			end
			continue
		end
		for line in string.gmatch(fs.readFile(path), "[^\n]+") do
			local code = string.gsub(line, "%-%-.*", "")
			if string.find(code, "function") then
				continue
			end
			for call, args in string.gmatch(code, "([%w_%.]+)(%b())") do
				local last = string.match(call, "[%w_]+$") :: string
				-- Dev's own `send` talks to the server, and Snapshot.send sends "state" from inside
				local ours = (last == "send" or last == "tell" or last == "tellNearby" or last == "screen")
					and call ~= "Snapshot.send" and not (short == "Dev.luau" and call == "send")
				if not ours then
					continue
				end
				local kind = string.match(args, '^%("(%w+)"') or string.match(args, '^%([^,"]+, "(%w+)"')
					or string.match(args, '^%([^,"]+, [^,"]+, "(%w+)"')
				if kind then
					sent[kind] = `{short}: {call}`
					continue
				end
				local found = false
				for key, kinds in VARIABLE do
					local file, start = string.match(key, "^(%S+) %l+(%(.*)$")
					if file == short and string.sub(args, 1, #start) == start then
						found, seen[key] = true, true
						for _, one in kinds do
							sent[one] = short
						end
					end
				end
				check(found, `{short} sends a message this test cannot read: {call}{args}. Name it, or list it in VARIABLE`)
			end
		end
	end
end
scan(`{Arcade.root}/src/server`, "")

for key in VARIABLE do
	check(seen[key], `VARIABLE lists a call that is gone: {key}`)
end
check(sent.loose and sent.toast and sent.warp and sent.openBook and sent.hit, "the scan finds each way of sending")

local missing = {}
for kind, where in sent do
	if not handled[kind] then
		table.insert(missing, `"{kind}" ({where})`)
	end
end
table.sort(missing)
check(#missing == 0, `the server sends messages no module in client/Messages handles: {table.concat(missing, ", ")}`)

Arcade.done("server message")
