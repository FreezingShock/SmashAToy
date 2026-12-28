-- The "state" message carries only what changed since the last one. A whole state is several
-- kilobytes, mostly the toy lists, and goes out up to ten times a second while a player smashes.
-- The server packs (Snapshot), the client merges (Messages/Windows). Remotes arrive in order.
local StateDelta = {}

local function same(a: any, b: any): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for key, value in a do
		if not same(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

-- a copy of our own, because a state holds tables straight out of the save, which change in place
local function copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for key, inner in value do
		out[key] = copy(inner)
	end
	return out
end

-- What to send of `full`. `sent` is what this player has been sent so far, and is brought up to date.
-- A key that has gone is named in `gone`. Nil when there is nothing new to say.
function StateDelta.pack(sent: { [string]: any }, full: { [string]: any }): { [string]: any }?
	local out: { [string]: any } = {}
	if next(sent) == nil then
		out.whole = true -- nothing to build on: this one is everything
	end
	for key, value in full do
		if not same(value, sent[key]) then
			out[key] = value
			sent[key] = copy(value)
		end
	end
	local gone = {}
	for key in sent do
		if full[key] == nil then
			table.insert(gone, key)
		end
	end
	for _, key in gone do
		sent[key] = nil
	end
	if #gone > 0 then
		out.gone = gone
	end
	return if next(out) then out else nil
end

-- The whole state again: `held` is kept between messages. A new table comes back each time, and a
-- value that did not change is the same one as before, so do not change it in place. Nil while the
-- first whole one has not been seen.
function StateDelta.merge(held: { [string]: any }, message: { [string]: any }): { [string]: any }?
	if message.whole then
		table.clear(held)
	elseif next(held) == nil then
		return nil
	end
	for key, value in message do
		if key ~= "gone" and key ~= "whole" then
			held[key] = value
		end
	end
	for _, key in message.gone or {} do
		held[key] = nil
	end
	return table.clone(held)
end

return StateDelta
